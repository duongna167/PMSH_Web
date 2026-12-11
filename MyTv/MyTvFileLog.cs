using System.Text;

namespace MyTv
{
    internal static class MyTvFileLog
    {
        private static readonly object Sync = new();
        private const long RollBytes = 10 * 1024 * 1024;

        public static void Write(string logPath, string line)
        {
            if (string.IsNullOrWhiteSpace(logPath))
                return;

            try
            {
                var fullPath = Path.IsPathRooted(logPath)
                    ? logPath
                    : Path.Combine(AppContext.BaseDirectory, logPath);
                var dir = Path.GetDirectoryName(fullPath);
                if (!string.IsNullOrEmpty(dir))
                    Directory.CreateDirectory(dir);

                lock (Sync)
                {
                    if (File.Exists(fullPath))
                    {
                        var info = new FileInfo(fullPath);
                        if (info.Length >= RollBytes)
                        {
                            var bak = fullPath + ".1";
                            if (File.Exists(bak))
                                File.Delete(bak);
                            File.Move(fullPath, bak);
                        }
                    }

                    File.AppendAllText(fullPath,
                        DateTime.Now.ToString("dd.MM.yy HH:mm:ss") + " - " + line + Environment.NewLine,
                        Encoding.UTF8);
                }
            }
            catch
            {
                // File log must not stop the poller.
            }
        }
    }
}
