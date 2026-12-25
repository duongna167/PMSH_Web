# One agent for PMS, SMC and POS

Chỉ chạy **một `CardReaderAgent.exe` trên mỗi máy cắm đầu đọc**. Agent mở COM một lần và giữ ba kết nối độc lập tới PMS, SMC và POS. Mỗi web dùng token của chính nó.

Khi cửa sổ/trang đọc thẻ đang có focus, trình duyệt xin quyền nhận thẻ và giữ quyền bằng heartbeat. Agent chọn duy nhất một kết nối trình duyệt trên toàn bộ ba web. Khi chuyển web, tab, cửa sổ, đóng màn hình hoặc mất heartbeat, quyền được chuyển hoặc hết hạn. Heartbeat cũ không giành lại quyền của màn hình mới. Các kết nối chỉ lấy thông tin máy không xin quyền đọc.

Mỗi lần quẹt có `scanId` và `clientId` do server gắn với kết nối trình duyệt. Web chỉ chuyển sự kiện tới đúng client; client kiểm tra focus lần nữa và bỏ sự kiện lặp. Thẻ không được xếp hàng để phát lại sau khi chuyển ứng dụng. Việc xác nhận thanh toán vẫn nằm trong các màn hình nghiệp vụ hiện có.

## Nâng cấp server trước

Gói triển khai gồm `PMS`, `SMC`, `POS` và `Agent`. Cần nâng cấp cả ba web trước khi dùng agent chung. Chỉ đổi `appsettings.json` của agent cũ không đủ.

1. Sao lưu ba thư mục web và cấu hình đang chạy trên server.
2. Dừng ứng dụng cần cập nhật, chép đủ gói tương ứng vào đúng thư mục IIS đang chạy cổng 8024/PMS, 8022/SMC và 8023/POS. Giữ cấu hình database, site, token và IIS phù hợp với server hiện tại. Không chỉ chép DLL hoặc riêng trang đăng nhập.
3. Bảo đảm token từng target của agent giống cấu hình web: PMS `PmsCardReader:AgentToken`; SMC `CardReader:AgentToken`; POS `SmcReader.AgentToken` trong `Web.config`.
4. Mở lại ba web; kiểm tra các file `ones-shared-reader.js` và `ones-app-shell.js` trả HTTP 200.
5. Cài agent chung tại từng máy quầy sau khi server đã nâng cấp.

## Cài tại máy cắm đầu đọc

1. Cài đúng driver và xác định cổng trong Device Manager. Gói cho máy kiểm thử dùng COM5; máy khác có thể nhận cổng khác.
2. Chỉnh `PortName`, `BaudRate` và ba `Targets` trong `appsettings.json` của gói. Giữ `UseMachineNameAsStationId=true` để mỗi máy có trạm riêng.
3. Chạy `Install.cmd` ngay tại thư mục đã chọn. Bộ cài dừng bản cũ đang đăng ký và cập nhật startup trỏ tới thư mục hiện tại; không chép exe/DLL vào AppData.
4. Giữ cấu hình ba Targets và COM của máy quầy trong appsettings.json cạnh exe. Bộ cài không thay URL/token/COM; OpenBrowserOnStart được đặt false.
5. Agent chạy nền, không tự mở website. Sau khi đăng nhập Windows, mở PMS/SMC/POS bằng trình duyệt bất kỳ; web tự tìm StationId theo kết nối agent của máy quầy. Đóng phần mềm test COM như Terminal khi dùng agent.

Log: `<thu-muc-chua-exe>/logs`. COM lỗi sẽ được thử mở lại mỗi 3 giây; một web mất kết nối không làm ngừng các web còn lại. Không tự đoán cổng COM vì máy có thể có nhiều thiết bị khác nhau.

## URL gọn

Mỗi web có trang khung cùng origin tại `/`; các trang MVC hiện có chạy bên trong khung để giữ thanh địa chỉ ở IP:cổng. Thông tin trạm được lưu riêng theo origin và bỏ khỏi URL sau khi đăng ký. Link trực tiếp tới màn hình được giữ lại khi chuyển vào khung; tải lại trang khung khôi phục màn hình gần nhất trong tab.

Đây là trang khung, không chuyển toàn bộ hệ thống thành SPA. Cửa sổ in hoặc liên kết ngoài mở riêng vẫn có địa chỉ của cửa sổ đó. Các tính năng yêu cầu fullscreen được cho phép trong khung cùng origin. Server phải cho phép frame cùng origin; các cấu hình hiện tại đã được kiểm tra (POS dùng SAMEORIGIN).

## Source và kiểm tra

Source agent dùng chung: `SharedCardReaderAgent/CardReaderAgent.csproj`. Các project agent riêng cũ không phải bản dùng chung này.

PMS: `Billing/Services/Implements/PmsCardReaderBroker.cs`, `ReaderBrowserCommands.cs`, `WebApp/Views/Reservation/Billing/Payment.cshtml` và assets/layout.

SMC: `OneS_SSMC_Web/WebApp/Services/CardReaderSocketBroker.cs`, `ReaderBrowserCommands.cs`, client đọc thẻ và assets/layout. Các sửa đổi nhận diện trạm có sẵn được giữ lại.

POS: `POS_Web/WebUI/Common/SmcCardReaderBroker.cs`, `Content/script/SmcInlinePayment.js`, root route/controller/view và assets/layout.

Chạy từ repo PMS:

```powershell
dotnet run --project tests/SharedReaderSmoke/SharedReaderSmoke.csproj -c Release
node tests/SharedReaderSmoke/browser-tests.cjs
dotnet publish SharedCardReaderAgent/CardReaderAgent.csproj -c Release -o outputs/SharedReader-Deploy/Agent
```

Smoke test dùng ba broker thật và WebSocket loopback, không kết nối database và không thực hiện thanh toán. Nó kiểm tra định tuyến ba web, cách ly tab, dữ liệu điều khiển phân mảnh, server tự gắn clientId, focus cũ, nhả/hết hạn quyền, ngắt kết nối, web offline và scanId. Kiểm thử JavaScript bao gồm focus/visibility, popup, vòng đời heartbeat, lưu trạm, link trực tiếp và URL gọn. Có thể đặt `SmcRoot`/`PosRoot` khi các repo không nằm cạnh repo PMS.

## Các lỗi triển khai đã sửa ngày 18/12/2026

- POS: các khai báo `WorkspaceController`, `AppShell.cshtml` và hai script dùng chung phải nằm trong ItemGroup có hiệu lực, không nằm trong XML comment. Thiếu các item này làm publish bỏ sót file dù build thành công. Smoke test hiện kiểm tra cấu trúc project, và có target `VerifyPosPublish.targets` để lấy danh sách file publish thực tế.
- POS: nếu thiếu `ones-shared-reader.js` hoặc chưa có trạm, màn hình báo rõ lỗi setup/Select reader thay vì ném exception trước khi gắn handler WebSocket rồi đứng Connecting. Không kết nối bằng DefaultStation khi chưa xác định máy quầy.
- PMS/SMC: HTML của trang gốc được nhúng vào DLL với resource `WebApp.ReaderAppShell`, nên route `/` không còn phụ thuộc riêng vào file vật lý `wwwroot/app-shell.html`. Hai file JavaScript vẫn phải được publish đầy đủ.
- PMS: mã trạm hợp lệ được giữ khi phiên đăng nhập hết hạn và chuyển về login; `/User` và `/User/Index` đều là trang login. Việc xác thực và xóa phiên không hợp lệ vẫn được giữ nguyên.
- Agent: snapshot trạng thái được lấy sau khi giữ khóa gửi, tránh trạng thái COM cũ ghi đè trạng thái mới khi các target khởi động hoặc kết nối lại.
- Agent: mở các web lần lượt, cách nhau một giây, độc lập với kết nối WebSocket/COM. Lỗi mở một web không ngăn mở các web còn lại. Log ghi rõ từng yêu cầu mở web và đường dẫn file cấu hình đang dùng. Kết nối lại không mở thêm tab.

`Select reader` là chưa có mã trạm trên trình duyệt, khác với lỗi COM. `Connected` chỉ xác nhận agent mở được cổng đã cấu hình; mở COM1 trống vẫn có thể thành công trong khi đầu đọc Prolific thực tế nằm ở COM4. Luôn lấy PortName từ đúng dòng thiết bị đầu đọc trong Device Manager.

Nếu chạy exe từ thư mục giải nén/Desktop thì phải sửa `appsettings.json` cạnh exe đó. File ở AppData chỉ áp dụng cho exe đã cài và đang chạy từ AppData. Có thể xem đường dẫn tiến trình trong Task Manager để xác định đúng bản.

## Tự nhận trạm (24/12/2026)

Cần cập nhật cả ba web và agent. /card-reader/resolve-station dùng IP kết nối thật và chỉ chọn khi có đúng một StationId; không lấy mã trạm cũ trong localStorage làm căn cứ khi discovery không thành công. Hai agent trên cùng máy dùng cùng StationId. Cùng máy server có thể mở web bằng IP LAN trong khi agent dùng localhost.

Bộ cài ép OpenBrowserOnStart=false, giữ COM và token, đăng ký Watch-Agent.ps1 chạy ẩn lúc đăng nhập Windows; watchdog tự chạy lại agent nếu tiến trình thoát. Đây là khởi động sau đăng nhập Windows. Không cần mở trình duyệt để kích hoạt agent.

PMS Hune dùng Tools/HuneLockerAgent (v2.2), SMC locker dùng HuneLockerAgent của repo SMC; giữ đúng gói tương ứng nghiệp vụ, không thay thế DLL hoặc journal giữa hai bản. Máy có Hune nhưng không có SR10 vẫn tự tìm được trạm. Không tự chọn agent quầy khác khi chỉ có một encoder trên toàn hệ thống.

Triển khai LAN phải để server nhìn thấy IP thật của từng máy. Nếu proxy/NAT gộp nhiều quầy về một IP, discovery từ chối khi mơ hồ; cần cấu hình mạng/proxy đúng trước khi nghiệm thu. Không tin X-Forwarded-For từ client tùy ý.

## Portable (25/12/2026)

Giữ nguyên thư mục ở nơi người dùng chọn rồi chạy Install.cmd. Startup trỏ tới Watch-Agent.ps1 tại đó; logs và dữ liệu Hune nằm cạnh exe. Không tạo thư mục cài oneS trong AppData. Khi chuyển nguyên thư mục, chạy lại Install.cmd để cập nhật đường dẫn startup. Uninstall chỉ tắt startup, không xóa thư mục hoặc journal. Dùng đúng binary portable mới; binary cũ vẫn có đường dẫn logs AppData.
