# Tra Pháp Luật Online (Android & iOS + Backend RAG kiểm chứng nguyên văn)

Ứng dụng tra cứu chi tiết từng **Phần, Chương, Mục, Tiểu mục, Điều, Khoản, Điểm** qua khung chat AI và duyệt mục lục. Toàn bộ dữ liệu văn bản được thu thập trực tiếp từ nguồn chính thống của Chính phủ (**Công báo điện tử nước CHXHCN Việt Nam** – `congbao.chinhphu.vn`).

## Cơ chế chống bịa đặt & giữ đúng câu chữ pháp luật
1. **Nguồn dữ liệu chính thống**: Tải trực tiếp tệp gốc Word (`.docx`/`.doc`) và PDF có lớp văn bản gốc từ `congbao.chinhphu.vn` kèm mã băm SHA-256; **từ chối PDF ảnh quét** (không OCR) để tránh sai lệch câu chữ.
2. **RAG bắt buộc có căn cứ**: AI (`Gemini` hoặc `OpenAI`; model đời cũ chạy `temperature=0.0`, model Gemini 3.x/GPT-5+ dùng thiết lập khuyến nghị của nhà cung cấp) chỉ được phép trả lời từ các Khoản/Điểm truy xuất ra từ PostgreSQL; nếu không đủ căn cứ, hệ thống bắt buộc trả trạng thái `no_basis` (từ chối đoán).
3. **Trích dẫn nguyên văn từ CSDL**: Backend **không bao giờ** hiển thị câu trích dẫn do AI tự gõ lại — trường `quote` luôn lấy nguyên văn byte-for-byte từ PostgreSQL kèm câu dẫn Khoản (mức phạt) và đường dẫn gốc tới Công báo.
4. **Kiểm toán số Điều & con số mức phạt**: Mô-đun `backend/app/verifier.py` đối chiếu mọi số `Điều X`, con số tiền phạt/thời hạn/điểm/tỷ lệ % (kể cả khoảng số kiểu "5 đến 6 triệu" và số viết bằng chữ như "năm triệu") trong phần giải thích của AI với nguyên văn trích dẫn. Nếu phát hiện số liệu không có trong văn bản gốc, backend yêu cầu AI viết lại hoặc tự động chuyển sang chế độ hiển thị nguyên văn an toàn.
5. **Cảnh báo sửa đổi/hiệu lực**: Tự động cảnh báo và đính kèm điều khoản sửa đổi khi văn bản đã có nghị định/luật sửa đổi (ví dụ: Nghị định `168/2024/NĐ-CP` đã được sửa đổi bởi `238/2026/NĐ-CP`).

## Phạm vi 10 lĩnh vực (34 văn bản chính thống trong bản sao lưu `db_backup/`)
Một văn bản có thể thuộc nhiều lĩnh vực; dưới đây xếp theo lĩnh vực chính.
1. 🚗 **Luật giao thông**: Luật TTATGTĐB `36/2024/QH15`, NĐ `168/2024/NĐ-CP`, NĐ `238/2026/NĐ-CP` (sửa đổi NĐ 168), VBHN Luật Đường bộ `49/VBHN-VPQH`, VBHN Bộ luật Hàng hải `101/VBHN-VPQH`.
2. 🏠 **Luật đất đai, nhà ở**: VBHN Luật Đất đai `44/VBHN-VPQH`, VBHN Luật Nhà ở `132/VBHN-VPQH`, VBHN Luật Kinh doanh BĐS `06/VBHN-VPQH`.
3. ⚖️ **Luật hình sự**: VBHN Bộ luật Hình sự `135/VBHN-VPQH`, VBHN Bộ luật Tố tụng hình sự `104/VBHN-VPQH`.
4. 📑 **Luật dân sự**: Bộ luật Dân sự `91/2015/QH13`, VBHN Bộ luật Tố tụng dân sự `21/VBHN-VPQH`.
5. 💼 **Luật lao động**: VBHN Bộ luật Lao động `125/VBHN-VPQH`, VBHN Luật BHXH `58/VBHN-VPQH`.
6. 👨‍👩‍👧 **Luật hôn nhân và gia đình**: VBHN Luật HNGĐ `121/VBHN-VPQH`, Luật Dân số `113/2025/QH15`.
7. 💰 **Thuế và kinh doanh**: Luật Quản lý thuế `108/2025/QH15`, Luật Thuế TNCN `109/2025/QH15` (sửa đổi bởi `09/2026/QH16`), Luật sửa đổi các luật thuế `09/2026/QH16`, VBHN Luật Thuế GTGT `114/VBHN-VPQH`, VBHN Luật Thuế TNDN `113/VBHN-VPQH`, VBHN NĐ xử phạt thuế & hóa đơn `03/VBHN-BTC`, Luật Thương mại điện tử `122/2025/QH15`.
8. 🏢 **Luật doanh nghiệp**: VBHN Luật Doanh nghiệp `67/VBHN-VPQH`, Luật Đầu tư `143/2025/QH15`.
9. 📋 **Xử phạt vi phạm hành chính**: VBHN Luật XLVPHC `63/VBHN-VPQH`, NĐ `282/2025/NĐ-CP` (an ninh trật tự, phòng chống bạo lực gia đình).
10. 🔐 **An ninh mạng và lừa đảo trực tuyến**: Luật An ninh mạng `116/2025/QH15`, Luật Bảo vệ dữ liệu cá nhân `91/2025/QH15`, Luật Trí tuệ nhân tạo `134/2025/QH15`, Luật Chuyển đổi số `148/2025/QH15`, VBHN Luật Giao dịch điện tử `36/VBHN-VPQH`, NĐ `15/2020/NĐ-CP` (sửa đổi bởi `14/2022/NĐ-CP`), NĐ `14/2022/NĐ-CP` (+ Bộ luật Hình sự).

> Trạng thái hiệu lực (`amended_by`, `replaced_by`, `effect_note`) do người quản trị nhập khi nạp dữ liệu. Hãy rà lại định kỳ trên Công báo vì văn bản mới sửa đổi/thay thế có thể đã ban hành sau lần nạp gần nhất.

## App điện thoại chạy offline (Android & iPhone)
Thư mục `app/` đóng gói giao diện web thành app thật bằng Capacitor, kèm sẵn dữ liệu 34 văn bản, không cần máy chủ.
GitHub Actions (`.github/workflows/build-app.yml`) tự build file `.apk` (Android) và `.ipa` (iPhone).
Xem hướng dẫn tại `app/README.md`.

### Cài lên iPhone
- **Cách dễ nhất (web app, không hết hạn):** mở **https://huongdaovp01-hub.github.io/tra-phap-luat-online/** bằng **Safari**, bấm **Chia sẻ → Thêm vào MH chính**. Lần mở đầu cần mạng để lưu dữ liệu (~33 MB). Sau đó app tra cứu được cả khi không có mạng. Workflow `.github/workflows/web-app.yml` tự cập nhật bản web mỗi khi `app/www` thay đổi.
- **File `.ipa`:** bản build là file **chưa ký**, nên 3uTools ghi "Jailbreak" và báo lỗi *Package verification failed*. Phải ký bằng Apple ID khi cài, ví dụ bằng **Sideloadly** trên Windows (xem `app/README.md`). Nếu dùng Apple ID miễn phí, app hết hạn sau 7 ngày và phải cài lại.

## Cấu trúc thư mục
- `pipeline/` – Bộ tải văn bản từ Công báo (`congbao.py`), đọc `.docx`/`.doc`/PDF gốc (`convert.py`), tách Phần/Chương/Mục/Điều/Khoản/Điểm (`parser.py`), nạp CSDL (`ingest.py`), tạo embedding 768 chiều (`embed.py`).
- `backend/` – API FastAPI (`app/main.py`), tìm kiếm lai FTS + pgvector (`app/retrieval.py`), khách gọi Gemini & OpenAI (`app/llm.py`), bộ kiểm chứng trích dẫn (`app/verifier.py`), bảo mật & giới hạn tần suất (`app/security.py`), schema SQL (`db/schema.sql`) và bộ kiểm thử (`tests/`).
- `db_backup/` – Bản sao lưu CSDL đã nạp sẵn 34 văn bản (khôi phục nhanh, không cần tải lại từ Công báo).
- `mobile/` – Ứng dụng điện thoại Flutter chạy cả **Android** và **iOS** (Hỏi đáp AI, Tra cứu mục lục theo Chương/Mục/Điều, Tìm kiếm nhanh, Cài đặt & Miễn trừ trách nhiệm).
- `docs/API.md` – Hợp đồng REST API giữa Backend và App.

## Hướng dẫn chạy nhanh

### Cách nhanh nhất trên Windows (chỉ cần Docker Desktop)
1. Cài và mở **Docker Desktop**, đợi đến khi báo *Engine running*.
2. Nhấp đúp **`xem-truoc.bat`** ở thư mục gốc dự án. Lần đầu sẽ tự tải image, nạp 34 văn bản từ `db_backup/` và mở API tại **http://localhost:8000** (giao diện web xem trước ở chính địa chỉ này).
3. Sửa code trong `backend\app` (API tự khởi động lại) hoặc `backend\web` (chỉ cần tải lại trang).
4. Dừng: nhấp đúp **`dung-xem-truoc.bat`**.

Các bước thủ công bên dưới dành cho macOS/Linux hoặc khi muốn chạy backend bằng Python trực tiếp.

### 1. Cấu hình môi trường
```bash
cp .env.example .env
# Điền GEMINI_API_KEY (https://aistudio.google.com/apikey)
# và/hoặc OPENAI_API_KEY (https://platform.openai.com/api-keys) vào tệp .env
```

### 2. Khởi chạy PostgreSQL (pgvector) & nạp dữ liệu luật
Dùng Docker cục bộ (hoặc đổi `DATABASE_URL` trong `.env` sang chuỗi kết nối **Supabase** và chạy `backend/db/schema.sql` trong Supabase SQL Editor):
```bash
docker compose up -d db
python3 -m venv .venv && source .venv/bin/activate
pip install -r backend/requirements.txt -r pipeline/requirements.txt
```
Sau đó chọn **một** trong hai cách nạp dữ liệu:
```bash
# Cách A – khôi phục nhanh từ bản sao lưu có sẵn (34 văn bản)
gunzip -c db_backup/phapluat_34_laws.sql.gz | docker compose exec -T db psql -U phapluat -d phapluat

# Cách B – tải lại từ Công báo và nạp từ đầu (cần LibreOffice để đọc tệp .doc, xem pipeline/requirements.txt)
python pipeline/ingest.py
```

*(Khuyến nghị sau khi đã điền `GEMINI_API_KEY` hoặc `OPENAI_API_KEY`)* — tạo vector embedding 768 chiều để bật tìm kiếm ngữ nghĩa lai:
```bash
python pipeline/embed.py --provider auto
```

### 3. Chạy Backend API
```bash
cd backend
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```
Kiểm tra nhanh: `curl http://localhost:8000/api/health`

Chạy bộ kiểm thử tự động (cần CSDL đã nạp dữ liệu):
```bash
cd backend && pip install pytest && pytest -v tests/
```

## Bảo mật khi đưa lên máy chủ thật
- **Khóa API chỉ nằm ở backend** (`.env`), không bao giờ đặt trong app điện thoại. Khóa Gemini được gửi qua header `x-goog-api-key`, không nằm trong URL; mọi thông báo lỗi đều được che khóa trước khi ghi log.
- **Câu hỏi của người dùng là dữ liệu cá nhân**: `GET /api/stats` chỉ trả danh sách câu hỏi gần đây khi có header `X-Admin-Token` khớp `ADMIN_TOKEN`. `GET /api/qa-logs/{answer_id}` chỉ mở được bằng mã câu trả lời 128-bit mà người hỏi nhận được.
- **Giới hạn tần suất**: mặc định 10 lượt hỏi AI và 60 lượt tìm kiếm mỗi phút cho mỗi IP (`RATE_LIMIT_*`). Bộ đếm nằm trong bộ nhớ của một tiến trình; khi chạy nhiều worker/máy chủ, hãy giới hạn thêm ở reverse proxy.
- **HTTPS bắt buộc**: bản Android release không cho phép HTTP thường. Đặt nginx/Caddy (HTTPS) trước cổng 8000 và đặt `TRUST_PROXY_HEADERS=true`.
- **CSDL**: docker-compose chỉ mở cổng 5432/8000 cho `127.0.0.1`. Đổi `POSTGRES_PASSWORD` trong `.env`.
- **Model AI**: các model bị nhà cung cấp ngừng hỗ trợ theo lịch. Khi model chết, backend tự chuyển sang chế độ hiển thị nguyên văn và ghi `llm_call_failed` vào nhật ký — hãy theo dõi nhật ký này và kiểm tra trang deprecations của Google/OpenAI trước mỗi lần phát hành.

### 4. Chạy ứng dụng điện thoại (Flutter – Android & iOS)
Xem hướng dẫn chi tiết tại `mobile/README.md`:
```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # Android emulator
# Trên máy thật: thay bằng IP mạng LAN hoặc tên miền HTTPS của server backend
```
> Lưu ý:
> - Để build file `.ipa` / phát hành lên App Store cho iOS, cần biên dịch trên máy macOS đã cài Xcode.
> - Để phát hành Android, tạo khóa ký và tệp `mobile/android/key.properties` (xem chú thích đầu `mobile/android/app/build.gradle.kts`). Thiếu tệp này, bản release sẽ ký bằng khóa debug và Google Play sẽ từ chối.
> - Bản release chỉ gọi được backend qua **HTTPS**; HTTP thường chỉ dùng được ở bản debug.

## Miễn trừ trách nhiệm
Ứng dụng là công cụ hỗ trợ tra cứu văn bản quy phạm pháp luật công khai, **không thay thế tư vấn pháp lý chính thức** của luật sư hoặc cơ quan nhà nước có thẩm quyền. Luôn đối chiếu nguyên văn trích dẫn và đường dẫn Công báo Chính phủ kèm theo mỗi kết quả.
