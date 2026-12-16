# App Tra Pháp Luật (Android & iPhone) — chạy offline

App đóng gói nguyên giao diện Lam ngọc (`backend/web`) bằng **Capacitor 8**, kèm sẵn dữ liệu 34 văn bản
(4.804 Điều, 27.936 Khoản/Điểm). Không cần máy chủ, không cần mạng. Câu trả lời là **trích nguyên văn**
các quy định liên quan nhất (chưa có AI tóm tắt — phần đó cần máy chủ backend).

## Lấy file cài đặt (không cần cài gì trên máy)
Mỗi lần có thay đổi trong `app/` được đẩy lên nhánh `main`, GitHub tự build và tạo một bản phát hành ở mục
**Releases** của kho (https://github.com/huongdaovp01-hub/tra-phap-luat-online/releases), có link tải trực tiếp:
- `TraPhapLuat-<số>.apk` → Android (có ngay sau khoảng 3 phút).
- `TraPhapLuat-<số>-unsigned.ipa` → iPhone (gắn thêm khi máy Mac của GitHub build xong; lúc GitHub đông có thể
  phải chờ lâu hơn).

Muốn build lại thủ công: tab **Actions** > **Build app Tra Pháp Luật** > **Run workflow**.

## Cài lên điện thoại
- **Android:** chép file `.apk` vào máy (Zalo, USB, Google Drive) và mở nó. Lần đầu, máy sẽ hỏi cho phép
  "Cài ứng dụng không rõ nguồn gốc" cho ứng dụng bạn dùng để mở file — chọn Cho phép.
- **iPhone, cách dễ nhất:** mở https://huongdaovp01-hub.github.io/tra-phap-luat-online/ bằng **Safari**, bấm
  **Chia sẻ → Thêm vào MH chính**. App web này không hết hạn và tra cứu được khi không có mạng.
- **iPhone, cài file `.ipa`:** file build ra là bản **chưa ký**. Nếu cài thẳng, 3uTools sẽ ghi "Jailbreak" và báo
  *Package verification failed*. Phải ký trong lúc cài. Trên Windows làm như sau:
  1. Cài **iTunes** và **iCloud** bản tải từ apple.com. Bản từ Microsoft Store không dùng được với Sideloadly.
     Sau đó cài **Sideloadly** (sideloadly.io).
  2. Cắm iPhone bằng cáp, mở khóa máy, bấm **Tin cậy máy tính này**.
  3. Mở Sideloadly, kéo file `.ipa` vào, nhập Apple ID, bấm **Start**. Mật khẩu chỉ gửi cho Apple.
     Nên dùng một Apple ID phụ.
  4. Trên iPhone, vào **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển**, bật lên rồi khởi động lại máy.
     Mục này có từ iOS 16.
  5. Vào **Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị**, chọn Apple ID của bạn, bấm **Tin cậy**.

  Với Apple ID miễn phí, app hết hạn sau **7 ngày**. Muốn gia hạn thì cài lại bằng Sideloadly. Với tài khoản
  Apple Developer (99 USD/năm), app dùng được 1 năm và có thể đưa lên TestFlight/App Store.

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
