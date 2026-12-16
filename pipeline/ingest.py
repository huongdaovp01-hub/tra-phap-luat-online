"""Thu thập văn bản gốc từ Công báo Chính phủ, chuẩn hóa thành cấu trúc
Phần/Chương/Mục/Điều/Khoản/Điểm và nạp vào PostgreSQL.

Ví dụ chạy:
  python ingest.py --only nd-168-2024 nd-238-2026
  python ingest.py                 # nạp toàn bộ danh mục 26 văn bản chính thống
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
from pathlib import Path

import psycopg

from catalog import CATALOG, CatalogEntry
from congbao import CongBaoDocument, download, fetch_effective_date, find_by_id_or_number
from convert import to_lines
from parser import ParsedDocument, parse_document

RAW_DIR = Path(__file__).resolve().parent / "data" / "raw"
DEFAULT_DB_URL = os.getenv("DATABASE_URL", "postgresql://phapluat:phapluat@localhost:5432/phapluat")


def fetch_and_parse(entry: CatalogEntry) -> tuple[CongBaoDocument, ParsedDocument, str, str]:
    cb = find_by_id_or_number(entry.congbao_id, entry.number)
    if cb is None:
        raise RuntimeError(f"Không tìm thấy văn bản {entry.number} (id={entry.congbao_id}) trên Công báo.")
    files = cb.best_files()
    if not files:
        raise RuntimeError(f"{entry.number}: Công báo không có tệp đính kèm (.doc/.docx/.pdf).")

    is_pdf = all(f.ext == "pdf" for f in files)
    parts_lines: list[list[str]] = []
    sha_acc = hashlib.sha256()

    for idx, f in enumerate(files, start=1):
        ext = f.ext if f.ext in ("doc", "docx", "pdf") else "bin"
        dest = RAW_DIR / entry.id / f"part{idx}.{ext}"
        file_sha = download(f.url, dest)
        sha_acc.update(file_sha.encode("ascii"))
        lines = to_lines(dest)
        parts_lines.append(lines)

    parsed = parse_document(
        doc_id=entry.id,
        doc_number=entry.number,
        doc_title=entry.title,
        part_lines_list=parts_lines,
        is_pdf=is_pdf,
    )
    if not parsed.articles:
        raise RuntimeError(f"{entry.id} ({entry.number}): Không tách được Điều luật nào!")

    if not cb.effective_date:
        cb.effective_date = fetch_effective_date(cb.id)

    return cb, parsed, files[0].url, sha_acc.hexdigest()


def upsert_document(
    conn: psycopg.Connection,
    entry: CatalogEntry,
    cb: CongBaoDocument,
    parsed: ParsedDocument,
    primary_file_url: str,
    combined_sha256: str,
) -> None:
    issuer = ", ".join(cb.issuers) if cb.issuers else None
    with conn.cursor() as cur:
        # Xóa dữ liệu cũ của văn bản (cascade sections/articles/units) để nạp sạch
        cur.execute("DELETE FROM documents WHERE id = %s", (entry.id,))
        cur.execute(
            """
            INSERT INTO documents (
                id, number, title, doc_type, issuer, issued_date, effective_date,
                domains, source_name, source_url, file_url, file_sha256,
                effect_note, amended_by, is_active, full_text
            ) VALUES (
                %s, %s, %s, %s, %s, %s, %s,
                %s, %s, %s, %s, %s,
                %s, %s, %s, %s
            )
            """,
            (
                entry.id,
                entry.number,
                entry.title,
                entry.doc_type,
                issuer,
                cb.issued_date,
                cb.effective_date,
                list(entry.domains),
                "congbao.chinhphu.vn",
                cb.source_url,
                primary_file_url,
                combined_sha256,
                entry.effect_note,
                list(entry.amended_by),
                entry.is_active,
                parsed.full_text,
            ),
        )

        if parsed.sections:
            cur.executemany(
                """
                INSERT INTO sections (id, document_id, parent_id, kind, label, title, ordinal)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                """,
                [
                    (s.id, entry.id, s.parent_id, s.kind, s.label, s.title, s.ordinal)
                    for s in parsed.sections
                ],
            )

        cur.executemany(
            """
            INSERT INTO articles (id, document_id, section_id, ordinal, number, title, path, content, clauses)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s::jsonb)
            """,
            [
                (
                    a.id,
                    entry.id,
                    a.section_id,
                    a.ordinal,
                    a.number,
                    a.title,
                    a.path,
                    a.content,
                    json.dumps(
                        [
                            {
                                "number": c.number,
                                "text": c.text,
                                "points": [{"letter": p.letter, "text": p.text} for p in c.points],
                            }
                            for c in a.clauses
                        ],
                        ensure_ascii=False,
                    ),
                )
                for a in parsed.articles
            ],
        )

        cur.executemany(
            """
            INSERT INTO units (id, article_id, document_id, ordinal, location, lead_text, text, search_text)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
            """,
            [
                (u.id, u.article_id, entry.id, u.ordinal, u.location, u.lead_text, u.text, u.search_text)
                for u in parsed.units
            ],
        )
    conn.commit()


def main() -> int:
    ap = argparse.ArgumentParser(description="Thu thập và nạp dữ liệu pháp luật chính thống vào PostgreSQL.")
    ap.add_argument("--only", nargs="*", help="Chỉ nạp các id cụ thể (vd: nd-168-2024 blds-2015).")
    ap.add_argument("--dry-run", action="store_true", help="Chỉ tải và phân tích, chưa ghi vào DB.")
    ap.add_argument("--sync-meta", action="store_true", help="Chỉ cập nhật metadata (effect_note, amended_by, domains) từ catalog vào DB.")
    ap.add_argument("--db-url", default=DEFAULT_DB_URL)
    args = ap.parse_args()

    entries = CATALOG
    if args.only:
        wanted = set(args.only)
        entries = [e for e in CATALOG if e.id in wanted]
        missing = wanted - {e.id for e in entries}
        if missing:
            print(f"Không có trong danh mục: {sorted(missing)}", file=sys.stderr)
            return 2

    if args.sync_meta:
        with psycopg.connect(args.db_url) as conn:
            updated = 0
            with conn.cursor() as cur:
                for e in entries:
                    cur.execute(
                        """
                        UPDATE documents
                        SET title = %s, doc_type = %s, domains = %s,
                            effect_note = %s, amended_by = %s, is_active = %s
                        WHERE id = %s
                        """,
                        (e.title, e.doc_type, list(e.domains), e.effect_note, list(e.amended_by), e.is_active, e.id),
                    )
                    updated += cur.rowcount
            conn.commit()
        print(f"Đã đồng bộ metadata cho {updated}/{len(entries)} văn bản trong PostgreSQL.")
        return 0

    conn = None if args.dry_run else psycopg.connect(args.db_url)
    ok = 0
    failed: list[tuple[str, str]] = []
    try:
        for entry in entries:
            try:
                cb, parsed, file_url, sha = fetch_and_parse(entry)
                if conn is not None:
                    upsert_document(conn, entry, cb, parsed, file_url, sha)
                ok += 1
                print(
                    f"[OK] {entry.id:30s} | {entry.number:16s} | "
                    f"sections={len(parsed.sections):3d} articles={len(parsed.articles):4d} units={len(parsed.units):5d} | "
                    f"issued={cb.issued_date} eff={cb.effective_date}",
                    flush=True,
                )
            except Exception as exc:  # noqa: BLE001
                if conn is not None:
                    conn.rollback()
                failed.append((entry.id, str(exc)))
                print(f"[ERR] {entry.id}: {exc}", file=sys.stderr, flush=True)
    finally:
        if conn is not None:
            conn.close()

    print(f"\nTổng kết: thành công {ok}/{len(entries)}, lỗi {len(failed)}.")
    if failed:
        for eid, msg in failed:
            print(f"  - {eid}: {msg}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
