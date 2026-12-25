# PMS Card Reader Agent

Independent flow: **reader → PMS Agent → PMS web → Payment**.
The SMC web application and SMC Agent are not used by this reader channel.
Card balance/payment still uses the existing SMC databases.

Publish with `dotnet publish PmsCardReaderAgent/PmsCardReaderAgent.csproj -c Release -o outputs/pms-card-reader-agent`.
Deploy that folder to the PMS workstation, configure `appsettings.json`, then run `PmsCardReaderAgent.exe`.

- `ServerUrl`: PMS web address (local default `http://localhost:5012`).
- `AgentToken`: must match the PMS server's `PmsCardReader:AgentToken`; keep it private.
- `PortName`: the PMS workstation's reader port, currently `COM3`.
- `UseMachineNameAsStationId`: use the workstation name as the station identifier.
- `OpenBrowserOnStart`: false; the Agent runs in the background.

On the PMS server set `PmsCardReader:Enabled=true` and `DefaultStation` to the workstation name.
Other workstations can open Payment with `?cardStation=<workstation-name>`; PMS stores this under its own browser storage key.
Logs are in `<thu-muc-chua-exe>/logs`.

For separate PMS and SMC computers, both may use the name COM3: they are different physical ports.
On one test PC, only one Agent may open the same physical COM3 at a time. Stop the SMC Agent while testing the PMS Agent.
No database schema changes are required.

## Portable (25/12/2026)

Giữ nguyên thư mục ở nơi người dùng chọn rồi chạy Install.cmd. Startup trỏ tới Watch-Agent.ps1 tại đó; logs và dữ liệu Hune nằm cạnh exe. Không tạo thư mục cài oneS trong AppData. Khi chuyển nguyên thư mục, chạy lại Install.cmd để cập nhật đường dẫn startup. Uninstall chỉ tắt startup, không xóa thư mục hoặc journal. Dùng đúng binary portable mới; binary cũ vẫn có đường dẫn logs AppData.
