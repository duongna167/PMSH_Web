using System.Diagnostics;

namespace CardReaderAgent;

public static class BrowserLauncher
{
    // One startup sequence, independent of COM and WebSocket reconnects.
    // Space shell requests apart so the default browser can handle each URL.
    public static async Task RunAsync(AgentOptions options, CancellationToken token,
        Action<Uri>? launch = null, TimeSpan? interval = null)
    {
        if (!options.OpenBrowserOnStart) return;
        launch ??= url => { Process.Start(new ProcessStartInfo(url.AbsoluteUri) { UseShellExecute = true }); };
        for (var index = 0; index < options.Targets.Count; index++)
        {
            token.ThrowIfCancellationRequested();
            if (index > 0) await Task.Delay(interval ?? TimeSpan.FromSeconds(1), token);
            var target = options.Targets[index];
            var url = new UriBuilder(target.ServerUrl)
            {
                Path = "/", Query = "cardStation=" + Uri.EscapeDataString(options.StationId), Fragment = ""
            }.Uri;
            try
            {
                launch(url);
                AgentLog.Info($"Đã gửi yêu cầu mở web {target.Name}: {url.GetLeftPart(UriPartial.Authority)}/");
            }
            catch (Exception ex) { AgentLog.Error($"Không mở được {target.Name}: {ex.Message}"); }
        }
    }
}
