# 📷 APP_take_photo – Composition Camera

App chụp ảnh iOS/Android có **khung bố cục overlay** lên camera (1/3, tỉ lệ vàng, xoắn ốc, tam giác, chân dung, đường dẫn…), sẵn kiến trúc để gắn **AI gợi ý bố cục**.

- Ngôn ngữ / framework: **Flutter (Dart)**: 1 codebase cho cả iOS và Android
- Code app: [`composition_camera/`](composition_camera/)
- Tài liệu: [`00_architecture`](docs/00_architecture.md) · [`01_BA_requirements`](docs/01_BA_requirements.md) · [`02_tech_lead_review`](docs/02_tech_lead_review.md) · [`03_owner_decisions`](docs/03_owner_decisions.md) · [`04_fix_report`](docs/04_fix_report.md)

## Tính năng MVP
- Chụp **dọc và ngang**; crop đúng tỉ lệ **3:4 / 9:16 / 1:1** (4:3 / 16:9 khi xoay ngang); ảnh lưu khớp đúng khung đang thấy
- **22 template bố cục**: 1/3, phi, xoắn ốc vàng, phi + xoắn, tam giác vàng, dynamic symmetry, harmonic armature, tam giác, đường chéo, đường dẫn, đường cong S, hội tụ, tiền-trung-hậu, bộ ba, khoảng trống, khung trong khung, đối xứng, chân dung, travel, món ăn (giống ảnh mẫu)… Tất cả tính theo tỉ lệ khung thật, không bị kéo méo
- Bật/tắt khung mà không mất lựa chọn; lật ngang/dọc; chỉnh độ đậm; app nhớ lựa chọn khi mở lại
- Yêu thích (♥) bố cục, bố cục yêu thích được đưa lên đầu danh sách
- Ảnh camera trước mặc định **không lật gương** (có công tắc để đổi)
- Nếu lưu ảnh lỗi: ảnh được giữ lại, có nút Thử lại / Bỏ ảnh, và vẫn còn sau khi mở lại app
- Zoom nhanh (.5/1/2/3 tuỳ thiết bị) + pinch zoom; chạm để lấy nét/đo sáng; flash off/auto/on/torch; đổi camera trước/sau
- 💡 **Gợi ý bố cục**: bản MVP dùng luật đơn giản và hiện nút "Áp dụng"; giao diện `CompositionAdvisor` để thay bằng ML Kit/TFLite ở Phase 2
- Lưu ảnh vào Thư viện ảnh (iOS chỉ xin quyền thêm ảnh)

Hỗ trợ: **Android 7.0+ (API 24)** và **iOS 15+**.

## Tải bản build (GitHub Actions)
Mỗi lần push lên `main`, workflow [`ios-unsigned.yml`](.github/workflows/ios-unsigned.yml) tự build. Muốn build thủ công: vào **Actions › Build iOS (unsigned) + Android APK › Run workflow**.

1. Mở https://github.com/luuhuy01/App-photo/actions và chọn lần chạy mới nhất có dấu ✅.
2. Kéo xuống mục **Artifacts** để tải về (phải đăng nhập GitHub):
   - `composition_camera-unsigned-ipa`: file `.ipa` cho iPhone, **chưa ký**.
   - `composition_camera-apk`: `app-release.apk` (bản universal, khoảng 53 MB) và `app-debug.apk` cho Android.
   - `composition_camera-apk-arm64`: `app-arm64-v8a-release.apk`, bản nhẹ, chạy được trên hầu hết điện thoại Android từ 2017 trở lại đây.
3. Giải nén file `.zip` vừa tải để lấy `.ipa` hoặc `.apk`.

### Cài lên Android
Chép `app-release.apk` vào điện thoại, mở file và cho phép **Cài ứng dụng không rõ nguồn gốc**. Bản này ký bằng debug key, chỉ để dùng cá nhân.

### Cài lên iPhone bằng Sideloadly (Windows, Apple ID miễn phí)
1. Cài **iTunes** và **iCloud** bản tải từ apple.com (không dùng bản Microsoft Store), rồi cài **Sideloadly** (https://sideloadly.io).
2. Cắm iPhone bằng cáp USB, mở khoá máy và chọn **Tin cậy máy tính này**.
3. Mở Sideloadly, kéo file `composition_camera-unsigned.ipa` vào, nhập **Apple ID** (nên dùng Apple ID phụ), rồi bấm **Start**. Sideloadly sẽ ký app bằng chứng chỉ miễn phí của Apple ID đó.
4. Trên iPhone (iOS 16 trở lên), bật **Cài đặt › Quyền riêng tư & Bảo mật › Chế độ nhà phát triển (Developer Mode)**. Máy sẽ khởi động lại; sau đó chọn **Bật**.
5. Vào **Cài đặt › Cài đặt chung › Quản lý VPN & thiết bị**, chọn Apple ID của anh rồi bấm **Tin cậy**.
6. Mở app **Composition Camera** và cho phép quyền Camera / Ảnh.

> ⚠️ Ký bằng Apple ID miễn phí thì **app chỉ chạy được 7 ngày**. Sau đó phải mở Sideloadly và cài lại cùng file `.ipa` (ảnh đã lưu trong Thư viện ảnh không mất). Mỗi Apple ID chỉ có tối đa 3 app sideload cùng lúc.

## Chạy và test trên máy dev
Yêu cầu: Flutter SDK 3.50.3 (đã cài tại `D:\1.project\1.install\flutter`). Muốn chạy trực tiếp trên Android thì cần thêm Android Studio + Android SDK.

```bash
cd composition_camera
flutter pub get
flutter analyze                 # No issues found
flutter test                    # 88 test (lifecycle camera giả lập, pixel EXIF/mirror, hình học 5 tỉ lệ, layout dọc/ngang, ảnh chờ lưu)
flutter test --exclude-tags golden   # như trên CI (golden chỉ so sánh trên Windows)
flutter run                     # cắm điện thoại Android (bật USB debugging)
```

> Camera không chạy trên emulator một cách đầy đủ. Nên thử trên máy thật.

## Thêm template mới
Thêm một `CompositionTemplate` vào `lib/features/composition/data/template_catalog.dart`. Toạ độ chuẩn hoá trong khoảng 0..1 (gốc ở góc trên-trái khung). Có 3 vai trò nét: `grid` (nét liền mảnh), `guide` (nét đứt), `subject` (khung đặt chủ thể).
