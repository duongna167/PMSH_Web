using System.IO.Ports;

namespace CardReaderAgent;

internal static class SerialReaderWorker
{
    public static async Task RunAsync(AgentOptions options,
        Func<object, CancellationToken, Task> send, CancellationToken cancellationToken)
    {
        while (!cancellationToken.IsCancellationRequested)
        {
            try
            {
                using var port = new SerialPort(options.PortName, options.BaudRate, Parity.None, 8, StopBits.One)
                {
                    Handshake = Handshake.None,
                    ReadTimeout = 500
                };
                port.Open();
                AgentLog.Info($"Đã mở {options.PortName}. Đưa thẻ vào đầu đọc để thử.");
                await send(Status(true, $"Đầu đọc đang hoạt động tại {options.PortName}", options), cancellationToken);
                var parser = new DecimalCardParser();
                // Poll the port so unplug/read errors also trigger reopening it.
                while (!cancellationToken.IsCancellationRequested)
                {
                    var chunk = port.ReadExisting();
                    foreach (var result in parser.Append(chunk))
                    {
                        AgentLog.Info($"Đọc thẻ: {result.CardNumber} (raw: {result.Raw})");
                        await send(new { type = "card", cardNumber = result.CardNumber, raw = result.Raw,
                            readAt = DateTimeOffset.Now }, cancellationToken);
                    }
                    await Task.Delay(50, cancellationToken);
                }
            }
            catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested) { break; }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or InvalidOperationException
                or ArgumentException or System.ComponentModel.Win32Exception)
            {
                var available = string.Join(", ", SerialPort.GetPortNames());
                var message = $"Không đọc được {options.PortName}: {ex.Message}. Thử lại sau 3 giây. Cổng hiện có: {available}";
                AgentLog.Error(message);
                await send(Status(false, message, options), cancellationToken);
            }
            await Task.Delay(TimeSpan.FromSeconds(3), cancellationToken);
        }
    }

    private static object Status(bool connected, string message, AgentOptions options) => new
    {
        type = "status", connected, message,
        machineName = Environment.MachineName, portName = options.PortName
    };
}
