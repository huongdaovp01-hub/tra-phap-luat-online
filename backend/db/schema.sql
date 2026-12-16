-- Schema CSDL tra cứu pháp luật (tương thích Supabase / Postgres 15+ có pgvector)
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS unaccent;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Hàm unaccent IMMUTABLE để dùng trong cột generated / index
CREATE OR REPLACE FUNCTION vn_unaccent(text) RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE STRICT AS
$$ SELECT lower(public.unaccent('public.unaccent'::regdictionary, replace(replace($1, 'Đ', 'D'), 'đ', 'd'))) $$;

-- Văn bản pháp luật (mỗi văn bản = 1 file gốc từ nguồn chính phủ)
CREATE TABLE IF NOT EXISTS documents (
    id            text PRIMARY KEY,            -- ví dụ: nd-168-2024-nd-cp
    number        text NOT NULL,               -- 168/2024/NĐ-CP
    title         text NOT NULL,               -- trích yếu
    doc_type      text,                        -- Luật, Bộ luật, Nghị định, Thông tư, Văn bản hợp nhất...
    issuer        text,
    issued_date   date,
    effective_date date,
    domains       text[] NOT NULL DEFAULT '{}',
    source_name   text NOT NULL,               -- 'congbao.chinhphu.vn' | 'vanban.chinhphu.vn'
    source_url    text NOT NULL,               -- trang chi tiết chính thức
    file_url      text,                        -- file gốc đã tải (docx/pdf)
    file_sha256   text,                        -- băm file gốc để kiểm chứng
    effect_note   text,                        -- ghi chú hiệu lực do người quản trị xác nhận
    amended_by    text[] NOT NULL DEFAULT '{}',-- số hiệu văn bản sửa đổi, bổ sung
    replaced_by   text,                        -- nếu đã bị thay thế
    is_active     boolean NOT NULL DEFAULT true,
    fetched_at    timestamptz NOT NULL DEFAULT now(),
    full_text     text NOT NULL                -- toàn văn đã trích xuất (dùng đối chiếu)
);

-- Cấu trúc: Phần / Chương / Mục / Tiểu mục
CREATE TABLE IF NOT EXISTS sections (
    id          text PRIMARY KEY,
    document_id text NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    parent_id   text REFERENCES sections(id) ON DELETE CASCADE,
    kind        text NOT NULL,                 -- phan|chuong|muc|tieu_muc
    label       text NOT NULL,                 -- 'Chương II'
    title       text,
    ordinal     int NOT NULL
);

-- Điều
CREATE TABLE IF NOT EXISTS articles (
    id          text PRIMARY KEY,              -- <document_id>-d<number>
    document_id text NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    section_id  text REFERENCES sections(id) ON DELETE SET NULL,
    ordinal     int NOT NULL,
    number      text NOT NULL,                 -- '7', '7a'
    title       text,
    path        text[] NOT NULL DEFAULT '{}',  -- ['Chương II. ...', 'Mục 1. ...']
    content     text NOT NULL,                 -- nguyên văn toàn bộ Điều
    clauses     jsonb NOT NULL DEFAULT '[]'
);
CREATE INDEX IF NOT EXISTS articles_doc_idx ON articles(document_id, ordinal);

-- Đơn vị tìm kiếm: Điều (nếu ngắn) / Khoản / Điểm. Văn bản luôn là nguyên văn.
CREATE TABLE IF NOT EXISTS units (
    id          text PRIMARY KEY,              -- <article_id>-k<khoan>-<diem>
    article_id  text NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
    document_id text NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
    ordinal     int NOT NULL,
    location    text NOT NULL,                 -- 'Điểm c Khoản 7 Điều 7'
    lead_text   text,                          -- câu dẫn của Khoản (nguyên văn) khi unit là Điểm
    text        text NOT NULL,                 -- nguyên văn của Khoản/Điểm
    search_text text NOT NULL,                 -- ngữ cảnh để tìm kiếm (tên văn bản + điều + câu dẫn + nội dung)
    tsv         tsvector GENERATED ALWAYS AS (
                    setweight(to_tsvector('simple', lower(search_text)), 'A') ||
                    setweight(to_tsvector('simple', vn_unaccent(search_text)), 'B')
                ) STORED,
    embedding   vector(768),
    embedding_model text
);
CREATE INDEX IF NOT EXISTS units_tsv_idx ON units USING gin(tsv);
CREATE INDEX IF NOT EXISTS units_article_idx ON units(article_id, ordinal);
CREATE INDEX IF NOT EXISTS units_trgm_idx ON units USING gin (vn_unaccent(search_text) gin_trgm_ops);
CREATE INDEX IF NOT EXISTS units_embedding_idx ON units USING hnsw (embedding vector_cosine_ops);

-- Nhật ký hỏi đáp để kiểm tra chất lượng
CREATE TABLE IF NOT EXISTS qa_logs (
    id          text PRIMARY KEY,
    created_at  timestamptz NOT NULL DEFAULT now(),
    question    text NOT NULL,
    domain      text,
    status      text NOT NULL,
    response    jsonb NOT NULL,
    retrieved_unit_ids text[] NOT NULL DEFAULT '{}',
    rejected    jsonb NOT NULL DEFAULT '[]'    -- các trích dẫn/khẳng định bị bộ kiểm tra loại bỏ
);
