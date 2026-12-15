using System.Text.Encodings.Web;
using System.Text.Json;

namespace MyTv
{
    internal sealed class MyTvRetryItem
    {
        public string Room { get; set; } = "";
        public string Key { get; set; } = "";
        public string LastInterfaceId { get; set; } = "";
        public int Attempts { get; set; }
        public DateTime NextUtc { get; set; }
    }

    internal sealed class MyTvRetryQueue
    {
        private static readonly JsonSerializerOptions JsonUtf8 = new()
        {
            Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
            WriteIndented = true
        };

        private readonly string _path;
        private readonly Action<string> _log;
        private readonly object _sync = new();
        private readonly Dictionary<string, MyTvRetryItem> _byRoom = new(StringComparer.OrdinalIgnoreCase);
        private bool _loaded;

        public MyTvRetryQueue(string path, Action<string> log)
        {
            _path = Resolve(path);
            _log = log;
        }

        public IReadOnlyList<MyTvRetryItem> DueNow(DateTime utcNow)
        {
            lock (_sync)
            {
                LoadUnlocked();
                return _byRoom.Values
                    .Where(x => x.NextUtc <= utcNow)
                    .OrderBy(x => x.NextUtc)
                    .Select(Clone)
                    .ToList();
            }
        }

        public MyTvRetryItem Enqueue(string room, string key, string interfaceId, int attempt, int backoffSeconds)
        {
            lock (_sync)
            {
                LoadUnlocked();
                var now = DateTime.UtcNow;
                var item = new MyTvRetryItem
                {
                    Room = room,
                    Key = key,
                    LastInterfaceId = interfaceId,
                    Attempts = attempt,
                    NextUtc = now.AddSeconds((double)attempt * backoffSeconds)
                };
                if (attempt == 1 && _byRoom.TryGetValue(room, out var existing) && existing.NextUtc > now)
                {
                    item.Attempts = existing.Attempts;
                    item.NextUtc = existing.NextUtc;
                }

                SaveUnlocked(room, item);
                _byRoom[room] = item;
                return Clone(item);
            }
        }

        public void Remove(string room)
        {
            lock (_sync)
            {
                LoadUnlocked();
                if (!_byRoom.ContainsKey(room))
                    return;
                SaveUnlocked(room, null);
                _byRoom.Remove(room);
            }
        }

        private void LoadUnlocked()
        {
            if (_loaded)
                return;
            try
            {
                var json = File.ReadAllText(_path);
                var list = JsonSerializer.Deserialize<List<MyTvRetryItem>>(json, JsonUtf8) ?? [];
                foreach (var item in list)
                {
                    if (item == null || string.IsNullOrWhiteSpace(item.Room))
                        continue;
                    _byRoom[item.Room] = item;
                }
            }
            catch (FileNotFoundException) { }
            catch (DirectoryNotFoundException) { }
            catch (JsonException ex)
            {
                _log("retry queue JSON invalid " + _path + ": " + ex.Message);
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
            {
                throw new IOException("cannot read MyTV retry queue " + _path + ": " + ex.Message, ex);
            }

            _loaded = true;
        }

        private void SaveUnlocked(string room, MyTvRetryItem? replacement)
        {
            var items = _byRoom.Values
                .Where(x => !StringComparer.OrdinalIgnoreCase.Equals(x.Room, room)).ToList();
            if (replacement != null)
                items.Add(replacement);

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
                try
                {
                    File.Delete(tempPath);
                }
                catch (Exception cleanupError) when (cleanupError is IOException or UnauthorizedAccessException)
                {
                    _log("cannot delete MyTV retry queue temporary file " + tempPath + ": " + cleanupError.Message);
                }

                throw new IOException("cannot write MyTV retry queue for room " + room + " at " + _path + ": " + ex.Message, ex);
            }
        }

        private static MyTvRetryItem Clone(MyTvRetryItem item) => new()
        {
            Room = item.Room,
            Key = item.Key,
            LastInterfaceId = item.LastInterfaceId,
            Attempts = item.Attempts,
            NextUtc = item.NextUtc
        };

        private static string Resolve(string path) =>
            Path.GetFullPath(path, AppContext.BaseDirectory);
    }
}
