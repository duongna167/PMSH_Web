using System.IO.Ports;
using System.Net.WebSockets;
using System.Diagnostics;
using System.Text;
using System.Text.Json;
using CardReaderAgent;

var configPath = Path.Combine(AppContext.BaseDirectory, "appsettings.json");
if (!File.Exists(configPath))
{
    AgentLog.Error($"Không tìm thấy cấu hình: {configPath}");
    return 1;
}

var options = JsonSerializer.Deserialize<AgentOptions>(await File.ReadAllTextAsync(configPath),
    new JsonSerializerOptions { PropertyNameCaseInsensitive = true }) ?? new AgentOptions();
if (options.CardReaderType != 4)
{
    AgentLog.Error("Bản thử đầu tiên chỉ hỗ trợ CardReaderType = 4 (Decimal/SR10).");
    return 2;
}

try
{
    options.StationId = ResolveStationId(options);
}
catch (Exception ex)
{
    AgentLog.Error(ex.Message);
    return 3;
}

AgentLog.Info("oneS Card Reader Agent khởi động");
AgentLog.Info($"Cổng đọc thẻ: {options.PortName} ({options.BaudRate}/8/N/1)");
AgentLog.Info($"Máy chủ: {options.ServerUrl} | Máy trạm: {Environment.MachineName} | StationId: {options.StationId}");

using var shutdown = new CancellationTokenSource();
Console.CancelKeyPress += (_, eventArgs) => { eventArgs.Cancel = true; shutdown.Cancel(); };
var browserOpened = false;

while (!shutdown.IsCancellationRequested)
{
    try
    {
        await RunAsync(options, shutdown.Token, () =>
        {
            if (!browserOpened && options.OpenBrowserOnStart)
                browserOpened = TryOpenBrowser(options);
        });
    }
    catch (OperationCanceledException) when (shutdown.IsCancellationRequested) { }
    catch (Exception ex) { AgentLog.Error(ex.ToString()); }

    if (!shutdown.IsCancellationRequested)
    {
        AgentLog.Info("Thử kết nối lại sau 3 giây...");
        try { await Task.Delay(TimeSpan.FromSeconds(3), shutdown.Token); }
        catch (OperationCanceledException) when (shutdown.IsCancellationRequested) { }
    }
}
return 0;

static async Task RunAsync(AgentOptions options, CancellationToken cancellationToken, Action onConnected)
{
    using var socket = new ClientWebSocket();
    if (options.AllowInvalidServerCertificate)
        socket.Options.RemoteCertificateValidationCallback = (_, _, _, _) => true;
    socket.Options.SetRequestHeader("X-Card-Reader-Token", options.AgentToken);

    var serverUri = new Uri(options.ServerUrl.TrimEnd('/'));
    var socketUri = new UriBuilder(serverUri)
    {
        Scheme = serverUri.Scheme.Equals("https", StringComparison.OrdinalIgnoreCase) ? "wss" : "ws",
        Path = "/card-reader/ws",
        Query = $"role=agent&station={Uri.EscapeDataString(options.StationId)}"
    }.Uri;

    AgentLog.Info("Đang kết nối tới máy chủ web...");
    await socket.ConnectAsync(socketUri, cancellationToken);
    AgentLog.Info("Đã kết nối máy chủ web.");

    using var sendLock = new SemaphoreSlim(1, 1);
    await SendJsonAsync(socket, sendLock, new
    {
        type = "status",
        connected = false,
        message = "Agent đã kết nối, đang mở đầu đọc",
        machineName = Environment.MachineName,
        portName = options.PortName
    }, cancellationToken);
    onConnected();

    using var connectionShutdown = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
    var readerTask = SerialReaderWorker.RunAsync(options,
        (message, token) => SendJsonAsync(socket, sendLock, message, token), connectionShutdown.Token);
    var receiveTask = ReceiveServerAsync(socket, connectionShutdown.Token);
    try
    {
        var completed = await Task.WhenAny(readerTask, receiveTask);
        await completed;
    }
    finally
    {
        connectionShutdown.Cancel();
        socket.Abort();
        // Finish both tasks before disposing the socket and send lock.
        try { await Task.WhenAll(readerTask, receiveTask); }
        catch (OperationCanceledException) { }
        catch (WebSocketException) { }
    }
}

static async Task ReceiveServerAsync(ClientWebSocket socket, CancellationToken cancellationToken)
{
    var receiveBuffer = new byte[256];
    while (socket.State == WebSocketState.Open && !cancellationToken.IsCancellationRequested)
    {
        var result = await socket.ReceiveAsync(receiveBuffer, cancellationToken);
        if (result.MessageType == WebSocketMessageType.Close) break;
    }
}

static string ResolveStationId(AgentOptions options)
{
    string source = options.UseMachineNameAsStationId
        ? Environment.MachineName
        : options.StationId;
    string stationId = NormalizeStationId(source);
    if (stationId.Length == 0)
        throw new InvalidOperationException("Cannot determine StationId. Check the Windows machine name or StationId setting.");
    return stationId;
}

static string NormalizeStationId(string? value)
{
    if (string.IsNullOrWhiteSpace(value)) return "";
    var chars = value.Trim().ToLowerInvariant()
        .Select(c => c is >= 'a' and <= 'z' or >= '0' and <= '9' or '.' or '_' or '-' ? c : '-')
        .ToArray();
    string result = new string(chars).Trim('-');
    while (result.Contains("--", StringComparison.Ordinal))
        result = result.Replace("--", "-", StringComparison.Ordinal);
    if (result.Length > 64) result = result[..64].TrimEnd('-');
    return result;
}

static bool TryOpenBrowser(AgentOptions options)
{
    try
    {
        var serverUri = new Uri(options.ServerUrl.TrimEnd('/') + "/");
        string browserPath = string.IsNullOrWhiteSpace(options.BrowserPath) ? "User" : options.BrowserPath.TrimStart('/');
        var builder = new UriBuilder(new Uri(serverUri, browserPath));
        string stationQuery = $"cardStation={Uri.EscapeDataString(options.StationId)}";
        string existingQuery = builder.Query.TrimStart('?');
        builder.Query = existingQuery.Length == 0 ? stationQuery : $"{existingQuery}&{stationQuery}";

        Process.Start(new ProcessStartInfo(builder.Uri.AbsoluteUri) { UseShellExecute = true });
        AgentLog.Info($"Opened browser: {builder.Uri.AbsoluteUri}");
        return true;
    }
    catch (Exception ex)
    {
        AgentLog.Error($"Cannot open browser automatically: {ex.Message}");
        return false;
    }
}

static async Task SendJsonAsync(ClientWebSocket socket, SemaphoreSlim sendLock, object message, CancellationToken cancellationToken)
{
    if (socket.State != WebSocketState.Open) return;
    var bytes = JsonSerializer.SerializeToUtf8Bytes(message);
    await sendLock.WaitAsync(cancellationToken);
    try
    {
        if (socket.State == WebSocketState.Open)
            await socket.SendAsync(bytes, WebSocketMessageType.Text, true, cancellationToken);
    }
    finally { sendLock.Release(); }
}
