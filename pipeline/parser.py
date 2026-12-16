"""Phân tách văn bản pháp luật Việt Nam (từ tệp gốc Công báo) thành cấu trúc chuẩn:
Phần -> Chương -> Mục -> Tiểu mục -> Điều -> Khoản -> Điểm -> Đơn vị tra cứu (units).

Nguyên tắc: KHÔNG chỉnh sửa, thêm bớt hay diễn giải lại nội dung điều luật; chỉ loại bỏ
header/footer lặp của tờ Công báo (số trang, dòng 'Xem tiếp Công báo...', chữ ký số).
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field


@dataclass
class SectionNode:
    id: str
    parent_id: str | None
    kind: str  # phan | chuong | muc | tieu_muc
    label: str
    title: str
    ordinal: int


@dataclass
class PointNode:
    letter: str
    text: str


@dataclass
class ClauseNode:
    number: str
    text: str
    points: list[PointNode] = field(default_factory=list)


@dataclass
class ArticleNode:
    id: str
    section_id: str | None
    ordinal: int
    number: str
    title: str
    path: list[str]
    content: str
    clauses: list[ClauseNode] = field(default_factory=list)


@dataclass
class UnitNode:
    id: str
    article_id: str
    ordinal: int
    location: str
    lead_text: str | None
    text: str
    search_text: str


@dataclass
class ParsedDocument:
    sections: list[SectionNode]
    articles: list[ArticleNode]
    units: list[UnitNode]
    full_text: str


# Các mẫu loại bỏ tạp âm Công báo (chỉ ở ranh giới phần/trang)
RE_GAZETTE_SEE_NEXT = re.compile(r"^\(?\s*Xem tiếp\s+Công báo.*\)?$", re.I)
RE_GAZETTE_CONT = re.compile(r"^\(?\s*Tiếp theo\s+Công báo.*\)?$", re.I)
RE_GAZETTE_HEADER = re.compile(r"^CÔNG BÁO\s*/\s*Số\s+.*$", re.I)
RE_PAGE_NUM = re.compile(r"^\d{1,4}$")
RE_SIG_START = re.compile(r"^(?:Ký bởi|Người ký)\s*:\s*Cổng Thông tin điện tử Chính phủ", re.I)
RE_SIG_LINE = re.compile(r"^(?:Email|Cơ quan|Thời gian ký)\s*:", re.I)
RE_DOC_END = re.compile(
    r"^(?:XÁC THỰC VĂN BẢN HỢP NHẤT|Nơi nhận\s*:|TM\.\s*CHÍNH PHỦ|KT\.\s*THỦ TƯỚNG|"
    r"CHỦ TỊCH QUỐC HỘI|KT\.\s*CHỦ TỊCH QUỐC HỘI|TM\.\s*ỦY BAN THƯỜNG VỤ)\b",
    re.I,
)

# Cấu trúc văn bản (KHÔNG bắt dòng bắt đầu bằng dấu ngoặc kép trích dẫn sửa đổi)
RE_PHAN = re.compile(r"^(Phần\s+(?:thứ\s+\S+|[IVXLCDM]+|\d+))(?:\s*[.:–-]\s*(.*))?$", re.I)
RE_CHUONG = re.compile(r"^(Chương\s+(?:[IVXLCDM]+|\d+[a-z]?))(?:\s*[.:–-]\s*(.*))?$", re.I)
RE_MUC = re.compile(r"^(Mục\s+(?:\d+[a-z]?|[IVXLCDM]+))(?:\s*[.:–-]\s*(.*))?$", re.I)
RE_TIEU_MUC = re.compile(r"^(Tiểu mục\s+(?:\d+[a-z]?|[IVXLCDM]+))(?:\s*[.:–-]\s*(.*))?$", re.I)
# Điều: yêu cầu dấu '.' hoặc ':' ngay sau số điều (hoặc chú thích số [12]) để tránh nhầm câu dẫn chiếu "Điều 7 của Luật này..."
RE_DIEU = re.compile(r"^Điều\s+(\d+[a-zđ]?)(?:\s*\[\d+\])?\s*[.:]\s*(.*)$")
RE_DIEU_BARE = re.compile(r"^Điều\s+(\d+[a-zđ]?)(?:\s*\[\d+\])?$")

RE_CLAUSE = re.compile(r"^(\d+[a-z]?)\.\s+(.+)$")
RE_POINT = re.compile(r"^([a-zđ]\d?)\)\s+(.+)$")

RE_CROSSREF_START = re.compile(r"^(?:của|này|trên|được|quy định|tại|và|hoặc|,)\b", re.I)


def strip_gazette_noise(part_lines_list: list[list[str]], is_pdf: bool = False) -> list[str]:
    """Gộp nhiều phần Công báo thành một chuỗi dòng sạch, giữ nguyên văn nội dung luật."""
    merged: list[str] = []
    for idx, lines in enumerate(part_lines_list):
        cleaned: list[str] = []
        skip_sig = 0
        for raw in lines:
            s = raw.strip()
            if not s:
                cleaned.append("")
                continue
            if RE_SIG_START.match(s):
                skip_sig = 4
                continue
            if skip_sig > 0:
                if RE_SIG_LINE.match(s):
                    skip_sig -= 1
                    continue
                skip_sig = 0
            if RE_GAZETTE_HEADER.match(s) or RE_GAZETTE_SEE_NEXT.match(s):
                continue
            if is_pdf and RE_PAGE_NUM.match(s):
                continue
            cleaned.append(s)

        # Với phần thứ 2 trở đi của Công báo, bỏ phần đầu trang lặp cho tới dòng "(Tiếp theo Công báo...)"
        if idx > 0:
            cont_pos = None
            for i, line in enumerate(cleaned[:40]):
                if RE_GAZETTE_CONT.match(line):
                    cont_pos = i
                    break
            if cont_pos is not None:
                cleaned = cleaned[cont_pos + 1 :]
        else:
            cleaned = [x for x in cleaned if not RE_GAZETTE_CONT.match(x)]

        merged.extend(cleaned)

    if is_pdf:
        merged = _rejoin_pdf_paragraphs(merged)
    return merged


def _starts_structural(line: str) -> bool:
    if not line:
        return True
    if line[0] in ('"', "“", "”", "'", "«"):
        return False
    return bool(
        RE_DIEU.match(line)
        or RE_DIEU_BARE.match(line)
        or RE_PHAN.match(line)
        or RE_CHUONG.match(line)
        or RE_MUC.match(line)
        or RE_TIEU_MUC.match(line)
        or RE_CLAUSE.match(line)
        or RE_POINT.match(line)
        or RE_DOC_END.match(line)
        or line.startswith("- ")
    )


def _is_heading_title_line(line: str) -> bool:
    """Dòng tiêu đề viết hoa toàn bộ (sau Phần/Chương/Mục)."""
    letters = [c for c in line if c.isalpha()]
    if not letters or len(line) > 180:
        return False
    upper_ratio = sum(1 for c in letters if c.isupper()) / len(letters)
    return upper_ratio >= 0.85


def _rejoin_pdf_paragraphs(lines: list[str]) -> list[str]:
    """Ghép các dòng bị ngắt cứng trong PDF có lớp chữ về đúng đoạn văn gốc."""
    out: list[str] = []
    for line in lines:
        if not line:
            if out and out[-1] != "":
                out.append("")
            continue
        if not out or out[-1] == "":
            out.append(line)
            continue
        prev = out[-1]
        if _starts_structural(line) or _starts_structural(prev):
            # Ngoại lệ: tiêu đề Chương/Mục nhiều dòng viết hoa có thể nằm tiếp ngay sau
            if _is_heading_title_line(prev) and _is_heading_title_line(line) and not _starts_structural(line):
                out[-1] = prev + " " + line
            elif RE_DIEU.match(prev) and not _starts_structural(line) and not prev.endswith((".", ":", ";")):
                # Tên Điều dài bị ngắt dòng trong PDF
                out[-1] = prev + " " + line
            else:
                out.append(line)
            continue
        if prev.endswith((".", ":", ";", "?", "!", "”", '"')) and not _is_heading_title_line(prev):
            out.append(line)
        elif _is_heading_title_line(prev) and not _is_heading_title_line(line):
            out.append(line)
        else:
            out[-1] = prev + " " + line
    return out


def _looks_like_real_heading(match: re.Match[str]) -> tuple[str, str] | None:
    label = match.group(1).strip()
    rest = (match.group(2) or "").strip() if match.lastindex and match.lastindex >= 2 else ""
    if rest and (len(rest) > 200 or RE_CROSSREF_START.match(rest)):
        return None
    return label, rest


def _update_quote_flag(in_quote: bool, s: str) -> bool:
    opens = s.count("“")
    closes = s.count("”")
    if opens > closes:
        return True
    if closes > opens:
        return False
    # Xử lý dấu ngoặc kép thẳng '"' trong nghị định sửa đổi
    if s.count('"') % 2 == 1:
        return not in_quote
    return in_quote


def _parse_clauses_and_points(body_lines: list[str]) -> list[ClauseNode]:
    """Phân tách thân Điều thành danh sách Khoản và Điểm, giữ nguyên câu chữ."""
    clauses: list[ClauseNode] = []
    current_clause: ClauseNode | None = None
    current_point: PointNode | None = None
    in_quote = False

    for line in body_lines:
        s = line.strip()
        if not s:
            continue

        starts_quoted = s[0] in ("“", '"', "«")
        if not in_quote and not starts_quoted:
            cm = RE_CLAUSE.match(s)
            if cm:
                cnum, ctext = cm.group(1), cm.group(2).strip()
                # Kiểm tra hợp lý để tránh số thứ tự bảng/năm (vd "2024. ...") bị nhận nhầm là Khoản
                num_digits = int(re.match(r"\d+", cnum).group(0))  # type: ignore[union-attr]
                if 1 <= num_digits <= 60:
                    current_clause = ClauseNode(number=cnum, text=ctext)
                    clauses.append(current_clause)
                    current_point = None
                    in_quote = _update_quote_flag(in_quote, s)
                    continue

            pm = RE_POINT.match(s)
            if pm and current_clause is not None:
                plet, ptext = pm.group(1), pm.group(2).strip()
                current_point = PointNode(letter=plet, text=ptext)
                current_clause.points.append(current_point)
                in_quote = _update_quote_flag(in_quote, s)
                continue

        # Dòng tiếp nối của Điểm, Khoản, hoặc đoạn mở đầu của Điều không đánh số Khoản
        if current_point is not None:
            current_point.text = current_point.text + "\n" + s
        elif current_clause is not None:
            current_clause.text = current_clause.text + "\n" + s
        in_quote = _update_quote_flag(in_quote, s)

    return clauses


def parse_document(
    doc_id: str,
    doc_number: str,
    doc_title: str,
    part_lines_list: list[list[str]],
    is_pdf: bool = False,
) -> ParsedDocument:
    """Phân tách toàn văn thành sections, articles và units nguyên văn."""
    lines = strip_gazette_noise(part_lines_list, is_pdf=is_pdf)

    sections: list[SectionNode] = []
    articles: list[ArticleNode] = []

    # Stack theo cấp độ: 0=phan, 1=chuong, 2=muc, 3=tieu_muc
    level_rank = {"phan": 0, "chuong": 1, "muc": 2, "tieu_muc": 3}
    active_stack: dict[int, SectionNode] = {}

    sec_ord = 0
    art_ord = 0

    current_art_num: str | None = None
    current_art_title: str = ""
    current_art_section_id: str | None = None
    current_art_path: list[str] = []
    current_art_lines: list[str] = []

    seen_article_ids: dict[str, int] = {}
    in_quote = False
    started_body = False

    def _current_path() -> list[str]:
        out = []
        for lvl in sorted(active_stack):
            sn = active_stack[lvl]
            out.append(f"{sn.label}. {sn.title}" if sn.title else sn.label)
        return out

    def _current_section_id() -> str | None:
        if not active_stack:
            return None
        return active_stack[max(active_stack)].id

    def _flush_article() -> None:
        nonlocal current_art_num, current_art_title, current_art_lines, art_ord
        if current_art_num is None:
            return
        art_ord += 1
        base_id = f"{doc_id}-d{current_art_num}"
        seen_article_ids[base_id] = seen_article_ids.get(base_id, 0) + 1
        aid = base_id if seen_article_ids[base_id] == 1 else f"{base_id}-{seen_article_ids[base_id]}"
        header = f"Điều {current_art_num}. {current_art_title}".strip() if current_art_title else f"Điều {current_art_num}."
        body = [ln for ln in current_art_lines if ln.strip()]
        content = "\n".join([header] + body)
        clauses = _parse_clauses_and_points(body)
        articles.append(
            ArticleNode(
                id=aid,
                section_id=current_art_section_id,
                ordinal=art_ord,
                number=current_art_num,
                title=current_art_title,
                path=list(current_art_path),
                content=content,
                clauses=clauses,
            )
        )
        current_art_num = None
        current_art_title = ""
        current_art_lines = []

    i = 0
    n = len(lines)
    while i < n:
        line = lines[i].strip()
        i += 1
        if not line:
            continue

        # Dừng ở khối chữ ký / xác thực cuối văn bản (chỉ sau khi đã vào nội dung Điều)
        if started_body and not in_quote and RE_DOC_END.match(line):
            break

        starts_quoted = line[0] in ("“", '"', "«")

        if not in_quote and not starts_quoted:
            # Kiểm tra Phần / Chương / Mục / Tiểu mục
            matched_sec: tuple[str, str, str] | None = None
            for kind, pat in (
                ("phan", RE_PHAN),
                ("chuong", RE_CHUONG),
                ("muc", RE_MUC),
                ("tieu_muc", RE_TIEU_MUC),
            ):
                m = pat.match(line)
                if m:
                    parsed = _looks_like_real_heading(m)
                    if parsed:
                        matched_sec = (kind, parsed[0], parsed[1])
                        break

            if matched_sec is not None:
                kind, label, title = matched_sec
                # Nếu tiêu đề nằm ở dòng tiếp theo (rất phổ biến trong văn bản luật VN)
                if not title:
                    title_parts: list[str] = []
                    while i < n:
                        nxt = lines[i].strip()
                        if not nxt:
                            if title_parts:
                                break
                            i += 1
                            continue
                        if (
                            RE_DIEU.match(nxt)
                            or RE_DIEU_BARE.match(nxt)
                            or RE_PHAN.match(nxt)
                            or RE_CHUONG.match(nxt)
                            or RE_MUC.match(nxt)
                            or RE_TIEU_MUC.match(nxt)
                            or RE_CLAUSE.match(nxt)
                            or RE_DOC_END.match(nxt)
                        ):
                            break
                        if len(nxt) <= 200 and (len(title_parts) == 0 or _is_heading_title_line(nxt)):
                            title_parts.append(nxt)
                            i += 1
                            if not _is_heading_title_line(nxt):
                                break
                        else:
                            break
                    title = " ".join(title_parts).strip()

                _flush_article()
                sec_ord += 1
                rank = level_rank[kind]
                for k in list(active_stack):
                    if k >= rank:
                        del active_stack[k]
                parent_id = active_stack[max(active_stack)].id if active_stack else None
                sn = SectionNode(
                    id=f"{doc_id}-s{sec_ord}",
                    parent_id=parent_id,
                    kind=kind,
                    label=label,
                    title=title,
                    ordinal=sec_ord,
                )
                sections.append(sn)
                active_stack[rank] = sn
                continue

            # Kiểm tra Điều
            dm = RE_DIEU.match(line) or RE_DIEU_BARE.match(line)
            if dm:
                anum = dm.group(1)
                atitle = dm.group(2).strip() if dm.lastindex and dm.lastindex >= 2 else ""
                _flush_article()
                started_body = True
                current_art_num = anum
                current_art_title = atitle
                current_art_section_id = _current_section_id()
                current_art_path = _current_path()
                current_art_lines = []
                in_quote = False
                continue

        if current_art_num is not None:
            current_art_lines.append(line)
            in_quote = _update_quote_flag(in_quote, line)

    _flush_article()

    # Tạo đơn vị tra cứu (units) từ các Điều đã phân tách – mọi nội dung đều nguyên văn
    units: list[UnitNode] = []
    seen_unit_ids: dict[str, int] = {}
    u_ord = 0

    def _unique_uid(base: str) -> str:
        seen_unit_ids[base] = seen_unit_ids.get(base, 0) + 1
        return base if seen_unit_ids[base] == 1 else f"{base}-{seen_unit_ids[base]}"

    for art in articles:
        art_label = f"Điều {art.number}"
        art_ctx = f"{doc_number} {doc_title} | {' > '.join(art.path)} | {art_label}. {art.title}".strip()

        if not art.clauses:
            u_ord += 1
            units.append(
                UnitNode(
                    id=_unique_uid(f"{art.id}-u0"),
                    article_id=art.id,
                    ordinal=u_ord,
                    location=art_label,
                    lead_text=None,
                    text=art.content,
                    search_text=f"{art_ctx}\n{art.content}",
                )
            )
            continue

        for cl in art.clauses:
            cl_full = f"{cl.number}. {cl.text}"
            if not cl.points:
                u_ord += 1
                units.append(
                    UnitNode(
                        id=_unique_uid(f"{art.id}-k{cl.number}"),
                        article_id=art.id,
                        ordinal=u_ord,
                        location=f"Khoản {cl.number} {art_label}",
                        lead_text=None,
                        text=cl_full,
                        search_text=f"{art_ctx}\n{cl_full}",
                    )
                )
            else:
                # Mỗi điểm mang theo câu dẫn nguyên văn của Khoản (vd: mức phạt tiền)
                for pt in cl.points:
                    u_ord += 1
                    pt_full = f"{pt.letter}) {pt.text}"
                    units.append(
                        UnitNode(
                            id=_unique_uid(f"{art.id}-k{cl.number}-{pt.letter}"),
                            article_id=art.id,
                            ordinal=u_ord,
                            location=f"Điểm {pt.letter} Khoản {cl.number} {art_label}",
                            lead_text=cl_full,
                            text=pt_full,
                            search_text=f"{art_ctx}\n{cl_full}\n{pt_full}",
                        )
                    )

    full_text = "\n\n".join(a.content for a in articles)
    return ParsedDocument(sections=sections, articles=articles, units=units, full_text=full_text)
