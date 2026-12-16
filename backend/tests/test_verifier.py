"""Kiểm thử đơn vị cho bộ kiểm chứng chống bịa đặt (verifier.py)."""
from __future__ import annotations

from app.llm import LLMGeneration
from app.retrieval import RetrievedUnit
from app.verifier import verify_generation


def _sample_unit() -> RetrievedUnit:
    return RetrievedUnit(
        unit_id="nd-168-2024-d7-k7-c",
        article_id="nd-168-2024-d7",
        document_id="nd-168-2024",
        document_number="168/2024/NĐ-CP",
        document_title="Nghị định quy định xử phạt vi phạm hành chính về trật tự, an toàn giao thông đường bộ",
        document_type="Nghị định",
        issued_date="2024-12-26",
        article_number="7",
        article_title="Xử phạt, trừ điểm giấy phép lái xe của người điều khiển xe mô tô, xe gắn máy",
        location="Điểm c Khoản 7 Điều 7",
        path=["Chương II. HÀNH VI VI PHẠM", "Mục 1. VI PHẠM QUY TẮC GIAO THÔNG ĐƯỜNG BỘ"],
        lead_text="7. Phạt tiền từ 4.000.000 đồng đến 6.000.000 đồng đối với người điều khiển xe thực hiện một trong các hành vi vi phạm sau đây:",
        text="c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;",
        source_url="https://congbao.chinhphu.vn/van-ban/43733.htm",
        pdf_url="https://congbaocdn.chinhphu.vn/example.doc",
        effect_note="Có hiệu lực từ 01/01/2025",
        amended_by=["238/2026/NĐ-CP"],
        is_active=True,
        score=1.0,
    )


def test_accepts_grounded_answer_and_replaces_quote_with_db_verbatim() -> None:
    u = _sample_unit()
    gen = LLMGeneration(
        has_basis=True,
        summary="Theo Điểm c Khoản 7 Điều 7 Nghị định 168/2024/NĐ-CP [1], người đi xe mô tô vượt đèn đỏ bị phạt tiền từ 4 triệu đến 6 triệu đồng.",
        citations=[
            {
                "index": 1,
                "unit_id": u.unit_id,
                "excerpt": "Không chấp hành hiệu lệnh của đèn tín hiệu giao thông",
            }
        ],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.ok is True
    assert res.needs_retry is False
    assert len(res.citations) == 1
    assert res.citations[0].verified is True
    # Phải lấy nguyên văn đầy đủ từ CSDL (bao gồm cả câu dẫn Khoản 7)
    assert res.citations[0].quote == u.verbatim_quote
    # Cảnh báo sửa đổi bởi 238/2026/NĐ-CP phải tự động xuất hiện
    assert any("238/2026/NĐ-CP" in w for w in res.warnings)


def test_rejects_fabricated_unit_id_forces_no_basis() -> None:
    u = _sample_unit()
    gen = LLMGeneration(
        has_basis=True,
        summary="Theo Điều 999 [1], bị phạt 100 triệu đồng.",
        citations=[{"index": 1, "unit_id": "fake-id-999", "excerpt": "Bịa đặt"}],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.ok is False
    assert res.citations == []
    assert any(r["reason"] == "unknown_unit_id" for r in res.rejected)


def test_flags_fabricated_penalty_number_for_retry() -> None:
    u = _sample_unit()
    gen = LLMGeneration(
        has_basis=True,
        summary="Theo Điều 7 [1], người vi phạm bị phạt tiền từ 10.000.000 đồng đến 20.000.000 đồng.",
        citations=[
            {
                "index": 1,
                "unit_id": u.unit_id,
                "excerpt": "Không chấp hành hiệu lệnh của đèn tín hiệu giao thông",
            }
        ],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.ok is True
    assert res.needs_retry is True
    assert any(r["reason"] == "ungrounded_numeric_claim" for r in res.rejected)


def test_flags_fabricated_article_number_for_retry() -> None:
    u = _sample_unit()
    gen = LLMGeneration(
        has_basis=True,
        summary="Theo Điều 7 và Điều 88 Nghị định 168/2024/NĐ-CP [1], mức phạt là 4.000.000 đồng đến 6.000.000 đồng.",
        citations=[
            {
                "index": 1,
                "unit_id": u.unit_id,
                "excerpt": "Không chấp hành hiệu lệnh của đèn tín hiệu giao thông",
            }
        ],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.needs_retry is True
    assert any(r["reason"] == "ungrounded_article_ref" and "88" in r["articles"] for r in res.rejected)


def test_rejects_completely_fabricated_excerpt() -> None:
    u = _sample_unit()
    gen = LLMGeneration(
        has_basis=True,
        summary="Phạt 4 triệu [1].",
        citations=[
            {
                "index": 1,
                "unit_id": u.unit_id,
                "excerpt": "Câu trích dẫn hoàn toàn do AI tự sáng tác không tồn tại trong văn bản gốc nào cả",
            }
        ],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.ok is False
    assert any(r["reason"] == "excerpt_not_verbatim" for r in res.rejected)


def test_prunes_dangling_citation_marker() -> None:
    u = _sample_unit()
    gen = LLMGeneration(
        has_basis=True,
        summary="Hành vi vượt đèn đỏ bị phạt từ 4.000.000 đồng đến 6.000.000 đồng [1] và [9].",
        citations=[
            {
                "index": 1,
                "unit_id": u.unit_id,
                "excerpt": "Không chấp hành hiệu lệnh của đèn tín hiệu giao thông",
            }
        ],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.ok is True
    assert "[9]" not in res.summary
    assert "[1]" in res.summary


def test_emits_upcoming_transition_warning_from_effect_note() -> None:
    u = _sample_unit()
    u.document_number = "135/VBHN-VPQH"
    u.amended_by = []
    u.effect_note = (
        "Đang có hiệu lực đến hết 28/02/2027; sẽ được thay thế bởi Bộ luật Hình sự 2026 từ 01/03/2027."
    )
    gen = LLMGeneration(
        has_basis=True,
        summary="Theo Điều 7 [1], mức phạt từ 4.000.000 đồng đến 6.000.000 đồng.",
        citations=[
            {
                "index": 1,
                "unit_id": u.unit_id,
                "excerpt": "Không chấp hành hiệu lệnh của đèn tín hiệu giao thông",
            }
        ],
        raw_text="{}",
    )
    res = verify_generation(gen, [u])
    assert res.ok is True
    assert any("Bộ luật Hình sự 2026" in w and "01/03/2027" in w for w in res.warnings)



# ---------------------------------------------------------------------------
# Các lỗ hổng kiểm tra con số đã được vá (mỗi câu dưới đây từng lọt qua bộ kiểm chứng)
# ---------------------------------------------------------------------------
import pytest  # noqa: E402

from app.security import redact_secrets  # noqa: E402
from app.verifier import _extract_numeric_tokens  # noqa: E402


def _gen(summary: str) -> LLMGeneration:
    u = _sample_unit()
    return LLMGeneration(
        has_basis=True,
        summary=summary,
        citations=[{"index": 1, "unit_id": u.unit_id, "excerpt": ""}],
        raw_text="{}",
    )


@pytest.mark.parametrize(
    "summary",
    [
        "Người vượt đèn đỏ bị phạt từ 5 đến 6 triệu đồng [1].",  # sai cận dưới trong khoảng dùng chung đơn vị
        "Mức phạt là 4–8 triệu đồng [1].",  # sai cận trên dạng gạch nối
        "Người vi phạm được giảm 50% mức phạt [1].",  # phần trăm (regex cũ không bao giờ khớp '%')
        "Người vi phạm bị phạt năm triệu đồng [1].",  # số viết bằng chữ
        "Bị trừ hai điểm giấy phép lái xe và phạt 4 triệu đồng, tối đa 6 triệu đồng, kèm 4 điểm [1].",
        "Phạt tiền 4.000.000 hoặc 15 [1].",  # số trơ trọi > 10 không có trong bằng chứng
    ],
)
def test_flags_ungrounded_numbers(summary: str) -> None:
    res = verify_generation(_gen(summary), [_sample_unit()])
    assert res.ok is True
    assert res.needs_retry is True, f"Bộ kiểm chứng phải bắt được: {summary}"


@pytest.mark.parametrize(
    "summary",
    [
        "Vượt đèn đỏ bị phạt từ 4 triệu đến 6 triệu đồng [1].",
        "Vượt đèn đỏ bị phạt 4–6 triệu đồng [1].",
        "Vượt đèn đỏ bị phạt từ 4 đến 6 triệu đồng [1].",
        "Mức phạt từ 4.000.000 đồng đến 6.000.000 đồng theo Điều 7 Nghị định 168/2024/NĐ-CP [1].",
        "Bị phạt từ bốn triệu đến sáu triệu đồng và trừ 2 điểm [1].",
        "Có 2 trường hợp cần lưu ý theo Bộ luật Hình sự 2015 [1].",
        "Quy định có hiệu lực từ 01/01/2025 [1].",
    ],
)
def test_accepts_faithful_paraphrases(summary: str) -> None:
    u = _sample_unit()
    u.lead_text = u.lead_text + " và bị trừ điểm giấy phép lái xe 02 điểm"
    res = verify_generation(_gen(summary), [u])
    assert res.ok is True
    assert res.needs_retry is False, f"Không được báo nhầm: {summary} -> {res.retry_reason}"


def test_numeric_normalization_cases() -> None:
    assert _extract_numeric_tokens("từ 02 năm đến 07 năm") == {"năm:2", "năm:7"}
    assert _extract_numeric_tokens("từ hai đến bảy năm") >= {"năm:7"}
    assert "năm:5" in _extract_numeric_tokens("phạt tù năm năm")
    assert "money:1500000" in _extract_numeric_tokens("phạt 1,5 triệu đồng")
    assert "money:1500000" in _extract_numeric_tokens("phạt tiền đến 1.500 nghìn đồng")
    assert "money:8000000" in _extract_numeric_tokens("từ 8.000.000 đến 12 triệu đồng")
    assert "money:25000000" in _extract_numeric_tokens("hai mươi lăm triệu đồng")
    assert "%:50" in _extract_numeric_tokens("giảm 50 phần trăm")


def test_redact_secrets_hides_api_keys_in_error_text() -> None:
    msg = (
        "Client error '404 Not Found' for url "
        "'https://generativelanguage.googleapis.com/v1beta/models/x:generateContent?key=AIzaSyFAKEFAKEFAKEFAKE1234567'"
    )
    out = redact_secrets(msg)
    assert "AIza" not in out and "FAKEFAKE" not in out
    assert "sk-" not in redact_secrets("Bearer sk-proj-abcdefghijklmnop1234567890")
