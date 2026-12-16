"""Khách gọi AI (Google Gemini & OpenAI) và tạo vector truy vấn, kèm chế độ trích xuất nguyên văn dự phòng.

Nguyên tắc an toàn pháp lý:
- temperature = 0.0 với model đời cũ; Gemini 3.x / GPT-5+ dùng mặc định của nhà cung cấp
  (theo khuyến nghị của họ) — tính chính xác được bảo đảm bởi verifier, không phải bởi temperature.
- Bắt buộc trả JSON có cấu trúc gồm `has_basis`, `summary`, và danh sách `citations` tham chiếu
  chính xác `unit_id` trong tập bằng chứng được cung cấp.
- Nếu bằng chứng không trả lời đúng câu hỏi, bắt buộc đặt `has_basis = false`.
"""
from __future__ import annotations

import json
import logging
import re
from dataclasses import dataclass

import httpx

from .config import Settings
from .retrieval import RetrievedUnit
from .security import describe_llm_error

logger = logging.getLogger(__name__)

SYSTEM_PROMPT = """Bạn là trợ lý tra cứu văn bản quy phạm pháp luật Việt Nam.
QUY TẮC TUYỆT ĐỐI (KHÔNG ĐƯỢC VI PHẠM):
1. CHỈ sử dụng các đơn vị điều luật được cung cấp trong phần [BẰNG CHỨNG PHÁP LÝ]. TUYỆT ĐỐI KHÔNG tự nhớ, không suy đoán, không thêm bớt mức phạt, thời hạn, điều khoản hoặc tên văn bản nào nằm ngoài [BẰNG CHỨNG PHÁP LÝ].
2. Nếu [BẰNG CHỨNG PHÁP LÝ] không chứa quy định trực tiếp liên quan đến tình huống của người dùng, BẮT BUỘC đặt "has_basis": false và "citations": [].
3. Khi "has_basis": true:
   - Viết "summary" bằng tiếng Việt rõ ràng, trung thực, ngắn gọn, bám sát đúng câu chữ, con số (mức phạt tiền, điểm bị trừ, khung hình phạt, thời hạn...) trong bằng chứng.
   - Mỗi khẳng định pháp lý trong "summary" phải gắn số trích dẫn dạng [1], [2]... khớp với mục trong "citations".
   - Mọi phần tử trong "citations" PHẢI dùng đúng "unit_id" có trong [BẰNG CHỨNG PHÁP LÝ] và sao chép nguyên văn một đoạn ngắn tiêu biểu vào "excerpt" (KHÔNG tự diễn đạt lại excerpt).
   - Nếu trong bằng chứng có văn bản sửa đổi, bổ sung (ví dụ Nghị định 238/2026/NĐ-CP sửa đổi Nghị định 168/2024/NĐ-CP), phải nêu rõ quy định sửa đổi.
4. Trả về DUY NHẤT một đối tượng JSON hợp lệ theo lược đồ:
{
  "has_basis": true | false,
  "summary": "string",
  "citations": [
    {"index": 1, "unit_id": "string", "excerpt": "trích nguyên văn từ bằng chứng"}
  ]
}"""


@dataclass
class LLMGeneration:
    has_basis: bool
    summary: str
    citations: list[dict]
    raw_text: str


def _format_evidence(units: list[RetrievedUnit]) -> str:
    blocks: list[str] = []
    for idx, u in enumerate(units, start=1):
        meta = [
            f"[{idx}] unit_id={u.unit_id}",
            f"Văn bản: {u.document_number} ({u.document_type or 'Văn bản'}) - {u.document_title}",
            f"Vị trí: {u.location}",
            f"Cấu trúc: {' > '.join(u.full_path)}",
        ]
        if u.effect_note:
            meta.append(f"Hiệu lực: {u.effect_note}")
        if u.amended_by:
            meta.append(f"Lưu ý sửa đổi: Đã được sửa đổi, bổ sung bởi {', '.join(u.amended_by)}")
        meta.append("Nguyên văn:")
        meta.append(u.verbatim_quote)
        blocks.append("\n".join(meta))
    return "\n\n---\n\n".join(blocks)


def _extract_json(text: str) -> dict:
    s = (text or "").strip()
    if s.startswith("```"):
        s = re.sub(r"^```(?:json)?\s*", "", s)
        s = re.sub(r"\s*```$", "", s)
    try:
        return json.loads(s)
    except json.JSONDecodeError:
        m = re.search(r"\{.*\}", s, re.S)
        if m:
            return json.loads(m.group(0))
        raise


def embed_query(question: str, settings: Settings) -> list[float] | None:
    """Tạo vector truy vấn 768 chiều (khớp với pipeline/embed.py)."""
    prov = settings.active_llm_provider
    try:
        if prov == "gemini" and settings.gemini_api_key:
            # Khóa gửi qua header, KHÔNG đặt trong URL (URL hay bị ghi vào log / thông báo lỗi).
            url = (
                f"https://generativelanguage.googleapis.com/v1beta/models/"
                f"{settings.gemini_embed_model}:embedContent"
            )
            payload = {
                "model": f"models/{settings.gemini_embed_model}",
                "content": {"parts": [{"text": question[:4000]}]},
                "taskType": "RETRIEVAL_QUERY",
                "outputDimensionality": 768,
            }
            r = httpx.post(url, json=payload, headers=_gemini_headers(settings), timeout=15.0)
            r.raise_for_status()
            return r.json()["embedding"]["values"]

        if prov == "openai" and settings.openai_api_key:
            r = httpx.post(
                f"{settings.openai_base_url}/embeddings",
                headers={"Authorization": f"Bearer {settings.openai_api_key}"},
                json={"model": settings.openai_embed_model, "input": question[:4000], "dimensions": 768},
                timeout=15.0,
            )
            r.raise_for_status()
            return r.json()["data"][0]["embedding"]
    except Exception as exc:  # noqa: BLE001
        # Không có vector thì vẫn tìm kiếm toàn văn được; chỉ ghi log đã che khóa.
        logger.warning("Không tạo được vector truy vấn: %s", describe_llm_error(exc))
        return None
    return None


def _gemini_headers(settings: Settings) -> dict[str, str]:
    return {"x-goog-api-key": settings.gemini_api_key, "Content-Type": "application/json"}


def _model_major_version(model: str, prefix: str) -> int | None:
    m = re.match(rf"^{prefix}-(\d+)", (model or "").strip().lower())
    return int(m.group(1)) if m else None


def _is_openai_reasoning_model(model: str) -> bool:
    """GPT-5 trở đi và dòng o-series là model suy luận: không nhận temperature khi reasoning bật."""
    name = (model or "").strip().lower()
    major = _model_major_version(name, "gpt")
    return (major is not None and major >= 5) or bool(re.match(r"^o\d", name))


def _error_mentions(exc: httpx.HTTPStatusError, *words: str) -> bool:
    try:
        body = exc.response.text.lower()
    except Exception:  # noqa: BLE001
        return False
    return exc.response.status_code == 400 and any(w in body for w in words)


def _gemini_generation_config(settings: Settings, with_thinking: bool = True) -> dict:
    cfg: dict = {"responseMimeType": "application/json", "maxOutputTokens": 8192}
    major = _model_major_version(settings.gemini_model, "gemini")
    is_v3_plus = major is not None and major >= 3
    if settings.llm_temperature is not None:
        cfg["temperature"] = settings.llm_temperature
    elif not is_v3_plus:
        # Model đời 2.x: temperature 0 cho kết quả bám sát nhất.
        cfg["temperature"] = 0.0
    # Gemini 3.x: Google khuyến nghị giữ temperature mặc định; giảm độ trễ bằng thinkingLevel.
    if with_thinking and is_v3_plus and settings.gemini_thinking_level:
        cfg["thinkingConfig"] = {"thinkingLevel": settings.gemini_thinking_level}
    return cfg


def _gemini_text_from_response(data: dict) -> str:
    candidates = data.get("candidates") or []
    if not candidates:
        reason = (data.get("promptFeedback") or {}).get("blockReason", "không có candidates")
        raise ValueError(f"Gemini không trả nội dung ({reason})")
    parts = (candidates[0].get("content") or {}).get("parts") or []
    # Bỏ qua phần "thought" (suy luận nội bộ) nếu có, chỉ lấy câu trả lời.
    text = "".join(p.get("text", "") for p in parts if not p.get("thought"))
    if not text.strip():
        raise ValueError(f"Gemini trả nội dung rỗng (finishReason={candidates[0].get('finishReason')})")
    return text


def _call_gemini(user_prompt: str, settings: Settings) -> str:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{settings.gemini_model}:generateContent"

    def _post(with_thinking: bool) -> httpx.Response:
        payload = {
            "systemInstruction": {"parts": [{"text": SYSTEM_PROMPT}]},
            "contents": [{"role": "user", "parts": [{"text": user_prompt}]}],
            "generationConfig": _gemini_generation_config(settings, with_thinking=with_thinking),
        }
        r = httpx.post(url, json=payload, headers=_gemini_headers(settings), timeout=60.0)
        r.raise_for_status()
        return r

    try:
        r = _post(with_thinking=True)
    except httpx.HTTPStatusError as exc:
        # Model không hỗ trợ thinkingLevel -> thử lại một lần không có tham số này
        if _error_mentions(exc, "thinking"):
            r = _post(with_thinking=False)
        else:
            raise
    return _gemini_text_from_response(r.json())


def _openai_payload(user_prompt: str, settings: Settings, compat: bool = False) -> dict:
    payload: dict = {
        "model": settings.openai_model,
        "response_format": {"type": "json_object"},
        "messages": [
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": user_prompt},
        ],
    }
    if compat:
        # Chế độ tương thích: chỉ gửi tham số tối thiểu mà mọi model đều nhận.
        return payload
    if _is_openai_reasoning_model(settings.openai_model):
        effort = settings.openai_reasoning_effort
        if effort:
            payload["reasoning_effort"] = effort
        # Model suy luận chỉ nhận temperature khi reasoning_effort = none.
        if effort == "none":
            payload["temperature"] = settings.llm_temperature if settings.llm_temperature is not None else 0.0
    else:
        payload["temperature"] = settings.llm_temperature if settings.llm_temperature is not None else 0.0
    return payload


def _call_openai(user_prompt: str, settings: Settings) -> str:
    url = f"{settings.openai_base_url}/chat/completions"
    headers = {"Authorization": f"Bearer {settings.openai_api_key}"}

    def _post(compat: bool) -> httpx.Response:
        r = httpx.post(url, headers=headers, json=_openai_payload(user_prompt, settings, compat=compat), timeout=60.0)
        r.raise_for_status()
        return r

    try:
        r = _post(compat=False)
    except httpx.HTTPStatusError as exc:
        # Model/cổng tương thích OpenAI không nhận temperature hoặc reasoning_effort -> thử lại tối giản
        if _error_mentions(exc, "temperature", "reasoning_effort", "unsupported_parameter"):
            r = _post(compat=True)
        else:
            raise
    content = r.json()["choices"][0]["message"].get("content") or ""
    if not content.strip():
        raise ValueError("OpenAI trả nội dung rỗng")
    return content


def build_extractive_answer(units: list[RetrievedUnit], reason: str | None = None) -> LLMGeneration:
    """Chế độ dự phòng hoàn toàn không bịa đặt: chỉ liệt kê chính xác các căn cứ đã truy xuất."""
    chosen = units[:4]
    if not chosen:
        return LLMGeneration(has_basis=False, summary="", citations=[], raw_text="")

    lines = []
    if reason:
        lines.append(reason)
    else:
        lines.append(
            "Hệ thống đang chạy ở chế độ tra cứu nguyên văn (chưa cấu hình GEMINI_API_KEY hoặc OPENAI_API_KEY). "
            "Các quy định pháp luật liên quan nhất đã được đối chiếu từ Công báo Chính phủ:"
        )

    cits: list[dict] = []
    for idx, u in enumerate(chosen, start=1):
        lines.append(f"- {u.location}, {u.document_number} ({u.document_title}) [{idx}].")
        cits.append({"index": idx, "unit_id": u.unit_id, "excerpt": u.text[:240]})

    lines.append("Vui lòng đọc nguyên văn các điều khoản được trích dẫn bên dưới để áp dụng chính xác cho trường hợp của bạn.")
    return LLMGeneration(has_basis=True, summary="\n".join(lines), citations=cits, raw_text="")


def generate_answer(
    question: str,
    units: list[RetrievedUnit],
    history: list[dict],
    settings: Settings,
    correction_feedback: str | None = None,
) -> LLMGeneration:
    prov = settings.active_llm_provider
    if prov == "extractive":
        return build_extractive_answer(units)

    hist_lines: list[str] = []
    for h in history[-6:]:
        role_label = "Người dùng" if h.get("role") == "user" else "Trợ lý"
        hist_lines.append(f"{role_label}: {str(h.get('content', ''))[:400]}")
    hist_block = "\n".join(hist_lines)

    prompt_parts = []
    if hist_block:
        prompt_parts.append(f"[NGỮ CẢNH HỘI THOẠI TRƯỚC ĐÓ]\n{hist_block}")
    prompt_parts.append(f"[CÂU HỎI / TÌNH HUỐNG CỦA NGƯỜI DÙNG]\n{question}")
    prompt_parts.append(f"[BẰNG CHỨNG PHÁP LÝ CHÍNH THỐNG]\n{_format_evidence(units)}")
    if correction_feedback:
        prompt_parts.append(
            f"[YÊU CẦU SỬA LỖI KIỂM CHỨNG]\n{correction_feedback}\n"
            "Hãy viết lại câu trả lời JSON chỉ sử dụng đúng số liệu và số Điều có thật trong [BẰNG CHỨNG PHÁP LÝ]."
        )

    user_prompt = "\n\n".join(prompt_parts)
    raw = _call_gemini(user_prompt, settings) if prov == "gemini" else _call_openai(user_prompt, settings)
    parsed = _extract_json(raw)
    return LLMGeneration(
        has_basis=bool(parsed.get("has_basis", False)),
        summary=str(parsed.get("summary") or "").strip(),
        citations=list(parsed.get("citations") or []),
        raw_text=raw,
    )
