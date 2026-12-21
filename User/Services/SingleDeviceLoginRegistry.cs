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
    private readonly OneS.Login.BrowserLoginRegistry policy = new(() => clock.GetUtcNow());
    public bool TryAcquire(int userId, string device, string machine, out string token, out string occupiedMachine) =>
        policy.TryAcquire(userId, device, machine, out token, out occupiedMachine, out _);
    public bool ValidateAndTouch(int userId, string? device, string? token, bool touch = true) => policy.Validate(userId, device, token, touch);
    public string? BeginNavigation(int userId, string? device, string? token) => policy.BeginNavigation(userId, device, token);
    public void EndNavigation(int userId, string? device, string? token, string tabId, bool rendered) => policy.EndNavigation(userId, device, token, tabId, rendered);
    public bool UpdateTab(int userId, string? device, string? token, string tabId, bool open) => policy.UpdateTab(userId, device, token, tabId, open);
    public void Release(int userId, string? token) => policy.Release(userId, token);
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
