# BRD + SRS rút gọn — Camera hướng dẫn bố cục

- Phiên bản: 0.1 — bản đề xuất để Huy xác nhận, không phải cam kết phát hành.
- Vai trò soạn: AI 2 — Business Analyst & Tech Lead Reviewer.
- Đối tượng: chủ sản phẩm, thiết kế, Flutter developer, QA, nhóm AI sau này.
- Căn cứ: brief của Huy, quyết định kiến trúc AI 1, ảnh `../anh_example.jpg`.
- Quy ước: “phải” là điều kiện nghiệm thu; “đề xuất” là giả định cần duyệt.
- Tên app, thiết bị chuẩn và phiên bản OS tối thiểu chưa được chủ sản phẩm chốt.

## 1. Mục tiêu kinh doanh và phạm vi

### 1.1 Vấn đề và giá trị
- Người chụp phổ thông khó biết nên đặt chủ thể ở đâu trước khi bấm máy.
- App cung cấp khung hướng dẫn trực tiếp trên preview, không cần học lý thuyết dài.
- Giá trị MVP: chọn bố cục → căn khung → chụp → lưu ảnh sạch lên điện thoại.
- Hướng phát triển: AI gợi ý, không thay quyền quyết định của người chụp.
- Không hứa rằng dùng template sẽ luôn tạo ảnh đẹp hoặc phù hợp mọi cảnh.

### 1.2 Phân kỳ và MoSCoW
| Giai đoạn | Mức | Phạm vi |
|---|---|---|
| MVP | Must | Camera iOS/Android, preview, 9 nhóm template, bật/tắt overlay, chụp và lưu |
| MVP | Must | Đổi camera, zoom theo khả năng thiết bị, flash có kiểm tra hỗ trợ |
| MVP | Must | Quyền truy cập, lỗi có hướng khắc phục, offline, không upload ảnh |
| MVP | Must | Khung ảnh 4:3, giao diện dọc, yêu thích cục bộ, nhớ template gần nhất |
| MVP | Should | Lật/xoay biến thể bố cục; hỗ trợ ngang nếu không làm chậm bản MVP |
| MVP | Could | Giải thích ngắn, chỉ báo gợi ý cách đặt chủ thể thủ công |
| MVP | Won’t | AI thực, filter, video, đăng nhập, cloud, mạng xã hội, thu phí |
| Phase 2 | Must khi triển khai AI | Advisor on-device, xếp hạng bố cục, hướng dẫn dịch máy |
| Phase 2 | Should | Bật/tắt AI, kiểm soát tần suất, ổn định gợi ý, đánh giá chất lượng |
| Phase 3 | Candidate | Filter, thêm tỉ lệ ảnh, template cá nhân, chia sẻ ảnh do người dùng chủ động |
| Phase 3 | Candidate | Bộ template mở rộng, editor nhẹ; cần BRD riêng trước khi cam kết |
- Must là cổng phát hành; Should/Could bị bỏ phải ghi rõ trong release notes.
- Ảnh mẫu là tham khảo hành vi và phân cấp thị giác, không yêu cầu sao chép thương hiệu.
- Nhãn “travel/Name” trong ảnh không đồng nghĩa phải có kho ảnh hoặc cộng đồng.

### 1.3 Thước đo thành công đề xuất
- Người thử mới hoàn thành chọn template và chụp/lưu mà không cần hỗ trợ: ≥ 8/10 người.
- Cả iOS và Android vượt toàn bộ acceptance criteria Must trên thiết bị thật đã thống nhất.
- 100% ảnh kiểm thử mặc định không chứa đường overlay hoặc thành phần giao diện.
- Không có kết nối truyền ảnh/frame trong phiên sử dụng offline và kiểm tra mạng.
- Các con số là mục tiêu sản phẩm, không phải kết quả đã đo.

## 2. Persona và luồng chính

| Persona | Nhu cầu | Bối cảnh |
|---|---|---|
| Huy / người mới chụp | Có hướng dẫn rõ, ít thao tác | Chụp đồ uống, người thân, đời thường |
| Người đi du lịch | Đổi nhanh bố cục cảnh vật, đường dẫn | Một tay, ánh sáng ngoài trời, có thể mất mạng |
| Người sáng tạo nội dung nhỏ | Canh chủ thể nhất quán | Chụp nhiều ảnh sản phẩm hoặc chân dung liên tiếp |
- Không giả định người dùng biết golden ratio, tiêu cự hay thuật ngữ nhiếp ảnh.
- Luồng thành công: mở app → cấp quyền camera → thấy preview 4:3 → chọn template.
- Tiếp theo: căn chủ thể → tùy chọn zoom/flash → chụp → nhận xác nhận lưu.
- Luồng khác: từ chối quyền → xem lý do/cách bật lại → quay lại và thử tiếp.
- Lưu thất bại không được hiển thị thành công; phải có nút thử lưu lại hoặc hủy.

## 3. User stories và acceptance criteria

### US-01 — Mở camera [Must, MVP]
- Là người chụp, tôi muốn thấy hình camera để căn bố cục ngay.
- Given đã cấp quyền và camera khả dụng; When mở app; Then preview hiển thị, không méo hình.
- Given lần đầu sử dụng; When vào màn chụp; Then giải thích ngắn rồi yêu cầu quyền camera.
- Given chưa có camera khả dụng; When khởi tạo; Then báo lỗi dễ hiểu và cho thử lại.

### US-02 — Chọn và bật/tắt overlay [Must, MVP]
- Là người mới, tôi muốn đổi khung mà không rời preview.
- Given preview hoạt động; When chọn thumbnail; Then tên và trạng thái chọn cập nhật cùng overlay.
- Given đang bật khung; When tắt overlay; Then đường hướng dẫn biến mất, camera vẫn chạy.
- Given bật lại; When hiển thị; Then khôi phục template đang chọn, không reset zoom.
- Given mở lần đầu; When chưa có lựa chọn lưu; Then mặc định rule of thirds, overlay bật.

### US-03 — Chụp ảnh sạch [Must, MVP]
- Là người dùng, tôi muốn ảnh chụp không chứa khung hướng dẫn.
- Given camera sẵn sàng; When nhấn nút chụp; Then tạo đúng một ảnh và có phản hồi thao tác.
- Given đang chụp/lưu; When chạm nhiều lần; Then không tạo tác vụ trùng hoặc treo app.
- Given overlay đang bật; When xem ảnh đầu ra; Then không có overlay, thumbnail hoặc nút UI.
- Given flash bật và thiết bị hỗ trợ; When chụp; Then áp dụng đúng chế độ đã chọn.

### US-04 — Lưu ảnh và phục hồi lỗi [Must, MVP]
- Là người dùng, tôi muốn ảnh xuất hiện trong thư viện của điện thoại.
- Given được phép lưu và đủ dung lượng; When chụp xong; Then lưu JPEG và báo thành công.
- Given lưu lỗi hoặc quyền bị từ chối; When thao tác kết thúc; Then báo lý do, không báo đã lưu.
- Given có ảnh chờ lưu; When chọn thử lại sau khi khắc phục; Then lưu ảnh đó, không chụp lại.
- Given thử lưu lại nhiều lần; When có lần đã thành công; Then không tạo bản sao ngoài ý muốn.
- Given hủy ảnh chờ; When xác nhận hủy; Then xóa bản tạm do app tạo.

### US-05 — Đổi camera [Must, MVP]
- Là người chụp, tôi muốn chuyển giữa camera trước và sau.
- Given có hai hướng camera; When đổi; Then preview mới hoạt động và giữ template yêu thích.
- Given chỉ có một hướng; When xem điều khiển; Then nút đổi bị ẩn hoặc vô hiệu hóa có lý do.
- Given chuyển camera; When hoàn tất; Then zoom/flash được xác thực lại theo camera mới.
- Given camera trước; When chụp; Then preview và ảnh lưu cùng chính sách mirror tại mục 6.

### US-06 — Zoom an toàn [Must, MVP]
- Là người dùng, tôi muốn thay đổi độ gần của khung hình.
- Given camera báo dải zoom; When chọn mức; Then zoom được giới hạn trong dải được hỗ trợ.
- Given không hỗ trợ 0.5x hoặc 3x; When mở UI; Then không có nút hứa mức không khả dụng.
- Given nhấn 1x; When camera cho phép; Then trở về mức mặc định được xác định cho camera đó.
- Given zoom thay đổi; When vẽ overlay; Then khung vẫn gắn đúng vùng ảnh, không dịch sai.

### US-07 — Điều khiển flash [Must, MVP]
- Là người chụp, tôi muốn bật hoặc tắt flash nếu camera hỗ trợ.
- Given camera hỗ trợ; When chọn Off/On; Then trạng thái thể hiện rõ và áp dụng lần chụp tới.
- Given thiết bị không hỗ trợ; When mở màn chụp; Then flash bị ẩn hoặc vô hiệu hóa.
- Given lệnh flash lỗi; When xử lý; Then báo ngắn, trả trạng thái thực, vẫn có thể chụp không flash.
- Auto/torch không thuộc Must; chỉ thêm sau khi có kiểm chứng trên cả hai nền tảng.

### US-08 — Khung ảnh 4:3 và phép ánh xạ [Must, MVP]
- Là người dùng, tôi muốn căn khung nhìn thấy tương ứng với ảnh lưu.
- Given giao diện dọc; When chụp; Then ảnh có tỉ lệ rộng:cao là 3:4, nhãn chế độ là 4:3.
- Given cảm biến có tỉ lệ khác; When hiển thị; Then dùng cùng phép crop cho preview và ảnh lưu.
- Given chụp bảng kiểm chuẩn; When đối chiếu; Then vị trí tương đối sai lệch ≤ 2% mỗi chiều.
- Given có vùng đen/điều khiển; When vẽ; Then không vẽ khung vào vùng ngoài ảnh thực.

### US-09 — Yêu thích và ghi nhớ [Must, MVP]
- Là người dùng, tôi muốn gọi lại bố cục thường dùng.
- Given template đang chọn; When chạm tim; Then bật/tắt yêu thích và cập nhật thumbnail tương ứng.
- Given đã lưu lựa chọn; When đóng/mở app; Then giữ danh sách yêu thích và template gần nhất.
- Given dữ liệu cục bộ lỗi; When khởi động; Then dùng mặc định an toàn, không chặn camera.
- Yêu thích áp dụng cho template, không phải tự động đánh dấu ảnh trong Photos/Gallery.

### US-10 — Quyền và gián đoạn [Must, MVP]
- Là người dùng, tôi muốn kiểm soát quyền truy cập mà không làm app bị treo.
- Given từ chối quyền camera; When quay lại app; Then không lặp hộp thoại liên tục.
- Given cần chỉnh trong Settings; When chạm hướng dẫn; Then có đường mở cài đặt phù hợp.
- Given app vào nền hoặc camera bị chiếm; When trở lại; Then phục hồi hoặc báo lỗi có nút thử lại.
- Given quyền bị thu hồi khi app đang mở; When thao tác camera/lưu; Then xử lý không crash.

### US-11 — Biến thể bố cục [Should, MVP]
- Là người chụp, tôi muốn đưa điểm nhấn sang phía khác.
- Given template có biến thể; When chọn lật/xoay; Then chỉ hình học khung thay đổi, không lật ảnh camera.
- Given biến thể đã chọn; When chụp; Then ảnh sạch vẫn đúng chiều và crop hiện tại.
- Given template không có biến thể; When xem UI; Then không có điều khiển gây hiểu nhầm.

### US-12 — Giải thích nhanh [Could, MVP]
- Là người mới, tôi muốn biết nên đặt chủ thể thế nào.
- Given chọn một template; When xem trợ giúp; Then thấy một câu mô tả ngắn bằng tiếng Việt.
- Given đóng trợ giúp; When quay về; Then template và camera giữ nguyên.

### US-13 — AI gợi ý không ép buộc [Must, Phase 2]
- Là người chụp, tôi muốn nhận gợi ý nhưng vẫn tự quyết định khung.
- Given AI bật và đủ tự tin; When phân tích; Then đưa tối đa ba template có lý do ngắn.
- Given người dùng chọn thủ công; When có gợi ý mới; Then không tự đổi template.
- Given AI tắt/lỗi/không chắc; When tiếp tục chụp; Then toàn bộ chức năng MVP vẫn dùng được.
- Given AI bật; When theo dõi kết nối; Then không truyền frame, ảnh hoặc embedding ra mạng.

## 4. Catalogue template MVP và mô tả hình học

### 4.1 Quy ước chung
- Tọa độ chuẩn hóa `(x,y)` trong `[0,1]`, gốc trái trên của vùng ảnh sau crop.
- X tăng sang phải, Y tăng xuống dưới; pixel UI không được ghi cứng trong template.
- Các template chỉ là chỉ dẫn; không kiểm tra bắt buộc chủ thể phải nằm trong khung.
- Nét chính liền, vùng đặt chủ thể nét đứt; màu/độ dày phải rõ trên sáng và tối.
- Vùng gợi ý là đường viền, không tô kín che cảnh; không hiển thị đồng thời mọi template.
- Một template có thể kết hợp nhiều primitive nhưng phải có ý nghĩa bố cục duy nhất.

| ID | Template | Hình học cơ sở và hướng dẫn |
|---|---|---|
| T01 | Rule of thirds | Đường dọc x=1/3,2/3; ngang y=1/3,2/3; đặt điểm nhấn gần giao điểm |
| T02 | Golden ratio / phi grid | Dọc x≈0.382,0.618; ngang y≈0.382,0.618; bố cục tập trung gần vùng vàng |
| T03 | Golden spiral | Đường xoắn logarit với bán kính tăng φ mỗi 90°; điểm cuộn là điểm nhấn |
| T04 | Center / symmetry | Trục x=0.5 và y=0.5; tâm (0.5,0.5); đặt chủ thể giữa hoặc cân hai phía |
| T05 | Diagonal | Đường từ (0,1) đến (1,0); biến thể đường chéo còn lại; căn cạnh/hướng chuyển động |
| T06 | Triangle | Đỉnh (0.5,0.2),(0.15,0.8),(0.85,0.8); nối kín nét đứt; nhóm ba điểm nhấn |
| T07 | Leading lines | Hai đoạn từ (0.08,1),(0.92,1) hội tụ (0.5,0.35); gợi ý đường dẫn vào cảnh |
| T08 | Frame-in-frame | Khung chữ nhật x=0.15..0.85,y=0.15..0.85; dùng cửa/cành cây bao chủ thể |
| T09 | Portrait / headroom | Khung x=0.3..0.7,y=0.12..0.88; đường mắt y=0.3, giới hạn đỉnh đầu y=0.15 |
- Golden spiral: φ≈1.618; đây là lựa chọn hình học sản phẩm, không dùng hình xoáy tùy ý.
- Đường spiral phải được tạo trong không gian đẳng hướng theo kích thước ảnh thực.
- Tịnh tiến/xoay và scale đồng nhất để nằm trong vùng ảnh; không kéo X/Y độc lập.
- Lưu điểm mẫu đã chuẩn hóa cho tỉ lệ 4:3; có fixture hình học để QA đối chiếu.
- Nếu bổ sung tỉ lệ ảnh, tái tạo spiral theo tỉ lệ đó thay vì kéo méo dữ liệu có sẵn.
- T09 là khung chân dung tham khảo, không phải nhận diện khuôn mặt trong MVP.
- Hướng mặc định của từng template ở bảng là bắt buộc; biến thể bổ sung thuộc US-11.
- Không yêu cầu sao chép bộ đường ghép nhiều lớp trong ảnh mẫu thành template thứ mười.

## 5. Yêu cầu UI và trạng thái
- Preview là vùng chính; overlay không bắt sự kiện khiến nút camera không bấm được.
- Thanh thumbnail ngang thể hiện tên ngắn, hình khung, trạng thái chọn và yêu thích.
- Mỗi thumbnail dùng hình minh họa đóng gói sẵn, không cần tải ảnh từ Internet.
- Nút chụp tròn ở dưới; đổi camera/flash/tỉ lệ phải dễ tìm nhưng không che chủ thể.
- Nhãn 4:3 ở MVP là chỉ báo cố định; không giả là menu có nhiều tỉ lệ.
- Các mức zoom gợi ý như 0.5/1.5/2/3 chỉ hiện khi ánh xạ khả dụng đã được xác minh.
- Mức dưới 1x cần camera/ống kính tương ứng; không hứa zoom siêu rộng bằng nội suy.
- Không đặt nút filter hoạt động giả; ẩn hoàn toàn tính năng ngoài phạm vi.
- Các trạng thái: initializing, ready, capturing, saving, permissionDenied, recoverableError.
- Khi capturing/saving, vô hiệu hóa thao tác đổi camera và chụp tiếp; có trạng thái tiến trình.
- Khi lỗi lưu, giữ tối đa một ảnh chờ; chỉ cho chụp tiếp sau lưu thành công hoặc hủy.
- Sau sự cố khởi động lại, phát hiện ảnh tạm hợp lệ và hỏi thử lưu/hủy; không tự tạo bản sao.
- Điều khiển phải có nhãn trợ năng; vùng chạm tối thiểu đề xuất 44pt iOS / 48dp Android.
- Không dùng màu làm dấu hiệu duy nhất; phải có icon/check/text để biểu thị trạng thái.
- Giao diện MVP tiếng Việt; tên template có thể kèm thuật ngữ tiếng Anh quen thuộc.

## 6. SRS kỹ thuật và dữ liệu
- Kiến trúc đã chọn: Flutter/Dart; plugin `camera`; overlay bằng `CustomPainter`.
- Camera service quản lý khả năng thiết bị, lifecycle, zoom, flash, capture; không chứa AI.
- Overlay renderer chỉ nhận template và phép biến đổi viewport; không đọc dữ liệu camera.
- Template repository đọc dữ liệu Dart/JSON có kiểm tra schema và version.
- Không cần backend, tài khoản hay khóa API để hoàn thành luồng MVP.
- Model template tối thiểu: id ổn định, version, tên, hướng dẫn, nhóm, primitives, biến thể.
- Primitive: line/polyline/rect/path; tọa độ chuẩn hóa, loại nét, vai trò guide/subject.
- Chặn tọa độ ngoài miền, path không hợp lệ; fallback T01 nếu template bị hỏng.
- Preference cục bộ: templateId, biến thể, overlayVisible, favoriteIds; không lưu frame.
- Tách metadata yêu thích khỏi model đóng gói để có thể cập nhật bộ template sau này.
- Cùng một phép ánh xạ phải quản lý sensor rotation, preview crop, mirror và vùng overlay.
- MVP dọc: khóa hướng giao diện; vẫn xử lý orientation metadata để ảnh không nằm ngang sai.
- Chính sách đề xuất: camera trước preview mirror; ảnh lưu mirror như preview, có kiểm thử chữ.
- Nếu Huy muốn ảnh trước không mirror, phải đổi chính sách và cập nhật US-05 trước triển khai.
- JPEG dùng độ phân giải ổn định cao nhất đáp ứng ngân sách hiệu năng trên thiết bị chuẩn.
- Tỉ lệ/crop là cam kết; số megapixel cụ thể không hứa đồng nhất giữa các thiết bị.
- Không chủ động ghi GPS; không xin vị trí; loại metadata nhạy cảm nếu pipeline tạo ra.
- Bản tạm nằm trong sandbox; xóa sau lưu/hủy, không đưa vào log hoặc analytics.
- Chính sách ảnh tạm tồn đọng đề xuất: hỏi phục hồi, tự dọn sau 24 giờ nếu không xử lý.

## 7. Yêu cầu phi chức năng và quyền

### 7.1 Hiệu năng và cách đo
- NFR-01: preview có overlay đạt trung bình ≥ 30fps trong phiên 60 giây ở ánh sáng đủ.
- Đo trên thiết bị thật, profile/release, không dùng FPS emulator hoặc debug làm kết luận.
- Ma trận nghiệm thu tối thiểu: hai iPhone và hai Android, gồm máy cấu hình thấp nhất được hỗ trợ.
- Ghi riêng FPS nguồn camera và thời gian render UI; không suy ra FPS camera từ animation Flutter.
- NFR-02: p95 thời gian frame UI/overlay ≤ 33.3ms; không dựng lại toàn bộ preview mỗi frame.
- NFR-03: đổi overlay phản hồi p95 ≤ 100ms; khởi tạo preview warm p95 ≤ 2 giây.
- NFR-04: chụp đến xác nhận lưu p95 ≤ 3 giây khi đủ quyền/dung lượng, flash tắt, máy không quá nhiệt.
- Mỗi phép đo p95 cần ≥ 30 lần/thiết bị; ghi điều kiện, phiên bản build và kết quả thô.
- Thiếu sáng/quá nhiệt có thể giảm FPS nguồn; phải ghi rõ giới hạn, không quảng cáo đảm bảo tuyệt đối.
- NFR-05: chạy liên tục 15 phút và 100 lần chụp không crash, không tăng bộ nhớ không giới hạn.

### 7.2 Quyền và quyền riêng tư
- NFR-06: xin quyền đúng thời điểm, lý do tiếng Việt; không xin microphone cho app chỉ chụp ảnh.
- iOS: khai báo lý do camera `NSCameraUsageDescription`; quyền lưu add-only dùng khóa tương ứng [S1,S2].
- iOS: ưu tiên `NSPhotoLibraryAddUsageDescription`; không xin đọc cả thư viện chỉ để thêm ảnh [S2].
- Android: khai báo/yêu cầu CAMERA; chỉ mở camera sau khi được chấp thuận.
- Android 10+: lưu ảnh do app tạo qua MediaStore, không cần quyền lưu trữ rộng cho ảnh app sở hữu [S3].
- Không xin `READ_MEDIA_IMAGES` hoặc quyền “all files” cho luồng chỉ chụp/lưu của MVP [S3].
- OS tối thiểu được quyết định sau spike thiết bị; không mặc định hỗ trợ Android cũ cần quyền legacy.
- NFR-07: hoạt động đầy đủ ở chế độ máy bay sau cài đặt; template và tài nguyên nằm trong gói app.
- NFR-08: không upload ảnh/frame/embedding; không tích hợp SDK quảng cáo hoặc analytics ảnh.
- Nhật ký chỉ có mã lỗi kỹ thuật; không ghi dữ liệu hình, tên file nhạy cảm hoặc khuôn mặt.
- Thư viện hệ thống có thể đồng bộ bằng tài khoản của người dùng; đó không phải upload do app thực hiện.
- Bảng thông tin riêng tư phải phân biệt rõ lưu cục bộ của app và đồng bộ Photos/Gallery của OS.
- Nếu tương lai thêm tính năng mạng, cần yêu cầu và chấp thuận riêng; không sửa ngầm nguyên tắc này.

### 7.3 Độ bền và bảo trì
- NFR-09: không crash khi hết dung lượng, camera bị chiếm, bị thu hồi quyền hoặc xoay thiết bị.
- NFR-10: tách UI/camera/template/advisor; unit test hình học không cần truy cập phần cứng.
- Pin phiên bản dependencies trong triển khai; kiểm chứng hỗ trợ OS thực trước khi chốt release.
- Lifecycle do app quản lý rõ ràng; khởi tạo/giải phóng/phục hồi camera theo tài liệu plugin [S1].

## 8. Hợp đồng Phase 2 — CompositionAdvisor
- MVP chỉ chuẩn bị interface và trạng thái “không có gợi ý”; không giả lập AI để quảng cáo tính năng.
- Engine khả dụng tương lai: TFLite hoặc Google ML Kit; chọn sau spike chất lượng/tương thích.
- Thư viện nhận diện chỉ là đầu vào; ranking bố cục và hướng dịch cần logic/model riêng.
- Input: frame giảm mẫu trong RAM, timestamp, frameId, rotation, mirror, kích thước ảnh và crop transform.
- Context: camera trước/sau, zoom, template hiện tại, catalogue hỗ trợ, chế độ portrait/landscape.
- Output: danh sách tối đa ba {templateId, confidence 0..1, reasonCode}, timestamp và frameId.
- Output tùy chọn: subject boxes chuẩn hóa sau crop, điểm mục tiêu, moveLeft/Right/Up/Down hoặc hold.
- “Move” phải chỉ chuyển động của điện thoại trong hệ tọa độ màn hình, không nhập nhằng với chủ thể.
- Có trạng thái noSubject/lowConfidence/unavailable; không ép sinh gợi ý khi không đủ bằng chứng.
- Ngưỡng tin cậy được hiệu chỉnh bằng bộ đánh giá có đồng ý sử dụng, không mặc định 0.5 là đủ tốt.
- NFR-AI-01: on-device toàn bộ pipeline; không lưu frame/embedding vào đĩa và không upload.
- NFR-AI-02: lấy mẫu tối đa 5fps; chỉ một inference đang chạy; bỏ frame cũ, không tạo hàng đợi tăng dần.
- NFR-AI-03: p95 từ nhận frame đến gợi ý ≤ 300ms trên thiết bị AI chuẩn; kết quả quá 500ms bị bỏ.
- NFR-AI-04: gợi ý mới ổn định ít nhất ba kết quả liên tiếp trước khi hiển thị thay thế.
- NFR-AI-05: vẫn đáp ứng preview ≥ 30fps; khi nóng/chậm, giảm tần suất hoặc tắt advisor có thông báo.
- AI mặc định tắt cho đến khi người dùng bật; không chặn nút chụp hoặc thay template tự động.
- Model đầu tiên đóng gói offline; tải model về sau chỉ khi có thiết kế mạng riêng được duyệt.
- Trước phát hành AI: thống nhất tập cảnh, tiêu chí top-3 phù hợp và ngưỡng chất lượng với Huy.
- Không nhận diện danh tính, suy luận nhạy cảm hoặc lưu hồ sơ người được chụp.

## 9. Rủi ro và câu hỏi cần xác nhận

| Rủi ro | Ảnh hưởng | Biện pháp / người chốt |
|---|---|---|
| Crop/rotation/mirror không thống nhất | Căn đúng preview nhưng ảnh sai vị trí | Fixture và test bảng chuẩn; Tech Lead |
| Thiết bị không có ultrawide/flash | Nút 0.5x/flash gây hiểu nhầm | Capability-first, ẩn mức không hỗ trợ; Mobile |
| Nhiệt/thiếu sáng/AI quá tải | FPS thấp, pin hao | Benchmark, giảm tải advisor; Mobile + AI |
| Quyền lưu hoặc dung lượng lỗi | Mất ảnh, báo thành công sai | Ảnh chờ + retry/idempotency; Mobile + QA |
| Template bị hiểu là chỉnh ảnh tự động | Lệch kỳ vọng | Giải thích đây là khung hướng dẫn; Product |
- Q1. Huy chấp thuận MVP chỉ 4:3, giao diện dọc và chưa có filter/AI chứ?
- Q2. iOS/Android tối thiểu và bốn máy thật nào sẽ dùng để nghiệm thu?
- Q3. Camera trước lưu ảnh mirror như preview hay ảnh không mirror?
- Q4. Có chốt lưu JPEG sạch vào thư viện, không xuất ảnh kèm overlay không?
- Q5. Bộ chín template và ưu tiên yêu thích có đủ cho bản đầu, hay đổi mục nào?
- Các lựa chọn đề xuất trong tài liệu chỉ thành baseline sau khi Huy xác nhận năm câu trên.

## 10. Definition of Done — MVP
- [ ] Huy duyệt phạm vi và các quyết định mở; ma trận thiết bị/OS được ghi rõ trong nghiệm thu.
- [ ] Tất cả US Must (US-01..US-10) vượt Given/When/Then trên iOS và Android thật.
- [ ] Đủ T01..T09, thumbnail/tên đúng; đường hình học và normalize có unit/golden test.
- [ ] Chọn/bật/tắt overlay không dừng camera; quyền, zoom và flash phản ánh khả năng thật.
- [ ] Ảnh JPEG sạch, 4:3 đúng chiều; crop/mirror đạt sai số US-08; không chứa đường guide.
- [ ] Lưu thư viện thành công được đọc lại bằng công cụ QA hệ thống; retry không tạo ảnh trùng.
- [ ] Từ chối/thu hồi quyền, hết dung lượng, vào nền, đổi camera và lỗi khởi tạo đều có test.
- [ ] NFR-01..NFR-05 có số đo thật và điều kiện đo; không lấy cảm nhận mượt làm bằng chứng.
- [ ] Chạy máy bay đủ luồng; kiểm tra mạng xác nhận không có truyền ảnh/frame/embedding.
- [ ] Preference/yêu thích tồn tại sau restart; ảnh tạm được phục hồi/dọn theo chính sách.
- [ ] Không xin quyền không cần thiết; nội dung giải thích quyền khớp hành vi app.
- [ ] Interface advisor tách biệt; chưa có AI vẫn build và dùng đủ camera/template/capture.
- [ ] Không còn lỗi blocker/critical; Should/Could chưa làm và giới hạn phần cứng được công bố.
- [ ] Có bản cài thử iOS/Android, hướng dẫn chạy và bằng chứng QA bàn giao; chưa đồng nghĩa lên store.

## 11. Nguồn kỹ thuật đối chiếu
- Nguồn chỉ phục vụ kiểm chứng nền tảng; thông số nghiệm thu trong tài liệu là yêu cầu đề xuất.
- [S1] Flutter camera, README chính chủ: `https://github.com/flutter/packages/blob/main/packages/camera/camera/README.md`
- [S2] Apple, quyền thêm ảnh: `https://developer.apple.com/documentation/BundleResources/Information-Property-List/NSPhotoLibraryAddUsageDescription`
- [S3] Android, shared media: `https://developer.android.com/training/data-storage/shared/media`
