using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace CardReaderAgent;

public sealed class SharedReaderService
{
    private readonly AgentOptions options;
    private readonly ReaderOwnership ownership = new();
    private readonly Dictionary<string, TargetConnection> connections;
    private string lastStatus;
    public (string Target, string Client)? ActiveOwner => ownership.Current();

    public SharedReaderService(AgentOptions options)
    {
        this.options = options;
        lastStatus = JsonSerializer.Serialize(new { type = "status", connected = false,
            message = "Agent connected; waiting for the reader", machineName = Environment.MachineName, portName = options.PortName });
        connections = options.Targets.ToDictionary(t => t.Name, t => new TargetConnection(t, this), StringComparer.OrdinalIgnoreCase);
    }

    public Task RunConnectionsAsync(CancellationToken token) => Task.WhenAll(connections.Values.Select(c => c.RunAsync(token)));

    public async Task PublishAsync(object message, CancellationToken token)
    {
        var json = JsonSerializer.Serialize(message);
        using var document = JsonDocument.Parse(json);
        if (document.RootElement.GetProperty("type").GetString() != "card")
        {
            Volatile.Write(ref lastStatus, json);
            await Task.WhenAll(connections.Values.Select(c => c.SendAsync(json, token)));
            return;
        }
        var owner = ownership.Current();
        if (owner == null) { AgentLog.Info("Không có màn hình đang nhận thẻ; bỏ qua lần quẹt."); return; }
        var card = JsonNode.Parse(json)!.AsObject();
        card["clientId"] = owner.Value.Client;
        card["scanId"] = Guid.NewGuid().ToString("N");
        card["stationId"] = options.StationId;
        if (await connections[owner.Value.Target].SendAsync(card.ToJsonString(), token))
            AgentLog.Info($"Đã chuyển thẻ tới {owner.Value.Target} / {owner.Value.Client}.");
        // Never queue or replay a scan to a different app after a disconnect.
    }

    private void Control(string target, string json)
    {
        try
        {
            using var doc = JsonDocument.Parse(json);
            var root = doc.RootElement;
            if (!root.TryGetProperty("clientId", out var clientElement)) return;
            var client = clientElement.GetString() ?? "";
            if (!Guid.TryParse(client, out _)) return;
            var type = root.GetProperty("type").GetString();
            if (type == "reader-release") ownership.Release(target, client);
            if (type == "reader-claim" && root.TryGetProperty("focusedAt", out var focus) && focus.TryGetInt64(out var timestamp))
            {
                var previous = ownership.Current();
                ownership.Claim(target, client, timestamp);
                var current = ownership.Current();
                if (current != previous && current != null) AgentLog.Info($"Reader owner: {current.Value.Target} / {current.Value.Client}");
            }
        }
        catch (Exception ex) when (ex is JsonException or InvalidOperationException or KeyNotFoundException) { }
    }

    private sealed class TargetConnection
    {
        private readonly ReaderTarget target;
        private readonly SharedReaderService service;
        private readonly SemaphoreSlim sends = new(1, 1);
        private ClientWebSocket? socket;
        private bool browserOpened;
        public TargetConnection(ReaderTarget target, SharedReaderService service) { this.target = target; this.service = service; }

        public async Task<bool> SendAsync(string json, CancellationToken token)
        {
            var current = Volatile.Read(ref socket);
            if (current?.State != WebSocketState.Open) return false;
            using var deadline = CancellationTokenSource.CreateLinkedTokenSource(token);
            deadline.CancelAfter(TimeSpan.FromSeconds(3));
            var entered = false;
            try
            {
                await sends.WaitAsync(deadline.Token); entered = true;
                if (current.State != WebSocketState.Open) return false;
                await current.SendAsync(Encoding.UTF8.GetBytes(json), WebSocketMessageType.Text, true, deadline.Token);
                return true;
            }
            catch (Exception ex) when (ex is WebSocketException or OperationCanceledException or ObjectDisposedException)
            { current.Abort(); return false; }
            finally { if (entered) sends.Release(); }
        }

        public async Task RunAsync(CancellationToken token)
        {
            while (!token.IsCancellationRequested)
            {
                using var current = new ClientWebSocket();
                current.Options.KeepAliveInterval = TimeSpan.FromSeconds(15);
                if (service.options.AllowInvalidServerCertificate)
                    current.Options.RemoteCertificateValidationCallback = (_, _, _, _) => true;
                current.Options.SetRequestHeader("X-Card-Reader-Token", target.AgentToken);
                try
                {
                    var server = new Uri(target.ServerUrl);
                    var address = new UriBuilder(server) { Scheme = server.Scheme == "https" ? "wss" : "ws",
                        Path = "/card-reader/ws", Query = "role=agent&station=" + Uri.EscapeDataString(service.options.StationId) }.Uri;
                    using var connecting = CancellationTokenSource.CreateLinkedTokenSource(token);
                    connecting.CancelAfter(TimeSpan.FromSeconds(10));
                    await current.ConnectAsync(address, connecting.Token);
                    Volatile.Write(ref socket, current);
                    AgentLog.Info($"Đã kết nối {target.Name}: {target.ServerUrl}");
                    await SendAsync(Volatile.Read(ref service.lastStatus), token);
                    if (!browserOpened && service.options.OpenBrowserOnStart)
                    {
                        var url = new UriBuilder(server) { Path = "/", Query = "cardStation=" + Uri.EscapeDataString(service.options.StationId) }.Uri;
                        try { System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo(url.AbsoluteUri) { UseShellExecute = true }); browserOpened = true; }
                        catch (Exception ex) { AgentLog.Error($"Không mở được {target.Name}: {ex.Message}"); }
                    }
                    var bytes = new byte[2048];
                    using var frame = new MemoryStream();
                    while (!token.IsCancellationRequested && current.State == WebSocketState.Open)
                    {
                        var result = await current.ReceiveAsync(bytes, token);
                        if (result.MessageType == WebSocketMessageType.Close) break;
                        if (result.MessageType != WebSocketMessageType.Text) break;
                        frame.Write(bytes, 0, result.Count);
                        if (frame.Length > 8192) break;
                        if (!result.EndOfMessage) continue;
                        service.Control(target.Name, Encoding.UTF8.GetString(frame.ToArray()));
                        frame.SetLength(0);
                    }
                }
                catch (OperationCanceledException) when (token.IsCancellationRequested) { }
                catch (Exception ex) { AgentLog.Error($"{target.Name}: {ex.Message}"); }
                finally { Volatile.Write(ref socket, null); service.ownership.Release(target.Name); current.Abort(); }
                if (!token.IsCancellationRequested) await Task.Delay(3000, token);
            }
        }
    }
}
