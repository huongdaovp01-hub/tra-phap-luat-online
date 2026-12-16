"""Kiểm thử tích hợp toàn bộ API và độ chính xác truy xuất trên dữ liệu thực từ Công báo Chính phủ."""
from __future__ import annotations

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health_and_domains() -> None:
    r = client.get("/api/health")
    assert r.status_code == 200
    data = r.json()
    assert data["status"] == "ok"
    assert data["documents"] >= 26
    assert data["articles"] >= 3000

    r2 = client.get("/api/domains")
    assert r2.status_code == 200
    domains = r2.json()
    assert len(domains) == 10
    for d in domains:
        assert d["document_count"] >= 1, f"Lĩnh vực {d['id']} chưa có văn bản nào!"


def test_browse_document_toc_and_article() -> None:
    r = client.get("/api/documents", params={"domain": "giao_thong"})
    assert r.status_code == 200
    docs = r.json()
    assert any(d["id"] == "nd-168-2024" for d in docs)

    r_doc = client.get("/api/documents/nd-168-2024")
    assert r_doc.status_code == 200
    detail = r_doc.json()
    assert detail["number"] == "168/2024/NĐ-CP"
    assert len(detail["toc"]) > 0

    r_art = client.get("/api/articles/nd-168-2024-d7")
    assert r_art.status_code == 200
    art = r_art.json()
    assert art["number"] == "7"
    assert "đèn tín hiệu giao thông" in art["content"]
    assert art["prev_article_id"] == "nd-168-2024-d6"
    assert art["next_article_id"] == "nd-168-2024-d8"
    assert len(art["clauses"]) >= 7


def _delete_qa_log(answer_id: str) -> None:
    from app.db import get_conn

    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("DELETE FROM qa_logs WHERE id = %s", (answer_id,))
        conn.commit()


def test_search_and_chat_traffic_red_light_verbatim() -> None:
    r = client.post(
        "/api/chat",
        json={"question": "Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?", "domain": "giao_thong"},
    )
    assert r.status_code == 200
    body = r.json()
    try:
        assert body["status"] == "answered"
        assert len(body["citations"]) >= 1
        assert all(c["verified"] is True for c in body["citations"])
        # Phải trích dẫn được đúng Điều 7 Nghị định 168/2024 và mức phạt nguyên văn 4.000.000 - 6.000.000
        quotes_joined = "\n".join(c["quote"] for c in body["citations"])
        assert "đèn tín hiệu giao thông" in quotes_joined
        assert "4.000.000 đồng" in quotes_joined or "6.000.000 đồng" in quotes_joined
        # Cảnh báo văn bản sửa đổi 238/2026/NĐ-CP
        assert any("238/2026/NĐ-CP" in w for w in body["warnings"])
    finally:
        _delete_qa_log(body["answer_id"])


def test_chat_cyber_fraud_finds_blhs_articles() -> None:
    r = client.post(
        "/api/chat",
        json={"question": "Lừa đảo qua mạng chiếm đoạt tài sản bị xử lý tội gì?", "domain": "an_ninh_mang"},
    )
    assert r.status_code == 200
    body = r.json()
    try:
        assert body["status"] == "answered"
        art_ids = {c["article_id"] for c in body["citations"]} | {a["article_id"] for a in body["related_articles"]}
        assert "vbhn-blhs-2025-d290" in art_ids or "vbhn-blhs-2025-d174" in art_ids
    finally:
        _delete_qa_log(body["answer_id"])


def test_chat_no_basis_for_nonsense() -> None:
    r = client.post(
        "/api/chat",
        json={"question": "xyzqwertyloremipsum12345"},
    )
    assert r.status_code == 200
    body = r.json()
    try:
        assert body["status"] == "no_basis"
        assert body["citations"] == []

        # Kiểm tra vết audit log
        r_log = client.get(f"/api/qa-logs/{body['answer_id']}")
        assert r_log.status_code == 200
        log = r_log.json()
        assert log["answer_id"] == body["answer_id"]
        assert log["status"] == "no_basis"
    finally:
        _delete_qa_log(body["answer_id"])


def test_preview_web_served() -> None:
    r = client.get("/")
    assert r.status_code == 200
    assert "Tra Pháp Luật Online" in r.text
    r_js = client.get("/static/app.js")
    assert r_js.status_code == 200
    r_css = client.get("/static/styles.css")
    assert r_css.status_code == 200

    r_stats = client.get("/api/stats")
    assert r_stats.status_code == 200
    st = r_stats.json()
    assert st["totals"]["documents"] >= 26
    assert st["totals"]["articles"] >= 3000
    assert st["totals"]["units"] >= 20000
    assert len(st["domains"]) == 10


# ---------------------------------------------------------------------------
# Kiểm thử bảo mật (các lỗi đã vá)
# ---------------------------------------------------------------------------
import httpx  # noqa: E402

import app.main as main_mod  # noqa: E402

FAKE_KEY = "AIzaSyFAKEFAKEFAKEFAKEFAKE12345678"


def test_llm_error_never_stores_or_returns_api_key(monkeypatch) -> None:
    monkeypatch.setenv("LLM_PROVIDER", "gemini")
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_KEY)
    monkeypatch.setenv("RATE_LIMIT_CHAT_PER_MIN", "0")
    monkeypatch.setattr(main_mod, "embed_query", lambda q, s: None)

    def _boom(*args, **kwargs):
        req = httpx.Request("POST", f"https://generativelanguage.googleapis.com/v1beta/models/x:generateContent?key={FAKE_KEY}")
        resp = httpx.Response(404, request=req)
        resp.raise_for_status()

    monkeypatch.setattr(main_mod, "generate_answer", _boom)
    r = client.post("/api/chat", json={"question": "Đi xe máy vượt đèn đỏ bị phạt bao nhiêu tiền?"})
    assert r.status_code == 200
    body = r.json()
    try:
        assert FAKE_KEY not in r.text
        r_log = client.get(f"/api/qa-logs/{body['answer_id']}")
        assert r_log.status_code == 200
        assert FAKE_KEY not in r_log.text
        assert any(x.get("reason") == "llm_call_failed" for x in r_log.json()["rejected"])
        # Kiểm tra cả dữ liệu thô trong CSDL
        from app.db import get_conn

        with get_conn() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT rejected::text AS t FROM qa_logs WHERE id = %s", (body["answer_id"],))
                assert FAKE_KEY not in cur.fetchone()["t"]
    finally:
        _delete_qa_log(body["answer_id"])


def test_stats_hides_other_users_questions_unless_admin(monkeypatch) -> None:
    monkeypatch.setenv("ADMIN_TOKEN", "test-admin-token-123")
    monkeypatch.setenv("LLM_PROVIDER", "extractive")
    monkeypatch.setenv("RATE_LIMIT_CHAT_PER_MIN", "0")
    r = client.post("/api/chat", json={"question": "Câu hỏi riêng tư về ly hôn nuôi con"})
    answer_id = r.json()["answer_id"]
    try:
        assert client.get("/api/stats").json()["recent_qa"] == []
        assert client.get("/api/stats", headers={"X-Admin-Token": "sai"}).json()["recent_qa"] == []
        admin = client.get("/api/stats", headers={"X-Admin-Token": "test-admin-token-123"}).json()
        assert any(q["answer_id"] == answer_id for q in admin["recent_qa"])
    finally:
        _delete_qa_log(answer_id)


def test_legacy_logs_with_leaked_key_are_redacted_on_read() -> None:
    import json

    from app.db import get_conn

    legacy_id = "legacy0test01"
    with get_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO qa_logs (id, question, status, response, rejected) VALUES (%s, %s, %s, %s, %s)",
                (
                    legacy_id,
                    "q",
                    "answered",
                    json.dumps({}),
                    json.dumps([{"reason": "llm_call_failed", "error": f"for url 'https://x/y?key={FAKE_KEY}'"}]),
                ),
            )
        conn.commit()
    try:
        r = client.get(f"/api/qa-logs/{legacy_id}")
        assert r.status_code == 200
        assert FAKE_KEY not in r.text
    finally:
        _delete_qa_log(legacy_id)


def test_source_download_endpoint_removed() -> None:
    assert client.get("/api/download/source").status_code == 404


def test_chat_rate_limit_returns_429(monkeypatch) -> None:
    monkeypatch.setenv("RATE_LIMIT_SEARCH_PER_MIN", "2")
    main_mod._rate_limiter.reset()
    try:
        codes = [client.get("/api/search", params={"q": "đèn tín hiệu"}).status_code for _ in range(3)]
        assert codes[:2] == [200, 200]
        assert codes[2] == 429
    finally:
        main_mod._rate_limiter.reset()


# ---------------------------------------------------------------------------
# Gọi đích danh số Điều phải trả đúng Điều đó (trước đây "Điều 174 BLHS" trả về Điều 7, 1, 6)
# ---------------------------------------------------------------------------
import pytest  # noqa: E402


@pytest.mark.parametrize(
    "question, expected_article, expected_first_location",
    [
        ("Điều 174 BLHS", "vbhn-blhs-2025-d174", "Điểm a Khoản 1 Điều 174"),
        ("Điều 174 Bộ luật Hình sự", "vbhn-blhs-2025-d174", "Điểm a Khoản 1 Điều 174"),
        ("Điều 81 Luật Hôn nhân và gia đình", "vbhn-luat-hngd-2025-d81", "Khoản 1 Điều 81"),
        ("Khoản 2 Điều 8 Nghị định 168", "nd-168-2024-d8", "Điểm a Khoản 2 Điều 8"),
        ("Điều 7 168/2024/NĐ-CP", "nd-168-2024-d7", "Điểm a Khoản 1 Điều 7"),
    ],
)
def test_explicit_article_reference_returns_that_article_first(
    monkeypatch, question: str, expected_article: str, expected_first_location: str
) -> None:
    monkeypatch.setenv("LLM_PROVIDER", "extractive")
    monkeypatch.setenv("RATE_LIMIT_CHAT_PER_MIN", "0")
    body = client.post("/api/chat", json={"question": question}).json()
    try:
        assert body["status"] == "answered"
        cites = body["citations"]
        assert cites[0]["article_id"] == expected_article
        assert cites[0]["location"] == expected_first_location
        # 3 trích dẫn đầu đều thuộc đúng Điều được hỏi
        assert all(c["article_id"] == expected_article for c in cites[:3])
    finally:
        _delete_qa_log(body["answer_id"])


def test_reference_plus_question_still_ranks_by_relevance(monkeypatch) -> None:
    monkeypatch.setenv("LLM_PROVIDER", "extractive")
    monkeypatch.setenv("RATE_LIMIT_CHAT_PER_MIN", "0")
    body = client.post("/api/chat", json={"question": "Điều 174 BLHS lừa đảo bao nhiêu tiền thì bị đi tù"}).json()
    try:
        assert body["citations"][0]["article_id"] == "vbhn-blhs-2025-d174"
    finally:
        _delete_qa_log(body["answer_id"])
