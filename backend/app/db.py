"""Tầng truy cập PostgreSQL (tương thích Supabase / Docker Postgres)."""
from __future__ import annotations

import json
from contextlib import contextmanager
from typing import Iterator

import psycopg
from psycopg.rows import dict_row

from .config import get_settings
from .schemas import (
    ArticleDetail,
    ClauseSchema,
    DocumentDetail,
    DocumentSummary,
    DomainItem,
    TocNode,
)

DOMAINS_META: list[dict[str, str]] = [
    {"id": "giao_thong", "name": "Luật giao thông", "icon": "🚗"},
    {"id": "dat_dai_nha_o", "name": "Luật đất đai, nhà ở", "icon": "🏠"},
    {"id": "hinh_su", "name": "Luật hình sự", "icon": "⚖️"},
    {"id": "dan_su", "name": "Luật dân sự", "icon": "📑"},
    {"id": "lao_dong", "name": "Luật lao động", "icon": "💼"},
    {"id": "hon_nhan_gia_dinh", "name": "Luật hôn nhân và gia đình", "icon": "👨‍👩‍👧"},
    {"id": "thue_kinh_doanh", "name": "Thuế và kinh doanh", "icon": "💰"},
    {"id": "doanh_nghiep", "name": "Luật doanh nghiệp", "icon": "🏢"},
    {"id": "xu_phat_hanh_chinh", "name": "Xử phạt vi phạm hành chính", "icon": "📋"},
    {"id": "an_ninh_mang", "name": "An ninh mạng và lừa đảo trực tuyến", "icon": "🔐"},
]


@contextmanager
def get_conn() -> Iterator[psycopg.Connection]:
    settings = get_settings()
    conn = psycopg.connect(settings.database_url, row_factory=dict_row)
    try:
        yield conn
    finally:
        conn.close()


def get_health_counts(conn: psycopg.Connection) -> tuple[int, int]:
    with conn.cursor() as cur:
        cur.execute("SELECT count(*) AS c FROM documents")
        docs = int(cur.fetchone()["c"])
        cur.execute("SELECT count(*) AS c FROM articles")
        arts = int(cur.fetchone()["c"])
    return docs, arts


def list_domains(conn: psycopg.Connection) -> list[DomainItem]:
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT d_id, count(*) AS cnt
            FROM documents, unnest(domains) AS d_id
            GROUP BY d_id
            """
        )
        counts = {row["d_id"]: int(row["cnt"]) for row in cur.fetchall()}
    return [
        DomainItem(
            id=item["id"],
            name=item["name"],
            icon=item["icon"],
            document_count=counts.get(item["id"], 0),
        )
        for item in DOMAINS_META
    ]


def list_documents(conn: psycopg.Connection, domain: str | None = None) -> list[DocumentSummary]:
    sql = """
        SELECT d.id, d.number, d.title, d.doc_type, d.issuer, d.issued_date,
               d.domains, d.source_url, d.file_url, d.effect_note,
               (SELECT count(*) FROM articles a WHERE a.document_id = d.id) AS article_count
        FROM documents d
    """
    params: list[object] = []
    if domain:
        sql += " WHERE %s = ANY(d.domains)"
        params.append(domain)
    sql += " ORDER BY d.issued_date DESC NULLS LAST, d.number"

    with conn.cursor() as cur:
        cur.execute(sql, params)
        rows = cur.fetchall()

    return [
        DocumentSummary(
            id=r["id"],
            number=r["number"],
            title=r["title"],
            type=r["doc_type"],
            issuer=r["issuer"],
            issued_date=r["issued_date"].isoformat() if r["issued_date"] else None,
            domains=list(r["domains"] or []),
            article_count=int(r["article_count"]),
            source_url=r["source_url"],
            pdf_url=r["file_url"],
            effect_note=r["effect_note"],
        )
        for r in rows
    ]


def get_document_detail(conn: psycopg.Connection, document_id: str) -> DocumentDetail | None:
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT d.id, d.number, d.title, d.doc_type, d.issuer, d.issued_date,
                   d.domains, d.source_url, d.file_url, d.effect_note,
                   (SELECT count(*) FROM articles a WHERE a.document_id = d.id) AS article_count
            FROM documents d
            WHERE d.id = %s
            """,
            (document_id,),
        )
        doc = cur.fetchone()
        if not doc:
            return None

        cur.execute(
            "SELECT id, parent_id, kind, label, title, ordinal FROM sections WHERE document_id = %s ORDER BY ordinal",
            (document_id,),
        )
        sec_rows = cur.fetchall()

        cur.execute(
            "SELECT id, section_id, number, title, ordinal FROM articles WHERE document_id = %s ORDER BY ordinal",
            (document_id,),
        )
        art_rows = cur.fetchall()

    # Dựng cây mục lục lồng nhau
    sec_nodes: dict[str, TocNode] = {}
    roots: list[TocNode] = []

    for s in sec_rows:
        node = TocNode(type=s["kind"], label=s["label"], title=s["title"] or "", children=[])
        sec_nodes[s["id"]] = node

    for s in sec_rows:
        node = sec_nodes[s["id"]]
        pid = s["parent_id"]
        if pid and pid in sec_nodes:
            sec_nodes[pid].children.append(node)
        else:
            roots.append(node)

    for a in art_rows:
        anode = TocNode(
            type="dieu",
            article_id=a["id"],
            label=f"Điều {a['number']}",
            title=a["title"] or "",
            children=[],
        )
        sid = a["section_id"]
        if sid and sid in sec_nodes:
            sec_nodes[sid].children.append(anode)
        else:
            roots.append(anode)

    return DocumentDetail(
        id=doc["id"],
        number=doc["number"],
        title=doc["title"],
        type=doc["doc_type"],
        issuer=doc["issuer"],
        issued_date=doc["issued_date"].isoformat() if doc["issued_date"] else None,
        domains=list(doc["domains"] or []),
        article_count=int(doc["article_count"]),
        source_url=doc["source_url"],
        pdf_url=doc["file_url"],
        effect_note=doc["effect_note"],
        toc=roots,
    )


def get_article_detail(conn: psycopg.Connection, article_id: str) -> ArticleDetail | None:
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT a.id, a.document_id, a.ordinal, a.number, a.title, a.path, a.content, a.clauses,
                   d.number AS document_number, d.title AS document_title,
                   d.source_url, d.file_url, d.effect_note
            FROM articles a
            JOIN documents d ON d.id = a.document_id
            WHERE a.id = %s
            """,
            (article_id,),
        )
        row = cur.fetchone()
        if not row:
            return None

        cur.execute(
            """
            SELECT id FROM articles
            WHERE document_id = %s AND ordinal < %s
            ORDER BY ordinal DESC LIMIT 1
            """,
            (row["document_id"], row["ordinal"]),
        )
        prev_row = cur.fetchone()

        cur.execute(
            """
            SELECT id FROM articles
            WHERE document_id = %s AND ordinal > %s
            ORDER BY ordinal ASC LIMIT 1
            """,
            (row["document_id"], row["ordinal"]),
        )
        next_row = cur.fetchone()

    raw_clauses = row["clauses"] or []
    clauses = [ClauseSchema.model_validate(c) for c in raw_clauses]

    return ArticleDetail(
        id=row["id"],
        document_id=row["document_id"],
        document_number=row["document_number"],
        document_title=row["document_title"],
        path=list(row["path"] or []),
        number=row["number"],
        title=row["title"] or "",
        content=row["content"],
        clauses=clauses,
        source_url=row["source_url"],
        pdf_url=row["file_url"],
        effect_note=row["effect_note"],
        prev_article_id=prev_row["id"] if prev_row else None,
        next_article_id=next_row["id"] if next_row else None,
    )


def log_qa(
    conn: psycopg.Connection,
    answer_id: str,
    question: str,
    domain: str | None,
    status: str,
    response_dict: dict,
    retrieved_unit_ids: list[str],
    rejected: list[dict],
) -> None:
    with conn.cursor() as cur:
        cur.execute(
            """
            INSERT INTO qa_logs (id, question, domain, status, response, retrieved_unit_ids, rejected)
            VALUES (%s, %s, %s, %s, %s::jsonb, %s, %s::jsonb)
            ON CONFLICT (id) DO NOTHING
            """,
            (
                answer_id,
                question,
                domain,
                status,
                json.dumps(response_dict, ensure_ascii=False),
                retrieved_unit_ids,
                json.dumps(rejected, ensure_ascii=False),
            ),
        )
    conn.commit()


def get_qa_log(conn: psycopg.Connection, answer_id: str) -> dict | None:
    """Lấy vết kiểm chứng chi tiết của một câu trả lời (dùng cho bảng kiểm tra trực tiếp)."""
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT id, created_at, question, domain, status, retrieved_unit_ids, rejected
            FROM qa_logs
            WHERE id = %s
            """,
            (answer_id,),
        )
        row = cur.fetchone()
        if not row:
            return None

        unit_ids = list(row["retrieved_unit_ids"] or [])
        provenance: list[dict] = []
        if unit_ids:
            cur.execute(
                """
                SELECT u.id AS unit_id, u.location, d.number AS document_number,
                       d.source_name, d.source_url, d.file_sha256, d.fetched_at
                FROM units u
                JOIN documents d ON d.id = u.document_id
                WHERE u.id = ANY(%s)
                """,
                (unit_ids,),
            )
            by_id = {r["unit_id"]: r for r in cur.fetchall()}
            for uid in unit_ids:
                item = by_id.get(uid)
                if item:
                    provenance.append(
                        {
                            "unit_id": item["unit_id"],
                            "location": item["location"],
                            "document_number": item["document_number"],
                            "source_name": item["source_name"],
                            "source_url": item["source_url"],
                            "file_sha256": item["file_sha256"],
                            "fetched_at": item["fetched_at"].isoformat() if item["fetched_at"] else None,
                        }
                    )

    return {
        "answer_id": row["id"],
        "created_at": row["created_at"].isoformat() if row["created_at"] else None,
        "question": row["question"],
        "domain": row["domain"],
        "status": row["status"],
        "retrieved_count": len(unit_ids),
        "retrieved_units": provenance,
        "rejected": list(row["rejected"] or []),
    }


def get_dashboard_stats(conn: psycopg.Connection) -> dict:
    """Số liệu thống kê trực tiếp từ PostgreSQL phục vụ dashboard chuyên nghiệp."""
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT
                (SELECT count(*) FROM documents) AS documents,
                (SELECT count(*) FROM sections) AS sections,
                (SELECT count(*) FROM articles) AS articles,
                (SELECT count(*) FROM units) AS units,
                (SELECT count(*) FROM units WHERE embedding IS NOT NULL) AS embedded_units,
                (SELECT count(*) FROM documents WHERE array_length(amended_by, 1) > 0) AS amended_docs,
                (SELECT max(issued_date) FROM documents) AS latest_issued_date,
                (SELECT count(*) FROM qa_logs) AS qa_total,
                (SELECT count(*) FROM qa_logs WHERE status = 'answered') AS qa_answered,
                (SELECT count(*) FROM qa_logs WHERE status = 'no_basis') AS qa_no_basis
            """
        )
        totals = cur.fetchone()

        cur.execute(
            """
            SELECT d_id,
                   count(DISTINCT d.id) AS doc_count,
                   count(DISTINCT a.id) AS article_count,
                   (
                       SELECT count(*) FROM units u2
                       JOIN documents d2 ON d2.id = u2.document_id
                       WHERE d_id = ANY(d2.domains)
                   ) AS unit_count
            FROM documents d
            CROSS JOIN LATERAL unnest(d.domains) AS d_id
            LEFT JOIN articles a ON a.document_id = d.id
            GROUP BY d_id
            """
        )
        dom_rows = {r["d_id"]: r for r in cur.fetchall()}

        cur.execute(
            """
            SELECT id, created_at, question, domain, status,
                   coalesce(array_length(retrieved_unit_ids, 1), 0) AS retrieved_count,
                   jsonb_array_length(coalesce(rejected, '[]'::jsonb)) AS rejected_count
            FROM qa_logs
            ORDER BY created_at DESC
            LIMIT 12
            """
        )
        recent_logs = [
            {
                "answer_id": r["id"],
                "created_at": r["created_at"].isoformat() if r["created_at"] else None,
                "question": r["question"],
                "domain": r["domain"],
                "status": r["status"],
                "retrieved_count": int(r["retrieved_count"]),
                "rejected_count": int(r["rejected_count"]),
            }
            for r in cur.fetchall()
        ]

    domains_breakdown = []
    for meta in DOMAINS_META:
        dr = dom_rows.get(meta["id"])
        domains_breakdown.append(
            {
                "id": meta["id"],
                "name": meta["name"],
                "icon": meta["icon"],
                "documents": int(dr["doc_count"]) if dr else 0,
                "articles": int(dr["article_count"]) if dr else 0,
                "units": int(dr["unit_count"]) if dr else 0,
            }
        )

    return {
        "totals": {
            "documents": int(totals["documents"]),
            "sections": int(totals["sections"]),
            "articles": int(totals["articles"]),
            "units": int(totals["units"]),
            "embedded_units": int(totals["embedded_units"]),
            "amended_docs": int(totals["amended_docs"]),
            "latest_issued_date": totals["latest_issued_date"].isoformat() if totals["latest_issued_date"] else None,
            "qa_total": int(totals["qa_total"]),
            "qa_answered": int(totals["qa_answered"]),
            "qa_no_basis": int(totals["qa_no_basis"]),
        },
        "domains": domains_breakdown,
        "recent_qa": recent_logs,
    }
