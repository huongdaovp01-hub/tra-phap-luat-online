# App Tra Pháp Luật (Android & iPhone) — chạy offline

App đóng gói nguyên giao diện Lam ngọc (`backend/web`) bằng **Capacitor 8**, kèm sẵn dữ liệu 34 văn bản
(4.804 Điều, 27.936 Khoản/Điểm). Không cần máy chủ, không cần mạng. Câu trả lời là **trích nguyên văn**
các quy định liên quan nhất (chưa có AI tóm tắt — phần đó cần máy chủ backend).

## Lấy file cài đặt (không cần cài gì trên máy)
1. Đưa toàn bộ thư mục dự án lên một kho GitHub của bạn.
2. Vào kho > tab **Actions** > **Build app Tra Pháp Luật** > **Run workflow**.
3. Chờ khoảng 10–20 phút, mở lượt chạy, tải ở mục **Artifacts**:
   - `tra-phap-luat-android` → file `.apk`.
   - `tra-phap-luat-ios` → file `.ipa` chưa ký.

## Cài lên điện thoại
- **Android:** chép file `.apk` vào máy (Zalo, USB, Google Drive) và mở nó. Lần đầu, máy sẽ hỏi cho phép
  "Cài ứng dụng không rõ nguồn gốc" cho ứng dụng bạn dùng để mở file — chọn Cho phép.
- **iPhone:** Apple không cho cài file `.ipa` trực tiếp. Dùng **Sideloadly** (Windows/Mac, miễn phí) hoặc
  **AltStore**: cắm iPhone vào máy tính, kéo file `.ipa` vào Sideloadly, đăng nhập Apple ID của bạn.
  Với Apple ID miễn phí, app hết hạn sau **7 ngày** và cần cài lại; với tài khoản Apple Developer
  (99 USD/năm) app dùng được 1 năm và có thể đưa lên TestFlight/App Store.

## Cập nhật nội dung app
Giao diện hoặc dữ liệu thay đổi thì dựng lại `app/www` (cần CSDL đã nạp, ví dụ từ `db_backup/`):

```bash
pip install -r backend/requirements.txt
DATABASE_URL=postgresql://phapluat:phapluat@localhost:5432/phapluat \
    python tools/offline_app/build_www.py app
```

Đẩy lên nhánh `main` là GitHub tự build lại.

## Ghi chú kỹ thuật
- Mã app: `vn.traphapluat.app`. Biểu tượng và màn hình chờ sinh từ `app/assets/` bằng `@capacitor/assets`.
- Thư mục `android/` và `ios/` do `npx cap add` tạo ra trong lúc build, không lưu vào git.
- File `.apk` được ký bằng khóa debug: cài và dùng bình thường, nhưng **không đưa lên Google Play được**.
  Muốn phát hành lên Play Store cần tạo khóa ký riêng (keystore) và build `assembleRelease`/`bundleRelease`.
