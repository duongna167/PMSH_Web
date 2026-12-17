using System.Net.WebSockets;
using System.Text;
using System.Text.Json;

namespace Billing.Services.Implements;

public static class ReaderBrowserCommands
{
    public static bool TargetsBrowser(string json, Guid browser)
    {
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        if (root.GetProperty("type").GetString() != "card") return true;
        // Preserve older single-web agents; shared-agent scans always carry a clientId.
        return !root.TryGetProperty("clientId", out var client)
            || Guid.TryParse(client.GetString(), out var target) && target == browser;
    }

    public static async Task RunAsync(WebSocket browser, Guid id,
        Func<string, CancellationToken, Task> forward, CancellationToken cancellationToken)
    {
        try
        {
            var bytes = new byte[1024];
            using var frame = new MemoryStream();
            while (browser.State == WebSocketState.Open && !cancellationToken.IsCancellationRequested)
            {
                var result = await browser.ReceiveAsync(bytes, cancellationToken);
                if (result.MessageType != WebSocketMessageType.Text) break;
                frame.Write(bytes, 0, result.Count);
                if (frame.Length > 4096) break;
                if (!result.EndOfMessage) continue;
                try
                {
                    using var doc = JsonDocument.Parse(frame.ToArray());
                    var root = doc.RootElement;
                    if (!root.TryGetProperty("type", out var kind)) continue;
                    var type = kind.GetString();
                    if (type is not ("reader-claim" or "reader-release")) continue;
                    long focusedAt = 0;
                    if (type == "reader-claim" && (!root.TryGetProperty("focusedAt", out var focus)
                        || !focus.TryGetInt64(out focusedAt) || focusedAt <= 0)) continue;
                    // The server binds the browser identity; never trust a supplied clientId.
                    await forward(JsonSerializer.Serialize(new { type, clientId = id.ToString("N"), focusedAt }), cancellationToken);
                }
                catch (JsonException) { }
                catch (InvalidOperationException) { }
                finally { frame.SetLength(0); }
            }
        }
        finally
        {
            using var deadline = new CancellationTokenSource(TimeSpan.FromSeconds(3));
            try { await forward(JsonSerializer.Serialize(new { type = "reader-release", clientId = id.ToString("N") }), deadline.Token); }
            catch (Exception ex) when (ex is WebSocketException or OperationCanceledException or ObjectDisposedException) { }
        }
    }
}
