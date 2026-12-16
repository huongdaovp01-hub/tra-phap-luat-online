# API hợp đồng giữa App (Flutter) và Backend

Base URL mặc định (dev): `http://10.0.2.2:8000` (Android emulator) / `http://localhost:8000` (iOS simulator).
Mọi response là JSON UTF-8. Lỗi trả về `{"detail": "..."}` với HTTP 4xx/5xx.
`POST /api/chat` và `GET /api/search` có giới hạn tần suất theo IP: vượt giới hạn trả **HTTP 429** kèm header `Retry-After` (giây).

## Nguyên tắc chính xác (bắt buộc)
- Nội dung pháp luật (`quote`, `content`, `text`) **luôn lấy nguyên văn từ CSDL** đã thu thập từ nguồn chính phủ
  (vanban.chinhphu.vn / datafiles.chinhphu.vn). App hiển thị nguyên văn, không chỉnh sửa.
- `summary` là phần AI giải thích, luôn hiển thị kèm nhãn "Giải thích của AI – đối chiếu nguyên văn bên dưới".
- Trích dẫn có `verified=false` sẽ KHÔNG được backend trả về (đã bị loại). App vẫn nên kiểm tra và ẩn nếu có.
- `status = "no_basis"`: không tìm thấy căn cứ → app hiển thị thông báo, KHÔNG hiển thị câu trả lời đoán.

## GET /api/health
`{"status":"ok","documents":123,"articles":4567,"llm_provider":"gemini"}`

## GET /api/domains
```json
[{"id":"giao_thong","name":"Luật giao thông","icon":"🚗","document_count":3}]
```
Danh sách id: `giao_thong, dat_dai_nha_o, hinh_su, dan_su, lao_dong, hon_nhan_gia_dinh, thue_kinh_doanh, doanh_nghiep, xu_phat_hanh_chinh, an_ninh_mang`.

## POST /api/chat
Request:
```json
{"question":"Đi xe máy vượt đèn đỏ bị phạt bao nhiêu?","domain":"giao_thong","history":[{"role":"user","content":"..."},{"role":"assistant","content":"..."}]}
```
`domain` và `history` là tùy chọn.

Response:
```json
{
  "answer_id": "3f2c9a7d0b8e4c1a9d6e5f4a3b2c1d0e",
  "status": "answered",
  "summary": "Theo điểm c khoản 7 Điều 7 Nghị định ... người điều khiển xe mô tô ... bị phạt tiền từ ... [1]",
  "citations": [
    {
      "index": 1,
      "article_id": "nd-168-2024-d7",
      "document_id": "nd-168-2024",
      "document_number": "168/2024/NĐ-CP",
      "document_title": "Nghị định quy định xử phạt vi phạm hành chính về trật tự, an toàn giao thông ...",
      "document_type": "Nghị định",
      "issued_date": "2024-12-26",
      "location": "Điểm c Khoản 7 Điều 7",
      "path": ["Chương II. HÀNH VI VI PHẠM ...", "Mục 1. ...", "Điều 7. Xử phạt người điều khiển xe mô tô ..."],
      "quote": "c) Không chấp hành hiệu lệnh của đèn tín hiệu giao thông;",
      "verified": true,
      "source_url": "https://vanban.chinhphu.vn/?pageid=27160&docid=212345",
      "pdf_url": "https://datafiles.chinhphu.vn/cpp/files/vbpq/2024/12/168-nd.signed.pdf",
      "effect_note": "Còn hiệu lực theo danh mục ngày 2026-12-01"
    }
  ],
  "related_articles": [{"article_id":"...","document_number":"...","location":"Điều 6","title":"..."}],
  "warnings": ["Văn bản ... đã được sửa đổi bởi ..."],
  "disclaimer": "Thông tin chỉ mang tính tra cứu, không thay thế tư vấn pháp lý chính thức."
}
```
`status`: `answered` | `no_basis` | `error`. Trong `summary`, ký hiệu `[n]` tham chiếu tới `citations[index=n]`.

## GET /api/search?q=...&domain=...&limit=20
```json
[{"article_id":"...","document_id":"...","document_number":"...","document_title":"...","location":"Điều 7","article_title":"Điều 7. ...","snippet":"...","score":0.83}]
```

## GET /api/documents?domain=giao_thong
```json
[{"id":"nd-168-2024","number":"168/2024/NĐ-CP","title":"...","type":"Nghị định","issuer":"Chính phủ","issued_date":"2024-12-26","domains":["giao_thong"],"article_count":54,"source_url":"...","pdf_url":"...","effect_note":"..."}]
```

## GET /api/documents/{document_id}
Document + mục lục:
```json
{"id":"...","number":"...","title":"...", "...": "...",
 "toc":[{"type":"chuong","label":"Chương I","title":"QUY ĐỊNH CHUNG","children":[
    {"type":"muc","label":"Mục 1","title":"...","children":[
        {"type":"dieu","article_id":"nd-168-2024-d1","label":"Điều 1","title":"Phạm vi điều chỉnh"}]}]}]}
```
`type` ∈ `phan|chuong|muc|tieu_muc|dieu`. Có thể có `dieu` nằm trực tiếp dưới gốc.

## GET /api/articles/{article_id}
```json
{"id":"nd-168-2024-d7","document_id":"nd-168-2024","document_number":"168/2024/NĐ-CP","document_title":"...",
 "path":["Chương II. ...","Mục 1. ..."],"number":"7","title":"Xử phạt người điều khiển xe mô tô ...",
 "content":"Điều 7. Xử phạt ...\n1. Phạt tiền từ ...\na) ...",
 "clauses":[{"number":"1","text":"Phạt tiền từ ...","points":[{"letter":"a","text":"..."}]}],
 "source_url":"...","pdf_url":"...","effect_note":"...","prev_article_id":"...","next_article_id":"..."}
```

## GET /api/stats
Số liệu tổng quan cho màn hình Dashboard. Trường `recent_qa` (câu hỏi gần đây của người dùng) **chỉ có dữ liệu khi gửi header
`X-Admin-Token`** khớp biến môi trường `ADMIN_TOKEN`; người dùng thường luôn nhận `"recent_qa": []`.

## GET /api/qa-logs/{answer_id}
Hồ sơ kiểm chứng của một câu trả lời (các đơn vị điều luật đã truy xuất, mã băm SHA-256 tệp gốc, các mục bị bộ kiểm chứng loại).
`answer_id` là chuỗi hex 32 ký tự ngẫu nhiên do `POST /api/chat` trả về. Trường `rejected[].error` chỉ chứa loại lỗi
(ví dụ `HTTPStatusError (HTTP 404)`), không bao giờ chứa URL hay khóa API.
