using System.Text;

namespace HuneLockerAgent;

internal static class AgentLog
{
    private static readonly object SyncRoot = new();

    public static string DataDirectory { get; } = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "oneS", "PMSH", "HuneLockerAgent");

    private static readonly string LogDirectory = Path.Combine(DataDirectory, "logs");

    public static void Info(string message) => Write("INFO", message);
    public static void Error(string message) => Write("ERROR", message);

    private static void Write(string level, string message)
    {
        try
        {
            Directory.CreateDirectory(LogDirectory);
            var path = Path.Combine(LogDirectory, $"agent-{DateTime.Now:yyyyMMdd}.log");
            var line = $"{DateTime.Now:yyyy-MM-dd HH:mm:ss.fff} [{level}] {message}{Environment.NewLine}";
            lock (SyncRoot) File.AppendAllText(path, line, new UTF8Encoding(false));
        }
        catch
        {
            // Không để lỗi ghi log làm dừng agent.
        }
    }
}
