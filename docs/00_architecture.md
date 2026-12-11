# 00 – Kiến trúc hệ thống (AI 1 – Architect & Coder: Claude)

## 1. Lựa chọn công nghệ

| Hạng mục | Lựa chọn | Lý do |
|---|---|---|
| Framework | **Flutter 3.x / Dart 3** | 1 codebase cho iOS + Android; render overlay bằng Skia/Impeller ở 60fps; plugin `camera` chính thức của Flutter team. |
| Camera | `camera` ^0.11 | Preview, chụp, zoom, flash, focus/exposure point, stream frame (dùng cho AI Phase 2). |
| Overlay | `CustomPainter` | Vẽ vector trực tiếp lên preview, không tạo widget thừa → nhẹ, mượt. |
| Lưu ảnh | `gal` | Lưu vào Photos/Gallery **không dùng album riêng**: iOS xin quyền add-only, Android 10+ dùng MediaStore không cần quyền. |
| Xử lý ảnh | `image` (chạy trong `Isolate`) | Xoay theo EXIF + crop đúng tỉ lệ khung 3:4 / 9:16 / 1:1 mà không block UI. |
| Lưu cấu hình | `shared_preferences` | `AppSettings` (JSON v1): yêu thích, template gần nhất, bật/tắt khung, lật, độ đậm, chính sách lật gương, ảnh chờ lưu. |
| Cài đặt hệ thống | `app_settings` | Nút "Mở Cài đặt" khi bị từ chối quyền camera. |
| UI | `material_ui` | Thay `package:flutter/material.dart` (bị đánh dấu deprecated từ Flutter 3.47). |
| AI (Phase 2) | Google ML Kit (Image Labeling / Object Detection) hoặc TFLite (`tflite_flutter`) | Chạy **on-device**, offline, ảnh không rời máy. |

Phương án đã cân nhắc và loại: React Native (camera phụ thuộc lib bên thứ 3 – vision-camera – mạnh nhưng setup native nặng hơn), native Swift + Kotlin (2 codebase, tốn gấp đôi công sức), Unity (quá nặng cho app camera).

## 2. Cấu trúc thư mục

```
13.APP_take_photo/
├── anh_example.jpg                 # ảnh tham khảo UI
├── README.md
├── docs/
│   ├── 00_architecture.md          # (file này) – Claude
│   ├── 01_BA_requirements.md       # BRD/SRS – ChatGPT (BA)
│   └── 02_tech_lead_review.md      # Review code – ChatGPT (Tech Lead)
└── composition_camera/             # Flutter app
    ├── pubspec.yaml
    ├── android/  ios/              # project native (flutter create)
    ├── lib/
    │   ├── main.dart / app.dart    # khởi tạo, khoá portrait, DI thủ công
    │   ├── core/app_theme.dart
    │   └── features/
    │       ├── composition/        # ★ lõi: dữ liệu bố cục + vẽ overlay
    │       │   ├── domain/overlay_shape.dart        # Line/Polyline/Rect/Ellipse/Spiral (toạ độ 0..1)
    │       │   ├── domain/composition_template.dart
    │       │   ├── data/template_catalog.dart       # 12 template dựng sẵn
    │       │   ├── data/favorites_repository.dart
    │       │   └── presentation/composition_painter.dart, template_strip.dart
    │       ├── camera/
    │       │   ├── domain/capture_aspect.dart       # 3:4, 9:16, 1:1 + thuật toán center-crop
    │       │   ├── data/camera_session.dart         # bọc plugin camera (lifecycle, zoom, flash, focus)
    │       │   ├── data/photo_processor.dart        # crop + lưu gallery
    │       │   └── presentation/camera_screen.dart, widgets/camera_controls.dart
    │       └── advisor/            # ★ điểm mở rộng AI
    │           ├── domain/composition_advisor.dart  # interface CompositionAdvisor, SceneLabeler
    │           └── data/rule_based_advisor.dart     # MVP: heuristic
    └── test/                       # unit + widget test
```

## 3. Nguyên tắc thiết kế chính

1. **Template = dữ liệu thuần**: mỗi bố cục là danh sách `OverlayShape` với toạ độ chuẩn hoá `0..1` trong khung chụp. Không phụ thuộc độ phân giải hay tỉ lệ → cùng 1 template hiển thị đúng ở 3:4, 9:16, 1:1, và **AI có thể sinh trực tiếp** template (ví dụ trả về box chủ thể) mà không cần đổi code vẽ.
2. **Vai trò thay vì style**: shape chỉ mang `ShapeRole` (`grid` – nét liền mảnh, `guide` – nét đứt, `subject` – khung đặt chủ thể). Painter quyết định màu/độ dày → đổi theme, thumbnail, độ đậm dễ dàng.
3. **WYSIWYG**: preview được center-crop theo tỉ lệ đã chọn (`FittedBox.cover`), ảnh chụp được crop bằng **cùng thuật toán** (`centerCropRect`), nên bố cục trên màn hình khớp với ảnh lưu. Hướng chụp được khoá theo hướng UI (dọc, ngang trái hoặc ngang phải).
5. **Hình học đẳng hướng**: `TemplateCatalog.forFrame(a)` tính trong không gian pixel a×1 rồi mới chuẩn hoá về 0..1. Spiral fit đồng nhất vào hộp vàng (dọc hoặc ngang). Đổi tỉ lệ hay xoay máy đều không làm méo hình.
6. **Vòng đời camera tuần tự**: mọi thao tác open/close đi qua một hàng đợi; pause/dispose làm các lần open đang chạy trở nên cũ (generation token).
4. **AI tách lớp**: UI chỉ biết `CompositionAdvisor.suggest(AdvisorContext) → CompositionSuggestion`. MVP dùng `RuleBasedAdvisor`; Phase 2 thay bằng `MlKitAdvisor` mà không sửa UI.

## 4. Luồng chính

```
App start → CameraSession.start() → chọn camera sau → init controller (veryHigh, no audio)
   ↓
CameraScreen: [Preview cropped] + [CustomPaint overlay] + [Zoom chips] + [♥]
   ↓ chọn template ở TemplateStrip / bấm ✨ (advisor) / lật khung
   ↓ bấm chụp
takePicture() → Isolate: bakeOrientation + centerCrop → Gal.putImage(album) → thumbnail
```

Lifecycle: `paused/hidden` → đóng controller (qua hàng đợi); `resumed` → mở lại, hoặc retry nếu đang lỗi quyền. Không đóng camera khi `inactive`, vì popup xin quyền iOS cũng làm app chuyển sang inactive.

## 5. Lộ trình tích hợp AI (Phase 2)

```
CameraController.startImageStream (throttle ~2-3 fps)
   → SceneLabeler (ML Kit Image Labeling)          → List<SceneLabel>
   → (tuỳ chọn) Object Detection → box chủ thể      → so với SubjectShape của template
   → CompositionAdvisor.suggest(...)               → template gợi ý + lý do
   → UI: badge "Gợi ý: Tam giác" + mũi tên "dịch máy sang trái" khi box lệch khỏi điểm 1/3
```

Phase 3: model TFLite riêng (huấn luyện trên tập ảnh đẹp đã gán nhãn bố cục) xuất trực tiếp `template_id` + toạ độ subject; có thể tải template từ server (JSON cùng schema với `OverlayShape`).

## 6. Quyền & cấu hình nền tảng

- **Android**: `CAMERA`; `WRITE_EXTERNAL_STORAGE` (maxSdk 28, chỉ cho Android 7–9); `minSdk 24`; dọc + ngang.
- **iOS**: `NSCameraUsageDescription`, `NSPhotoLibraryAddUsageDescription` (add-only), `NSMicrophoneUsageDescription` (plugin camera yêu cầu khai báo); **iOS tối thiểu 15.0**: Huy chốt (R04), khớp với mức tối thiểu của Flutter 3.50; dọc + ngang.
- **Camera trước**: ảnh lưu không lật gương (Q3). iOS trả ảnh dạng gương nên app lật lại; Android không cần lật.

## Build & phân phối (CI)
- Repo: https://github.com/luuhuy01/App-photo (gốc repo là `13.APP_take_photo/`). Workflow `.github/workflows/ios-unsigned.yml` chạy khi push lên `main` hoặc bấm tay, ghim Flutter 3.50.3:
  - Job `ios-unsigned` (macos-latest): pub get → analyze → test (bỏ tag `golden`) → `flutter build ios --release --no-codesign` → đóng gói `Payload/Runner.app` → artifact `composition_camera-unsigned.ipa`.
  - Job `android-apk` (ubuntu-latest, **JDK 21**, vì lint của AGP 9 cần Java 21): test → `app-debug.apk` + `app-release.apk`. Bản release ký bằng debug key, dùng để cài cá nhân, không đưa lên Play.
- **Phân phối iOS theo CÁCH 2** (không dùng Mac, không trả phí Apple Developer): Huy cài `.ipa` bằng Sideloadly trên Windows, ký bằng Apple ID miễn phí. Chứng chỉ có hạn 7 ngày, tối đa 3 app.
- Golden test (`test/golden_templates_test.dart`, tag `golden`) chỉ so sánh trên Windows, vì font và khử răng cưa khác nhau giữa các hệ điều hành.
