using System.Collections.Concurrent;
using OneS.Devices;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;

namespace Billing.Services.Implements;

public sealed class PmsCardReaderBroker
{
    private readonly ConcurrentDictionary<string, WebSocket> _agents = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, ConcurrentDictionary<Guid, WebSocket>> _browsers = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, object> _agentGates = new(StringComparer.OrdinalIgnoreCase);
    private readonly ConcurrentDictionary<string, PmsReaderStationStatus> _stationStatus = new(StringComparer.OrdinalIgnoreCase);
    private readonly string _agentToken;
    private readonly StationDiscoveryRegistry _discovery;
    public StationResolution ResolveStation(System.Net.IPAddress? address) => _discovery.Resolve(address);

    public PmsReaderStationStatus GetStationStatus(string stationId)
    {
        var key = NormalizeStation(stationId);
        if (_stationStatus.TryGetValue(key, out var status))
            return status;
        bool connected = _agents.TryGetValue(key, out var agent) && agent.State == WebSocketState.Open;
        return new PmsReaderStationStatus(connected, connected ? "Card reader connected" : "Card Reader Agent is not connected", "", "");
    }

    public PmsCardReaderBroker(IConfiguration configuration, StationDiscoveryRegistry? discovery = null)
    {
        _agentToken = configuration["PmsCardReader:AgentToken"] ?? string.Empty;
        _discovery = discovery ?? new StationDiscoveryRegistry();
    }

    public async Task HandleAsync(HttpContext context)
    {
        if (!context.WebSockets.IsWebSocketRequest)
        {
            context.Response.StatusCode = StatusCodes.Status400BadRequest;
            return;
        }

        var role = context.Request.Query["role"].ToString();
        var stationId = NormalizeStation(context.Request.Query["station"].ToString());

        if (role.Equals("agent", StringComparison.OrdinalIgnoreCase))
        {
            var suppliedToken = context.Request.Headers["X-Card-Reader-Token"].ToString();
            if (string.IsNullOrWhiteSpace(_agentToken) ||
                !System.Security.Cryptography.CryptographicOperations.FixedTimeEquals(Encoding.UTF8.GetBytes(suppliedToken), Encoding.UTF8.GetBytes(_agentToken)))
            {
                context.Response.StatusCode = StatusCodes.Status401Unauthorized;
                return;
            }

            using var socket = await context.WebSockets.AcceptWebSocketAsync();
            using var registration = _discovery.Register(stationId, context.Connection.RemoteIpAddress, () => socket.State == WebSocketState.Open);
            await RunAgentAsync(stationId, socket, context.RequestAborted);
            return;
        }

        context.Response.StatusCode = StatusCodes.Status401Unauthorized;
    }

    // Only the controller's session/origin-checked endpoint may subscribe.
    public async Task SubscribeAsync(HttpContext context, string stationId)
    {
        using var socket = await context.WebSockets.AcceptWebSocketAsync();
        await RunBrowserAsync(stationId, socket, context.RequestAborted);
    }

    private async Task RunAgentAsync(string stationId, WebSocket socket, CancellationToken cancellationToken)
    {
        var agentGate = _agentGates.GetOrAdd(stationId, _ => new object());
        WebSocket? oldSocket;
        lock (agentGate)
        {
            _agents.TryGetValue(stationId, out oldSocket);
            _agents[stationId] = socket;
            MergeStationStatus(stationId, false, "Agent connected; waiting for the reader", null, null);
        }

        if (oldSocket is not null && !ReferenceEquals(oldSocket, socket))
        {
            await CloseQuietlyAsync(oldSocket, "A new agent has connected");
        }

        var snap = GetStationStatus(stationId);
        await BroadcastAsync(stationId, JsonSerializer.Serialize(new
        {
            type = "status",
            connected = false,
            message = "Agent connected; waiting for the reader",
            machineName = snap.MachineName,
            portName = snap.PortName
        }), cancellationToken);

        try
        {
            await ReceiveAndForwardAsync(stationId, socket, cancellationToken);
        }
        catch (OperationCanceledException) { }
        catch (WebSocketException) { }
        finally
        {
            var removedCurrentAgent = false;
            lock (agentGate)
            {
                if (_agents.TryGetValue(stationId, out var current) && ReferenceEquals(current, socket))
                {
                    removedCurrentAgent = _agents.TryRemove(stationId, out _);
                    if (removedCurrentAgent)
                        MergeStationStatus(stationId, false, "Card reader disconnected", null, null);
                }
            }

            if (removedCurrentAgent)
            {
                var snapOff = GetStationStatus(stationId);
                await BroadcastAsync(stationId, JsonSerializer.Serialize(new
                {
                    type = "status",
                    connected = false,
                    message = "Card reader disconnected",
                    machineName = snapOff.MachineName,
                    portName = snapOff.PortName
                }), CancellationToken.None);
            }
        }
    }

    private async Task RunBrowserAsync(string stationId, WebSocket socket, CancellationToken cancellationToken)
    {
        var id = Guid.NewGuid();
        var stationBrowsers = _browsers.GetOrAdd(stationId, _ => new ConcurrentDictionary<Guid, WebSocket>());
        stationBrowsers[id] = socket;

        await SendAsync(socket, JsonSerializer.Serialize(new
        {
            type = "status",
            connected = GetStationStatus(stationId).Connected,
            message = GetStationStatus(stationId).Message,
            machineName = GetStationStatus(stationId).MachineName,
            portName = GetStationStatus(stationId).PortName
        }), cancellationToken);

        try
        {
            await ReaderBrowserCommands.RunAsync(socket, id, async (message, token) =>
            {
                if (_agents.TryGetValue(stationId, out var agent) && agent.State == WebSocketState.Open)
                    await SendAsync(agent, message, token);
            }, cancellationToken);
        }
        catch (OperationCanceledException) { }
        catch (WebSocketException) { }
        finally
        {
            stationBrowsers.TryRemove(id, out _);
        }
    }

    private async Task ReceiveAndForwardAsync(string stationId, WebSocket socket, CancellationToken cancellationToken)
    {
        try
        {
            var buffer = new byte[4096];
            using var message = new MemoryStream();

            while (socket.State == WebSocketState.Open && !cancellationToken.IsCancellationRequested)
            {
                WebSocketReceiveResult result;
                try
                {
                    result = await socket.ReceiveAsync(buffer, cancellationToken);
                }
                catch (OperationCanceledException)
                {
                    break;
                }
                catch (WebSocketException)
                {
                    break;
                }

                if (result.MessageType == WebSocketMessageType.Close) break;
                if (result.MessageType != WebSocketMessageType.Text) continue;

                message.Write(buffer, 0, result.Count);
                if (message.Length > 16384) break;
                if (!result.EndOfMessage) continue;

                var json = Encoding.UTF8.GetString(message.ToArray());
                message.SetLength(0);

                if (IsAllowedAgentMessage(json))
                {
                    CaptureAgentMeta(stationId, json);
                    await BroadcastAsync(stationId, json, cancellationToken);
                }
            }
        }
        catch (OperationCanceledException) { }
        catch (WebSocketException) { }
    }

    private static bool IsAllowedAgentMessage(string json)
    {
        try
        {
            using var document = JsonDocument.Parse(json);
            var root = document.RootElement;
            if (!root.TryGetProperty("type", out var type)) return false;
            var value = type.GetString();
            return value is "card" or "status" or "error";
        }
        catch (JsonException)
        {
            return false;
        }
    }

    private async Task BroadcastAsync(string stationId, string message, CancellationToken cancellationToken)
    {
        if (!_browsers.TryGetValue(stationId, out var browsers)) return;

        foreach (var item in browsers.ToArray())
        {
            if (!ReaderBrowserCommands.TargetsBrowser(message, item.Key)) continue;
            if (item.Value.State != WebSocketState.Open)
            {
                browsers.TryRemove(item.Key, out _);
                continue;
            }

            try
            {
                await SendAsync(item.Value, message, cancellationToken);
            }
            catch
            {
                browsers.TryRemove(item.Key, out _);
            }
        }
    }

    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<WebSocket, SemaphoreSlim> SendGates = new();
    private static async Task SendAsync(WebSocket socket, string message, CancellationToken cancellationToken)
    {
        var bytes = Encoding.UTF8.GetBytes(message);
        var gate = SendGates.GetValue(socket, _ => new SemaphoreSlim(1, 1));
        await gate.WaitAsync(cancellationToken);
        try { await socket.SendAsync(bytes, WebSocketMessageType.Text, true, cancellationToken); }
        finally { gate.Release(); }
    }

    private static async Task CloseQuietlyAsync(WebSocket socket, string description)
    {
        try
        {
            if (socket.State is WebSocketState.Open or WebSocketState.CloseReceived)
            {
                await socket.CloseAsync(WebSocketCloseStatus.NormalClosure, description, CancellationToken.None);
            }
        }
        catch { }
    }

    private void CaptureAgentMeta(string stationId, string json)
    {
        try
        {
            using var document = JsonDocument.Parse(json);
            var root = document.RootElement;
            if (!root.TryGetProperty("type", out var type)) return;
            if (type.GetString() == "error")
            {
                string error = root.TryGetProperty("message", out var e) ? e.GetString() ?? "" : "";
                MergeStationStatus(stationId, false, error, null, null);
                return;
            }
            if (type.GetString() != "status") return;
            bool connected = root.TryGetProperty("connected", out var c) && c.ValueKind == JsonValueKind.True;
            string message = root.TryGetProperty("message", out var m) ? m.GetString() ?? "" : "";
            string? machineName = root.TryGetProperty("machineName", out var mn) ? mn.GetString() : null;
            string? portName = root.TryGetProperty("portName", out var pn) ? pn.GetString() : null;
            MergeStationStatus(stationId, connected, message, machineName, portName);
        }
        catch (JsonException) { }
    }

    private void MergeStationStatus(string stationId, bool connected, string message, string? machineName, string? portName)
    {
        var current = GetStationStatus(stationId);
        _stationStatus[NormalizeStation(stationId)] = new PmsReaderStationStatus(
            connected,
            string.IsNullOrWhiteSpace(message) ? current.Message : message,
            string.IsNullOrWhiteSpace(machineName) ? current.MachineName : machineName.Trim(),
            string.IsNullOrWhiteSpace(portName) ? current.PortName : portName.Trim());
    }

    private static string NormalizeStation(string stationId) =>
        string.IsNullOrWhiteSpace(stationId) ? "default" : stationId.Trim().ToLowerInvariant();
}

public sealed record PmsReaderStationStatus(bool Connected, string Message, string MachineName, string PortName);
