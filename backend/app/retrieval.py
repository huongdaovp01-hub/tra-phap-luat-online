"""Truy xuất pháp luật lai (Hybrid Vietnamese Legal Retrieval):
1. Nhận diện dẫn chiếu tường minh (Điều X, Khoản Y, số hiệu văn bản, viết tắt BLHS/BLLĐ/BLDS...).
2. Mở rộng từ ngữ đời thường -> thuật ngữ pháp lý chuẩn (vd: 'vượt đèn đỏ' -> 'đèn tín hiệu giao thông',
   'xe máy' -> 'xe mô tô', 'sổ đỏ' -> 'Giấy chứng nhận quyền sử dụng đất'...).
3. Kết hợp tìm kiếm toàn văn PostgreSQL (có dấu + không dấu), tương đồng cụm từ (trigram),
   và tìm kiếm vector ngữ nghĩa (pgvector) bằng Reciprocal Rank Fusion (RRF).
4. Tự động kéo kèm quy định sửa đổi/bổ sung (amended_by) liên quan cùng số Điều.
"""
from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass, field

import psycopg

# Từ điển ánh xạ ngôn ngữ đời thường -> thuật ngữ trong văn bản pháp luật Việt Nam
LEGAL_SYNONYMS: list[tuple[str, list[str]]] = [
    # Giao thông
    ("vuot den do", ["khong chap hanh hieu lenh cua den tin hieu giao thong", "den tin hieu giao thong"]),
    ("den do", ["den tin hieu giao thong", "khong chap hanh hieu lenh"]),
    ("xe may", ["xe mo to", "xe gan may"]),
    ("mo to", ["xe mo to"]),
    ("o to", ["xe o to"]),
    ("nong do con", ["trong mau hoac hoi tho co nong do con", "nong do con"]),
    ("uong ruou", ["trong mau hoac hoi tho co nong do con", "nong do con"]),
    ("uong bia", ["trong mau hoac hoi tho co nong do con", "nong do con"]),
    ("ruou bia", ["trong mau hoac hoi tho co nong do con", "nong do con"]),
    ("say xin", ["trong mau hoac hoi tho co nong do con", "nong do con"]),
    ("mu bao hiem", ["mu bao hiem cho nguoi di mo to xe may", "doi mu bao hiem"]),
    ("bang lai", ["giay phep lai xe"]),
    ("gplx", ["giay phep lai xe"]),
    ("tru diem", ["tru diem giay phep lai xe"]),
    ("qua toc do", ["chay qua toc do quy dinh"]),
    ("nguoc chieu", ["di nguoc chieu cua duong mot chieu", "di nguoc chieu"]),
    ("chay len via he", ["di tren via he"]),
    ("dien thoai", ["dung tay cam va su dung dien thoai"]),
    # Đất đai, nhà ở
    ("so do", ["giay chung nhan quyen su dung dat", "quyen so huu tai san gan lien voi dat"]),
    ("so hong", ["giay chung nhan quyen su dung dat", "quyen so huu nha o"]),
    ("tach thua", ["tach thua dat", "hop thua dat"]),
    ("sang ten", ["chuyen nhuong quyen su dung dat", "dang ky bien dong"]),
    ("thu hoi dat", ["thu hoi dat", "boi thuong khi nha nuoc thu hoi dat"]),
    ("den bu", ["boi thuong ho tro tai dinh cu"]),
    ("mua ban nha", ["hop dong mua ban nha o", "kinh doanh bat dong san"]),
    ("dat coc", ["dat coc"]),
    # Hình sự & An ninh mạng / Lừa đảo
    ("lua dao qua mang", ["su dung mang may tinh mang vien thong phuong tien dien tu thuc hien hanh vi chiem doat tai san", "toi lua dao chiem doat tai san"]),
    ("lua dao online", ["su dung mang may tinh mang vien thong phuong tien dien tu thuc hien hanh vi chiem doat tai san", "toi lua dao chiem doat tai san"]),
    ("lua dao", ["toi lua dao chiem doat tai san", "chiem doat tai san"]),
    ("hack", ["xam nhap trai phep vao mang may tinh", "tan cong mang"]),
    ("lo thong tin ca nhan", ["bao ve du lieu ca nhan", "thu thap su dung trai phep thong tin"]),
    ("tin gia", ["thong tin gia mao thong tin sai su that", "thong tin sai su that"]),
    ("xuc pham tren mang", ["xuc pham uy tin", "lam nhuc nguoi khac", "thong tin gia mao"]),
    ("danh nguoi", ["toi co y gay thuong tich", "xam pham suc khoe"]),
    ("danh nhau", ["toi co y gay thuong tich", "gay roi trat tu cong cong"]),
    ("trom cap", ["toi trom cap tai san"]),
    ("cuop giat", ["toi cuop giat tai san"]),
    ("cho vay nang lai", ["toi cho vay lai nang trong giao dich dan su"]),
    ("danh bac", ["toi danh bac"]),
    # Lao động
    ("sa thai", ["xu ly ky luat sa thai", "don phuong cham dut hop dong lao dong"]),
    ("duoi viec", ["don phuong cham dut hop dong lao dong", "sa thai"]),
    ("nghi viec", ["nguoi lao dong don phuong cham dut hop dong lao dong", "thoi han bao truoc"]),
    ("thu viec", ["thu viec", "tien luong trong thoi gian thu viec"]),
    ("tang ca", ["lam them gio", "tien luong lam them gio"]),
    ("nghi phep", ["nghi hang nam"]),
    ("thai san", ["che do thai san", "lao dong nu mang thai"]),
    ("tro cap thoi viec", ["tro cap thoi viec", "tro cap mat viec lam"]),
    ("bhxh mot lan", ["huong bao hiem xa hoi mot lan"]),
    # Hôn nhân & Gia đình
    ("ly hon", ["ly hon", "chia tai san cua vo chong khi ly hon"]),
    ("nuoi con", ["trong nom cham soc nuoi duong giao duc con sau khi ly hon", "truc tiep nuoi con", "con duoi 36 thang tuoi"]),
    ("36 thang", ["con duoi 36 thang tuoi duoc giao cho me truc tiep nuoi"]),
    ("gianh quyen nuoi con", ["trong nom cham soc nuoi duong giao duc con sau khi ly hon", "con duoi 36 thang tuoi"]),
    ("cap duong", ["nghia vu cap duong"]),
    ("ngoai tinh", ["che do hon nhan mot vo mot chong", "chung song nhu vo chong"]),
    ("bao luc gia dinh", ["bao luc gia dinh", "phong chong bao luc gia dinh"]),
    ("tuoi ket hon", ["dieu kien ket hon"]),
    # Dân sự
    ("thua ke", ["thua ke theo di chuc", "thua ke theo phap luat", "hang thua ke"]),
    ("di chuc", ["di chuc hop phap", "thua ke theo di chuc"]),
    ("vay tien", ["hop dong vay tai san", "lai suat"]),
    ("lai suat", ["lai suat trong hop dong vay", "20%/nam"]),
    ("boi thuong thiet hai", ["boi thuong thiet hai ngoai hop dong"]),
    # Thuế & Doanh nghiệp
    ("tron thue", ["hanh vi tron thue", "xu phat hanh vi tron thue", "toi tron thue"]),
    ("khong xuat hoa don", ["khong lap hoa don khi ban hang hoa cung cap dich vu", "xu phat hanh vi vi pham quy dinh ve lap hoa don"]),
    ("cham nop thue", ["tien cham nop", "cham nop ho so khai thue"]),
    ("hoa don", ["hoa don dien tu", "xu phat vi pham hanh chinh ve hoa don"]),
    ("thue tncn", ["thue thu nhap ca nhan", "giam tru gia canh"]),
    ("giam tru gia canh", ["giam tru gia canh", "nguoi phu thuoc"]),
    ("thue vat", ["thue gia tri gia tang"]),
    ("thue gtgt", ["thue gia tri gia tang"]),
    ("mo cong ty", ["thanh lap doanh nghiep", "dang ky doanh nghiep"]),
    ("giai the", ["giai the doanh nghiep"]),
    ("von dieu le", ["gop von thanh lap doanh nghiep", "von dieu le", "90 ngay"]),
    # Xử phạt VPHC
    ("thoi hieu xu phat", ["thoi hieu xu phat vi pham hanh chinh la 01 nam", "thoi hieu xu phat vi pham hanh chinh"]),
    ("tam giu xe", ["tam giu tang vat phuong tien vi pham hanh chinh"]),
    ("lap bien ban", ["lap bien ban vi pham hanh chinh"]),
    ("gay on ao", ["gay tieng dong lon lam on ao huyen nao", "dam bao su yen tinh chung"]),
    # Tố tụng, Hàng hải, AI, Thương mại điện tử, Chuyển đổi số, Dân số
    ("tam giam", ["thoi han tam giam", "lenh tam giam"]),
    ("khoi to", ["khoi to vu an hinh su", "khoi to bi can"]),
    ("khoi kien", ["quyen khoi kien vu an", "don khoi kien", "thu ly vu an"]),
    ("khang cao", ["thoi han khang cao", "quyen khang cao"]),
    ("tri tue nhan tao", ["he thong tri tue nhan tao", "tri tue nhan tao"]),
    ("livestream", ["ban hang livestream", "nen tang thuong mai dien tu"]),
    ("san tmdt", ["nen tang thuong mai dien tu", "thuong mai dien tu"]),
    ("ban hang online", ["thuong mai dien tu", "nguoi ban tren nen tang thuong mai dien tu"]),
    ("tau bien", ["tau bien", "hang hai", "thuyen truong"]),
]

# Từ dừng tiếng Việt (không dùng làm từ khóa tìm kiếm chính)
VI_STOPWORDS = {
    "la", "va", "cua", "cho", "voi", "trong", "khi", "thi", "co", "khong", "duoc", "bi",
    "bao", "nhieu", "nao", "sao", "the", "gi", "toi", "minh", "em", "anh", "chi", "nguoi",
    "neu", "ma", "de", "nhung", "cac", "mot", "nhu", "hay", "hoac", "ve", "tai", "tu", "den",
    "ra", "vao", "len", "xuong", "nay", "kia", "do", "day", "oi", "a", "nhi", "nhe", "vay",
    "hoi", "xin", "cho", "biet", "phai", "can", "muon", "nen", "se", "da", "dang", "vua",
    "truong", "hop", "tinh", "huong", "loi", "quy", "dinh", "phap", "luat", "theo", "hien", "hanh",
    "tien", "phat", "muc", "xu",
}

# Viết tắt tên văn bản -> gợi ý nhận diện số hiệu/tiêu đề
DOC_SHORTCUTS: list[tuple[str, str]] = [
    ("blhs", "bo luat hinh su"),
    ("bltths", "bo luat to tung hinh su"),
    ("blds", "bo luat dan su"),
    ("blttds", "bo luat to tung dan su"),
    ("blld", "bo luat lao dong"),
    ("blhh", "bo luat hang hai"),
    ("hngd", "hon nhan va gia dinh"),
    ("xlvphc", "xu ly vi pham hanh chinh"),
    ("bhxh", "bao hiem xa hoi"),
    ("gtgt", "gia tri gia tang"),
    ("tncn", "thue thu nhap ca nhan"),
    ("tndn", "thue thu nhap doanh nghiep"),
    ("tmdt", "thuong mai dien tu"),
]


@dataclass
class RetrievedUnit:
    unit_id: str
    article_id: str
    document_id: str
    document_number: str
    document_title: str
    document_type: str | None
    issued_date: str | None
    article_number: str
    article_title: str
    location: str
    path: list[str]
    lead_text: str | None
    text: str
    source_url: str
    pdf_url: str | None
    effect_note: str | None
    amended_by: list[str] = field(default_factory=list)
    replaced_by: str | None = None
    is_active: bool = True
    score: float = 0.0

    @property
    def verbatim_quote(self) -> str:
        """Nguyên văn đầy đủ lấy trực tiếp từ CSDL (gồm câu dẫn Khoản nếu là Điểm)."""
        if self.lead_text:
            return f"{self.lead_text}\n{self.text}"
        return self.text

    @property
    def full_path(self) -> list[str]:
        art_label = f"Điều {self.article_number}. {self.article_title}".strip() if self.article_title else f"Điều {self.article_number}"
        return [*self.path, art_label]


def vn_unaccent(text: str) -> str:
    s = unicodedata.normalize("NFC", text or "").replace("Đ", "D").replace("đ", "d")
    s = unicodedata.normalize("NFD", s)
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn")
    return s.lower()


def _extract_tokens(text: str, drop_stopwords: bool = True) -> list[str]:
    norm = vn_unaccent(text)
    raw = re.findall(r"[a-z0-9/]+", norm)
    out: list[str] = []
    seen: set[str] = set()
    for tok in raw:
        if len(tok) < 2 and not tok.isdigit():
            continue
        if drop_stopwords and tok in VI_STOPWORDS:
            continue
        if tok not in seen:
            seen.add(tok)
            out.append(tok)
    return out


def expand_query(question: str) -> tuple[str, list[str], dict[str, str | None]]:
    """Phân tích câu hỏi: mở rộng từ đồng nghĩa pháp lý và tách dẫn chiếu tường minh."""
    norm = vn_unaccent(question)
    expansions: list[str] = []

    for phrase, legal_terms in LEGAL_SYNONYMS:
        if phrase in norm:
            expansions.extend(legal_terms)

    doc_title_hints: list[str] = []
    for abbr, full in DOC_SHORTCUTS:
        if re.search(rf"\b{re.escape(abbr)}\b", norm):
            expansions.append(full)
            doc_title_hints.append(full)
    # Tên văn bản viết đầy đủ trong câu hỏi ("Điều 174 Bộ luật Hình sự", "Điều 81 Luật Hôn nhân và gia đình")
    # cũng dùng để khoanh văn bản. Chỉ áp dụng khi câu hỏi có nêu số Điều (xem hybrid_search).
    for _abbr, full in DOC_SHORTCUTS:
        if re.search(rf"\b{re.escape(full)}\b", norm) and full not in doc_title_hints:
            doc_title_hints.append(full)

    # Tách dẫn chiếu tường minh: Điều 174, Khoản 7, số hiệu 168/2024
    art_m = re.search(r"\bdieu\s+(\d+[a-z]?)\b", norm)
    clause_m = re.search(r"\bkhoan\s+(\d+[a-z]?)\b", norm)
    doc_num_m = re.search(r"\b(\d{1,4}/\d{4}(?:/[a-z0-9-]+)?)\b", norm)
    # Số hiệu rút gọn: "Nghị định 168", "NĐ 168", "Luật 36", "Thông tư 12" -> tiền tố "168/"
    doc_short_m = None if doc_num_m else re.search(
        r"\b(?:nghi dinh|nd|luat|thong tu|tt|quyet dinh|qd)\s+(?:so\s+)?(\d{1,4})\b(?!\s*/)", norm
    )

    explicit = {
        "article_number": art_m.group(1) if art_m else None,
        "clause_number": clause_m.group(1) if clause_m else None,
        "doc_number": doc_num_m.group(1) if doc_num_m else None,
        "doc_number_prefix": f"{doc_short_m.group(1)}/" if doc_short_m else None,
        "doc_title_hints": doc_title_hints,
        "reference_only": _is_reference_only(norm, doc_title_hints),
    }

    expanded_text = question
    if expansions:
        expanded_text = question + " " + " ".join(expansions)

    return expanded_text, expansions, explicit


_REFERENCE_WORDS = {
    "dieu", "khoan", "diem", "so", "nghi", "dinh", "nd", "luat", "bo", "thong", "tu", "tt", "quyet", "qd",
    "van", "ban", "hop", "nhat", "vbhn", "cp", "qh", "qh13", "qh14", "qh15", "qh16", "vpqh", "btc", "nam",
    "cua", "theo", "trong", "tai", "noi", "dung", "gi", "la", "quy", "xem", "toan", "van",
}


def _is_reference_only(norm: str, doc_title_hints: list[str]) -> bool:
    """Câu hỏi chỉ gọi đích danh (vd "Điều 174 BLHS", "Khoản 2 Điều 8 Nghị định 168") -> hiện theo thứ tự Khoản/Điểm."""
    rest = norm
    for h in doc_title_hints:
        rest = rest.replace(h, " ")
    abbrs = {a for a, _ in DOC_SHORTCUTS}
    words = re.findall(r"[a-z0-9]+", rest)
    return all(w.isdigit() or w in _REFERENCE_WORDS or w in abbrs or len(w) == 1 for w in words)


def _build_or_tsquery(tokens: list[str]) -> str:
    clean = [re.sub(r"[^a-z0-9]", "", t) for t in tokens]
    clean = [t for t in clean if len(t) >= 2 or t.isdigit()]
    if not clean:
        return ""
    return " | ".join(clean[:28])


def _build_phrase_tsquery(phrase: str) -> str:
    words = [re.sub(r"[^a-z0-9]", "", w) for w in vn_unaccent(phrase).split()]
    words = [w for w in words if w]
    if len(words) < 2:
        return ""
    return " <-> ".join(words[:10])


def _row_to_unit(r: dict, score: float) -> RetrievedUnit:
    return RetrievedUnit(
        unit_id=r["unit_id"],
        article_id=r["article_id"],
        document_id=r["document_id"],
        document_number=r["document_number"],
        document_title=r["document_title"],
        document_type=r["document_type"],
        issued_date=r["issued_date"].isoformat() if r["issued_date"] else None,
        article_number=r["article_number"],
        article_title=r["article_title"] or "",
        location=r["location"],
        path=list(r["path"] or []),
        lead_text=r["lead_text"],
        text=r["text"],
        source_url=r["source_url"],
        pdf_url=r["file_url"],
        effect_note=r["effect_note"],
        amended_by=list(r["amended_by"] or []),
        replaced_by=r["replaced_by"],
        is_active=bool(r["is_active"]),
        score=score,
    )


_BASE_SELECT = """
    SELECT u.id AS unit_id, u.article_id, u.document_id, u.location, u.lead_text, u.text,
           a.number AS article_number, a.title AS article_title, a.path,
           d.number AS document_number, d.title AS document_title, d.doc_type AS document_type,
           d.issued_date, d.source_url, d.file_url, d.effect_note,
           d.amended_by, d.replaced_by, d.is_active
    FROM units u
    JOIN articles a ON a.id = u.article_id
    JOIN documents d ON d.id = u.document_id
"""


def hybrid_search(
    conn: psycopg.Connection,
    question: str,
    domain: str | None = None,
    top_k: int = 10,
    query_embedding: list[float] | None = None,
    embedding_model_tag: str | None = None,
) -> list[RetrievedUnit]:
    """Truy xuất đa tín hiệu kết hợp RRF + tự động đính kèm điều khoản sửa đổi (nếu có)."""
    expanded_text, expansions, explicit = expand_query(question)
    tokens = _extract_tokens(expanded_text, drop_stopwords=True)
    if not tokens:
        tokens = _extract_tokens(expanded_text, drop_stopwords=False)
    if not tokens:
        return []

    domain_clause = " AND %s = ANY(d.domains)" if domain else ""
    domain_params: list[object] = [domain] if domain else []

    rrf_scores: dict[str, float] = {}
    unit_map: dict[str, dict] = {}
    k_rrf = 60.0

    def _add_ranked(rows: list[dict], weight: float = 1.0) -> None:
        for rank, r in enumerate(rows, start=1):
            uid = r["unit_id"]
            unit_map.setdefault(uid, r)
            rrf_scores[uid] = rrf_scores.get(uid, 0.0) + weight / (k_rrf + rank)

    with conn.cursor() as cur:
        # 1) Dẫn chiếu tường minh (ví dụ người dùng hỏi thẳng "Điều 174 BLHS" hoặc "Điều 7 Nghị định 168").
        #    Kết quả khớp đúng số Điều (và văn bản nếu có nêu) được cộng điểm áp đảo ở bước 5 để luôn đứng đầu,
        #    thay vì bị các kết quả khớp từ khóa chung ("bộ luật hình sự"...) lấn át như trước.
        explicit_rank: dict[str, int] = {}
        if explicit["article_number"] or explicit["doc_number"]:
            or_q = _build_or_tsquery(tokens)
            rank_expr = "ts_rank_cd(u.tsv, to_tsquery('simple', %s))" if or_q else "1.0"

            def _explicit_query(with_doc_hint: bool) -> list[dict]:
                conds = ["1=1"]
                eparams: list[object] = []
                if domain:
                    conds.append("%s = ANY(d.domains)")
                    eparams.append(domain)
                if explicit["article_number"]:
                    conds.append("lower(a.number) = lower(%s)")
                    eparams.append(explicit["article_number"])
                if explicit["clause_number"]:
                    conds.append("u.location ILIKE %s")
                    eparams.append(f"%Khoản {explicit['clause_number']} %")
                if explicit["doc_number"]:
                    conds.append("vn_unaccent(d.number) LIKE %s")
                    eparams.append(f"%{explicit['doc_number']}%")
                if with_doc_hint and explicit["doc_number_prefix"]:
                    conds.append("vn_unaccent(d.number) LIKE %s")
                    eparams.append(f"{explicit['doc_number_prefix']}%")
                if with_doc_hint and explicit["doc_title_hints"]:
                    conds.append("(" + " OR ".join("vn_unaccent(d.title) LIKE %s" for _ in explicit["doc_title_hints"]) + ")")
                    eparams.extend(f"%{h}%" for h in explicit["doc_title_hints"])
                if explicit["reference_only"]:
                    # Chỉ gọi tên Điều -> đọc theo đúng thứ tự trong văn bản
                    order_sql, order_params = "d.id, u.ordinal ASC", []
                else:
                    order_sql, order_params = f"{rank_expr} DESC, u.ordinal ASC", ([or_q] if or_q else [])
                sql = f"""
                    {_BASE_SELECT}
                    WHERE {' AND '.join(conds)}
                    ORDER BY {order_sql}
                    LIMIT 30
                """
                cur.execute(sql, [*eparams, *order_params])
                return cur.fetchall()

            has_doc_hint = bool(explicit["doc_number_prefix"] or explicit["doc_title_hints"])
            rows = _explicit_query(with_doc_hint=True)
            if not rows and has_doc_hint:
                # Gợi ý văn bản không khớp (viết tắt lạ...) -> vẫn tìm theo số Điều
                rows = _explicit_query(with_doc_hint=False)
            for i, r in enumerate(rows):
                explicit_rank[r["unit_id"]] = i
            _add_ranked(rows, weight=2.5)

        # 2) Khớp cụm từ pháp lý đã mở rộng (độ chính xác cực cao cho tình huống đời thường)
        phrase_queries = [_build_phrase_tsquery(p) for p in expansions]
        phrase_queries = [pq for pq in phrase_queries if pq]
        if phrase_queries:
            combined_phrase = " | ".join(f"({pq})" for pq in phrase_queries[:8])
            sql = f"""
                {_BASE_SELECT}
                WHERE u.tsv @@ to_tsquery('simple', %s) {domain_clause}
                ORDER BY ts_rank_cd(u.tsv, to_tsquery('simple', %s), 32) DESC
                LIMIT 40
            """
            cur.execute(sql, [combined_phrase, *domain_params, combined_phrase])
            _add_ranked(cur.fetchall(), weight=2.2)

        # 3) Tìm kiếm toàn văn theo trọng số từ khóa (ưu tiên khớp nhiều từ khóa cốt lõi nhất)
        or_q = _build_or_tsquery(tokens)
        if or_q:
            # Nếu có câu hỏi ngắn gọn với cụm từ nguyên gốc, dùng websearch_to_tsquery trước
            raw_tokens = _extract_tokens(question, drop_stopwords=True)
            if 2 <= len(raw_tokens) <= 7:
                and_q = " & ".join(re.sub(r"[^a-z0-9]", "", t) for t in raw_tokens if re.sub(r"[^a-z0-9]", "", t))
                if and_q:
                    sql_and = f"""
                        {_BASE_SELECT}
                        WHERE u.tsv @@ to_tsquery('simple', %s) {domain_clause}
                        ORDER BY ts_rank_cd(u.tsv, to_tsquery('simple', %s), 32) DESC
                        LIMIT 30
                    """
                    cur.execute(sql_and, [and_q, *domain_params, and_q])
                    _add_ranked(cur.fetchall(), weight=1.8)

            # Tín hiệu OR rộng có chấm điểm mật độ khớp (ts_rank_cd với normalization=32)
            sql_or = f"""
                {_BASE_SELECT}
                WHERE u.tsv @@ to_tsquery('simple', %s) {domain_clause}
                ORDER BY ts_rank_cd(u.tsv, to_tsquery('simple', %s), 32) DESC
                LIMIT 60
            """
            cur.execute(sql_or, [or_q, *domain_params, or_q])
            _add_ranked(cur.fetchall(), weight=1.3)

        # 4) Tìm kiếm ngữ nghĩa bằng vector pgvector (nếu CSDL đã được nhúng bằng cùng model)
        if query_embedding and embedding_model_tag:
            vec_literal = "[" + ",".join(f"{x:.6f}" for x in query_embedding) + "]"
            sql_vec = f"""
                {_BASE_SELECT}
                WHERE u.embedding IS NOT NULL
                  AND u.embedding_model = %s
                  {domain_clause}
                ORDER BY u.embedding <=> %s::vector ASC
                LIMIT 40
            """
            cur.execute(sql_vec, [embedding_model_tag, *domain_params, vec_literal])
            _add_ranked(cur.fetchall(), weight=2.0)

        # 5) Điểm thưởng theo độ phủ từ khóa câu hỏi + ngữ cảnh câu hỏi + khớp cụm pháp lý đặc thù
        q_norm = vn_unaccent(question)
        asks_penalty = any(k in q_norm for k in ("phat", "muc phat", "bao nhieu", "di tu", "toi gi", "xu ly", "tru diem"))
        core_tokens = set(_extract_tokens(expanded_text, drop_stopwords=True))
        raw_q_tokens = set(_extract_tokens(question, drop_stopwords=True))
        numeric_q_tokens = {t for t in raw_q_tokens if t.isdigit()}
        specific_phrases = [vn_unaccent(p) for p in expansions if len(p.split()) >= 4]

        for uid, row in unit_map.items():
            body_hay = vn_unaccent(f"{row['article_title'] or ''} {row['lead_text'] or ''} {row['text']}")
            hay = vn_unaccent(f"{row['document_number']} {row['document_title']} ") + body_hay
            matched = sum(1 for t in core_tokens if t in hay)
            coverage = matched / max(1, len(core_tokens))
            rrf_scores[uid] += coverage * 0.045
            if specific_phrases:
                sp_hits = sum(1 for sp in specific_phrases if sp in body_hay)
                if sp_hits:
                    rrf_scores[uid] += 0.04 * sp_hits
            if numeric_q_tokens:
                num_hits = sum(1 for nt in numeric_q_tokens if re.search(rf"\b0*{re.escape(nt)}\b", hay))
                rrf_scores[uid] += (num_hits / len(numeric_q_tokens)) * 0.03
            if asks_penalty and any(w in body_hay for w in ("phat tien", "phat tu", "phat canh cao", "tru diem")):
                rrf_scores[uid] += 0.012
            if not row["is_active"] or row["replaced_by"]:
                rrf_scores[uid] *= 0.6
            if uid in explicit_rank:
                # Người dùng gọi đích danh số Điều: đưa đúng Điều đó lên đầu, giữ thứ tự Khoản/Điểm
                # (chỉ gọi tên Điều: bước 0.2 để thứ tự Khoản 1, 2, 3... không bị các điểm thưởng nhỏ đảo lộn)
                step = 0.2 if explicit["reference_only"] else 0.001
                rrf_scores[uid] += 1.0 + (30 - explicit_rank[uid]) * step

        # Chọn top_k tốt nhất (tránh dồn hết vào 1 điều duy nhất khi có nhiều điều liên quan)
        ranked_ids = sorted(rrf_scores, key=lambda uid: rrf_scores[uid], reverse=True)
        if not ranked_ids:
            return []

        max_score = rrf_scores[ranked_ids[0]] or 1.0
        selected: list[RetrievedUnit] = []
        per_article_cap: dict[str, int] = {}

        for uid in ranked_ids:
            row = unit_map[uid]
            aid = row["article_id"]
            if per_article_cap.get(aid, 0) >= 3 and len(ranked_ids) > top_k:
                continue
            per_article_cap[aid] = per_article_cap.get(aid, 0) + 1
            norm_score = round(min(1.0, rrf_scores[uid] / max_score), 4)
            selected.append(_row_to_unit(row, score=norm_score))
            if len(selected) >= top_k:
                break

        # 6) Kiểm tra văn bản sửa đổi/bổ sung: tìm đúng điều sửa đổi nhắc tới "Điều X" của văn bản gốc
        #    (khớp đúng ranh giới từ trong tiêu đề điều sửa đổi, tránh khớp nhầm Điều 14 với Điều 4 hay số Điều tự thân).
        existing_ids = {u.unit_id for u in selected}
        amend_pairs: set[tuple[str, str]] = set()
        for u in selected[:5]:
            for amend_num in u.amended_by:
                amend_pairs.add((amend_num, u.article_number))

        for amend_num, art_num in list(amend_pairs)[:3]:
            pat = rf"Điều\s+{re.escape(art_num)}(?:\s|$|[.,;:])"
            cur.execute(
                f"""
                {_BASE_SELECT}
                WHERE d.number = %s
                  AND a.title ~* %s
                ORDER BY u.ordinal ASC
                LIMIT 2
                """,
                (amend_num, pat),
            )
            for ar in cur.fetchall():
                if ar["unit_id"] not in existing_ids:
                    existing_ids.add(ar["unit_id"])
                    selected.append(_row_to_unit(ar, score=0.75))

    return selected
