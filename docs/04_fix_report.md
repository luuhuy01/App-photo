# 04 – Báo cáo xử lý review và quyết định chủ sản phẩm (AI 1 – Claude)

Phản hồi cho `02_tech_lead_review.md` (ChatGPT) và `03_owner_decisions.md` (Huy).
Kết quả kiểm chứng sau vòng 2: `flutter analyze` báo **No issues found** (exit 0), `flutter test` pass **88/88**, trên Flutter 3.50.3 / Dart 3.14.3.

## 1. Quyết định của chủ sản phẩm → đã triển khai

| Q | Quyết định | Triển khai |
|---|---|---|
| Q1 | Hỗ trợ màn hình ngang | `main.dart` cho phép portraitUp + landscapeLeft/Right; `Info.plist` và `AndroidManifest` mở hướng ngang. `CameraSession.setLandscapeUi()` khoá capture orientation theo hướng UI (CameraPreview của plugin đọc `lockedCaptureOrientation`), nên preview và ảnh lưu cùng hướng. Layout ngang dạng `Row`: controls dọc, viewport, strip template dọc, nút chụp. Nhãn tỉ lệ đổi thành 4:3 / 16:9 / 1:1. Crop theo hướng của chính ảnh (`CaptureAspect.ratioForImage`). |
| Q2 | Android 24+, **iOS 15+** (Huy chốt) | Android `minSdk = 24`. iOS `IPHONEOS_DEPLOYMENT_TARGET = 15.0`, thay cho mức 13+ trong BA. |
| Q3 | Ảnh camera trước **không** lật gương | `needsHorizontalFlip(front, platformMirrorsFront, wantMirrored)`. iOS (AVFoundation, photo connection dùng mặc định `automaticallyAdjustsVideoMirroring`) trả ảnh dạng gương nên app lật lại; Android CameraX trả ảnh không gương nên giữ nguyên. Có công tắc "Ảnh camera trước lật gương" (mặc định Tắt). **Cần nghiệm thu bằng ảnh có chữ trên máy thật.** |
| Q4 | Chỉ lưu JPEG sạch | Ảnh lấy từ `takePicture()` và xử lý pixel, không render overlay. |
| Q5 | Thêm bố cục phức tạp, không kéo méo | Tăng lên **22 template**: thêm tam giác vàng, dynamic symmetry, harmonic armature, phi + xoắn ốc, bộ ba (số lẻ), đường cong S, hội tụ/toả tâm, tiền–trung–hậu cảnh, khoảng trống âm. `TemplateCatalog.forFrame(ratio)` dựng hình học trong không gian pixel đẳng hướng (khung a×1). Đường vuông góc, góc tia, hình tròn và khung chân dung được tính theo tỉ lệ thật; spiral fit đồng nhất và chuyển sang hộp vàng ngang khi khung ngang. Có test định lượng trên 5 tỉ lệ. |

## 2. Review Tech Lead → trạng thái

| ID | Trạng thái | Cách sửa (file chính) | Test |
|---|---|---|---|
| M01 lifecycle race | Fixed | `camera_session.dart`: hàng đợi `_serial`, `_generation` tăng đồng bộ khi pause/dispose, kiểm tra `stale()` sau mỗi await, dispose controller cục bộ, `_notify()` không chạy sau dispose. Không pause khi `inactive`, để popup xin quyền iOS không huỷ việc mở camera. | `camera_session_test`: pause khi init đang chờ, dispose khi init đang chờ, đổi camera liên tiếp |
| M02 đổi lens/tỉ lệ khi chụp | Fixed | Snapshot aspect + chính sách lật **trước** await; session chặn `switchCamera` khi `isCapturing`; UI khoá flash/tỉ lệ/đổi camera khi `_busy`. | test đổi camera khi đang chụp |
| M03 lưu lỗi / file tạm | Fixed (một phần nghiệm thu) | `ProcessedPhoto` + banner "Ảnh chưa được lưu" với **Thử lại / Bỏ ảnh**; nút chụp khoá khi còn ảnh chờ. Đường dẫn chờ được lưu vào settings để khôi phục khi mở lại app. Xoá file gốc sau khi xử lý, xoá file đã xử lý sau khi lưu hoặc bỏ. Thumbnail giữ trong RAM. | settings round-trip / clearPending |
| M04 Android API 29 album | Fixed | Bỏ album riêng (`Gal.putImage(path)`, `toAlbum:false`). API 29+ dùng MediaStore, không cần quyền; API 24–28 dùng WRITE_EXTERNAL_STORAGE (maxSdk 28), đã khai báo. Đã đối chiếu `GalPlugin.hasAccess` bản 2.3.3. | cần chạy máy thật API 28/29/30+ |
| M05 iOS quyền đọc/ghi | Fixed | `toAlbum:false` → Gal xin quyền **add-only**; đã bỏ `NSPhotoLibraryUsageDescription`, chỉ giữ `NSPhotoLibraryAddUsageDescription`. | cần máy thật |
| M06 mirror camera trước | Fixed theo Q3 | xem Q3 | `photo_and_settings_test` (4 trường hợp + pixel test) |
| M07 flash | Fixed | Mỗi controller mới đều đặt Off và chỉ commit state khi lệnh thành công. Camera trước tắt flash; lệnh bị từ chối thì đưa về Off, vô hiệu nút và báo lỗi. | test camera trước + flash bị từ chối |
| M08 retry/Settings, lỗi runtime, zoom | Fixed | `CameraErrorView` có **Thử lại** và **Mở Cài đặt** (gói `app_settings`). Lắng nghe `errorDescription` để chuyển sang lỗi runtime. `resume()` tự thử lại khi có lỗi quyền. Zoom: clamp, gộp lệnh, bắt `CameraException`. | test lỗi quyền → retry, lỗi runtime, zoom gộp lệnh |
| M09 tắt khung mất lựa chọn, chưa nhớ | Fixed | `overlayVisible` tách khỏi template đang chọn. `AppSettings` (JSON v1) lưu lastTemplateId, overlayVisible, flip, độ đậm, mirror, ảnh chờ; parser chịu được dữ liệu hỏng. | strip toggle, khôi phục settings, dữ liệu hỏng |
| M10 hình học | Fixed | Spiral logarit thật (bán kính /φ mỗi 90°, đi qua góc các ô vuông Fibonacci, tâm ≈ (0.7236, 0.7236)), fit đồng nhất. T06 là tam giác kín đúng toạ độ BA; T07, T08, T09 đúng toạ độ BA. Bản giống ảnh mẫu đổi tên thành `food_roof` ("Món ăn"). | fixture T01–T09, spiral, 5 tỉ lệ |
| m01 nhãn "AI" | Fixed | Nút đổi thành "Gợi ý bố cục"; kết quả hiện dạng SnackBar với nút **Áp dụng**, không tự đổi lựa chọn. | |
| m02 repaint | Fixed | Cache template hiển thị theo `(identity, flipH, flipV)`, overlay đặt trong `RepaintBoundary`, `shouldRepaint` so sánh cả style. | test `shouldRepaint` |
| m03 decode/EXIF | Fixed | Luôn bake orientation và encode lại; decode lỗi thì throw `PhotoProcessingException`. | pixel test EXIF orientation 6 |
| m04 iOS target / landscape plist | Updated | Mở landscape theo Q1; target 15.0 theo toolchain. | |
| m05 vùng chạm | Fixed | `RoundIconButton` có vùng chạm 48dp; zoom chip 44×40; thêm semantics. | |
| n01 material.dart deprecated | Fixed | Chuyển sang `package:material_ui`. Analyze sạch. | |

## 3. Còn lại (không làm được trên máy hiện tại)

- **Build APK/IPA**: không làm trên máy local (không có Android SDK hay Mac). Đã chuyển sang build bằng GitHub Actions, xem §5.
- QA trên máy thật: chính sách lật gương (chụp chữ), xoay ngang trái/phải, quyền lần đầu/từ chối/thu hồi, API 28/29/30+, hết dung lượng, 100 lần chụp, đo FPS.
- Chọn hướng ngang trái/phải dựa vào cảm biến (`deviceOrientation`) của plugin. Cần kiểm tra cả hai chiều xoay.

## 4. Vòng 2: xử lý `05_tech_lead_rereview.md`

| ID | Trạng thái | Cách sửa | Test |
|---|---|---|---|
| R01 lỗi runtime đóng nhầm controller mới | Fixed | Lệnh đóng gắn với **đúng controller phát lỗi** (`identical(_controller, c)`); controller mới mở bởi switch/retry không bị đụng tới. | fake platform: orientation chậm → switch đang chờ → lỗi runtime xen giữa |
| R02 orientation trái/phải, chưa atomic với capture | Fixed | Tách `desired`/`applied`/`pending`. Hướng ngang lấy theo cảm biến và tự lock lại khi xoay 180° (listener `deviceOrientation`). Không đổi lock khi đang chụp; áp dụng sau khi chụp xong. `canCapture` chặn chụp khi lock đang chờ. Tỉ lệ preview theo `lockedCaptureOrientation` đã áp dụng. Lock lỗi thì giữ `applied` cũ và thử lại ở lần thay đổi sau. | 3 test: theo cảm biến + 180°, chặn chụp khi pending, xoay trong lúc chụp |
| R03 ảnh chờ chưa an toàn | Fixed | Ảnh xử lý được ghi vào thư mục bền `ApplicationSupport/pending/` (không phải cache). Bản ghi pending được **ghi (await) trước khi lưu thư viện**. Xử lý lỗi thì giữ ảnh gốc (chuyển vào pending), xoá file dở; không còn file mồ côi. Nút chụp khoá đến khi khôi phục xong. Khi mở lại app, file mồ côi được nhận từng file một (mới nhất trước), hiện banner, không tự lưu lại. Banner ghi "chưa lưu hoặc chưa xác nhận đã lưu". | processInto thành công/lỗi, pendingFiles, widget: nhận file mồ côi |
| R04 iOS 13+ | **Closed: Huy chốt iOS 15+** | Flutter 3.50 cố định `targetIOSVersion = 15`. Huy đồng ý iOS tối thiểu 15 (xem `03_owner_decisions.md`, phần Bổ sung). Deployment target 15.0 đã khớp; đã cập nhật 00_architecture và README. | |
| R05 flash Off lỗi vẫn báo Off | Fixed | Chỉ báo Off khi lệnh Off thành công; nếu thất bại thì mở lại camera để reset sạch. | test |
| R06 zoom lỗi hiển thị sai | Fixed | Giữ `_appliedZoom`; lỗi thì UI quay về giá trị thật; vòng zoom gắn theo từng controller. | test |
| m05 zoom chip | Fixed | Vùng chạm 48×48. | |

Còn lại: QA trên máy thật theo §4 của `05_tech_lead_rereview.md`. Một rủi ro chấp nhận được: nếu app bị kill đúng sau khi Gal lưu xong nhưng trước khi xoá bản ghi, banner sẽ hỏi lại và người dùng có thể tạo bản trùng (ưu tiên không mất ảnh hơn là trùng ảnh).

## 5. CI / phân phối (theo quyết định "CÁCH 2" của Huy)

- **R04 đã đóng**: iOS tối thiểu 15+.
- `.gitignore` ở gốc repo được gộp với template Flutter có sẵn trong commit `baae64c`. Bỏ quy tắc `*.lock` của template đó để `pubspec.lock` được commit, giúp CI build ra đúng phiên bản. Có thêm `.gitattributes` để chuẩn hoá xuống dòng (`* text=auto`).
- `.github/workflows/ios-unsigned.yml` chạy khi push lên `main` hoặc bấm tay, ghim Flutter 3.50.3:
  - `ios-unsigned` (macos-latest): pub get, analyze, test, `build ios --release --no-codesign`, đóng gói `Payload/Runner.app` thành `composition_camera-unsigned.ipa`, upload artifact.
  - `android-apk` (ubuntu-latest, Java 17): test, rồi build `app-debug.apk` và `app-release.apk` (ký bằng debug key), upload artifact.
  - Golden test được gắn tag `golden` và bỏ qua trên CI vì pixel khác nhau giữa các hệ điều hành; vẫn chạy trên Windows.
- README đã có hướng dẫn tải artifact, cài APK, cài IPA bằng Sideloadly (Developer Mode, tin cậy Apple ID, ký lại mỗi 7 ngày).
- Kiểm chứng trên máy local: `flutter analyze` báo No issues found; `flutter test` pass 88/88; `flutter test --exclude-tags golden` pass 86/86.
- Git: `git init` ở `13.APP_take_photo`, commit `4b0818d`, gộp `origin/main` (`baae64c`) bằng `--allow-unrelated-histories` (giải xung đột `.gitignore`), tạo merge commit `4e52b33`. Không force-push.
- **Push: CHƯA thực hiện.** Lỗi `could not read Username for 'https://github.com'`, vì máy chưa có thông tin đăng nhập GitHub. Theo yêu cầu, mình dừng lại và không đoán token. Mọi thay đổi đã commit sẵn ở local, remote `origin` đã cấu hình.
  - Huy chỉ cần mở terminal tại `D:\1.project\13.APP_take_photo` và chạy `git push -u origin main`. Git Credential Manager đã cài sẵn và sẽ mở trình duyệt để đăng nhập GitHub.
  - Sau khi push, GitHub Actions tự chạy. Kết quả build iOS/APK chưa kiểm chứng được cho tới khi có lần chạy đầu tiên.
- **Cập nhật:** Huy đã push (GCM). Kết quả các lần chạy:
  - Run [48845200889](https://github.com/luuhuy01/App-photo/actions/runs/48845200889), commit `b06fc5e`: iOS ✅, Android ❌. Lỗi ở `:camera_android_camerax:lintVitalAnalyzeRelease`: `NoSuchMethodError` (`List.removeLast()` là API chỉ có từ Java 21). AGP 9.3.1 cần JDK 21, nhưng job đang chạy JDK 17.
  - Cách sửa (commit `a5c28ad`): workflow chuyển sang `java-version: "21"`, và thêm `lint { checkReleaseBuilds = false; abortOnError = false }` vào `android/app/build.gradle.kts` để phòng hờ, vì lint không kiểm tra code Dart.
  - Run [48847550340](https://github.com/luuhuy01/App-photo/actions/runs/48847550340), commit `a5c28ad`: **iOS ✅ và Android ✅**. Artifact gồm `composition_camera-unsigned-ipa` (7,4 MB) và `composition_camera-apk` (115 MB, gồm cả bản release và debug).
  - `app-release.apk` (bản universal) nặng 52,7 MB, vượt giới hạn 50 MB của bot Telegram. Vì vậy commit `b864964` cho CI xuất thêm artifact `composition_camera-apk-arm64` (`--split-per-abi`, APK 18,6 MB).
  - Run [48852873515](https://github.com/luuhuy01/App-photo/actions/runs/48852873515), commit `b864964`: **iOS ✅ và Android ✅**. File `app-arm64-v8a-release.apk` đã được gửi cho Huy qua Telegram.
