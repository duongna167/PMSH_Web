# Agent chạy tại thư mục người dùng chọn

Bản portable không chép chương trình vào AppData và không tạo thư mục oneS để cài đặt. Mỗi agent cần một thư mục riêng có quyền ghi, gồm exe, appsettings.json, Install.cmd, Watch-Agent.ps1 và các DLL cần thiết.

Ví dụ đặt ở Desktop\Agent\CardReaderAgent thì agent chạy đúng exe tại đó, cấu hình ở đó và ghi log vào Desktop\Agent\CardReaderAgent\logs. Hune ghi journal.json, servers\id-...\journal.json và dữ liệu giả lập cạnh exe của Hune. Đường dẫn dựa trên thư mục exe, không dựa vào thư mục làm việc của Windows.

## Cách dùng

1. Giải nén gói mới vào thư mục muốn giữ lâu dài. Không chạy exe ngay trong ZIP/RAR.
2. Giữ appsettings.json đúng của máy quầy (URL/token/COM và ServerId Hune đang có), cùng đúng bộ DLL Hune. Nếu nâng cấp ngay thư mục đang dùng, dừng agent/watchdog trước khi chép đè binary; không chép cấu hình mẫu đè cấu hình thật.
3. Chạy Install.cmd ngay trong thư mục đã chọn. Install chỉ đăng ký Windows startup trỏ tới Watch-Agent.ps1 tại chỗ, không chép exe/DLL sang nơi khác. CardAgent tắt OpenBrowserOnStart; URL/token/COM giữ nguyên.
4. Sau đăng nhập Windows, watchdog chạy nền và khởi động lại agent nếu tiến trình dừng. Không tự mở ba website.

Khi đổi vị trí thư mục sau này, chuyển nguyên thư mục gồm cấu hình/logs/journal rồi chạy lại Install.cmd tại vị trí mới để cập nhật startup. Windows không thể khởi chạy một đường dẫn cũ đã bị chuyển đi. Nếu đặt trên ổ rời hoặc đường dẫn mạng, vị trí đó phải sẵn sàng khi đăng nhập Windows.

## Dữ liệu Hune khi chuyển từ bản cũ

Nếu bản đang đăng ký đã là portable, Install lấy dữ liệu tại thư mục đó. Với bản cũ có exe ở Desktop nhưng vẫn ghi journal vào AppData, bộ cài ưu tiên dữ liệu thực ở AppData thay vì journal cũ đóng kèm exe. Cấu hình của exe đang đăng ký được dùng để xác định server khi thư mục dữ liệu cũ không có appsettings.json. Đây chỉ là đọc dữ liệu cũ để nâng cấp, không ghi dữ liệu mới trở lại AppData.

Journal chỉ được sao chép khi cấu hình server khớp. ServerId cũ được giữ cho endpoint tương ứng để bản mới tiếp tục dùng đúng journal. Journal nguồn không bị xóa. Nếu file đích khác nội dung, có nhiều nguồn xung đột hoặc còn lệnh Writing/Received chưa hoàn tất, bộ cài dừng thay vì ghi đè/trộn dữ liệu. Khi cần chọn nguồn rõ ràng:

```powershell
.\Install-Startup.ps1 -ImportDataFrom 'D:\thu-muc-agent-cu'
```

Chỉ chọn thư mục của cùng loại Hune và cùng hệ thống. PMS dùng HuneLockerAgent v2.4; tủ SMC dùng HuneLockerAgent-SMC. Không chép journal giữa hai loại agent chỉ vì cùng tên exe.

Nếu chạy thẳng exe ở thư mục mới trong khi còn journal tại chỗ cũ, agent yêu cầu chạy Install trước để không bỏ sót lịch sử. Nếu di trú bị dừng giữa chừng, portable-migration.pending ngăn agent dùng đầu ghi cho tới khi chạy Install thành công. Không tự xóa file này để bỏ qua việc di trú.

Logs cũ tại vị trí cũ được giữ nguyên; logs mới nằm cạnh exe ở vị trí mới. Các thư mục cũ không bị xóa tự động.

## Uninstall

Uninstall.cmd chỉ dừng agent/watchdog của đúng thư mục và gỡ startup nếu startup còn trỏ tới nó. Không xóa exe, cấu hình, logs hay journal. Uninstall từ bản cũ không gỡ đăng ký của thư mục mới. Sau đó có thể tự sao lưu/xóa thư mục nếu không còn cần.

## Giữ các cải tiến trước đó

HTTP/HTTPS, URL theo setting, tự nhận trạm trên ba web và ServerId ổn định của Hune vẫn giữ nguyên. Thay đổi portable nằm ở agent; không cần sửa database hoặc triển khai lại web chỉ vì đổi nơi đặt exe. Các file cũ đã build không tự đổi hành vi: phải dùng binary và bộ cài portable mới.

Kiểm thử đã dùng thư mục/registry fixture riêng: đăng ký tại chỗ, chuyển thư mục, uninstall giữ dữ liệu, xung đột journal, lệnh đang ghi, logs/journal cạnh exe dù current directory thay đổi và watchdog tự phục hồi. Không ghi thẻ thật hoặc sửa startup của agent production trong kiểm thử.

## Startup compatibility
RestartAfterExit defaults to false: Windows login starts the agent, but End task does not immediately restart it. Set RestartAfterExit=true only when an explicitly requested watchdog is needed. AutoStart and the existing server/device settings are preserved during upgrade.
