# oneS Card Reader Agent

Agent phải chạy trên chính máy Windows đang cắm đầu đọc thẻ, không phải trên web server.

## Cài để không cần terminal

Trên máy phát triển, publish một lần:

```powershell
dotnet publish CardReaderAgent/CardReaderAgent.csproj -c Release -o artifacts/CardReaderAgent-win-x64
```

Chép thư mục `artifacts/CardReaderAgent-win-x64` sang máy thu ngân, chỉnh `appsettings.json`, rồi nhấp đúp `Install.cmd`. Agent sẽ chạy ẩn và tự mở khi người dùng đăng nhập Windows; máy thu ngân không cần source code, Visual Studio, terminal hay .NET Runtime.

Log được ghi tại `%LOCALAPPDATA%\oneS\CardReaderAgent\logs`.

## Cấu hình

Sửa `appsettings.json`: `ServerUrl`, `StationId`, `AgentToken`, `PortName` và `CardReaderType`. Máy hiện tại dùng `COM3` và bản đầu hỗ trợ `CardReaderType = 4`.

## Chạy thử

1. Chạy WebApp.
2. Chạy `dotnet run --project CardReaderAgent/CardReaderAgent.csproj` trên máy cắm đầu đọc.
3. Mở `/Sell`, chờ trạng thái xanh rồi đưa thẻ vào đầu đọc.

Khi triển khai thật phải đổi `AgentToken`, đặt `AllowInvalidServerCertificate=false` và dùng HTTPS hợp lệ.
