"""FastAPI Backend cho ứng dụng Tra cứu Pháp luật Việt Nam (Android & iOS)."""
from __future__ import annotations

import logging
import uuid
from pathlib import Path
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles

from .config import get_settings
from .db import (
    get_article_detail,
    get_conn,
    get_dashboard_stats,
    get_document_detail,
    get_health_counts,
    get_qa_log,
    list_documents,
    list_domains,
    log_qa,
)
from .llm import build_extractive_answer, embed_query, generate_answer
from .retrieval import hybrid_search
from .schemas import (
    DISCLAIMER_TEXT,
    ArticleDetail,
    ChatRequest,
    ChatResponse,
    DocumentDetail,
    DocumentSummary,
    DomainItem,
    HealthResponse,
    SearchResultItem,
)
from .security import SlidingWindowRateLimiter, describe_llm_error, is_admin, redact_secrets
from .verifier import verify_generation

logger = logging.getLogger("tra_phap_luat")

WEB_DIR = Path(__file__).resolve().parent.parent / "web"

app = FastAPI(
    title="Tra Pháp Luật Online API",
    description="API tra cứu pháp luật chính thống từ Công báo Chính phủ có kiểm chứng trích dẫn nguyên văn.",
    version="1.0.0",
)

# App điện thoại (Android/iOS) không cần CORS. Chỉ bật khi có trang web ở tên miền khác gọi API,
# liệt kê tên miền đó trong CORS_ORIGINS (vd: https://tracuuphapluat.vn). "*" = cho phép mọi nơi.
_cors_origins = get_settings().cors_origins
if _cors_origins:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=_cors_origins,
        allow_credentials=False,
        allow_methods=["GET", "POST"],
        allow_headers=["Content-Type", "X-Admin-Token"],
    )

_rate_limiter = SlidingWindowRateLimiter(window_seconds=60.0)


def _client_ip(request: Request) -> str:
    if get_settings().trust_proxy_headers:
        fwd = request.headers.get("x-forwarded-for", "")
        if fwd:
            return fwd.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _rate_limit(bucket: str, limit_attr: str):
    def _dep(request: Request) -> None:
        limit = getattr(get_settings(), limit_attr)
        ok, retry_after = _rate_limiter.check(f"{bucket}:{_client_ip(request)}", limit)
        if not ok:
            raise HTTPException(
                status_code=429,
                detail="Bạn gửi yêu cầu quá nhanh. Vui lòng thử lại sau ít phút.",
                headers={"Retry-After": str(retry_after)},
            )

    return _dep


def _sanitize_rejected(items: list[Any]) -> list[Any]:
    """Che mọi chuỗi giống khóa API trong nhật ký kiểm chứng (phòng thủ nhiều lớp)."""

    def _clean(v: Any) -> Any:
        if isinstance(v, str):
            return redact_secrets(v)
        if isinstance(v, dict):
            return {k: _clean(x) for k, x in v.items()}
        if isinstance(v, list):
            return [_clean(x) for x in v]
        return v

    return [_clean(x) for x in items]

if WEB_DIR.exists():
    app.mount("/static", StaticFiles(directory=str(WEB_DIR)), name="static")


@app.get("/api/health", response_model=HealthResponse)
def health() -> HealthResponse:
    settings = get_settings()
    try:
        with get_conn() as conn:
            docs, arts = get_health_counts(conn)
    except Exception as exc:  # noqa: BLE001
        # Không trả chi tiết lỗi (có thể chứa chuỗi kết nối) cho client; chỉ ghi log phía server.
        logger.error("Health check lỗi CSDL: %s", redact_secrets(str(exc)))
        raise HTTPException(status_code=503, detail="Lỗi kết nối cơ sở dữ liệu.") from exc
    return HealthResponse(
        status="ok",
        documents=docs,
        articles=arts,
        llm_provider=settings.active_llm_provider,
    )


@app.get("/api/domains", response_model=list[DomainItem])
def api_domains() -> list[DomainItem]:
    with get_conn() as conn:
        return list_domains(conn)


@app.get("/api/documents", response_model=list[DocumentSummary])
def api_documents(domain: str | None = Query(default=None)) -> list[DocumentSummary]:
    with get_conn() as conn:
        return list_documents(conn, domain=domain)


@app.get("/api/documents/{document_id}", response_model=DocumentDetail)
def api_document_detail(document_id: str) -> DocumentDetail:
    with get_conn() as conn:
        doc = get_document_detail(conn, document_id)
    if not doc:
        raise HTTPException(status_code=404, detail="Không tìm thấy văn bản pháp luật yêu cầu.")
    return doc


@app.get("/api/articles/{article_id}", response_model=ArticleDetail)
def api_article_detail(article_id: str) -> ArticleDetail:
    with get_conn() as conn:
        art = get_article_detail(conn, article_id)
    if not art:
        raise HTTPException(status_code=404, detail="Không tìm thấy điều luật yêu cầu.")
    return art


@app.get(
    "/api/search",
    response_model=list[SearchResultItem],
    dependencies=[Depends(_rate_limit("search", "rate_limit_search_per_min"))],
)
def api_search(
    q: str = Query(..., min_length=2, max_length=500),
    domain: str | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=50),
) -> list[SearchResultItem]:
    settings = get_settings()
    q_vec = embed_query(q, settings)
    with get_conn() as conn:
        units = hybrid_search(
            conn,
            question=q,
            domain=domain,
            top_k=limit,
            query_embedding=q_vec,
            embedding_model_tag=settings.active_embed_model_tag,
        )
    return [
        SearchResultItem(
            article_id=u.article_id,
            document_id=u.document_id,
            document_number=u.document_number,
            document_title=u.document_title,
            location=u.location,
            article_title=f"Điều {u.article_number}. {u.article_title}".strip()
            if u.article_title
            else f"Điều {u.article_number}",
            snippet=u.verbatim_quote[:320],
            score=u.score,
        )
        for u in units
    ]


@app.post(
    "/api/chat",
    response_model=ChatResponse,
    dependencies=[Depends(_rate_limit("chat", "rate_limit_chat_per_min"))],
)
def api_chat(req: ChatRequest) -> ChatResponse:
    settings = get_settings()
    # Mã đủ dài (128 bit) để không đoán được -> chỉ người hỏi mới mở được nhật ký kiểm chứng của mình.
    answer_id = uuid.uuid4().hex
    question = req.question.strip()

    q_vec = embed_query(question, settings)
    with get_conn() as conn:
        retrieved = hybrid_search(
            conn,
            question=question,
            domain=req.domain,
            top_k=settings.rag_top_k,
            query_embedding=q_vec,
            embedding_model_tag=settings.active_embed_model_tag,
        )

        # Không có bằng chứng đủ độ tin cậy -> từ chối trả lời đoán
        if not retrieved or retrieved[0].score < settings.rag_min_score:
            resp = ChatResponse(
                answer_id=answer_id,
                status="no_basis",
                summary="Không tìm thấy căn cứ pháp lý phù hợp trong cơ sở dữ liệu văn bản chính thống cho tình huống này.",
                citations=[],
                related_articles=[],
                warnings=[],
                disclaimer=DISCLAIMER_TEXT,
            )
            log_qa(conn, answer_id, question, req.domain, resp.status, resp.model_dump(), [], [{"reason": "no_retrieval_hit"}])
            return resp

        history_dicts = [h.model_dump() for h in req.history]
        all_rejected: list[dict] = []

        try:
            gen = generate_answer(question, retrieved, history_dicts, settings)
            ver = verify_generation(gen, retrieved, allow_summary_audit=(settings.active_llm_provider != "extractive"))
            all_rejected.extend(ver.rejected)

            # Nếu bộ kiểm chứng phát hiện số Điều hoặc con số không có trong bằng chứng -> gọi AI sửa lại 1 lần
            if ver.ok and ver.needs_retry and settings.active_llm_provider != "extractive":
                gen2 = generate_answer(
                    question,
                    retrieved,
                    history_dicts,
                    settings,
                    correction_feedback=ver.retry_reason,
                )
                ver2 = verify_generation(gen2, retrieved, allow_summary_audit=True)
                all_rejected.extend(ver2.rejected)
                if ver2.ok and not ver2.needs_retry:
                    ver = ver2
                else:
                    # Vẫn còn số liệu chưa kiểm chứng -> chuyển sang tóm tắt nguyên văn an toàn 100%
                    safe_gen = build_extractive_answer(
                        [u for u in retrieved if any(c.article_id == u.article_id for c in ver.citations)] or retrieved,
                        reason=(
                            "Để đảm bảo độ chính xác tuyệt đối và tránh sai lệch con số/câu từ, "
                            "hệ thống hiển thị trực tiếp các điều khoản nguyên văn đã đối chiếu từ Công báo Chính phủ:"
                        ),
                    )
                    ver = verify_generation(safe_gen, retrieved, allow_summary_audit=False)
        except Exception as exc:  # noqa: BLE001
            # Khi gọi API AI lỗi (hết quota / mất mạng / sai key), vẫn trả trích dẫn nguyên văn đã kiểm chứng kèm cảnh báo
            # KHÔNG lưu str(exc): thông báo lỗi httpx chứa nguyên URL (trước đây có cả API key).
            err_desc = describe_llm_error(exc)
            logger.warning("Gọi AI thất bại (%s): %s", settings.active_llm_provider, err_desc)
            all_rejected.append({"reason": "llm_call_failed", "error": err_desc})
            safe_gen = build_extractive_answer(
                retrieved,
                reason=(
                    "Không kết nối được tới dịch vụ AI tóm tắt vào lúc này; "
                    "hệ thống trả về trực tiếp các điều khoản nguyên văn liên quan đã đối chiếu từ CSDL chính phủ:"
                ),
            )
            ver = verify_generation(safe_gen, retrieved, allow_summary_audit=False)
            ver.warnings.append(f"Lưu ý kỹ thuật: Chưa gọi được AI ({settings.active_llm_provider}), đang hiển thị chế độ nguyên văn.")

        if not ver.ok or not ver.citations:
            resp = ChatResponse(
                answer_id=answer_id,
                status="no_basis",
                summary="Không tìm thấy căn cứ pháp lý đủ rõ ràng trong cơ sở dữ liệu hiện có để trả lời chính xác tình huống này.",
                citations=[],
                related_articles=ver.related_articles,
                warnings=ver.warnings,
                disclaimer=DISCLAIMER_TEXT,
            )
        else:
            resp = ChatResponse(
                answer_id=answer_id,
                status="answered",
                summary=ver.summary,
                citations=ver.citations,
                related_articles=ver.related_articles,
                warnings=ver.warnings,
                disclaimer=DISCLAIMER_TEXT,
            )

        log_qa(
            conn,
            answer_id,
            question,
            req.domain,
            resp.status,
            resp.model_dump(),
            [u.unit_id for u in retrieved],
            _sanitize_rejected(all_rejected),
        )
        return resp


@app.get("/api/stats")
def api_stats(x_admin_token: str | None = Header(default=None)) -> dict:
    settings = get_settings()
    with get_conn() as conn:
        data = get_dashboard_stats(conn)
    # Câu hỏi của người dùng là dữ liệu cá nhân: chỉ quản trị viên (gửi header X-Admin-Token) mới xem được.
    if not is_admin(x_admin_token, settings.admin_token):
        data["recent_qa"] = []
    data["llm_provider"] = settings.active_llm_provider
    data["source"] = "congbao.chinhphu.vn"
    return data


@app.get("/api/qa-logs/{answer_id}")
def api_qa_log(answer_id: str) -> dict:
    with get_conn() as conn:
        log = get_qa_log(conn, answer_id)
    if not log:
        raise HTTPException(status_code=404, detail="Không tìm thấy vết kiểm chứng cho mã câu trả lời này.")
    # Che khóa trong các bản ghi cũ (được ghi trước bản sửa lỗi lộ API key).
    log["rejected"] = _sanitize_rejected(log.get("rejected") or [])
    return log


@app.get("/", include_in_schema=False)
def serve_preview_index() -> FileResponse:
    index_path = WEB_DIR / "index.html"
    if not index_path.exists():
        raise HTTPException(status_code=404, detail="Chưa có giao diện web chạy thử.")
    return FileResponse(index_path, headers={"Cache-Control": "no-store"})
