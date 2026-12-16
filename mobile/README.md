# Tra Pháp Luật Online (Ứng dụng di động Flutter)

Ứng dụng di động **Tra Pháp Luật Online** viết bằng Flutter (Material 3) hỗ trợ hỏi đáp, tra cứu theo lĩnh vực và tìm kiếm văn bản quy phạm pháp luật Việt Nam với cơ chế **đối chiếu nguyên văn chống bịa đặt**.

## Tính năng chính

- **Hỏi đáp pháp luật**: Đặt câu hỏi tiếng Việt tự nhiên, lọc theo 10 lĩnh vực pháp luật, gợi ý câu hỏi mẫu theo từng lĩnh vực và lưu lịch sử hội thoại trên thiết bị.
  - Phần tóm tắt của AI luôn gắn nhãn *"Giải thích của AI – hãy đối chiếu nguyên văn bên dưới"*.
  - Ký hiệu `[n]` trong câu trả lời có thể chạm để cuộn và làm nổi bật đúng thẻ trích dẫn nguyên văn tương ứng.
  - Chỉ hiển thị trích dẫn đã qua kiểm định nguyên văn (`verified == true`) kèm nhãn xanh **✓ Đã đối chiếu nguyên văn**; ẩn hoàn toàn trích dẫn chưa kiểm chứng.
  - Khi không tìm thấy căn cứ pháp lý (`status == "no_basis"`), ứng dụng hiển thị cảnh báo từ chối rõ ràng và không suy đoán.
- **Tra cứu văn bản**: Duyệt 10 lĩnh vực phổ biến -> danh sách văn bản -> thông tin hiệu lực + cây mục lục phân cấp (`Phần / Chương / Mục / Tiểu mục / Điều`) -> toàn văn điều luật có cấu trúc Khoản/Điểm và điều hướng `Điều trước / Điều tiếp theo`.
- **Tìm kiếm điều luật**: Tìm kiếm toàn văn kết hợp bộ lọc lĩnh vực và mở thẳng toàn văn Điều luật.
- **Cài đặt & Giới thiệu**: Cấu hình địa chỉ Backend API, kiểm tra sức khỏe kết nối (`GET /api/health`), chuyển giao diện Sáng / Tối / Hệ thống, xóa lịch sử trò chuyện và xem thông tin nguồn văn bản chính thức (`vanban.chinhphu.vn`, `congbao.chinhphu.vn`) cùng miễn trừ trách nhiệm pháp lý.

## Yêu cầu môi trường

- Flutter SDK (khuyến nghị ổn định mới nhất, dự án dùng Dart `^3.14.0` và `material_ui`).
- Backend `tra-cuu-phap-luat` đang chạy (mặc định cổng `8000`).
- **Android**: Android SDK + Android Emulator hoặc thiết bị Android bật USB Debugging.
- **iOS**: Bắt buộc dùng máy **macOS có cài Xcode** và CocoaPods để biên dịch/chạy trên iOS Simulator hoặc iPhone thật (không thể build IPA/iOS trên Linux hay Windows).

## Cài đặt thư viện

```bash
cd mobile
flutter pub get
```

## Cấu hình địa chỉ Backend (`API_BASE_URL`)

Ứng dụng tự chọn địa chỉ Backend mặc định theo thứ tự ưu tiên:

1. Giá trị truyền qua `--dart-define=API_BASE_URL=...` khi chạy/build (nếu không rỗng).
2. Cấu hình người dùng đã lưu trong màn hình **Cài đặt** của ứng dụng.
3. Mặc định theo nền tảng:
   - **Android Emulator**: `http://10.0.2.2:8000` (trỏ tới `localhost:8000` của máy host).
   - **iOS Simulator / macOS / Linux / Web**: `http://localhost:8000`.

Ví dụ truyền URL backend từ dòng lệnh:

```bash
# Chạy trên điện thoại thật cùng mạng Wi-Fi (thay bằng IP LAN của máy chạy backend)
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:8000

# Hoặc trỏ tới máy chủ production (HTTPS)
flutter run --dart-define=API_BASE_URL=https://api.example.vn
```

Bạn cũng có thể thay đổi trực tiếp địa chỉ API ngay trong tab **Cài đặt** và nhấn **Kiểm tra kết nối** để xác nhận số lượng văn bản, điều luật và nhà cung cấp LLM đang hoạt động.

## Chạy và biên dịch ứng dụng

### Android

```bash
# Chạy debug trên Android Emulator hoặc thiết bị đã kết nối
flutter run -d android

# Biên dịch file APK bản phát hành (truyền kèm API_BASE_URL nếu cần)
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.vn
```

### iOS (chỉ thực hiện trên macOS + Xcode)

```bash
# Cài đặt CocoaPods lần đầu
cd ios && pod install && cd ..

# Chạy trên iOS Simulator
flutter run -d ios

# Biên dịch bản phát hành iOS (cần tài khoản Apple Developer & cấu hình Signing trong Xcode)
flutter build ios --release --dart-define=API_BASE_URL=https://api.example.vn
```

## Kiểm tra tĩnh & Chạy kiểm thử

```bash
flutter analyze
flutter test
```

## Cấu trúc thư mục chính

```text
lib/
├── main.dart                    # Khởi tạo ứng dụng, Material 3 Theme & MultiProvider
├── models/                      # Mô hình dữ liệu khớp docs/API.md
├── services/
│   └── api_client.dart          # HTTP client (timeout 30s chat, 15s tra cứu/tìm kiếm)
├── state/                       # SettingsProvider, DomainsProvider, ChatProvider
├── theme/
│   └── app_theme.dart           # Bảng màu Đỏ thẫm (#8B1E24) & Vàng đồng (#B8860B)
├── utils/
│   └── url_helper.dart          # Mở văn bản gốc & định dạng ngày tiếng Việt
├── widgets/
│   ├── answer_card.dart         # Thẻ câu trả lời AI, marker [n], no_basis, cảnh báo
│   ├── citation_card.dart       # Thẻ trích dẫn nguyên văn đã kiểm định
│   ├── domain_chips.dart        # Thanh chip lọc lĩnh vực
│   └── empty_error_views.dart   # Trạng thái tải / lỗi / trống
└── screens/
    ├── home_shell.dart          # Thanh điều hướng 4 tab
    ├── chat_screen.dart         # Hỏi đáp pháp luật
    ├── browse_screen.dart       # 10 lĩnh vực pháp luật
    ├── document_list_screen.dart
    ├── document_detail_screen.dart
    ├── article_screen.dart      # Toàn văn điều luật + Điều trước/tiếp theo
    ├── search_screen.dart       # Tìm kiếm điều luật
    ├── settings_screen.dart     # Cài đặt & kiểm tra kết nối
    └── about_screen.dart        # Giới thiệu & miễn trừ trách nhiệm
```
