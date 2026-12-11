# 03 – Quyết định của chủ sản phẩm (Huy) cho Q1–Q5 trong 01_BA_requirements.md §9

Huy trả lời qua Telegram ngày 2026-12-11 (~18:30). Các câu trả lời này thay cho baseline giả định trong 01_BA và 02_tech_lead_review.

| Câu hỏi | Quyết định |
|---|---|
| Q1. Chỉ 4:3, giao diện dọc, chưa filter/AI? | **Hỗ trợ cả màn hình ngang (landscape).** Giữ nhiều tỉ lệ khung (3:4/9:16/1:1 → 4:3/16:9/1:1 khi xoay ngang). |
| Q2. OS tối thiểu và bốn máy nghiệm thu | **OK**: chấp nhận đề xuất hiện tại (Android 24+, iOS 13+, ma trận 2 iPhone + 2 Android). |
| Q3. Camera trước lưu ảnh mirror hay không? | **Không lật gương**: ảnh lưu KHÔNG mirror (preview vẫn có thể mirror). Lưu ý iOS (AVFoundation) tự mirror ảnh camera trước nên cần lật ngang lại; Android CameraX trả ảnh không mirror. Cần kiểm tra bằng ảnh có chữ trên máy thật. |
| Q4. Có xuất ảnh kèm overlay không? | **Không cần**: chỉ lưu JPEG sạch. |
| Q5. Bộ template có đủ không? | **Thêm các bố cục phức tạp hơn**, ví dụ: tam giác vàng, dynamic symmetry, harmonic armature, lưới phi kết hợp xoắn ốc, quy tắc số lẻ (bộ ba), đường cong S, hội tụ/toả tâm, tiền–trung–hậu cảnh, khoảng trống âm. Hình học phải tính theo tỉ lệ khung thật (scale đồng nhất, không kéo méo). |

Huy yêu cầu: **"Cài luôn"**, tức là triển khai luôn các quyết định trên vào code.

## Bổ sung (Telegram, sau Q1–Q5)
- **iOS tối thiểu: iOS 15+** (thay cho iOS 13+). Cần cập nhật `IPHONEOS_DEPLOYMENT_TARGET` / `ios/Podfile` và tài liệu.
- Huy hỏi cách cài lên iPhone của mình: cài thẳng hay qua TestFlight. Máy dev hiện tại là Windows, chưa rõ Huy có máy Mac hay không.
- **Chốt phân phối iOS: CÁCH 2.** Không dùng Mac và không mua Apple Developer Program.
  - Build `.ipa` chưa ký trên CI macOS: GitHub Actions `macos-latest` (hoặc Codemagic), bằng `flutter build ios --release --no-codesign`. Sau đó đóng gói `Runner.app` thành `Payload/Runner.app` rồi nén thành `.ipa`; xuất ra dạng artifact.
  - Huy cài từ Windows bằng **Sideloadly** (hoặc AltStore), ký bằng Apple ID miễn phí qua cáp USB. Chứng chỉ hết hạn sau 7 ngày (phải ký lại), mỗi lúc tối đa 3 app.
  - Việc cho phiên code: thêm workflow CI (ví dụ `.github/workflows/ios-unsigned.yml`) và hướng dẫn cài bằng Sideloadly trong README. Lưu ý: dự án chưa là git repo, cần `git init` và push lên GitHub (Huy cung cấp repo).
  - Trên iPhone: bật Developer Mode, rồi vào Cài đặt › Cài đặt chung › Quản lý VPN & thiết bị để tin cậy Apple ID.
- **Repo GitHub:** https://github.com/luuhuy01/App-photo.git
  - Bot đã kiểm tra bằng `git ls-remote` không cần đăng nhập, nghĩa là repo đang **public**. Branch `main` đã có 1 commit (`baae64c`, có thể là README hoặc .gitignore lúc tạo repo).
  - Khi push: `git init` → `git remote add origin ...` → `git pull origin main --allow-unrelated-histories` (hoặc rebase), rồi mới push. **Không force-push** đè commit có sẵn.
  - Thư mục gốc repo nên là `13.APP_take_photo/` (gồm `docs/` và `composition_camera/`). Workflow CI phải `cd composition_camera` hoặc đặt `working-directory: composition_camera`.
  - Kiểm tra `.gitignore` trước khi push: bỏ `build/`, `.dart_tool/`, `android/local.properties`, `ios/Flutter/ephemeral/`, `.idea/`.

## Ghi chú cho phiên đang sửa code
- **Cập nhật (Huy chốt):** phiên đang sửa code trên máy là phiên DUY NHẤT triển khai. Bot Telegram chỉ chuyển tiếp câu trả lời, không sửa code. Bot đã gỡ file test lạc `test/photo_processor_test.dart`; `capture_aspect.dart` vẫn được giữ vì test hiện tại đang dùng.
- Phiên Telegram (Claude) đã bắt đầu triển khai, nhưng dừng lại khi phát hiện một phiên khác đang viết lại `lib/` cùng lúc, để tránh hai bên ghi đè nhau.
- Bản nháp của phiên Telegram (landscape, crop theo hướng ảnh, ánh xạ chạm-lấy-nét, test) được lưu tại
  `C:\Users\huylq\AppData\Local\hermes\cache\scratch\composition_camera_landscape_wip\`. Cùng nội dung đó hiện đang nằm trong `lib/features/camera/domain/capture_aspect.dart`, `lib/main.dart`, `lib/app.dart` và `test/*.dart`. Các file này **chưa khớp** với code mới của phiên kia (ví dụ `app.dart` gọi `templatesFor:`). Phiên đang sở hữu code cần hợp nhất hoặc ghi đè các file này.
