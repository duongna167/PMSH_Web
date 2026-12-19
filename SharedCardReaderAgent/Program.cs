using System.Text.Json;
using CardReaderAgent;

var path = Path.Combine(AppContext.BaseDirectory, "appsettings.json");
AgentOptions options;
try
{
    options = JsonSerializer.Deserialize<AgentOptions>(await File.ReadAllTextAsync(path),
        new JsonSerializerOptions { PropertyNameCaseInsensitive = true }) ?? throw new InvalidOperationException("Empty config");
    var source = options.UseMachineNameAsStationId ? Environment.MachineName : options.StationId;
    options.StationId = new string(source.Trim().ToLowerInvariant().Select(c => char.IsAsciiLetterOrDigit(c) || c is '.' or '_' or '-' ? c : '-').Take(64).ToArray()).Trim('-');
    if (!System.Text.RegularExpressions.Regex.IsMatch(options.StationId, "^[a-z0-9][a-z0-9._-]{0,63}$") || options.CardReaderType != 4)
        throw new InvalidOperationException("Invalid station or unsupported reader type");
    if (options.Targets.Count == 0 && !string.IsNullOrWhiteSpace(options.ServerUrl))
        options.Targets.Add(new ReaderTarget { Name = "default", ServerUrl = options.ServerUrl, AgentToken = options.AgentToken });
    if (options.Targets.Count == 0 || options.Targets.Select(t => t.Name).Distinct(StringComparer.OrdinalIgnoreCase).Count() != options.Targets.Count)
        throw new InvalidOperationException("Targets must contain uniquely named web servers");
    foreach (var target in options.Targets)
        if (string.IsNullOrWhiteSpace(target.Name) || string.IsNullOrWhiteSpace(target.AgentToken)
            || !Uri.TryCreate(target.ServerUrl, UriKind.Absolute, out var uri) || uri.Scheme is not ("http" or "https"))
            throw new InvalidOperationException($"Invalid target configuration: {target.Name}");
    if (options.Targets.Select(t => new Uri(t.ServerUrl).GetLeftPart(UriPartial.Authority)).Distinct(StringComparer.OrdinalIgnoreCase).Count() != options.Targets.Count)
        throw new InvalidOperationException("Each target must use a different web origin (host and port)");
}
catch (Exception ex) { AgentLog.Error($"Configuration: {ex.Message}"); return 1; }

// A named semaphore is not thread-affine, unlike a mutex held across async awaits.
using var instance = new Semaphore(1, 1, @"Local\oneS.SharedCardReaderAgent");
if (!instance.WaitOne(0)) { AgentLog.Info("Shared agent is already running."); return 2; }
try
{
    AgentLog.Info($"Shared CardReaderAgent | Station: {options.StationId} | COM: {options.PortName} | Webs: {string.Join(", ", options.Targets.Select(t => t.Name))}");
    AgentLog.Info($"Configuration file: {path}");
    using var shutdown = new CancellationTokenSource();
    Console.CancelKeyPress += (_, e) => { e.Cancel = true; shutdown.Cancel(); };
    var service = new SharedReaderService(options);
    try { await Task.WhenAll(service.RunConnectionsAsync(shutdown.Token), SerialReaderWorker.RunAsync(options, service.PublishAsync, shutdown.Token), BrowserLauncher.RunAsync(options, shutdown.Token)); }
    catch (OperationCanceledException) when (shutdown.IsCancellationRequested) { }
    return 0;
}
finally { instance.Release(); }
