"""Client cho nguồn dữ liệu chính thức: Công báo nước CHXHCN Việt Nam (congbao.chinhphu.vn).

Văn bản đăng Công báo là nguồn chính thức do Văn phòng Chính phủ phát hành. Công báo cung cấp
tệp Word (.doc/.docx) có lớp văn bản (không phải ảnh quét) nên trích xuất được nguyên văn chính xác.
"""
from __future__ import annotations

import hashlib
import re
import time
import unicodedata
from dataclasses import dataclass, field
from pathlib import Path

import requests

SEARCH_API = "https://api-searchcongbao.chinhphu.vn/search"
SITE = "https://congbao.chinhphu.vn"
HEADERS = {
    "User-Agent": "TraCuuPhapLuat-DataPipeline/1.0 (+https://congbao.chinhphu.vn)",
    "Origin": SITE,
    "Referer": SITE + "/",
}

# Một số văn bản trên nguồn dùng ký tự Cyrillic trông giống chữ Latin (ví dụ 'Р', 'С' trong 'NĐ-CР').
HOMOGLYPHS = str.maketrans({
    "А": "A", "В": "B", "С": "C", "Е": "E", "Н": "H", "К": "K", "М": "M", "О": "O", "Р": "P",
    "Т": "T", "Х": "X", "а": "a", "с": "c", "е": "e", "о": "o", "р": "p", "х": "x", "у": "y",
})


def normalize_number(number: str) -> str:
    """Chuẩn hóa số ký hiệu để so khớp: NFC, bỏ khoảng trắng, sửa ký tự giống nhau, viết hoa."""
    s = unicodedata.normalize("NFC", number or "").translate(HOMOGLYPHS)
    s = re.sub(r"\s+", "", s).upper()
    return s


@dataclass
class CongBaoFile:
    url: str
    order: int
    name: str
    ext: str


@dataclass
class CongBaoDocument:
    id: int
    number: str
    doc_type: str
    summary: str
    issued_date: str | None
    effective_date: str | None
    expired_date: str | None
    issuers: list[str]
    gazette_issues: str
    files: list[CongBaoFile] = field(default_factory=list)

    @property
    def source_url(self) -> str:
        return f"{SITE}/van-ban/{self.id}.htm"

    def word_files(self) -> list[CongBaoFile]:
        """Các tệp Word theo thứ tự (một văn bản dài có thể chia nhiều số Công báo)."""
        return sorted([f for f in self.files if f.ext in ("doc", "docx")], key=lambda f: f.order)

    def pdf_files(self) -> list[CongBaoFile]:
        """Các tệp PDF theo thứ tự (dùng khi Công báo chỉ đăng bản PDF có lớp chữ)."""
        return sorted([f for f in self.files if f.ext == "pdf"], key=lambda f: f.order)

    def best_files(self) -> list[CongBaoFile]:
        """Ưu tiên tệp Word (.docx/.doc), nếu không có mới dùng PDF có lớp chữ."""
        wf = self.word_files()
        return wf if wf else self.pdf_files()


def _session() -> requests.Session:
    s = requests.Session()
    s.headers.update(HEADERS)
    return s


_S = _session()


def _post(path: str, payload: dict, retries: int = 3) -> dict:
    last = None
    for i in range(retries):
        try:
            r = _S.post(f"{SEARCH_API}/{path}", json=payload, timeout=60)
            r.raise_for_status()
            return r.json()
        except Exception as e:  # noqa: BLE001
            last = e
            time.sleep(2 * (i + 1))
    raise RuntimeError(f"Công báo API lỗi: {last}")


def _detect_ext(raw_ext: str, url: str) -> str:
    cand = (raw_ext or "").lower().strip(".")
    if cand in ("pdf", "doc", "docx"):
        return cand
    for s in (url.lower(), cand):
        for ext in ("docx", "doc", "pdf"):
            if s.endswith("." + ext) or s.endswith(ext):
                return ext
    return cand


def _parse_doc(x: dict) -> CongBaoDocument:
    files = []
    for f in x.get("danh_sach_tep_van_ban") or []:
        url = f.get("duong_dan") or ""
        ext = _detect_ext(f.get("file_extension") or "", url)
        files.append(CongBaoFile(url=url, order=int(f.get("thu_tu") or 0), name=f.get("ten_file") or "", ext=ext))
    return CongBaoDocument(
        id=int(x["id_van_ban"]),
        number=x.get("so_ky_hieu") or x.get("tieu_de") or "",
        doc_type=x.get("loai_van_ban") or "",
        summary=(x.get("trich_yeu") or "").strip(),
        issued_date=(x.get("ngay_ban_hanh") or "")[:10] or None,
        effective_date=(x.get("ngay_co_hieu_luc") or "")[:10] or None,
        expired_date=(x.get("ngay_het_hieu_luc") or "")[:10] or None,
        issuers=x.get("ten_co_quan") or [],
        gazette_issues=x.get("danh_sach_dang_trong_cong_bao") or "",
        files=files,
    )


def search_documents(query: str, page_size: int = 20, filters: dict | None = None) -> list[CongBaoDocument]:
    data = _post("van-ban", {"filters": filters or {}, "page": 1, "page_size": page_size, "query": query})
    out = []
    for it in data.get("data") or []:
        x = it.get("data", it)
        if "id_van_ban" in x:
            out.append(_parse_doc(x))
    return out


def find_by_id_or_number(doc_id: int | None, number: str) -> CongBaoDocument | None:
    """Tìm đúng văn bản ưu tiên theo id_van_ban trên Công báo, dự phòng so khớp số ký hiệu."""
    target = normalize_number(number)
    queries = [number]
    if number.count("/") >= 1:
        parts = number.split("/")
        queries.append(f"{parts[0]}/{parts[1]}")
    for q in queries:
        for d in search_documents(q, page_size=40):
            if doc_id is not None and d.id == doc_id:
                return d
    for q in queries:
        for d in search_documents(q, page_size=40):
            if normalize_number(d.number) == target:
                return d
    return None


def fetch_effective_date(doc_id: int) -> str | None:
    """Đọc ngày hiệu lực hiển thị trên trang chi tiết Công báo (nếu API không trả về)."""
    try:
        r = _S.get(f"{SITE}/van-ban/{doc_id}.htm", timeout=60)
        m = re.search(r"Hiệu lực:\s*(\d{2})/(\d{2})/(\d{4})", r.text)
        if m:
            return f"{m.group(3)}-{m.group(2)}-{m.group(1)}"
    except Exception:  # noqa: BLE001
        pass
    return None


def download(url: str, dest: Path) -> str:
    """Tải tệp gốc, trả về SHA-256 để lưu vết kiểm chứng."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    if not dest.exists() or dest.stat().st_size == 0:
        r = _S.get(url, timeout=180)
        r.raise_for_status()
        dest.write_bytes(r.content)
        time.sleep(0.5)
    return hashlib.sha256(dest.read_bytes()).hexdigest()


if __name__ == "__main__":
    import sys

    for d in search_documents(" ".join(sys.argv[1:]) or "168/2024/NĐ-CP", page_size=15):
        print(d.id, d.number, d.doc_type, d.issued_date, d.effective_date, "|", d.summary[:90], [f.ext for f in d.files])
