# Nhật ký sửa lỗi – 16/12/2026

## 1. Lộ API key Gemini (nghiêm trọng)
- `backend/app/llm.py`, `pipeline/embed.py`: khóa Gemini gửi qua header `x-goog-api-key`, không còn nằm trong URL.
- `backend/app/main.py`: không lưu `str(exc)` (chứa nguyên URL) vào `qa_logs`; chỉ lưu loại lỗi, ví dụ `HTTPStatusError (HTTP 404)`.
- `backend/app/security.py` (mới): `redact_secrets()` che khóa API trong mọi bản ghi, áp dụng cả khi đọc các bản ghi cũ.
- `GET /api/stats`: `recent_qa` (câu hỏi của người khác) chỉ trả khi có header `X-Admin-Token` = `ADMIN_TOKEN`.
- `answer_id` dài 128 bit (32 ký tự hex), không đoán được.
- Đã xóa endpoint `/api/download/source` (trỏ tới `/home/antigravity/...`).
- `/api/health` không còn trả chi tiết lỗi CSDL cho client.

**Việc bạn cần tự làm:** nếu backend cũ đã từng chạy công khai với GEMINI_API_KEY, hãy **thu hồi và tạo khóa mới** tại
https://aistudio.google.com/apikey, rồi xóa các bản ghi cũ: `DELETE FROM qa_logs WHERE rejected::text LIKE '%key=%';`

## 2. Model AI mặc định
- `gemini-2.5-flash` → `gemini-3.8-flash` (kèm `thinkingLevel=low`, không gửi temperature theo khuyến nghị của Google cho Gemini 3).
- `gpt-4o-mini` (bị tắt 14/01/2027) → `gpt-6-luna` (gửi `reasoning_effort=low`, không gửi temperature).
- Tự thử lại với tham số tối giản nếu model báo không hỗ trợ `temperature` / `thinkingLevel`.
- Bỏ qua phần "thought" trong phản hồi Gemini; báo lỗi rõ khi model trả nội dung rỗng.
- Model embedding giữ nguyên (`gemini-embedding-001` còn hỗ trợ đến 14/05/2028) nên không phải nhúng lại dữ liệu.

## 3. Bộ kiểm chứng con số (`backend/app/verifier.py`)
Các câu sau trước đây lọt qua, nay đều bị bắt:
- Khoảng số dùng chung đơn vị: "phạt từ **5** đến 6 triệu" khi luật ghi 4–6 triệu.
- Phần trăm: "giảm **50%**" (regex cũ `%\b` không bao giờ khớp).
- Số viết bằng chữ: "phạt **năm** triệu đồng", "hai mươi lăm năm".
- Số trơ trọi lớn hơn 10 không có trong bằng chứng; ngày hiệu lực dạng dd/mm/yyyy.
Đã chạy trên toàn bộ 27.936 khoản/điểm trong CSDL: 0 lần báo nhầm với nguyên văn và với bản diễn đạt lại
(đổi "4.000.000 đồng" ↔ "4 triệu đồng", "02 năm" ↔ "2 năm").

## 4. Cấu hình & phát hành
- `docker-compose.yml`: CSDL và API chỉ mở cho `127.0.0.1` (đổi bằng `API_BIND`), healthcheck `pg_isready`,
  `api` chờ CSDL sẵn sàng, mật khẩu đọc từ `POSTGRES_PASSWORD`, `.env` không bắt buộc.
- `backend/Dockerfile`: chạy bằng user thường, có thư mục `web/`.
- Giới hạn tần suất theo IP cho `/api/chat` (10/phút) và `/api/search` (60/phút), trả HTTP 429.
- CORS tắt mặc định (app điện thoại không cần); bật bằng `CORS_ORIGINS`.
- `history` trong `/api/chat` được cắt bớt (20 lượt, 2.000 ký tự/lượt) thay vì nhận không giới hạn.
- Android: bản release ký bằng `android/key.properties`; `usesCleartextTraffic` chỉ còn ở bản debug/profile.
- Đã xóa các tệp Flutter tự sinh chứa đường dẫn máy build (`Generated.xcconfig`, `flutter_export_environment.sh`,
  `GeneratedPluginRegistrant.*`, `*.iml`) — `flutter pub get` sẽ tạo lại.
- `.gitignore`: thêm `.env.*`, khóa ký (`*.jks`, `key.properties`...), tệp build `*.apk/*.aab/*.ipa`.
- `pipeline/requirements.txt` (mới); README cập nhật đúng 34 văn bản và hướng dẫn khôi phục từ `db_backup/`.

## 5. Tra cứu theo số Điều (`backend/app/retrieval.py`)
Trước đây hỏi thẳng "Điều 174 BLHS" trả về Điều 7, Điều 1, Điều 6: kết quả khớp đúng số Điều bị các kết quả khớp
từ khóa chung ("bộ luật hình sự") lấn át. Nay:
- Kết quả khớp đúng số Điều được cộng điểm áp đảo nên luôn đứng đầu.
- Khoanh đúng văn bản theo viết tắt (BLHS, BLDS, BLLĐ...), tên đầy đủ ("Luật Hôn nhân và gia đình") hoặc số hiệu
  rút gọn ("Nghị định 168", "NĐ 168"); nếu không khớp văn bản nào thì vẫn tìm theo số Điều.
- Câu chỉ gọi đích danh ("Điều 81 Luật Hôn nhân và gia đình") hiện theo thứ tự Khoản 1, 2, 3...;
  câu có thêm nội dung hỏi ("Điều 174 BLHS lừa đảo bao nhiêu tiền thì bị đi tù") vẫn xếp theo mức liên quan.

## 6. Giao diện mới "Lam ngọc" (theo mẫu đã duyệt trên canvas thiết kế)
- Màu: xanh coban `#2340E8` chủ đạo, san hô `#FF6B4A` cho nút hành động, logo ô đỏ son `#D42A1F`,
  nền `#F5F6FB`, chữ màu mực `#0B1033`; có đủ chế độ Sáng và Tối.
- Thanh đầu là khoang trắng riêng: logo cán cân trong ô đỏ son, tên "Tra Pháp Luật" màu đen, dòng phụ
  "Nguyên Văn Từ Công Báo Chính Phủ". Màu vàng của dòng phụ làm sẫm thành `#8A6418` (bản mẫu `#E2C285` chỉ đạt
  độ tương phản 1,7:1 trên nền trắng, rất khó đọc; màu mới đạt khoảng 5:1).
- Tổng quan: dải xanh coban với tiêu đề "Hỏi luật như hỏi một người bạn hiểu luật.", ô hỏi bo tròn, nút gửi san hô.
- Thanh điều hướng nổi, bo tròn, màu mực; nút Hỏi luật tròn màu san hô.
- Web (`backend/web`): lớp giao diện mới ở cuối `styles.css`, thêm font Lexend (SIL OFL 1.1) chạy offline.
- Flutter (`mobile/`): `app_theme.dart` (bảng màu, theme thanh đầu, thẻ, ô nhập, thanh điều hướng), logo và khối hỏi
  nhanh ở `dashboard_screen.dart`, thanh điều hướng nổi ở `home_shell.dart`; test Flutter cập nhật theo chữ mới.
  Lưu ý: chưa biên dịch thử được (môi trường chỉnh sửa không có Flutter SDK). Hãy chạy `flutter analyze` và
  `flutter test` trên máy của bạn.

## 7. App điện thoại chạy offline (`app/`)
- Đóng gói giao diện Lam ngọc thành app Android/iPhone bằng Capacitor 8.7.1, dữ liệu 34 văn bản nằm sẵn trong app.
- Tìm kiếm và trả lời chạy ngay trên máy (bản chuyển thể từ `backend/app/retrieval.py`, kể cả bản sửa tra cứu theo số Điều).
- Theo chế độ Sáng/Tối của điện thoại; chừa chỗ cho tai thỏ và thanh vuốt.
- `tools/offline_app/`: công cụ dựng `app/www` từ CSDL; `.github/workflows/build-app.yml`: build `.apk` và `.ipa` trên GitHub.

## Kiểm thử
`cd backend && pytest -v tests/` → 47 bài (13 bài cũ + 34 bài mới), tất cả đều qua trên CSDL khôi phục từ `db_backup/`.
