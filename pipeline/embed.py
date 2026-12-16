"""Tạo vector embedding (768 chiều) cho bảng `units` để bật tìm kiếm ngữ nghĩa lai (hybrid RAG).

Hỗ trợ cả Google Gemini (`gemini-embedding-001`, 768 chiều) và OpenAI (`text-embedding-3-small`, 768 chiều).
Chạy lặp lại an toàn: chỉ nhúng các dòng chưa có vector hoặc khác model hiện tại.

Cách chạy:
  export GEMINI_API_KEY=...   # hoặc OPENAI_API_KEY=...
  python pipeline/embed.py --provider auto --batch-size 64
"""
from __future__ import annotations

import argparse
import os
import sys
import time

import psycopg
import requests

DEFAULT_DB_URL = os.getenv("DATABASE_URL", "postgresql://phapluat:phapluat@localhost:5432/phapluat")


def pick_provider(requested: str) -> tuple[str, str, str]:
    req = requested.lower()
    gem_key = os.getenv("GEMINI_API_KEY", "").strip()
    oai_key = os.getenv("OPENAI_API_KEY", "").strip()
    if req == "gemini" or (req == "auto" and gem_key):
        if not gem_key:
            raise RuntimeError("Thiếu biến môi trường GEMINI_API_KEY.")
        return "gemini", gem_key, os.getenv("GEMINI_EMBED_MODEL", "gemini-embedding-001")
    if req == "openai" or (req == "auto" and oai_key):
        if not oai_key:
            raise RuntimeError("Thiếu biến môi trường OPENAI_API_KEY.")
        return "openai", oai_key, os.getenv("OPENAI_EMBED_MODEL", "text-embedding-3-small")
    raise RuntimeError("Cần đặt GEMINI_API_KEY hoặc OPENAI_API_KEY trước khi tạo embedding.")


def embed_gemini(texts: list[str], api_key: str, model: str) -> list[list[float]]:
    # Khóa gửi qua header để không lọt vào log/thông báo lỗi chứa URL.
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:batchEmbedContents"
    payload = {
        "requests": [
            {
                "model": f"models/{model}",
                "content": {"parts": [{"text": t[:6000]}]},
                "taskType": "RETRIEVAL_DOCUMENT",
                "outputDimensionality": 768,
            }
            for t in texts
        ]
    }
    r = requests.post(url, json=payload, headers={"x-goog-api-key": api_key}, timeout=120)
    r.raise_for_status()
    data = r.json()
    return [e["values"] for e in data["embeddings"]]


def embed_openai(texts: list[str], api_key: str, model: str) -> list[list[float]]:
    url = os.getenv("OPENAI_BASE_URL", "https://api.openai.com/v1").rstrip("/") + "/embeddings"
    r = requests.post(
        url,
        headers={"Authorization": f"Bearer {api_key}"},
        json={"model": model, "input": [t[:6000] for t in texts], "dimensions": 768},
        timeout=120,
    )
    r.raise_for_status()
    data = sorted(r.json()["data"], key=lambda x: x["index"])
    return [item["embedding"] for item in data]


def main() -> int:
    ap = argparse.ArgumentParser(description="Tạo embedding cho toàn bộ đơn vị pháp luật (units).")
    ap.add_argument("--provider", default="auto", choices=["auto", "gemini", "openai"])
    ap.add_argument("--batch-size", type=int, default=50)
    ap.add_argument("--limit", type=int, default=0, help="Giới hạn số dòng (0 = tất cả).")
    ap.add_argument("--db-url", default=DEFAULT_DB_URL)
    args = ap.parse_args()

    provider, api_key, model = pick_provider(args.provider)
    model_tag = f"{provider}:{model}:768"
    embed_fn = embed_gemini if provider == "gemini" else embed_openai

    with psycopg.connect(args.db_url) as conn:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT count(*) FROM units WHERE embedding IS NULL OR embedding_model IS DISTINCT FROM %s",
                (model_tag,),
            )
            total = cur.fetchone()[0]
        print(f"Đang nhúng {total} đơn vị bằng {model_tag}...", flush=True)
        processed = 0
        while True:
            batch_lim = args.batch_size
            if args.limit and processed + batch_lim > args.limit:
                batch_lim = args.limit - processed
            if batch_lim <= 0:
                break
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id, search_text FROM units
                    WHERE embedding IS NULL OR embedding_model IS DISTINCT FROM %s
                    ORDER BY document_id, ordinal
                    LIMIT %s
                    """,
                    (model_tag, batch_lim),
                )
                rows = cur.fetchall()
            if not rows:
                break
            ids = [r[0] for r in rows]
            texts = [r[1] for r in rows]
            vecs = embed_fn(texts, api_key, model)
            with conn.cursor() as cur:
                cur.executemany(
                    "UPDATE units SET embedding = %s::vector, embedding_model = %s WHERE id = %s",
                    [("[" + ",".join(f"{x:.6f}" for x in v) + "]", model_tag, uid) for uid, v in zip(ids, vecs)],
                )
            conn.commit()
            processed += len(rows)
            print(f"  Đã nhúng {processed}/{total}", flush=True)
            time.sleep(0.2)

    print("Hoàn tất tạo embedding.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
