using System.Text.Encodings.Web;
using System.Text.Json;

namespace MyTv
{
    internal sealed class MyTvBirthdaySentItem
    {
        public string Room { get; set; } = "";
        public string Date { get; set; } = "";
    }

    internal sealed class MyTvBirthdaySent
    {
        private static readonly JsonSerializerOptions JsonUtf8 = new()
        {
            Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
            WriteIndented = true
        };

        private readonly string _path;
        private readonly Action<string> _log;
        private readonly object _sync = new();
        private readonly Dictionary<string, string> _byRoom = new(StringComparer.OrdinalIgnoreCase);
        private Dictionary<string, (string Date, int Count)> _fails = new(StringComparer.OrdinalIgnoreCase);
        private bool _loaded;

        private Dictionary<string, (string Date, int Count)> Fails()
            => _fails ??= new Dictionary<string, (string Date, int Count)>(StringComparer.OrdinalIgnoreCase);

        public MyTvBirthdaySent(string path, Action<string> log)
        {
            _path = Path.GetFullPath(path, AppContext.BaseDirectory);
            _log = log;
        }

        public bool WasSent(string room, string date)
        {
            if (string.IsNullOrWhiteSpace(room) || string.IsNullOrWhiteSpace(date))
                return false;
            lock (_sync)
            {
                LoadUnlocked();
                return _byRoom.TryGetValue(room.Trim(), out var sent) && sent == date;
            }
        }

        public void MarkSent(string room, string date)
        {
            if (string.IsNullOrWhiteSpace(room) || string.IsNullOrWhiteSpace(date))
                return;
            lock (_sync)
            {
                LoadUnlocked();
                var key = room.Trim();
                _byRoom[key] = date;
                Fails().Remove(key);
                SaveUnlocked(date);
            }
        }

        public int NoteFailure(string room, string date, int maxAttempts)
        {
            if (string.IsNullOrWhiteSpace(room) || string.IsNullOrWhiteSpace(date))
                return 0;
            if (maxAttempts <= 0)
                maxAttempts = 3;
            lock (_sync)
            {
                LoadUnlocked();
                var key = room.Trim();
                var fails = Fails();
                var count = 1;
                if (fails.TryGetValue(key, out var prev) && prev.Date == date)
                    count = prev.Count + 1;
                fails[key] = (date, count);
                if (count >= maxAttempts)
                {
                    _byRoom[key] = date;
                    fails.Remove(key);
                    SaveUnlocked(date);
                }

                return count;
            }
        }

        private void LoadUnlocked()
        {
            if (_loaded)
                return;
            try
            {
                var json = File.ReadAllText(_path);
                var list = JsonSerializer.Deserialize<List<MyTvBirthdaySentItem>>(json, JsonUtf8) ?? [];
                foreach (var item in list)
                {
                    if (item == null || string.IsNullOrWhiteSpace(item.Room) || string.IsNullOrWhiteSpace(item.Date))
                        continue;
                    _byRoom[item.Room.Trim()] = item.Date.Trim();
                }
            }
            catch (FileNotFoundException) { }
            catch (DirectoryNotFoundException) { }
            catch (JsonException ex)
            {
                _log("birthday sent JSON invalid " + _path + ": " + ex.Message);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                _log("cannot read birthday sent " + _path + ": " + ex.Message);
            }

            _loaded = true;
        }

        private void SaveUnlocked(string keepDate)
        {
            var items = _byRoom
                .Where(kv => kv.Value == keepDate)
                .Select(kv => new MyTvBirthdaySentItem { Room = kv.Key, Date = kv.Value })
                .ToList();
            foreach (var stale in _byRoom.Keys.Where(k => _byRoom[k] != keepDate).ToList())
                _byRoom.Remove(stale);

            var tempPath = _path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(_path)!);
                using (var stream = new FileStream(tempPath, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                {
                    JsonSerializer.Serialize(stream, items, JsonUtf8);
                    stream.Flush(flushToDisk: true);
                }
                File.Move(tempPath, _path, overwrite: true);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                try { File.Delete(tempPath); }
                catch (Exception cleanupError) when (cleanupError is IOException or UnauthorizedAccessException)
                {
                    _log("cannot delete birthday sent temp " + tempPath + ": " + cleanupError.Message);
                }

                _log("cannot write birthday sent " + _path + ": " + ex.Message);
            }
        }
    }
}
