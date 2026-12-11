# 05 — Tech Lead re-review (AI 2 — ChatGPT)

## Verdict: **Request changes**

Các sửa đổi đã giải quyết phần lớn review cũ, nhưng chưa thể duyệt: còn race đóng nhầm controller mới, đồng bộ orientation chưa đủ, phục hồi ảnh chưa có journal an toàn và baseline iOS chưa đúng quyết định chủ sản phẩm. **Không thấy Blocker; bốn Major R01–R04 dưới đây cần xử lý/chốt trước nghiệm thu.**

Phạm vi: đối chiếu `02_tech_lead_review.md`, `03_owner_decisions.md`, từng mapping trong `04_fix_report.md` với code hiện tại và source dependency local đã resolve. Đường dẫn code dưới đây tương đối với `composition_camera/`. Đây là review tĩnh và chạy test, không phải QA thiết bị.

**Đã chạy độc lập:** `flutter analyze` → **No issues found**; `flutter test` → **78 tests passed**, lệnh tổng exit 0. Chưa build APK/IPA: không có Android SDK/device và môi trường hiện tại là Windows. Thư mục app không phải Git repository; không có SHA/diff định danh snapshot. Chỉ tạo tài liệu này, không sửa code/test/golden.

## 1. Từng finding cũ

`Verified` = xác minh phần sửa trong code/test, không thay thế cổng QA native. `Not fixed` = còn ít nhất một phần yêu cầu chưa giải quyết; không phủ nhận phần đã sửa. Không có item nào được kết luận toàn bộ là `Regressed`; regression mới được ghi riêng ở R02.

| ID | Kết quả | Đối chiếu thực tế |
|---|---|---|
| M01 | **Not fixed** | `_serial`, token pause/dispose, dọn controller local và guard notify đã sửa các race init cũ. Runtime-error close vẫn không gắn với controller/generation: **R01**. Báo cáo “check sau mỗi await” không đúng từng dòng (ví dụ `camera_session.dart:200–202`), nhưng có check trước publish nên riêng điểm này không phải lỗi publish stale đã chứng minh. |
| M02 | **Not fixed** | Snapshot aspect enum + mirror trước await (`camera_screen.dart:185–191`), khóa nút đổi lens/aspect và session chặn switch khi capture đã có. Chưa snapshot/khóa giao dịch orientation, `setLandscapeUi` vẫn chạy trong capture: **R02**. |
| M03 | **Not fixed** | Có banner retry/bỏ, khóa shutter khi có pending, thumbnail RAM, xóa source sau process thành công và xóa output sau save/bỏ. Journal chỉ ghi sau save lỗi, startup chưa chặn capture và lỗi process bỏ rơi file: **R03**. Test JSON/clearPending không chứng minh giao dịch phục hồi. |
| M04 | **Verified** | Không truyền album; Gal mặc định `toAlbum:false`, API 29 bỏ permission gate WRITE; manifest maxSdk 28 phù hợp API 24–28. **Không xác nhận lời mô tả “API 29+ dùng đường scoped hiện đại”**: Gal 2.3.3 vẫn chọn nhánh `DATA` cho API ≤29; cần QA API 29, chưa có bằng chứng lỗi ghi mới để kết luận Not fixed. |
| M05 | **Verified** | Gal `hasAccess/requestAccess` mặc định false → `.addOnly` trên iOS 14+; `putImage` không album; plist chỉ giữ Photos Add usage key. Điều này đúng với target iOS 15 hiện tại; nếu đổi hỗ trợ iOS 13 phải xem lại fallback/usage key. |
| M06 | **Verified** | Đúng policy Q3 trong code: default không mirror; XOR chỉ áp dụng camera trước; iOS flip, Android không flip; bake EXIF trước flip. Có unit test policy/pixel. Giả định output native iOS đã mirror vẫn là **cổng QA**, không phải điều các test boolean chứng minh. |
| M07 | **Not fixed** | Reset Off từng controller, disable front/rejected mode, commit mode khi thành công đã có. Khi cả lệnh mới lẫn fallback Off thất bại vẫn báo Off: **R05 (Minor còn lại)**. |
| M08 | **Not fixed** | Có retry, Settings cho lỗi camera permission, listener runtime và catch/coalesce zoom. Runtime recovery còn **R01**; zoom vẫn commit UI trước kết quả và không reconcile khi lỗi: **R06 (Minor)**. `start()` vẫn xin quyền ngay, chưa có màn giải thích trước yêu cầu quyền camera. |
| M09 | **Verified** | Tách selection/visibility; lưu template, flip, opacity, mirror, favorite; fallback ID lạ → thirds; repository catch lỗi và parser chịu dữ liệu hỏng. Tắt/bật không mất template. Race restore lúc khởi động được ghi ở **R03**, không coi parser test là bằng chứng tránh race. |
| M10 | **Verified** | T06 kín, T07/T08 và T09 baseline 3:4 đúng tọa độ; `food_roof` tách riêng. Spiral sinh theo hàm mũ φ và fit đồng nhất; golden triangle/dynamic perpendicular, radial và circles tính pixel-space. Có fixtures trên năm ratio. Spiral là polyline lấy mẫu có clamp ở biên (`overlay_shape.dart:232–234`), không phải đường logarit chính xác tuyệt đối ở mọi điểm. |
| m01 | **Verified** | Nhãn “Gợi ý bố cục”, SnackBar + Áp dụng; không tự đổi template khi Future trả về (`camera_screen.dart:166–180`). Đây vẫn là heuristic, không phân tích frame. |
| m02 | **Verified** | Catalogue cache theo ratio, cache biến thể theo identity/flip, RepaintBoundary; `shouldRepaint` so cả style. Chưa có số đo FPS. |
| m03 | **Verified** | Decode null → exception; luôn bake và encode JPEG. Test EXIF 6 có thật, nhưng chưa bao phủ 1/3/8 và mirrored EXIF; lỗi I/O/cleanup thuộc R03. |
| m04 | **Not fixed** | Plist/main cho landscape đúng Q1. iOS target vẫn 15.0, không phải 13+ được owner chấp nhận: **R04**. Ghi “Updated” trong fix report không thay thế phê duyệt. |
| m05 | **Not fixed** | RoundIconButton 48×48 và semantics đã sửa; zoom chip chỉ 44×40 (`camera_controls.dart:191–193`), vẫn dưới đề xuất 44pt iOS/48dp Android. **Minor**: tăng hit area, không nhất thiết tăng hình tròn. |
| n01 | **Verified** | App chuyển sang `material_ui`; analyze độc lập sạch. |

## 2. Findings còn lại / mới

### R01 — **Major, mới:** runtime-error callback có thể đóng controller thay thế

**Vị trí:** `lib/features/camera/data/camera_session.dart:116–123,166–172,237–244`.

`_onControllerValue` đọc controller lỗi nhưng enqueue `_closeCurrent` không giữ identity/token và không tăng generation. `_closeCurrent` khi chạy sẽ lấy **controller hiện tại**, không nhất thiết controller phát lỗi. Chuỗi khả thi: một operation orientation đang await → đã queue switch → controller cũ phát runtime error → queue close đứng sau switch → switch đóng cũ, mở mới và xóa error → close runtime đóng luôn controller mới. Kết quả session không ready nhưng error đã null, UI chỉ còn loading, không có retry trên màn lỗi.

**Cần sửa:** vô hiệu generation của operation liên quan và gắn close với controller phát lỗi; operation cũ không được đóng controller của generation mới. Thêm fake-platform test có orientation bị trì hoãn, switch chờ và runtime error xen giữa. Test hiện tại chỉ phát lỗi sau start rồi mới retry, chưa phủ thứ tự này.

### R02 — **Major, mới/regression Q1:** orientation chưa theo đủ hai chiều ngang và chưa atomic với capture

**Vị trí:** `lib/features/camera/presentation/camera_screen.dart:183–204,328–333,475–478`; `lib/features/camera/data/camera_session.dart:265–283,351–357`; `lib/features/camera/data/photo_processor.dart:45–48`.

- UI chỉ gọi `setLandscapeUi` khi boolean portrait/landscape đổi. Xoay **landscapeLeft → landscapeRight** mà vẫn landscape không gọi lại; notification cảm biến chỉ rebuild, không cập nhật lock. Nếu lúc chuyển ngang sensor còn portrait, setter fallback Left; sensor cập nhật Right sau đó cũng không sửa lock. Hướng capture/preview vì vậy có thể giữ chiều cũ, không chỉ là “cần QA cả hai chiều”.
- Setter cập nhật `_uiOrientation` trước khi await lock, không có guard `_capturing` hay trạng thái orientation-pending. Capture không đi qua queue và chỉ snapshot aspect enum, không snapshot frame orientation/ratio. Người dùng có thể chụp khi lock đang chờ; đồng thời `_previewRatio` theo UI mới trong khi CameraPreview đọc lock cũ. Processor lại chọn crop dọc/ngang theo kích thước ảnh native, nên không bảo đảm cùng ratio với frame tại lúc bấm shutter. Lock lỗi chỉ debugPrint và trạng thái target vẫn giữ nguyên, không có retry/reconcile.

**Cần sửa:** theo dõi hướng UI thực tế cả Left/Right; phân biệt desired/applied orientation; chặn shutter trong chuyển hướng hoặc serialize capture với lock và snapshot transform/ratio đã áp dụng. Không đổi orientation native giữa một capture. Test sensor trễ, xoay 180° ngang, lock chậm/lỗi và chụp đúng lúc xoay. Các test layout hiện tại chưa chứng minh các trường hợp đó.

### R03 — **Major, còn M03 + race mới:** ảnh chờ chưa được quản lý như giao dịch phục hồi

**Vị trí:** `lib/features/camera/presentation/camera_screen.dart:63–80,183–228`; `lib/features/camera/data/photo_processor.dart:69–90`; `lib/features/composition/data/settings_repository.dart:108–114`.

- Chỉ set/persist pending trong catch **sau** `saveToGallery`. App bị kill lúc đang xin quyền/lưu hoặc sau process nhưng trước save lỗi sẽ để output không có record; mở lại không quét/phục hồi file đó. Source đã bị xóa khi process thành công. Settings save còn fire-and-forget, nuốt lỗi; không thể xem đây là journal đã commit. Retry pending vốn có không bị mất record trong khi save, nhưng ảnh chụp mới thì có cửa sổ này.
- `_restoreSettings()` chạy song song với camera start; shutter không đợi restore. Nếu load/existence check chậm, app cho chụp dù còn ảnh chờ cũ. Restore có thể đến muộn ghi đè `_pendingPath/_settings` của giao dịch mới. Đây là thiếu invariant “tối đa một ảnh chờ”, không phải lỗi parser JSON.
- Decode/transform/write/thumbnail lỗi trước dòng xóa source không có cleanup/finally hoặc record giữ source; catch ngoài chỉ toast. Đặc biệt hết dung lượng ở bước ghi output có thể bỏ rơi source/output dở dang và mở lại shutter. Chưa đạt dọn/phục hồi file tạm khi lỗi.

**Cần sửa:** gate shutter đến khi restore hoàn tất; persist record capture/process/save trước thao tác có thể gián đoạn, có ownership source/output và trạng thái save chưa xác định; không tự save lại khi restart. Pending cần storage bền vững thay vì chỉ giữ path file tạm native. Await/kiểm tra commit journal; recovery và cleanup có chủ đích cho mọi nhánh lỗi. Thêm widget/integration test restore trì hoãn, process lỗi, save lỗi/retry/bỏ và restart ở từng ranh giới await.

### R04 — **Major, còn m04 theo baseline mới:** chưa đáp ứng iOS 13+

**Vị trí:** `ios/Runner.xcodeproj/project.pbxproj:363,490,542`; đối chiếu `../docs/03_owner_decisions.md:8`.

Owner chấp nhận iOS 13+, project vẫn đặt target 15.0. `04_fix_report.md` tự ghi mức 15 theo toolchain không phải quyết định đổi requirement; thiết bị iOS 13/14 nằm trong phạm vi owner nhưng ngoài target app.

**Cần chốt:** xin owner duyệt iOS 15+ và cập nhật baseline, hoặc chọn SDK/dependency hỗ trợ 13 rồi build/QA thật. Không hạ số target đơn thuần; nếu hỗ trợ iOS 13 cần khôi phục thiết kế Photos permission fallback tương ứng.

### R05 — **Minor, còn M07:** fallback flash Off thất bại vẫn báo Off

**Vị trí:** `lib/features/camera/data/camera_session.dart:324–334`.

Catch lệnh flash thử Off, nhưng nếu Off cũng ném lỗi thì vẫn gán `flashMode=off` và disable nút. Không có xác nhận phần cứng đã tắt, có thể che trạng thái Torch trước đó. Chỉ commit Off khi thành công; nếu không, biểu diễn unknown/error và có đường đóng/reopen controller. Test hiện tại cố ý luôn cho Off thành công nên chưa phủ nhánh này.

### R06 — **Minor, còn M08:** zoom lỗi vẫn hiển thị giá trị chưa áp dụng

**Vị trí:** `lib/features/camera/data/camera_session.dart:288–308`.

`zoom` đổi trước await; catch chỉ debugPrint và break, không phục hồi last-applied zoom/báo người dùng. `_zoomInFlight` cũng là cờ chung cho mọi controller, không token theo generation. Tối thiểu giữ last-applied value và reconcile UI khi lỗi; test reject zoom và đổi controller khi zoom đang chờ. Đã bắt exception nên lỗi Future không bắt của review cũ được sửa, nhưng state sai chưa được sửa.

## 3. Xác minh riêng các quyết định / claim native

- **Q1:** layout Row/Column, nhãn 4:3/16:9 và allow-list portraitUp/landscapeLeft/Right đã có; preview dùng center-cover đúng ý đồ. Chưa bảo đảm orientation do R02; unit crop không chứng minh chung field-of-view preview/photo.
- **Q2:** Android minSdk 24 đúng; iOS chưa đúng baseline (R04).
- **Q3:** implementation đúng yêu cầu un-flip iOS/giữ Android và default không mirror. Source AVFoundation local `DefaultCamera.swift:150–163` đặt mirror cho **video output**; photo output được tạo riêng ở `:185,207`. Không dùng dòng video đó làm bằng chứng ảnh chụp chắc chắn mirror. Test chính sách chỉ kiểm tra giả định đầu vào; chưa có ảnh native chứng minh giả định, cũng chưa đủ cơ sở báo một bug double-flip đã tái hiện.
- **Q4:** pipeline lấy `takePicture`, decode/transform/encode JPEG, không render overlay vào ảnh. Chưa kiểm metadata trên ảnh thật.
- **Q5:** có 22 template, danh sách/ID ổn định theo năm ratio, cache theo ratio; không thấy lỗi vuông góc/circle/radial/portrait-proportion mới trong catalogue. `phi_spiral` ghép lưới phi toàn frame với spiral contain trong golden box: description nói “gần giao điểm”, không phải fixture chứng minh eye trùng phi-grid.
- **Gal 2.3.3 local:** Dart `lib/src/gal.dart:62–73` default false; Android `GalPlugin.java:47,175–187,206–211` phân biệt gate quyền và nhánh ghi; iOS `GalPlugin.swift:144–165` chọn addOnly/readWrite. Vì vậy M04/M05 được xác minh ở mức source chính phiên bản, không suy từ README latest. API 29 vẫn cần kiểm đường ghi thực tế, không chỉ `hasAccess`.

## 4. Cổng QA còn lại — chưa được thay bởi 78 test

1. Sửa R01–R03 và thêm regression test các interleaving nêu trên; chốt R04 trước chọn máy nghiệm thu. Build Android/iOS bằng toolchain thật, kiểm release/signing riêng.
2. Ma trận 2 iPhone + 2 Android; tối thiểu API 28/29/30+ cho đường lưu, camera có/không flash, front/back. Quyền camera/Photos lần đầu, từ chối, từ chối vĩnh viễn, đổi trong Settings, thu hồi khi chạy; iOS xác nhận add-only, không đòi đọc thư viện.
3. Khởi động ngay ở ngang trái/phải, sensor trễ, xoay ngang 180°, xoay lúc capture, background/resume trong init/capture/process/save, interruption cuộc gọi/runtime camera eviction. Không spinner vô hạn, không operation cũ tác động controller mới.
4. Chụp bảng chữ bất đối xứng front/back trên iOS/Android, cả hai hướng ngang, default không mirror; kiểm pixel/EXIF 1/3/6/8 và mirrored orientations. Đối chiếu chart preview–JPEG ở mọi ratio/zoom, sai lệch WYSIWYG theo BA ≤2%, tap-focus đúng vị trí.
5. Hết dung lượng ở process lẫn gallery, deny lưu, retry/bỏ đúng cùng ảnh; kill/restart lúc process/xin quyền/save; không mất ảnh chờ, không tự tạo bản sao, không tích file tạm. Kiểm shutter lúc settings đang restore chậm.
6. JPEG không overlay, metadata thực, offline/network; 100 lần chụp, bộ nhớ/nhiệt/FPS/p95 và vùng chạm/trợ năng trên máy thật. Chưa có số đo để kết luận đạt NFR.
