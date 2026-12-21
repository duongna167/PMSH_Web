# Login theo tab — 21/12/2026

- Một tài khoản chỉ có một thiết bị đang giữ quyền đăng nhập trong mỗi ứng dụng. Trạng thái hiện lưu trong bộ nhớ một process; triển khai một worker, không chia request sang nhiều worker độc lập. Restart ứng dụng yêu cầu đăng nhập lại.
- Máy chủ đăng ký trước document khi nhận GET điều hướng. Reservation được giữ suốt thời gian render, nên F5 không phụ thuộc việc JavaScript của trang mới có chạy trong 15 giây hay không. Chuyển trang, iframe và BFCache được theo dõi riêng.
- Khi nhận đóng tab cuối: cho thiết bị khác lấy quyền sau 15 giây. Mốc tính từ lúc máy chủ nhận tín hiệu, không phải đồng hồ trình duyệt. Request cũ không thể thu hồi phiên của chủ mới.
- Mỗi tab còn mở cập nhật trạng thái 20 giây/lần; lỗi đăng ký được thử lại sau 2 giây. Mất tín hiệu đóng: tab cũ được dọn sau 3 phút không cập nhật, rồi thêm 15 giây chờ. Không thể bảo đảm 15 giây khi trình duyệt bị kill hoặc mạng đứt. Tab bị trình duyệt đóng băng quá 3 phút cũng có thể phải đăng nhập lại.
- Heartbeat không gia hạn hạn đăng nhập 30 phút không có thao tác. Những request nghiệp vụ bình thường vẫn gia hạn như trước.
- HTTP 401 hoặc fetch bị chuyển tới login: một thông báo, bấm OK mới về login. HTTP 403 nghiệp vụ không bị coi là hết phiên. Endpoint presence từ chối proof theo tài khoản sẽ yêu cầu đăng nhập lại.
- Chỉ thay đổi quyền đăng nhập và dữ liệu phiên trình duyệt. Không đóng ca, không cập nhật ComputerID hoặc chuyển bill của ca. Quy trình mở/đóng/tiếp tục ca hiện có của PMS/POS được giữ nguyên. POS vẫn có hai vai trò cashier và admin riêng trong cùng browser.
- Kiểm thử hiện tại: core bằng clock giả, request/controller/guard bằng HTTP giả, JavaScript bằng Node VM, build đầy đủ hai web. Chưa thử thao tác đóng tab trên hai máy thật và chưa triển khai lên dịch vụ đang chạy.

## Kiểm tra thực tế sau triển khai

1. Login A; mở thêm tab, F5 nhiều lần, Back/Forward: vẫn dùng được. Đóng một tab trong khi còn tab khác: không giải phóng account.
2. Đóng tab cuối A; B thử ở giây 14 và sau giây 15. B lấy được quyền thì request cũ của A phải bị từ chối.
3. Giới hạn tốc độ mạng hoặc gây render chậm hơn 15 giây: F5 đã tới máy chủ phải tiếp tục được. Mất mạng trước khi yêu cầu tải mới tới máy chủ vẫn không có bảo đảm giữ phiên.
4. Làm mất tín hiệu đóng/kill browser: kiểm tra B đăng nhập sau khoảng 3 phút 15 giây tính từ lần cập nhật cuối.
5. Ghi lại ID/trạng thái ca trước khi đóng tab. Đăng nhập lại, xác nhận ca vẫn mở và bill/doanh thu không bị chuyển bởi endpoint presence.
6. POS: kiểm tra hai tài khoản cashier/admin trong cùng browser; PMS: kiểm tra yêu cầu đổi mật khẩu lần đầu và nhắc gia hạn mật khẩu.

Chạy: `dotnet run --project tests/LoginSessionSmoke/LoginSessionSmoke.csproj` và `node tests/LoginSessionSmoke/browser-checks.cjs`.
