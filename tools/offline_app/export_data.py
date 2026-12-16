"""Xuất dữ liệu từ CSDL (PostgreSQL) thành các tệp JSON tĩnh để app chạy offline.

Cách chạy: DATABASE_URL=... python tools/offline_app/export_data.py <thư-mục-www>
"""
import json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "backend"))
from app import db  # noqa: E402

OUT = Path(sys.argv[1]); (OUT / "data/art").mkdir(parents=True, exist_ok=True)

def dump(x):
    if hasattr(x, "model_dump"): return x.model_dump()
    if isinstance(x, list): return [dump(i) for i in x]
    return x

def iso(v): return v.isoformat() if hasattr(v, "isoformat") else v

with db.get_conn() as conn:
    stats = db.get_dashboard_stats(conn)
    stats["recent_qa"] = []
    dom_ids = [m["id"] for m in db.DOMAINS_META]
    docs_by_domain = {d: dump(db.list_documents(conn, domain=d)) for d in dom_ids}
    docs_all = dump(db.list_documents(conn))
    details = {d["id"]: dump(db.get_document_detail(conn, d["id"])) for d in docs_all}
    docmeta = {}
    for r in conn.execute("""select id, number, title, doc_type, issued_date, source_name, source_url, file_url,
                             file_sha256, effect_note, amended_by, replaced_by, is_active, fetched_at, domains
                             from documents""").fetchall():
        docmeta[r["id"]] = {k: iso(v) for k, v in r.items()}
    arts = {}
    for r in conn.execute("select id, document_id, number, title, path from articles order by document_id, ordinal").fetchall():
        arts[r["id"]] = [r["document_id"], r["number"], r["title"] or "", list(r["path"] or [])]
    leads, units = {}, []
    for r in conn.execute("select id, article_id, location, coalesce(lead_text,'') lt, text from units order by document_id, ordinal").fetchall():
        li = leads.setdefault(r["lt"], len(leads)) if r["lt"] else -1
        units.append([r["id"], r["article_id"], r["location"], li, r["text"]])
    per_doc = {}
    for aid in arts:
        per_doc.setdefault(arts[aid][0], {})[aid] = dump(db.get_article_detail(conn, aid))

def w(path, obj):
    (OUT / path).write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":"), default=str), encoding="utf-8")

w("data/meta.json", {"stats": stats, "domains_meta": db.DOMAINS_META, "docs_all": docs_all,
                     "docs_by_domain": docs_by_domain, "details": details, "docmeta": docmeta, "arts": arts})
w("data/units.json", {"leads": list(leads), "u": units})
for did, a in per_doc.items():
    w(f"data/art/{did}.json", a)
print("docs", len(docs_all), "arts", len(arts), "units", len(units))

# ---- Từ điển & câu chữ cố định lấy thẳng từ backend để bản xem trước luôn khớp ----
from app import retrieval, schemas, llm  # noqa: E402
_dummy = retrieval.RetrievedUnit(unit_id="x", article_id="a", document_id="d", document_number="N", document_title="T",
    document_type=None, issued_date=None, article_number="1", article_title="", location="L", path=[], lead_text=None,
    text="t", source_url="", pdf_url=None, effect_note=None)
_lines = llm.build_extractive_answer([_dummy]).summary.split("\n")
meta = json.loads((OUT / "data/meta.json").read_text(encoding="utf-8"))
meta["lexicon"] = {"synonyms": retrieval.LEGAL_SYNONYMS, "stopwords": sorted(retrieval.VI_STOPWORDS),
                   "shortcuts": retrieval.DOC_SHORTCUTS}
meta["texts"] = {"disclaimer": schemas.DISCLAIMER_TEXT, "extractive_intro": _lines[0], "extractive_outro": _lines[-1],
                 "no_basis": "Không tìm thấy căn cứ pháp lý phù hợp trong cơ sở dữ liệu văn bản chính thống cho tình huống này."}
w("data/meta.json", meta)
print("lexicon", len(retrieval.LEGAL_SYNONYMS), _lines[0][:60])
