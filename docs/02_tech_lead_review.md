# 02 — Tech Lead Review (AI 2)

## 1. Verdict: **Request changes**

Chưa đạt cổng nghiệm thu MVP của BA. Kiến trúc tách camera/template/painter/advisor hợp lý; ảnh lấy từ `takePicture()`, không chụp widget nên không ghi overlay vào ảnh. Tuy nhiên còn lỗi lifecycle, giao dịch chụp/lưu, quyền gallery và thiếu hành vi Must. **Không phát hiện Blocker đã được chứng minh; các Major dưới đây cần xử lý trước nghiệm thu.** Đây là review mã nguồn, không phải kết quả QA camera thật.

**Phạm vi:** toàn bộ `lib/`, bốn file Dart trong `test/`, AndroidManifest, Gradle, Info.plist; đối chiếu `01_BA_requirements.md` v0.1 và `00_architecture.md`. Kiểm tra bổ sung deployment target iOS và mã dependency đã resolve để tránh đoán hành vi plugin. Đường dẫn code bên dưới tương đối với `composition_camera/`.

**Baseline:** dùng giả định được giao: 3:4 / 9:16 / 1:1, portrait, Android 24+, iOS 13+, JPEG sạch, 12 template; vẫn chờ chủ sản phẩm xác nhận. Không coi việc có ba tỉ lệ/12 template là lỗi dù BA đề xuất một tỉ lệ/chín nhóm. Kiến trúc §6 còn ghi minSdk 21; Gradle thực tế là 24.

### Bằng chứng chạy kiểm tra

- Flutter **3.50.3**, Dart **3.14.3** theo `flutter doctor -v` (khác số Dart 3.14 trong mô tả ở mức phiên bản vá).
- `flutter analyze`: **9 info**, đều là `material.dart` deprecated; không có warning/error nhưng **exit code 1**. Vì vậy chuỗi `flutter analyze && flutter test` dừng trước bước test.
- Đã chạy riêng `flutter test`: **25 test pass**, có golden contact sheet. Không sửa/regenerate golden.
- Test hiện có kiểm tra catalogue, mirror hình học, spiral cơ bản, painter/strip, heuristic advisor và center-crop; **không có test CameraSession/CameraScreen/PhotoProcessor, EXIF thực, quyền, lifecycle hay save retry**.
- `flutter doctor -v`: không có Android SDK, không có thiết bị Android/iOS kết nối. Chưa build APK/IPA, chưa đo FPS/p95/bộ nhớ hoặc đối chiếu ảnh trên thiết bị thật.
- Thư mục app không phải Git repository; không có commit SHA/diff để định danh snapshot. Review theo nội dung file hiện có; chỉ tạo tài liệu này, không sửa code ứng dụng.

## 2. Đối chiếu user story BA ↔ implementation

`Done` = có hành vi trong code/phạm vi review, không thay thế nghiệm thu thiết bị. `Partial` = có luồng chính nhưng thiếu acceptance criteria. `Missing` = chưa có implementation của hành vi đó.

| BA | Trạng thái | Đã có / còn thiếu |
|---|---|---|
| US-01 — Mở camera | Partial | Init, preview và lỗi camera rỗng đã có; thiếu giải thích trước xin quyền và nút thử lại. |
| US-02 — Overlay | Partial | Chọn, tên, thumbnail, mặc định thirds, ô Tắt; Tắt làm mất selection chứ chưa có toggle giữ template để bật lại (M09). |
| US-03 — Ảnh sạch | Partial | Chụp từ camera, animation và khóa nút chụp; chưa khóa đổi camera/tỉ lệ trong giao dịch (M02), flash chưa capability-first. |
| US-04 — Lưu/phục hồi lỗi | Partial | Có Gal, catch lỗi, thumbnail sau thành công; thiếu ảnh chờ, retry/hủy, dọn/phục hồi file tạm (M03), lỗi API 29 (M04). |
| US-05 — Đổi camera | Partial | Có đổi, giữ template, disable nếu chỉ một camera; còn race, flash cũ và chưa thực hiện mirror ảnh trước theo BA (M01/M02/M06/M07). |
| US-06 — Zoom | Partial | Đọc min/max, clamp, preset theo range, pinch; lỗi `setZoomLevel` không được xử lý, UI cập nhật trước kết quả (M08). |
| US-07 — Flash | Partial | Có Off/Auto/On/Torch; luôn hiện kể cả không hỗ trợ, nuốt lỗi và giữ state sai khi mở lens mới (M07). |
| US-08 — Tỉ lệ/WYSIWYG | Partial | Portrait, preview cover, crop có test; chưa có transform dùng chung hay bằng chứng sai lệch ≤2%; mutable aspect và mirror là lỗi đã thấy (M02/M06). |
| US-09 — Ghi nhớ | Partial | Favorite IDs có SharedPreferences; thiếu template gần nhất, overlayVisible/biến thể và fallback lỗi preference (M09). |
| US-10 — Quyền/gián đoạn | Partial | Có observer pause/resume, thông báo quyền; thiếu retry/Settings, lifecycle chưa an toàn (M01/M08). |
| US-11 — Biến thể [Should] | Partial | Có lật ngang/dọc hình học, không lật preview; hiện nút cả với template đối xứng không tạo thay đổi, chưa lưu biến thể. |
| US-12 — Giải thích [Could] | Done | Bottom sheet có mô tả tiếng Việt; đóng sheet không thay camera/template. |
| US-13 — AI [Phase 2] | Partial | Có interface và heuristic; chưa có engine/frame pipeline/hợp đồng top-3/no-suggestion. Nút đang gắn nhãn AI dù không phân tích frame (m01). |
| Catalogue T01..T09 | Partial | Có đủ nhóm tên trong 12 template; hình học spiral và một số guide khác đặc tả BA (M10). |
| NFR/quyền riêng tư | Partial | `enableAudio:false`, xử lý ảnh qua isolate, không có luồng upload trong code đã đọc; quyền iOS rộng hơn BA (M05), file tạm không được dọn. Offline/FPS/100 lần chụp chưa đo. |

## 3. Findings — ưu tiên sửa

### M01 — Major: vòng đời init/pause/dispose không được tuần tự hóa

**Vị trí:** `lib/features/camera/data/camera_session.dart:48-79,101-112,154-157`; `lib/features/camera/presentation/camera_screen.dart:69-85`.

`_open()` giữ controller mới trong biến local `c` cho đến sau toàn bộ await. Nếu app pause trong `initialize()`, `pause()` thấy `_controller == null`, không dispose `c`; `_open()` vẫn có thể gán nó thành ready khi app đã ở nền. Nếu screen dispose trong khoảng đó, `_open()` còn publish controller/`notifyListeners()` sau `ChangeNotifier.dispose()`; controller local không có owner dọn đúng lúc. `_busy` chỉ bỏ lệnh mở mới, không hủy operation cũ; `resume()` cũng không chờ `pause()` dispose xong. Ngoài ra `old.dispose()` nằm trước `try/finally`, nên nếu lỗi, `_busy` không được reset.

**Sửa:** serialize open/close; lưu desired lifecycle + generation/cancellation token + disposed flag. Sau mỗi await, operation cũ phải dispose controller local và không publish nếu token hết hạn. Resume chờ close; switch chỉ cập nhật index khi operation được nhận. Đưa cả dispose cũ vào `try/finally`. Test bằng fake platform cho pause/dispose khi init đang chờ, resume nhanh, switch liên tiếp.

### M02 — Major: đổi lens/tỉ lệ khi đang chụp có thể phá capture hoặc crop khác khung lúc bấm máy

**Vị trí:** `lib/features/camera/presentation/camera_screen.dart:118-139,214-220`; `lib/features/camera/data/camera_session.dart:94-97`.

`_saving` chỉ khóa shutter. TopBar vẫn cho đổi camera và aspect; `_capture()` đọc `_aspect` **sau** `await takePicture()`. Đổi aspect trong lúc camera đang trả file khiến ảnh được crop bằng lựa chọn mới, khác khung tại thời điểm chụp. Đổi camera gọi dispose controller đang capture. Đây là race trong code, chưa phải kết quả thử máy thật.

**Sửa:** snapshot lens/aspect/transform trước await đầu tiên; khóa switch/aspect và các lệnh thay đổi camera khi capturing/saving. Session cũng phải enforce trạng thái, không chỉ dựa UI. Test với completer trì hoãn `takePicture()` rồi thử đổi aspect/switch.

### M03 — Major: mất đường phục hồi ảnh khi lưu lỗi; file tạm tích lũy

**Vị trí:** `lib/features/camera/presentation/camera_screen.dart:129-139`; `lib/features/camera/data/photo_processor.dart:18-41`.

Nếu Gal từ chối quyền/hết dung lượng, đường dẫn ảnh chỉ nằm trong biến local; catch hiện toast rồi mở lại shutter. Không có ảnh chờ, thử lưu lại cùng ảnh hoặc hủy. Mỗi lần chụp có file nguồn; crop có thể tạo thêm file, nhưng không có thao tác delete sau lưu/hủy hoặc journal phục hồi restart. Thumbnail chỉ giữ path của lần thành công gần nhất, không quản lý các file cũ. Vi phạm US-04 và BA §5/§6; có nguy cơ đầy sandbox sau nhiều lần chụp.

**Sửa:** một pending-capture record có trạng thái capture/process/save/saved, đường dẫn và ID; giữ shutter khóa cho đến save hoặc hủy. Retry dùng đúng file đó, chống gọi save đồng thời; persist record để hỏi phục hồi, không tự save lại khi chưa biết giao dịch trước đã hoàn tất. Dọn source/processed theo ownership; dùng thumbnail riêng trước khi xóa ảnh tạm. Có xác nhận lưu thành công rõ ràng, không chỉ đổi thumbnail.

### M04 — Major: không lưu được album trên Android API 29 với cấu hình Gal hiện tại

**Vị trí:** `android/app/src/main/AndroidManifest.xml:3,5-8`; `lib/features/camera/data/photo_processor.dart:36-41`.

App luôn dùng `toAlbum:true` và album riêng nhưng chỉ khai báo WRITE_EXTERNAL_STORAGE đến API 28. Đã đọc **Gal 2.3.3 đang resolve**: `GalPlugin.java:206-216` kiểm tra/xin WRITE_EXTERNAL_STORAGE trên API 29 khi `toAlbum:true`; `:47,175-183` dùng đường legacy cho API ≤29. Manifest cũng thiếu `requestLegacyExternalStorage` mà README package yêu cầu cho album API 29. Quyền không được khai báo trên API 29 nên nhánh request không thể cấp quyền, và app ném `GalleryPermissionDenied`.

**Sửa:** ưu tiên đường lưu scoped MediaStore phù hợp BA thay vì đòi quyền rộng: thay/adapt implementation cho API 29 và kiểm tra cả permission gate lẫn đường ghi. Nếu tạm giữ Gal legacy thì phải cấu hình theo đúng phiên bản (maxSdk 29 + legacy flag), ghi rõ ngoại lệ BA và kiểm chứng với targetSdk thực; không chỉ sửa một dòng manifest rồi kết luận đã xong. Test API 28/29/30+.

### M05 — Major: yêu cầu quyền đọc/ghi Photos thay vì add-only trên iOS 14+

**Vị trí:** `lib/features/camera/data/photo_processor.dart:36-41`; `ios/Runner/Info.plist:9-12`.

`toAlbum:true` không chỉ là thêm ảnh. Gal 2.3.3 `darwin/gal/Sources/gal/GalPlugin.swift:144-160` chọn `.readWrite`, thay vì `.addOnly`. Đây là hành vi thực của dependency, trái BA §7.2 cho app chỉ chụp/lưu. Các usage keys hiện có tránh thiếu khai báo nhưng không làm quyền trở thành add-only.

**Sửa:** trên iOS 14+ lưu không chỉ định album và dùng `toAlbum:false` để xin add-only; hoặc xin phê duyệt riêng việc quản lý album cần quyền rộng. Nếu vẫn hỗ trợ iOS 13, thiết kế fallback theo plugin và giải thích đúng quyền cần dùng, không xóa usage key một cách máy móc. Kiểm tra thêm/từ chối quyền độc lập với quyền camera.

### M06 — Major: pipeline ảnh không thực hiện chính sách mirror camera trước

**Vị trí:** `lib/features/camera/presentation/camera_screen.dart:129-132,317-325`; `lib/features/camera/data/photo_processor.dart:18-31`.

Processor chỉ nhận path/aspect, không biết lens/mirror, và không flip pixel ảnh. Plugin đã resolve mirror preview camera trước (đã đối chiếu CameraX `image_reader_rotated_preview.dart` và AVFoundation `DefaultCamera.swift:150-162`); lật template trong app chỉ lật đường guide. Trên iOS, đoạn mirror nói trên áp dụng video output preview, không phải chính sách mirror cho photo output. Vì vậy app chưa thực thi cam kết BA §6 “ảnh lưu mirror như preview”; không thể dùng việc có hàm `mirrored()` của template làm bằng chứng đã xử lý selfie.

**Sửa:** snapshot mirror policy theo lens/platform khi chụp; sau bake EXIF, biến đổi ảnh theo cùng chính sách màn hình, tránh double-mirror nếu output native đã mirror. Unit test ảnh bất đối xứng + EXIF; nghiệm thu bảng chữ trái/phải trên cả hai nền tảng. Nếu chọn ảnh không mirror, phải đổi baseline với chủ sản phẩm.

### M07 — Major: flash hiển thị không đúng khả năng và có thể báo state khác phần cứng

**Vị trí:** `lib/features/camera/data/camera_session.dart:71,122-133`; `lib/features/camera/presentation/widgets/camera_controls.dart:77`.

Flash luôn enabled, không có capability/unsupported state. `_open()` thử áp dụng `flashMode` cũ rồi nuốt lỗi, vẫn giữ mode cũ trên UI khi đổi sang lens không hỗ trợ. Khi cycle lỗi, chỉ gán biến `off`, không gửi lệnh Off xác nhận hay báo cho người dùng; phần cứng có thể vẫn ở mode trước. Auto/Torch cũng được expose dù chưa có bằng chứng kiểm thử hai nền tảng như BA yêu cầu.

**Sửa:** reset/xác nhận mode theo từng controller; chỉ commit state sau lệnh thành công. Nếu không hỗ trợ, disable/ẩn flash; lỗi phải báo ngắn và thử đưa phần cứng về Off có xử lý kết quả. Có test chuyển từ lens có flash sang lens không flash và các lệnh bị từ chối.

### M08 — Major: lỗi camera không có đường thử lại/Settings; zoom có Future lỗi không được bắt

**Vị trí:** `lib/features/camera/presentation/camera_screen.dart:58,254-256,309-315,347-368`; `lib/features/camera/data/camera_session.dart:83-91,109-119`.

Màn lỗi chỉ có icon/text, không retry hay mở Settings. Nếu init thất bại, `resume()` có thể bỏ qua khi `_cameras` rỗng; nếu đã tạo danh sách, resume vẫn không có hành động retry chủ động từ màn lỗi. `setZoom()` đổi state trước khi await, không catch lỗi; UI gọi Future từ callback void nên lỗi native lúc camera bị đóng/thu hồi quyền không được xử lý. CameraSession cũng không theo dõi lỗi runtime từ `CameraController.value.errorDescription`, nên chỉ catch lỗi init chưa đủ để phục hồi khi camera bị gián đoạn.

**Sửa:** state lỗi có mã/khả năng retry, nút Thử lại và mở Settings ở trường hợp phù hợp, giải thích trước xin quyền. Listen controller error, chuyển sang recoverableError và dispose listener đúng vòng đời. Bắt lỗi zoom, giữ/reconcile zoom thực; debounce/coalesce pinch nếu cần, không để lệnh cũ cập nhật session mới. Mọi toast sau await cần kiểm tra mounted trước truy cập context.

### M09 — Major: chưa giữ template khi tắt overlay và chưa nhớ lựa chọn gần nhất

**Vị trí:** `lib/features/composition/presentation/template_strip.dart:38-44`; `lib/features/camera/presentation/camera_screen.dart:56-61,229-232`; `lib/features/composition/data/favorites_repository.dart:8-20`.

Ô Tắt gửi `null` rồi gán trực tiếp vào `_template`; không giữ selected template riêng để bật lại. Mỗi init luôn lấy template đầu; repository chỉ có favorite IDs, không có lastTemplateId/overlayVisible/biến thể. Future load/save cũng không có fallback khi preference lỗi. Đây là thiếu US-02/US-09, không phải yêu cầu thêm AI.

**Sửa:** tách selectedTemplateId khỏi overlayVisible; persist selection/visibility/variant theo schema nhỏ, fallback thirds khi dữ liệu lỗi hoặc ID không tồn tại. Catch lỗi storage mà không chặn camera; test tắt→bật và restart với preference hợp lệ/hỏng.

### M10 — Major: hình học catalogue chưa khớp đặc tả, golden hiện tại chỉ khóa hình đang có

**Vị trí:** `lib/features/composition/domain/overlay_shape.dart:99-105,133-158,202-203`; `lib/features/composition/presentation/composition_painter.dart:62,78-80`; `lib/features/composition/data/template_catalog.dart:107-110,120-124,134-136,146-156`.

Spiral là ghép cung tròn trong golden rectangle, không phải đường logarithmic tăng bán kính φ mỗi 90° mà BA quy định. `_normalize()` chia trục theo φ, rồi painter scale X/Y riêng theo viewport nên hình còn bị kéo không đẳng hướng khi đổi tỉ lệ. Triangle đang là polyline **không kín** với đỉnh `(0,.42),(.5,.18),(1,.45)`, khác tam giác kín T06; leading lines/frame-in-frame/portrait cũng khác các tọa độ bắt buộc ở BA §4. Việc đủ 12 tên không đồng nghĩa đúng chín nhóm hình học cơ sở.

**Sửa:** thống nhất lại hình học với BA; nếu giữ bản thiết kế từ ảnh tham khảo thì phải duyệt cập nhật BA, không coi như đã match. Spiral sinh trong pixel-space đẳng hướng theo aspect rồi normalize, scale đồng nhất để fit. Thêm fixture định lượng từng primitive và spiral trên cả ba aspect, rồi mới cập nhật golden được duyệt. Test hiện tại chỉ kiểm tra trong miền/liên tục/ảnh golden, không xác minh công thức hay hình học BA.

## 4. Minor / Nit và giới hạn xác minh

- **m01 — Minor, `lib/features/camera/presentation/widgets/camera_controls.dart:237-240`; `lib/features/camera/presentation/camera_screen.dart:103-115`:** nút có tooltip “AI” nhưng chỉ gọi heuristic với lens/aspect, không đưa frame/labels; kết quả lập tức đổi selection. Đổi nhãn thành gợi ý thủ công hoặc ẩn ở MVP. Khi có AI thật, tách gợi ý khỏi hành động Áp dụng; không ghi đè lựa chọn khi Future cũ trả về.
- **m02 — Minor, `lib/features/camera/presentation/camera_screen.dart:64-65,89-90`; `lib/features/composition/presentation/composition_painter.dart:109-113`:** khi bật flip, mỗi rebuild tạo template mới; pinch zoom notify làm rebuild toàn screen và `identical` luôn khác nên repaint/rebuild dashed paths dù overlay không đổi. Cache template theo selection/flip, isolate repaint bằng RepaintBoundary và thu hẹp listen zoom. Chưa đo nên **không kết luận FPS thấp**. `shouldRepaint` cũng mới so opacity, chưa so color/width/dash nếu sau này đổi style.
- **m03 — Minor, `lib/features/camera/data/photo_processor.dart:23-27`:** decode thất bại trả source như thể xử lý thành công, không đảm bảo JPEG/crop hợp lệ. Nhánh cùng aspect trả source dù đã bake orientation trong RAM: không có nghĩa ảnh chắc chắn xoay sai (viewer có thể đọc EXIF đúng), nhưng không bảo đảm output đã normalize pixel/metadata. Throw lỗi decode; chỉ fast-path khi đã xác minh định dạng/orientation và chính sách metadata, còn lại encode kết quả đã bake. Cần fixture EXIF 1/3/6/8 và mirrored orientations; chưa có bằng chứng ảnh thật bị xoay sai để báo thành bug đã tái hiện.
- **m04 — Minor, kiểm tra bổ sung `ios/Runner.xcodeproj/project.pbxproj:363,490,542`:** deployment target thực tế là **15.0**, không phải 13+ trong giả định bàn giao. Chốt lại supported OS và kiểm tra tương thích SDK/plugin; không đơn giản hạ target nếu toolchain không hỗ trợ. `Info.plist:64-75` còn khai báo landscape; Dart có khóa portrait nên chưa kết luận app chắc chắn xoay ngang trên điện thoại.
- **m05 — Minor, `lib/features/camera/presentation/widgets/camera_controls.dart:16,33-35,145-148`:** nút tròn mặc định 36 và zoom chip 34×28, thấp hơn vùng chạm đề xuất BA; mở rộng hit area mà không nhất thiết phóng icon. Bổ sung semantics rõ cho zoom/trạng thái disabled.
- **n01 — Nit, ví dụ `lib/app.dart:1`:** migration `material.dart` theo cảnh báo SDK; xử lý hoặc thống nhất analyzer policy để CI không dừng ở info. Không coi đây là crash/runtime blocker.

**WYSIWYG/focus:** `_onTapFocus()` tại `camera_screen.dart:330-343` đã đảo phép center-cover theo aspect; không thấy lỗi đại số rõ trong nhánh này. Plugin có thể tự xử lý rotation/mirror tọa độ focus; **không đề xuất flip X thêm khi chưa đối chiếu backend**, tránh double-transform. Preview và photo vẫn lấy kích thước nguồn độc lập; chỉ có test `centerCropRect` chưa chứng minh cùng sensor field-of-view. Cần chart kiểm chuẩn cả ba aspect, front/back, zoom và rotation/EXIF trước khi nhận cam kết ≤2%. Không ghi một lỗi WYSIWYG phần cứng cụ thể khi chưa chạy được thiết bị.

**Leak/metadata:** đã thấy file tạm không được dọn (M03) và race owner controller (M01); chưa có số đo để kết luận leak RAM. Không thấy code xin GPS/upload; chưa có kiểm tra metadata JPEG/network thực để xác nhận sạch metadata/offline hoàn toàn.

## 5. Gợi ý Phase AI

1. Giữ DI `CompositionAdvisor`, nhưng dùng `NoopAdvisor`/kết quả unavailable ở MVP nếu chưa muốn cung cấp heuristic. Context cần frameId/timestamp, kích thước/rotation/mirror, crop transform, zoom, selectedTemplateId và catalogue; `Object frame` hiện quá lỏng để thống nhất backend.
2. Output thành danh sách tối đa ba suggestion + reasonCode + noSubject/lowConfidence/unavailable; subject boxes/move hints phải ở hệ tọa độ sau crop, hướng dịch là hướng điện thoại trên màn hình. Kiểm tra confidence/ID hợp lệ; UI hiển thị gợi ý và nút áp dụng riêng.
3. Frame RAM giảm mẫu, tối đa 5fps, một inference đang chạy; bỏ frame cũ, hủy/bỏ kết quả sau đổi lens/aspect/pause. Kết quả quá 500ms không hiển thị; ổn định ba kết quả trước thay gợi ý. Không lưu frame/embedding, không upload.
4. Spike ML Kit/TFLite trên thiết bị thật sau khi sửa lifecycle/transform. Đo preview/UI riêng và latency/thermal; AI mặc định tắt, lỗi AI không chặn camera/capture. Không coi Image Labeling là đã có ranking bố cục tốt.

## 6. Điều kiện review lại

- Sửa M01–M10 hoặc có quyết định thay đổi yêu cầu được duyệt; thêm regression test camera lifecycle, capture snapshot, save retry/cleanup, preference, flash và geometry.
- Chốt mirror/OS/baseline khác nhau giữa BA–kiến trúc–project; chạy build Android/iOS với toolchain thật.
- QA thiết bị: quyền lần đầu/từ chối/thu hồi, API 29, camera không flash, background khi init/chụp/lưu, bảng chữ selfie, EXIF, chart crop, hết dung lượng, restart ảnh chờ, 100 lần chụp và số đo NFR. 25 test hiện pass **chưa thay thế** các cổng này.

**Nguồn đối chiếu plugin:** mã package local theo `.dart_tool/package_config.json`: camera 0.11.4, camera_android_camerax 0.6.30, camera_avfoundation 0.9.23+2, gal 2.3.3. Quy định setup Android album cũng được đối chiếu README chính chủ Gal (`https://github.com/natsuk4ze/gal/blob/main/README.md`); kết luận M04/M05 dựa thêm mã phiên bản local, không suy từ README latest.
