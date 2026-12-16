"""Bộ kiểm chứng trích dẫn & chống bịa đặt (Zero-Fabrication Verifier).

Mọi câu trả lời AI trước khi gửi về app điện thoại đều phải đi qua mô-đun này:
1. Kiểm tra mọi `unit_id` trích dẫn phải tồn tại trong tập bằng chứng lấy từ PostgreSQL.
2. Kiểm tra `excerpt` (nếu AI trả về) có khớp nguyên văn với văn bản gốc trong CSDL không;
   nếu AI sửa chữ/thêm bớt thì ghi nhận lỗi kiểm chứng.
3. Trường `quote` gửi về app LUÔN lấy nguyên văn trực tiếp từ CSDL, KHÔNG BAO GIỜ lấy text AI tự gõ.
4. Kiểm toán `summary` của AI:
   - Mọi số `Điều X` xuất hiện trong `summary` phải có trong các bằng chứng đã trích dẫn.
   - Mọi số tiền / mức phạt / điểm / năm / tháng / phần trăm xuất hiện trong `summary` phải
     khớp với giá trị số thực tế trong bằng chứng (có quy đổi tương đương 4.000.000 <-> 4 triệu).
   - Mọi ký hiệu `[n]` phải tương ứng với một trích dẫn đã xác thực.
5. Tự động gắn cảnh báo khi văn bản đã bị sửa đổi, bổ sung hoặc hết hiệu lực.
"""
from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field

from .llm import LLMGeneration
from .retrieval import RetrievedUnit
from .schemas import CitationItem, RelatedArticleItem


def _norm_compare(s: str) -> str:
    s = unicodedata.normalize("NFC", s or "").lower()
    s = s.replace("“", '"').replace("”", '"').replace("’", "'").replace("–", "-")
    s = re.sub(r"\s+", " ", s).strip()
    return s


# ---------------------------------------------------------------------------
# Chuẩn hóa con số pháp lý để đối chiếu summary của AI với nguyên văn
# ---------------------------------------------------------------------------
_MONEY_MULT = {"nghìn": 1_000, "ngàn": 1_000, "triệu": 1_000_000, "tỷ": 1_000_000_000, "tỉ": 1_000_000_000}
_QTY_UNITS = ("năm", "tháng", "ngày", "giờ", "điểm")
_ALL_UNITS = "nghìn|ngàn|triệu|tỷ|tỉ|năm|tháng|ngày|giờ|điểm|%"
_NUM = r"\d+(?:[.,]\d+)*"
_RANGE_SEP = r"(?:-|–|—|~|đến|tới|hoặc|và)"
_NOT_WORD_AFTER = r"(?![0-9a-zà-ỹđ])"  # thay cho \b (không dùng được sau ký tự '%')

# Số viết bằng chữ (vd "năm triệu", "hai mươi lăm năm"). Bỏ "tư"/"không" vì dễ nhầm ("đầu tư", "không quá").
_VN_DIGITS = {
    "một": 1, "mốt": 1, "hai": 2, "ba": 3, "bốn": 4, "năm": 5, "lăm": 5,
    "sáu": 6, "bảy": 7, "bẩy": 7, "tám": 8, "chín": 9,
}
_VN_NUM_WORDS = "|".join([*_VN_DIGITS, "mười", "mươi", "trăm", "linh", "lẻ"])
_VN_WORD_NUMBER_RE = re.compile(
    rf"(?<![0-9a-zà-ỹđ])((?:{_VN_NUM_WORDS})(?:\s+(?:{_VN_NUM_WORDS}))*)\s+"
    rf"(nghìn|ngàn|triệu|tỷ|tỉ|năm|tháng|ngày|giờ|điểm|phần trăm){_NOT_WORD_AFTER}"
)


def _parse_vn_number_words(words: str) -> int | None:
    total, last = 0, None
    for t in words.split():
        if t == "trăm":
            total += (last if last is not None else 1) * 100
            last = None
        elif t == "mười":
            total += 10
            last = None
        elif t == "mươi":
            if last is None:
                return None
            total += last * 10
            last = None
        elif t in ("linh", "lẻ"):
            last = None
        elif t in _VN_DIGITS:
            if last is not None:
                return None  # hai chữ số liền nhau ("năm năm") -> không phải một số
            last = _VN_DIGITS[t]
        else:
            return None
    return total + (last or 0)


def _words_to_digits(norm: str) -> str:
    """Đổi số viết bằng chữ đứng trước đơn vị thành chữ số: 'năm triệu' -> '5 triệu'."""

    def _sub(m: re.Match[str]) -> str:
        val = _parse_vn_number_words(m.group(1))
        unit = "%" if m.group(2) == "phần trăm" else m.group(2)
        if val is None:
            return m.group(0)
        return f"{val} {unit}"

    norm = _VN_WORD_NUMBER_RE.sub(_sub, norm)
    return re.sub(r"(\d)\s*phần trăm", r"\1%", norm)


def _to_number(raw: str) -> float | None:
    """'4.000.000' -> 4000000 ; '1,5' -> 1.5 ; '02' -> 2 (dấu chấm = phân cách nghìn, dấu phẩy = thập phân)."""
    s = raw.strip()
    if re.fullmatch(r"\d{1,3}(?:\.\d{3})+(?:,\d+)?", s):
        s = s.replace(".", "").replace(",", ".")
    elif re.fullmatch(r"\d+,\d+", s):
        s = s.replace(",", ".")
    elif re.fullmatch(r"\d+\.\d{1,2}", s):
        pass  # "1.5 triệu" viết kiểu quốc tế
    elif not re.fullmatch(r"\d+", s):
        return None
    try:
        return float(s)
    except ValueError:
        return None


def _fmt(v: float) -> str:
    return str(int(v)) if float(v).is_integer() else f"{v:g}"


def _token_for(value: float, unit: str) -> str:
    if unit in _MONEY_MULT:
        return f"money:{int(round(value * _MONEY_MULT[unit]))}"
    return f"{unit}:{_fmt(value)}"


def _normalize_for_numbers(text: str) -> str:
    norm = unicodedata.normalize("NFC", text or "").lower()
    norm = norm.replace(" ", " ")
    return _words_to_digits(norm)


def _extract_numeric_tokens(text: str) -> set[str]:
    """Chuẩn hóa các con số pháp lý (tiền, thời hạn, tỷ lệ, điểm) về dạng chuẩn để đối chiếu."""
    norm = _normalize_for_numbers(text)
    found: set[str] = set()

    # 1. Khoảng số dùng chung một đơn vị: "5 đến 6 triệu", "4–6 triệu", "từ 2 đến 7 năm", "10-20%".
    #    Số đầu tiên KHÔNG có đơn vị riêng nhưng mang cùng đơn vị với số sau.
    for m in re.finditer(rf"({_NUM})\s*{_RANGE_SEP}\s*({_NUM})\s*({_ALL_UNITS}){_NOT_WORD_AFTER}", norm):
        unit = m.group(3)
        for i, raw in enumerate((m.group(1), m.group(2))):
            v = _to_number(raw)
            if v is None:
                continue
            # "8.000.000 đến 12 triệu": số đầu đã là số tiền đầy đủ, không nhân thêm đơn vị.
            if i == 0 and unit in _MONEY_MULT and re.fullmatch(r"\d{1,3}(?:\.\d{3}){2,}", raw):
                found.add(f"money:{int(v)}")
            else:
                found.add(_token_for(v, unit))

    # 2. Tiền tệ viết tắt: "4 triệu", "1,5 triệu", "500 nghìn", "2 tỷ"
    for m in re.finditer(rf"({_NUM})\s*(nghìn|ngàn|triệu|tỷ|tỉ){_NOT_WORD_AFTER}", norm):
        v = _to_number(m.group(1))
        if v is not None:
            found.add(_token_for(v, m.group(2)))

    # 3. Tiền tệ đầy đủ: "4.000.000 đồng", "20.000.000", "4000000 đồng"
    for m in re.finditer(r"(?<![\d.,])(\d{1,3}(?:\.\d{3})+)(?![\d.])(?!\s*(?:nghìn|ngàn|triệu|tỷ|tỉ))", norm):
        v = _to_number(m.group(1))
        if v is not None:
            found.add(f"money:{int(v)}")
    for m in re.finditer(r"(?<![\d.,])(\d{4,})\s*(?:đồng|vnđ|vnd)", norm):
        found.add(f"money:{int(m.group(1))}")

    # 4. Số lượng gắn đơn vị pháp lý: năm, tháng, ngày, giờ, điểm
    for m in re.finditer(rf"({_NUM})\s*({'|'.join(_QTY_UNITS)}){_NOT_WORD_AFTER}", norm):
        v = _to_number(m.group(1))
        if v is not None:
            found.add(_token_for(v, m.group(2)))

    # 5. Phần trăm: "50%", "50 %", "0,5%"
    for m in re.finditer(rf"({_NUM})\s*%", norm):
        v = _to_number(m.group(1))
        if v is not None:
            found.add(f"%:{_fmt(v)}")

    # 6. Ngày tháng dạng dd/mm/yyyy hoặc yyyy-mm-dd (ngày hiệu lực, ngày ban hành)
    for m in re.finditer(r"(?<!\d)(\d{1,2})/(\d{1,2})/(\d{4})(?!\d)", norm):
        found.add(f"date:{int(m.group(3))}-{int(m.group(2)):02d}-{int(m.group(1)):02d}")
    for m in re.finditer(r"(?<!\d)(\d{4})-(\d{2})-(\d{2})(?!\d)", norm):
        found.add(f"date:{m.group(1)}-{m.group(2)}-{m.group(3)}")

    return found


# Những chỗ có chữ số nhưng không phải "con số pháp lý" cần đối chiếu
_NON_CLAIM_NUMBER_PATTERNS = [
    r"\[\d+\]",                                          # ký hiệu trích dẫn [1]
    r"\(\d+\)",                                          # đánh số (1), (2)
    r"(?m)^\s*\d+[.)]\s",                                # đầu dòng "1. ", "2) "
    r"\b(?:điều|khoản|chương|mục|phần|tiểu mục)\s+\d+[a-zđ]?",  # dẫn chiếu cấu trúc
    r"\d+/\d{4}(?:/[0-9a-zà-ỹđ-]+)?",                    # số hiệu văn bản 168/2024/nđ-cp
    r"\d+/vbhn-[a-zà-ỹđ]+",                              # số hiệu VBHN
    r"(?<!\d)\d{1,2}/\d{1,2}/\d{4}(?!\d)",               # ngày dd/mm/yyyy (đã kiểm ở trên)
    r"\b\d{4}-\d{2}-\d{2}\b",
]


def _bare_numbers(text: str) -> set[str]:
    """Các con số đứng trơ trọi (không gắn đơn vị) trong summary, ví dụ '... phạt 5 hoặc 6' ."""
    norm = _normalize_for_numbers(text)
    for pat in _NON_CLAIM_NUMBER_PATTERNS:
        norm = re.sub(pat, " ", norm)
    out: set[str] = set()
    for m in re.finditer(_NUM, norm):
        v = _to_number(m.group(0))
        if v is None:
            continue
        # Số đếm nhỏ (0–10) thường là "2 trường hợp", "3 hành vi"... không phải mức phạt -> bỏ qua.
        # Mức phạt/thời hạn có đơn vị đã được kiểm chặt ở _extract_numeric_tokens.
        if float(v).is_integer() and v <= 10:
            continue
        # Năm dương lịch đứng riêng ("Bộ luật Hình sự 2015") không phải mức phạt; ngày hiệu lực đã kiểm ở trên.
        if float(v).is_integer() and 1900 <= v <= 2100:
            continue
        out.add(_fmt(v))
    return out


def _all_number_values(text: str) -> set[str]:
    """Mọi giá trị số xuất hiện trong bằng chứng (kể cả dạng rút gọn theo nghìn/triệu/tỷ)."""
    norm = _normalize_for_numbers(text)
    vals: set[str] = set()
    for m in re.finditer(_NUM, norm):
        v = _to_number(m.group(0))
        if v is None:
            continue
        vals.add(_fmt(v))
        for div in (1_000, 1_000_000, 1_000_000_000):
            if v >= div and (v / div) * 10 == int((v / div) * 10):
                vals.add(_fmt(v / div))
    for tok in _extract_numeric_tokens(text):
        _, _, val = tok.partition(":")
        vals.add(val)
    return vals


def _extract_article_refs(text: str) -> set[str]:
    norm = unicodedata.normalize("NFC", text or "")
    return {m.group(1).lower() for m in re.finditer(r"\bĐiều\s+(\d+[a-zđ]?)\b", norm, re.I)}


@dataclass
class VerificationResult:
    ok: bool
    summary: str
    citations: list[CitationItem]
    related_articles: list[RelatedArticleItem]
    warnings: list[str]
    rejected: list[dict] = field(default_factory=list)
    needs_retry: bool = False
    retry_reason: str = ""


def verify_generation(
    gen: LLMGeneration,
    retrieved_units: list[RetrievedUnit],
    allow_summary_audit: bool = True,
) -> VerificationResult:
    unit_by_id = {u.unit_id: u for u in retrieved_units}
    rejected: list[dict] = []

    if not gen.has_basis or not gen.citations:
        return VerificationResult(
            ok=False,
            summary="",
            citations=[],
            related_articles=_build_related(retrieved_units, set()),
            warnings=[],
            rejected=[{"reason": "model_declared_no_basis"}],
        )

    verified_citations: list[CitationItem] = []
    used_unit_ids: set[str] = set()
    used_article_ids: set[str] = set()
    old_to_new_idx: dict[int, int] = {}

    for raw_c in gen.citations:
        uid = str(raw_c.get("unit_id") or "").strip()
        old_idx = raw_c.get("index")
        excerpt = str(raw_c.get("excerpt") or "").strip()

        if uid not in unit_by_id:
            rejected.append({"reason": "unknown_unit_id", "unit_id": uid, "citation": raw_c})
            continue
        if uid in used_unit_ids:
            continue

        u = unit_by_id[uid]

        # Kiểm tra excerpt AI gửi ra có thực sự nằm nguyên văn trong bằng chứng gốc không
        if excerpt and len(excerpt) >= 12:
            norm_ex = _norm_compare(excerpt)
            norm_src = _norm_compare(u.verbatim_quote)
            # Chấp nhận bỏ dấu ba chấm đầu/cuối nếu AI rút gọn
            trimmed_ex = norm_ex.strip(".… ")
            if trimmed_ex and trimmed_ex not in norm_src:
                rejected.append(
                    {
                        "reason": "excerpt_not_verbatim",
                        "unit_id": uid,
                        "excerpt": excerpt[:200],
                    }
                )
                # Không cho phép dùng excerpt bị AI tự sửa; nếu excerpt bịa quá khác thì bỏ qua trích dẫn
                # hoặc kiểm tra xem ít nhất một vế dài >= 20 ký tự có khớp nguyên văn không
                chunks = [c.strip() for c in re.split(r"[.;\n]", trimmed_ex) if len(c.strip()) >= 20]
                if chunks and not any(ch in norm_src for ch in chunks):
                    continue

        new_idx = len(verified_citations) + 1
        if isinstance(old_idx, int):
            old_to_new_idx[old_idx] = new_idx
        used_unit_ids.add(uid)
        used_article_ids.add(u.article_id)

        # LUÔN dùng u.verbatim_quote trực tiếp từ PostgreSQL
        verified_citations.append(
            CitationItem(
                index=new_idx,
                article_id=u.article_id,
                document_id=u.document_id,
                document_number=u.document_number,
                document_title=u.document_title,
                document_type=u.document_type,
                issued_date=u.issued_date,
                location=u.location,
                path=u.full_path,
                quote=u.verbatim_quote,
                verified=True,
                source_url=u.source_url,
                pdf_url=u.pdf_url,
                effect_note=u.effect_note,
            )
        )

    if not verified_citations:
        return VerificationResult(
            ok=False,
            summary="",
            citations=[],
            related_articles=_build_related(retrieved_units, set()),
            warnings=[],
            rejected=rejected + [{"reason": "no_verified_citations_remaining"}],
        )

    # Cập nhật lại số [n] trong summary cho khớp với các trích dẫn đã xác thực
    summary = gen.summary
    if old_to_new_idx:
        def _remap_ref(m: re.Match[str]) -> str:
            num = int(m.group(1))
            if num in old_to_new_idx:
                return f"[{old_to_new_idx[num]}]"
            rejected.append({"reason": "dangling_marker_removed", "marker": m.group(0)})
            return ""

        summary = re.sub(r"\[(\d+)\]", _remap_ref, summary)
        summary = re.sub(r"[ ]{2,}", " ", summary).strip()

    # Kiểm toán số Điều và các con số mức phạt/thời hạn trong summary so với nguyên văn đã trích dẫn
    needs_retry = False
    retry_issues: list[str] = []
    if allow_summary_audit and summary:
        cited_corpus = "\n".join(
            f"{c.document_number} {c.document_title} {c.location} {' '.join(c.path)} {c.quote} "
            f"{c.effect_note or ''} {c.issued_date or ''}"
            for c in verified_citations
        )
        evidence_articles = _extract_article_refs(cited_corpus) | {
            unit_by_id[uid].article_number.lower() for uid in used_unit_ids
        }
        summary_articles = _extract_article_refs(summary)
        ungrounded_articles = sorted(summary_articles - evidence_articles)
        if ungrounded_articles:
            issue = f"Số Điều không có trong bằng chứng được trích dẫn: {', '.join('Điều ' + a for a in ungrounded_articles)}"
            rejected.append({"reason": "ungrounded_article_ref", "articles": ungrounded_articles})
            retry_issues.append(issue)

        evidence_nums = _extract_numeric_tokens(cited_corpus)
        summary_nums = _extract_numeric_tokens(summary)
        ungrounded_nums = sorted(summary_nums - evidence_nums)
        if ungrounded_nums:
            issue = f"Con số/mức phạt không xuất hiện trong bằng chứng: {', '.join(ungrounded_nums)}"
            rejected.append({"reason": "ungrounded_numeric_claim", "numbers": ungrounded_nums})
            retry_issues.append(issue)

        # Số trơ trọi (không đơn vị) lớn hơn 10 cũng phải có mặt trong bằng chứng
        ungrounded_bare = sorted(_bare_numbers(summary) - _all_number_values(cited_corpus))
        if ungrounded_bare:
            issue = f"Con số không có trong bằng chứng: {', '.join(ungrounded_bare)}"
            rejected.append({"reason": "ungrounded_bare_number", "numbers": ungrounded_bare})
            retry_issues.append(issue)

        if retry_issues:
            needs_retry = True

    warnings = _build_warnings([unit_by_id[uid] for uid in used_unit_ids])
    related = _build_related(retrieved_units, used_article_ids)

    return VerificationResult(
        ok=True,
        summary=summary,
        citations=verified_citations,
        related_articles=related,
        warnings=warnings,
        rejected=rejected,
        needs_retry=needs_retry,
        retry_reason="; ".join(retry_issues),
    )


def _build_warnings(units: list[RetrievedUnit]) -> list[str]:
    warnings: list[str] = []
    seen: set[str] = set()
    for u in units:
        if u.replaced_by:
            msg = f"Cảnh báo hiệu lực: Văn bản {u.document_number} đã bị thay thế bởi {u.replaced_by}."
            if msg not in seen:
                seen.add(msg)
                warnings.append(msg)
        if not u.is_active:
            msg = f"Cảnh báo hiệu lực: Văn bản {u.document_number} hiện không còn hiệu lực toàn phần."
            if msg not in seen:
                seen.add(msg)
                warnings.append(msg)
        if u.amended_by:
            msg = (
                f"Lưu ý sửa đổi: Văn bản {u.document_number} đã được sửa đổi, bổ sung một số điều bởi "
                f"{', '.join(u.amended_by)}. Vui lòng kiểm tra thêm quy định sửa đổi liên quan."
            )
            if msg not in seen:
                seen.add(msg)
                warnings.append(msg)
        if u.effect_note and any(
            kw in u.effect_note.lower()
            for kw in ("sẽ được thay thế", "sẽ được sửa đổi", "tiếp tục được sửa đổi", "tiếp tục có nội dung sửa đổi")
        ):
            msg = f"Lộ trình hiệu lực ({u.document_number}): {u.effect_note}"
            if msg not in seen:
                seen.add(msg)
                warnings.append(msg)
    return warnings


def _build_related(units: list[RetrievedUnit], used_article_ids: set[str]) -> list[RelatedArticleItem]:
    out: list[RelatedArticleItem] = []
    seen: set[str] = set(used_article_ids)
    for u in units:
        if u.article_id in seen:
            continue
        seen.add(u.article_id)
        out.append(
            RelatedArticleItem(
                article_id=u.article_id,
                document_number=u.document_number,
                location=f"Điều {u.article_number}",
                title=u.article_title or u.document_title,
            )
        )
        if len(out) >= 5:
            break
    return out
