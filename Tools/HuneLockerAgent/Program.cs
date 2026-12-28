using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using HuneLockerAgent;

// HUNE Locker Agent x86: nối chủ động về máy chủ oneS qua WebSocket, nhận lệnh đọc/ghi thẻ locker, gọi HUNERF.DLL
// và gửi kết quả. Không giữ tài khoản database; mật mã thẻ (CardPass/SystemCode/HotelCode) chỉ nằm ở máy quầy.
if(args.Contains("--self-test")){await HuneAgentSelfChecks.Run();return 0;}
const int ProtocolVersion = 1;
var jsonOptions = new JsonSerializerOptions(JsonSerializerDefaults.Web);

using var instance=AgentInstance.TryAcquire();
if(instance==null){AgentLog.Info("HuneLockerAgent is already running in this Windows session.");return 0;}

var configPath = Path.Combine(AppContext.BaseDirectory, "appsettings.json");
if (!File.Exists(configPath))
{
    AgentLog.Error("Không tìm thấy cấu hình: " + configPath);
    return 1;
}
var options = JsonSerializer.Deserialize<AgentOptions>(File.ReadAllText(configPath), new JsonSerializerOptions { PropertyNameCaseInsensitive = true })
    ?? new AgentOptions();
try { PortableStorage.Validate(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"oneS\PMSH\HuneLockerAgent")); }
catch (Exception error) { AgentLog.Error(error.Message); return 1; }
var servers=options.Servers.Count>0?options.Servers:new List<AgentServerOptions>{new(){ServerId=options.ServerId,PreviousServerUrls=options.PreviousServerUrls,ServerUrl=options.ServerUrl,AgentToken=options.AgentToken}};
Dictionary<AgentServerOptions,string> journalPaths;
try{
 if(servers.Count>16||servers.Any(s=>s.AgentToken.Trim().Length<16))throw new ArgumentException("Each server requires an agent token of at least 16 characters.");
 if(servers.Select(s=>AgentServerOptions.Identity(s.ServerUrl)).Distinct().Count()!=servers.Count)throw new ArgumentException("Duplicate server URLs are not supported.");
 journalPaths=JournalStorage.Prepare(options,servers,configPath,AgentLog.DataDirectory);
}catch(Exception error){AgentLog.Error(error.Message);return 1;}
WindowsStartup.Configure(options.AutoStart,options.RestartAfterExit);
LegacyConfig.Apply(options.Hune);
var stationId = Station.Resolve(options);

IHuneDevice device = options.Simulation ? new SimulatedHuneDevice(options.SimulatedCardSn) : new HuneDllDevice(options.Hune);


AgentLog.Info($"HUNE Locker Agent {AgentInfo.Version} khởi động | {(Environment.Is64BitProcess ? "x64" : "x86")} | StationId {stationId} | {device.Message}");

using var shutdown = new CancellationTokenSource();
Console.CancelKeyPress += (_, e) => { e.Cancel = true; shutdown.Cancel(); };
await Task.WhenAll(servers.Select(RunServerAsync));
return 0;

async Task RunServerAsync(AgentServerOptions endpoint){
 var identity=AgentServerOptions.Identity(endpoint.ServerUrl);
 var journal=new CommandJournal(journalPaths[endpoint]);var executor=new CommandExecutor(device,journal);
 while(!shutdown.IsCancellationRequested){
  try{await RunAsync(shutdown.Token);}
  catch(OperationCanceledException)when(shutdown.IsCancellationRequested){}
  catch(Exception error){AgentLog.Error("Server "+identity+": "+error.Message);}
  if(!shutdown.IsCancellationRequested)try{await Task.Delay(TimeSpan.FromSeconds(5),shutdown.Token);}catch(OperationCanceledException){}
 }

async Task RunAsync(CancellationToken cancellationToken)
{
    using var socket = new ClientWebSocket();
    socket.Options.KeepAliveInterval = TimeSpan.FromSeconds(10);
    socket.Options.KeepAliveTimeout = TimeSpan.FromSeconds(20);
    if (options.AllowInvalidServerCertificate)
        socket.Options.RemoteCertificateValidationCallback = (_, _, _, _) => true;
    socket.Options.SetRequestHeader("X-Locker-Agent-Token", endpoint.AgentToken);
    var server = new Uri(endpoint.ServerUrl.TrimEnd('/'));
    var uri = new UriBuilder(server)
    {
        Scheme = server.Scheme.Equals("https", StringComparison.OrdinalIgnoreCase) ? "wss" : "ws",
        Path = "/locker-device/ws",
        Query = "station=" + Uri.EscapeDataString(stationId)
    }.Uri;
    using (var connecting = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken))
    {
        connecting.CancelAfter(TimeSpan.FromSeconds(10));
        await socket.ConnectAsync(uri, connecting.Token);
    }
    AgentLog.Info("Đã kết nối máy chủ " + identity);

    var sendLock = new SemaphoreSlim(1, 1);
    async Task Send(object message)
    {
        var bytes = JsonSerializer.SerializeToUtf8Bytes(message, jsonOptions);
        await sendLock.WaitAsync(cancellationToken);
        try { if (socket.State == WebSocketState.Open) await socket.SendAsync(bytes, WebSocketMessageType.Text, true, cancellationToken); }
        finally { sendLock.Release(); }
    }

    object Status(string type) => new
    {
        type,
        protocolVersion = ProtocolVersion,
        agentVersion = AgentInfo.Version,
        machineName = Environment.MachineName,
        simulation = options.Simulation,
        ready = device.Ready,
        busy = executor.Busy,
        message = device.Message,
        journal = type == "hello" ? journal.All().Where(e=>!e.Acked).Take(100).Select(e => new { e.OperationId, e.Stage }) : null
    };

    await Send(Status("hello"));
    // Kết quả đã có nhưng máy chủ chưa ACK (mất mạng/khởi động lại): gửi lại.
    foreach(var interrupted in journal.All().Where(e=>e.Stage==CommandJournal.Writing||e.Stage==CommandJournal.Received)){
        interrupted.Stage=CommandJournal.Done;interrupted.Result=new JsonObject{["type"]="result",["operationId"]=interrupted.OperationId,["propertyId"]=interrupted.PropertyId,["outcome"]="Unknown",["message"]="Agent restarted before this operation was confirmed. Inspect the card; no automatic rewrite."};journal.Save(interrupted);
    }
    foreach (var pending in journal.All().Where(e => e.Stage == CommandJournal.Done && !e.Acked && e.Result != null))
        await Send(pending.Result!);

    using var heartbeatStop = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
    var heartbeat = Task.Run(async () =>
    {
        while (!heartbeatStop.IsCancellationRequested)
        {
            await Task.Delay(TimeSpan.FromSeconds(10), heartbeatStop.Token);
            await Send(Status("heartbeat"));
        }
    }, heartbeatStop.Token);

    var buffer = new byte[64 * 1024];
    using var message = new MemoryStream();
    try
    {
        while (socket.State == WebSocketState.Open && !cancellationToken.IsCancellationRequested)
        {
            var received = await socket.ReceiveAsync(buffer, cancellationToken);
            if (received.MessageType == WebSocketMessageType.Close) break;
            message.Write(buffer, 0, received.Count);
            if (!received.EndOfMessage) continue;
            var text = Encoding.UTF8.GetString(message.ToArray());
            message.SetLength(0);
            await HandleAsync(text, Send);
        }
    }
    finally
    {
        heartbeatStop.Cancel();
        try { await heartbeat; } catch { }
    }
}

async Task HandleAsync(string text, Func<object, Task> send)
{
    using var document = JsonDocument.Parse(text);
    var root = document.RootElement;
    var type = root.TryGetProperty("type", out var t) ? t.GetString() : null;
    if (type == "ack" && Guid.TryParse(root.GetProperty("operationId").GetString(), out var ackId))
    {
        if (journal.Get(ackId) is { } acked) { acked.Acked = true; journal.Save(acked); }
        return;
    }
    if(type=="cancel"&&Guid.TryParse(root.GetProperty("operationId").GetString(),out var cancelId)){executor.Cancel(cancelId);return;}
    if (type != "command") return;
    if (!root.TryGetProperty("protocolVersion", out var pv) || pv.GetInt32() != ProtocolVersion) return;
    var operationId = Guid.Parse(root.GetProperty("operationId").GetString()!);
    var propertyId = root.TryGetProperty("propertyId", out var p) ? p.GetInt32() : 0;
    var command = root.GetProperty("command").GetString() ?? "";

    var existing = journal.Get(operationId);
    if (existing != null)
    {
        // Lệnh trùng: không chạy lại. Đã có kết quả thì gửi lại; đang ghi dở (agent từng dừng) thì báo chưa rõ.
        if (existing.Stage == CommandJournal.Done && existing.Result != null) await send(existing.Result);
        else if (existing.Stage == CommandJournal.Writing || existing.Stage == CommandJournal.Received)
        {
            existing.Stage = CommandJournal.Done;
            existing.Result = new JsonObject
            {
                ["type"] = "result", ["operationId"] = operationId, ["propertyId"] = existing.PropertyId, ["outcome"] = "Unknown",
                ["message"] = "Agent bị dừng trong lúc ghi thẻ. Giữ thẻ để kiểm tra."
            };
            journal.Save(existing);
            await send(existing.Result);
        }
        return;
    }

    var entry = new CommandJournal.Entry { OperationId = operationId, PropertyId = propertyId, Command = command };
    journal.Save(entry);
    await send(new { type = "accepted", operationId, propertyId });

    var commandCopy = root.Clone();
    _ = Task.Run(async () =>
    {
        var result = await executor.ExecuteAsync(commandCopy, entry, send);
        entry.Stage = CommandJournal.Done;
        entry.Result = result;
        journal.Save(entry);
        try { await send(result); } catch (Exception exception) { AgentLog.Error("Chưa gửi được kết quả, sẽ gửi lại khi nối lại: " + exception.Message); }
    });
}

}

internal static class Station
{
    public static string Resolve(AgentOptions options)
    {
        var source = options.UseMachineNameAsStationId ? Environment.MachineName : options.StationId;
        var chars = (source ?? "").Trim().ToLowerInvariant()
            .Select(c => c is >= 'a' and <= 'z' or >= '0' and <= '9' or '.' or '_' or '-' ? c : '-').ToArray();
        var value = new string(chars).Trim('-');
        while (value.Contains("--", StringComparison.Ordinal)) value = value.Replace("--", "-", StringComparison.Ordinal);
        if (value.Length > 64) value = value[..64].TrimEnd('-');
        return value.Length == 0 ? "default" : value;
    }
}

// Đọc config.ini của app WinForms cũ (cùng định dạng Key=Value) để không phải nhập lại mật mã thẻ.
internal static class LegacyConfig
{
    public static void Apply(HuneOptions hune)
    {
        if (string.IsNullOrWhiteSpace(hune.LegacyConfigIni) || !File.Exists(hune.LegacyConfigIni)) return;
        foreach (var line in File.ReadAllLines(hune.LegacyConfigIni))
        {
            var parts = line.Split('=', 2);
            if (parts.Length != 2) continue;
            var key = parts[0].Trim();
            var value = parts[1].Trim();
            switch (key)
            {
                case "COMHUNE": if (int.TryParse(value, out var com)) hune.Com = com; break;
                case "nBlock": if (int.TryParse(value, out var block)) hune.NBlock = block; break;
                case "Encrypt": if (int.TryParse(value, out var encrypt)) hune.Encrypt = encrypt; break;
                case "CardPass": hune.CardPass = value.ToUpperInvariant(); break;
                case "SystemCode": hune.SystemCode = value.ToUpperInvariant(); break;
                case "HotelCode": hune.HotelCode = value.ToUpperInvariant(); break;
            }
        }
        AgentLog.Info("Đã nạp tham số HUNE từ config.ini cũ");
    }
}
