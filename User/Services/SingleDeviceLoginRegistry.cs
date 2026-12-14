using Microsoft.AspNetCore.Http;
using System.Net;

namespace User.Services;

/// <summary>One active browser/device lease per account in this PMS application instance.</summary>
public sealed class SingleDeviceLoginRegistry(TimeProvider clock)
{
    public const string DeviceCookie = "PMS.LoginDevice";
    public const string LeaseUserKey = "PMS.Login.UserId";
    public const string LeaseTokenKey = "PMS.Login.Token";
    public static readonly TimeSpan IdleTimeout = TimeSpan.FromMinutes(30);
    private readonly object gate = new();
    private readonly Dictionary<int, Entry> entries = new();
    private sealed record Entry(string Device, string Machine, string Token, DateTimeOffset Seen);

    public bool TryAcquire(int userId, string device, string machine, out string token, out string occupiedMachine)
    {
        lock (gate)
        {
            var now = clock.GetUtcNow();
            foreach (var id in entries.Where(p => now - p.Value.Seen >= IdleTimeout).Select(p => p.Key).ToArray()) entries.Remove(id);
            if (entries.TryGetValue(userId, out var existing))
            {
                token = existing.Token; occupiedMachine = existing.Machine;
                if (existing.Device != device) return false;
                entries[userId] = existing with { Seen = now };
                return true;
            }
            token = Guid.NewGuid().ToString("N"); occupiedMachine = "";
            entries[userId] = new Entry(device, machine, token, now);
            return true;
        }
    }
    public bool ValidateAndTouch(int userId, string? device, string? token)
    {
        lock (gate)
        {
            if (!entries.TryGetValue(userId, out var entry) || entry.Device != device || entry.Token != token) return false;
            var now = clock.GetUtcNow();
            if (now - entry.Seen >= IdleTimeout) { entries.Remove(userId); return false; }
            entries[userId] = entry with { Seen = now }; return true;
        }
    }
    public void Release(int userId, string? token)
    {
        lock (gate)
            if (entries.TryGetValue(userId, out var entry) && entry.Token == token) entries.Remove(userId);
    }
    public static string GetDevice(HttpContext context)
    {
        var value = context.Request.Cookies[DeviceCookie];
        if (Guid.TryParseExact(value, "N", out _)) return value!;
        value = Guid.NewGuid().ToString("N");
        context.Response.Cookies.Append(DeviceCookie, value, new CookieOptions {
            HttpOnly = true, Secure = context.Request.IsHttps, SameSite = SameSiteMode.Lax,
            IsEssential = true, Path = "/", MaxAge = TimeSpan.FromDays(365)
        });
        return value;
    }
    public static async Task<string> MachineNameAsync(HttpContext context)
    {
        var ip = context.Connection.RemoteIpAddress;
        if (ip == null) return "Unknown device";
        if (ip.IsIPv4MappedToIPv6) ip = ip.MapToIPv4();
        if (IPAddress.IsLoopback(ip)) return Environment.MachineName;
        try {
            var host = await Dns.GetHostEntryAsync(ip).WaitAsync(TimeSpan.FromSeconds(1));
            if (!string.IsNullOrWhiteSpace(host.HostName) && host.HostName != ip.ToString()) return host.HostName + " (" + ip + ")";
        } catch (Exception ex) when (ex is System.Net.Sockets.SocketException or TimeoutException or ArgumentException) { }
        return ip.ToString();
    }
}
