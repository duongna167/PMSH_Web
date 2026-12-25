using CardReaderAgent;

internal static class BrowserLaunchChecks
{
    public static async Task RunAsync()
    {
        var options = new AgentOptions
        {
            StationId = "thoan",
            OpenBrowserOnStart = true,
            Targets = new()
            {
                new() { Name = "PMS", ServerUrl = "http://localhost:8024/old?old=1#old" },
                new() { Name = "SMC", ServerUrl = "http://localhost:8022/" },
                new() { Name = "POS", ServerUrl = "http://localhost:8023/" }
            }
        };
        var opened = new List<Uri>();
        await BrowserLauncher.RunAsync(options, CancellationToken.None, url =>
        {
            opened.Add(url);
            if (opened.Count == 1) throw new InvalidOperationException("Simulated browser launch failure");
        }, TimeSpan.Zero);
        if (!opened.Select(u => u.Port).SequenceEqual(new[] { 8024, 8022, 8023 })
            || opened.Any(u => u.PathAndQuery != "/?cardStation=thoan" || u.Fragment != ""))
            throw new Exception("All three root URLs must be launched in order, including after one launch fails.");
        options.OpenBrowserOnStart = false;
        await BrowserLauncher.RunAsync(options, CancellationToken.None, _ => throw new Exception("Browser opening was disabled."));
        Console.WriteLine("PASS: sequential three-web browser launch, station bootstrap, launch failure isolation, disabled opening.");
    }
}
