using System.Text.Json;
using System.Text.Json.Nodes;

namespace HuneLockerAgent;

// Nhật ký bền vững của từng lệnh: lưu TRƯỚC khi gọi KeyCard và lưu kết quả TRƯỚC khi gửi lên máy chủ.
// Nhờ vậy cùng operationId không bao giờ bị ghi thẻ hai lần, và kết quả chưa được ACK sẽ gửi lại khi nối lại.
public sealed class CommandJournal
{
    public const string Received = "Received";
    public const string Writing = "Writing";
    public const string Done = "Done";

    public sealed class Entry
    {
        public Guid OperationId { get; set; }
        public int PropertyId { get; set; }
        public string Command { get; set; } = "";
        public string Stage { get; set; } = Received;
        public JsonObject? Result { get; set; }
        public bool Acked { get; set; }
        public DateTime UpdatedAt { get; set; } = DateTime.Now;
    }

    private readonly string _file;
    private readonly object _sync = new();
    private readonly Dictionary<Guid, Entry> _entries;

    public CommandJournal(string? path=null)
    {
        _file=path??Path.Combine(AgentLog.DataDirectory,"journal.json");
        try
        {
            _entries = File.Exists(_file)
                ? (JsonSerializer.Deserialize<List<Entry>>(File.ReadAllText(_file)) ?? new()).ToDictionary(e => e.OperationId)
                : new();
        }
        catch (Exception exception)
        {
            throw new InvalidOperationException("Agent journal cannot be read. Restore the journal before issuing cards.",exception);
        }
    }

    public Entry? Get(Guid id) { lock (_sync) return _entries.TryGetValue(id, out var e) ? e : null; }

    public List<Entry> All() { lock (_sync) return _entries.Values.ToList(); }

    public void Save(Entry entry)
    {
        lock (_sync)
        {
            entry.UpdatedAt = DateTime.Now;
            _entries[entry.OperationId] = entry;
            // Bỏ các lệnh đã ACK quá 7 ngày cho file gọn.
            foreach (var old in _entries.Values.Where(e => e.Acked && e.UpdatedAt < DateTime.Now.AddDays(-7)).Select(e => e.OperationId).ToList())
                _entries.Remove(old);
            Directory.CreateDirectory(Path.GetDirectoryName(_file)!);
            var temp = _file + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(_entries.Values.ToList()));
            File.Move(temp, _file, true);
        }
    }
}
