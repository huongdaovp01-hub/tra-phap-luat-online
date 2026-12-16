"""Chuyển tệp Word/PDF gốc thành danh sách đoạn văn (mỗi đoạn một dòng), giữ nguyên câu chữ.

- .docx (OOXML): đọc trực tiếp word/document.xml bằng zipfile + ElementTree (xử lý cả đường dẫn
  có dấu '\\' kiểu Windows mà LibreOffice trên Linux không mở được, đồng thời bỏ qua w:del nếu có).
- .doc (OLE2 nhị phân): dùng LibreOffice headless xuất ra UTF-8.
- .pdf: chỉ dùng khi PDF có lớp chữ. PDF ảnh quét bị TỪ CHỐI (không OCR) để tránh sai lệch câu chữ.
"""
from __future__ import annotations

import re
import shutil
import subprocess
import tempfile
import unicodedata
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

SOFFICE = shutil.which("soffice") or shutil.which("libreoffice")
W_NS = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"


class ConversionError(RuntimeError):
    pass


def _clean_line(s: str) -> str:
    s = unicodedata.normalize("NFC", s)
    s = s.replace("\ufeff", "").replace("\u00a0", " ").replace("\u200b", "").replace("\t", " ")
    s = re.sub(r"[ ]{2,}", " ", s)
    return s.strip()


def _extract_paragraph_text(elem: ET.Element) -> str:
    """Trích xuất nguyên văn text trong một <w:p>, bỏ qua nội dung bị xóa <w:del>."""
    parts: list[str] = []

    def walk(node: ET.Element) -> None:
        tag = node.tag.split("}")[-1]
        if tag in ("del", "instrText", "fldChar", "footnoteReference", "endnoteReference"):
            return
        if tag == "t" and node.text:
            parts.append(node.text)
            return
        if tag == "tab":
            parts.append(" ")
            return
        if tag in ("br", "cr"):
            parts.append("\n")
            return
        for child in node:
            walk(child)

    walk(elem)
    return "".join(parts)


def docx_to_lines(path: Path) -> list[str]:
    try:
        with zipfile.ZipFile(path) as z:
            doc_member = None
            for name in z.namelist():
                if name.replace("\\", "/").lower() == "word/document.xml":
                    doc_member = name
                    break
            if not doc_member:
                raise ConversionError(f"{path.name}: Không tìm thấy word/document.xml trong tệp .docx")
            root = ET.fromstring(z.read(doc_member))
    except zipfile.BadZipFile:
        # Một số tệp đuôi .docx thực chất là .doc nhị phân
        return doc_to_lines(path)

    lines: list[str] = []
    for para in root.iter(f"{{{W_NS}}}p"):
        txt = _extract_paragraph_text(para)
        if not txt.strip():
            lines.append("")
            continue
        for sub in txt.splitlines():
            lines.append(_clean_line(sub))
    return lines


def doc_to_lines(path: Path) -> list[str]:
    # Kiểm tra nhanh nếu tệp thực chất là ZIP/OOXML
    if path.read_bytes()[:2] == b"PK":
        return docx_to_lines(path)
    if not SOFFICE:
        raise ConversionError("Chưa cài LibreOffice (soffice).")
    with tempfile.TemporaryDirectory() as td:
        profile = Path(td) / "profile"
        cmd = [
            SOFFICE,
            f"-env:UserInstallation=file://{profile}",
            "--headless",
            "--convert-to",
            "docx",
            "--outdir",
            td,
            str(path),
        ]
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=300)
        out = Path(td) / (path.stem + ".docx")
        if not out.exists():
            raise ConversionError(f"LibreOffice không chuyển được {path.name}")
        return docx_to_lines(out)


def pdf_to_lines(path: Path) -> list[str]:
    import pymupdf  # type: ignore

    doc = pymupdf.open(path)
    text = "\n".join(page.get_text() for page in doc)
    body = re.sub(r"(?:Ký bởi|Người ký):.*?\+07:00", "", text, flags=re.S)
    if len(body.strip()) < 200 * max(1, len(doc)) * 0.2:
        raise ConversionError(f"{path.name}: PDF là ảnh quét (không có lớp chữ) – bỏ qua để tránh sai lệch.")
    return [_clean_line(x) for x in body.splitlines()]


def to_lines(path: Path) -> list[str]:
    ext = path.suffix.lower()
    if ext == ".docx":
        return docx_to_lines(path)
    if ext == ".doc":
        return doc_to_lines(path)
    if ext == ".pdf":
        return pdf_to_lines(path)
    raise ConversionError(f"Định dạng không hỗ trợ: {ext}")
