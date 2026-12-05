# Báo cáo kiểm thử thực tế SportHub

Ngày thực hiện: **26/11/2026**, múi giờ Asia/Bangkok (UTC+7).

## Kết quả chính

- **34 test case: 33 PASS, 1 FAIL (97,06%).**
- Tất cả luồng chức năng được yêu cầu trong hai ảnh đều có test thực tế và đạt: đăng ký, đăng nhập hợp lệ, tìm sân, đặt sân, chống trùng lịch, hủy booking, owner/admin duyệt, admin từ chối, tạo/tham gia trận, cập nhật kết quả/Elo, kết bạn, nhắn tin và xem thông báo.
- Ca không đạt là **TC04 – sai mật khẩu trả HTTP 400 thay vì HTTP 401 theo tiêu chí của bộ test**. API vẫn chặn đăng nhập và không cấp JWT. Đây là điểm cần thống nhất API contract, không phải bằng chứng vượt qua xác thực.
- Không thay đổi source ứng dụng trong đợt test. Không kiểm thử trên dữ liệu demo đang sử dụng.

## Môi trường và phương pháp

Phiên bản: `origin/main` tại commit `288bb7356cfca2b4eb58515e891435d9713a7ea2` (đã chứa thay đổi của `feat/real-world-usecases`). Build và khởi động snapshot thành công. Checkout làm việc hiện tại và các sửa đổi chưa commit được giữ nguyên.

API: `http://127.0.0.1:18081`. Database: `SportHub_ReportTest_20261126`, SQL Server 2025 Express LocalDB 17.0.4025.3. Runtime .NET 10.0.12, ứng dụng net8.0 với RollForward. Test driver: PowerShell 7, HTTP request thật; dữ liệu lưu bằng EF Core vào SQL Server thật.

Mỗi test kiểm tra HTTP status và các điều kiện dữ liệu ghi trong cột Expected. Các bước đọc lại booking, tin nhắn, thông báo và leaderboard đối chiếu dữ liệu đã lưu. File `database-evidence.txt` xác minh thêm dữ liệu SQL sau cùng. Response cho cả bước setup và test được lưu theo thứ tự trong `http-evidence.json`; JWT được che.

Dữ liệu của lần chạy: Player A `id=2`, Player B `id=3`, Owner `id=4`, sân `id=15`, trận `id=1`. Booking tạo cho ngày 03/12/2026, giá 200.000 đồng/giờ. Mỗi lần chạy lại sinh email riêng.

**Lưu ý fixture thời gian:** sau khi kiểm tra việc chặn gửi tỷ số trước trận, chỉ ngày của trận test được đổi về hôm qua bằng SQL. Các API đề xuất tỷ số, xác nhận và tính Elo sau đó chạy thật. Không đổi Elo/tỷ số bằng SQL, không chờ scheduler hoặc mô phỏng trôi qua thời gian thực.

## Bảng kết quả đầy đủ

Các ca trả HTTP 400/401/403 vẫn PASS khi mục tiêu là từ chối một yêu cầu không hợp lệ. Cột HTTP là mã thực tế nhận được.

| ID | Test case | Expected result | Actual result | HTTP status | Pass / Fail |
|---|---|---|---|---|---|
| TC01 | Register account | 201; CUSTOMER account created with JWT | userId=2; role=CUSTOMER; JWT present=True | 201 | PASS |
| TC02 | Login | 200; JWT authenticates GET /auth/me | JWT present=True; userId=2 | 200 | PASS |
| TC03 | Use issued JWT | 200; authenticated profile is Player A | id=2; role=CUSTOMER | 200 | PASS |
| TC04 | Reject incorrect password | 401; no JWT | Invalid email or password | 400 | FAIL |
| TC05 | Reject duplicate email | 400 or 409; no second account | Email is already registered | 400 | PASS |
| TC06 | Require authentication | 401 without JWT | Anonymous request to own bookings | 401 | PASS |
| TC07 | Deny player admin access | 403 | Player requested admin user list | 403 | PASS |
| TC08 | Search fields | 200; search returns the matching test field | Returned ids=15; expected fieldId=15 | 200 | PASS |
| TC09 | Create booking | 201; PENDING; total price 200000 | bookingId=1; status=PENDING; totalPrice=200000 | 201 | PASS |
| TC10 | Reject overlapping booking | 400; overlapping request rejected | Selected time slot is already booked | 400 | PASS |
| TC11 | Deny cancelling another player booking | 403; booking remains PENDING | You are not allowed to cancel this booking | 403 | PASS |
| TC12 | Owner confirms booking | 200; CONFIRMED | bookingId=1; status=CONFIRMED | 200 | PASS |
| TC13 | Cancel booking | 200; CANCELLED | bookingId=1; status=CANCELLED | 200 | PASS |
| TC14 | Reuse cancelled time slot | 201; PENDING on released slot | replacementId=2; status=PENDING | 201 | PASS |
| TC15 | Admin confirms booking | 200; CONFIRMED | id=2; status=CONFIRMED | 200 | PASS |
| TC16 | Admin rejects booking | 200; CANCELLED; reason saved | id=3; status=CANCELLED; reason=Report: field maintenance | 200 | PASS |
| TC17 | Booking persistence and isolation | 200; rejected booking remains CANCELLED; no Player B booking | Own ids=3,1; rejected state=CANCELLED | 200 | PASS |
| TC18 | Create match | 201; OPEN ranked match with host participant | id=1; status=OPEN; ranked=True | 201 | PASS |
| TC19 | Join match | 200; MATCHED; Player B joins | status=MATCHED; participants=2,3 | 200 | PASS |
| TC20 | Reject score before match starts | 400 | Chưa tới giờ thi đấu, chưa thể nhập tỉ số. | 400 | PASS |
| TC21 | Propose match result | 200; PENDING_CONFIRMATION with score 3-1 | scoreStatus=PENDING_CONFIRMATION; proposed=3-1 | 200 | PASS |
| TC22 | Reject self-confirming result | 400; submitter cannot confirm own score | Người gửi tỉ số không thể tự xác nhận; cần đối thủ xác nhận. | 400 | PASS |
| TC23 | Opponent confirms result | 200; COMPLETED; confirmed score 3-1 | status=COMPLETED; scoreStatus=CONFIRMED; score=3-1 | 200 | PASS |
| TC24 | Update sport Elo | 200; equal initial 1000 becomes 1016 / 984; 1 match each | A Elo=1016, matches=1; B Elo=984, matches=1 | 200 | PASS |
| TC25 | Reject duplicate score confirmation | 400; no second finalization | Trận đấu hiện không có tỉ số đang chờ xác nhận. | 400 | PASS |
| TC26 | Deny chat before friendship | 403 | Hai tài khoản cần chấp nhận kết bạn trước khi trò chuyện. | 403 | PASS |
| TC27 | Send friend request | 200; PENDING request created | requestId=1; status=PENDING | 200 | PASS |
| TC28 | Deny unrelated friend acceptance | 403 | Bạn không thể xử lý lời mời này. | 403 | PASS |
| TC29 | Accept friend request | 204 | Recipient accepts request | 204 | PASS |
| TC30 | Send message | 200; message id and original content | messageId=1; sender=2; content=Report 1795673729276: need one more player at 18:00 | 200 | PASS |
| TC31 | Read persisted message as recipient | 200; same message id/content | Message ids=1 | 200 | PASS |
| TC32 | View notifications | 200; BOOKING, FRIEND_REQUEST and CHAT_MESSAGE notifications present | Count=5; categories=CHAT_MESSAGE,FRIEND_REQUEST,MATCH,MATCH,BOOKING | 200 | PASS |
| TC33 | Mark notification read | 204 | notificationId=10 | 204 | PASS |
| TC34 | Persist read notification state | 200; isRead=true | isRead=True | 200 | PASS |

## Đối soát dữ liệu cuối cùng

- Booking `1`: CANCELLED; booking `2`: CONFIRMED; booking `3`: CANCELLED với lý do `Report: field maintenance`. Yêu cầu đặt trùng không tạo booking thứ tư ở sân test.
- Match `1`: COMPLETED, score_status CONFIRMED, tỷ số 3–1.
- Player A: Elo FOOTBALL 1016, 1 trận, 1 thắng. Player B: Elo FOOTBALL 984, 1 trận, 1 thua. SQL đọc sau cả lần xác nhận lặp cho thấy không cộng Elo thêm lần nữa.
- Friend request `1`: ACCEPTED, từ user 2 đến user 3.
- Message `1`: lưu sender user 2 và đúng nội dung; user 3 đọc lại được qua API.
- Notification `10`: user 3, CHAT_MESSAGE, is_read=1 sau thao tác đánh dấu đã đọc.

## Nhận xét cần đưa vào báo cáo

**TC04 – khác biệt mã lỗi xác thực (mức thấp, cần thống nhất contract):** Gửi POST `/api/auth/login` với email đã đăng ký và mật khẩu sai. Expected của bộ test: 401, không token. Actual: 400, message `Invalid email or password`, không token. `AuthService.LoginAsync` ném `ArgumentException`; `ApiExceptionMiddleware` ánh xạ exception này sang 400. Vì vậy hành vi từ chối đúng, nhưng mã trả về khác tiêu chí test. Đề xuất thống nhất mã 401 cho credentials không hợp lệ; không đổi mapping mọi `ArgumentException` sang 401 vì còn dùng cho validation. Nếu nhóm quyết định 400 là contract chính thức thì sửa tài liệu/tiêu chí có lý do, không tự đổi FAIL thành PASS sau khi chạy mà không ghi nhận.

## Giới hạn kết luận

Đợt này là **kiểm thử chức năng API/integration và một số kiểm tra phân quyền**, không phải unit test hay E2E trình duyệt. Kết quả không chứng minh toàn bộ phần mềm không còn lỗi.

Chưa kiểm tra Google OAuth bằng tài khoản thật, giao diện responsive/UX, upload ảnh/tài liệu, tất cả tổ hợp role, bảo mật toàn diện, request đồng thời tranh cùng slot, tải lớn, background expiry/auto-confirm, hoặc migration nâng cấp từ database cũ. Database trong lần chạy là database test được tạo mới.

`ElapsedMs` trong CSV/JSON là thời gian từng request ở một lần chạy local tuần tự, có ảnh hưởng của warm-up. Đây không phải load test, SLA hoặc số liệu chứng minh hiệu năng production.

## Đoạn tóm tắt có thể dùng trong báo cáo môn học

> Nhóm đã thực hiện 34 ca kiểm thử API trên phiên bản SportHub commit 288bb73 với database SQL Server độc lập. Kết quả đạt 33/34 ca (97,06%). Các luồng đăng ký, đăng nhập hợp lệ, tìm sân, đặt/hủy/duyệt booking, từ chối lịch trùng, tạo và tham gia trận, xác nhận kết quả và cập nhật Elo, kết bạn, tin nhắn và thông báo đều đạt trong phạm vi kịch bản đã chạy. Một ca không đạt do mã HTTP khi nhập sai mật khẩu là 400 thay vì 401 theo tiêu chí kiểm thử; hệ thống vẫn từ chối xác thực. Kiểm thử Elo sử dụng dữ liệu ngày trận đã qua được chuẩn bị riêng. Kết quả này phản ánh tầng API/integration, chưa bao gồm kiểm thử UI, tải đồng thời và đánh giá bảo mật toàn diện.
