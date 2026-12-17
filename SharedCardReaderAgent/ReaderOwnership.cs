namespace CardReaderAgent;

// One owner across every web and every browser tab for this physical reader.
public sealed class ReaderOwnership
{
    private readonly object gate = new();
    private readonly Func<DateTimeOffset> now;
    private (string Target, string Client, long FocusedAt, DateTimeOffset Expires)? owner;
    private long newestFocus;
    public ReaderOwnership(Func<DateTimeOffset>? clock = null) => now = clock ?? (() => DateTimeOffset.UtcNow);

    public void Claim(string target, string client, long focusedAt)
    {
        if (!Guid.TryParse(client, out _) || focusedAt <= 0 || focusedAt > now().ToUnixTimeMilliseconds() + 5000) return;
        lock (gate)
        {
            if (owner is { } expired && expired.Expires <= now()) owner = null;
            if (focusedAt < newestFocus) return;
            if (focusedAt == newestFocus && owner is { } sameTime
                && (sameTime.Target != target || sameTime.Client != client)) return;
            newestFocus = focusedAt;
            owner = (target, client, focusedAt, now().AddSeconds(4));
        }
    }

    public void Release(string target, string? client = null)
    {
        lock (gate)
            if (owner is { } current && current.Target == target && (client == null || current.Client == client)) owner = null;
    }

    public (string Target, string Client)? Current()
    {
        lock (gate)
        {
            if (owner is not { } current || current.Expires <= now()) { owner = null; return null; }
            return (current.Target, current.Client);
        }
    }
}
