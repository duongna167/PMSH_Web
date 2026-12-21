using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using User.Services;

namespace WebApp.Infrastructure;

public static class SingleDeviceLoginGuard
{
    public const string DocumentKey = "PMS.Login.Document";
    public const string RenderedKey = "PMS.Login.Rendered";
    public static async Task Enforce(HttpContext context, Func<Task> next)
    {
        var path = context.Request.Path.Value ?? "";
        if (path.Equals("/User", StringComparison.OrdinalIgnoreCase)
            || path.Equals("/User/Index", StringComparison.OrdinalIgnoreCase)
            || path.Equals("/User/Login", StringComparison.OrdinalIgnoreCase)
            || path.Equals("/User/Logout", StringComparison.OrdinalIgnoreCase)
            || path.Equals("/User/CancelChangePassword", StringComparison.OrdinalIgnoreCase))
        { await next(); return; }
        var userId = context.Session.GetInt32("UserID");
        var pending = context.Session.GetInt32("PendingChangeUserId");
        var ownerId = context.Session.GetInt32(SingleDeviceLoginRegistry.LeaseUserKey);
        if (!userId.HasValue && !pending.HasValue && !ownerId.HasValue) { await next(); return; }
        var registry = context.RequestServices.GetRequiredService<SingleDeviceLoginRegistry>();
        var device = context.Request.Cookies[SingleDeviceLoginRegistry.DeviceCookie];
        var token = context.Session.GetString(SingleDeviceLoginRegistry.LeaseTokenKey);
        bool presence = path.Equals("/User/TabPresence", StringComparison.OrdinalIgnoreCase);
        if (ownerId.HasValue && (!userId.HasValue || userId == ownerId)
            && (!pending.HasValue || pending == ownerId)
            && registry.ValidateAndTouch(ownerId.Value, device, token, !presence))
        {
            var dest = context.Request.Headers["Sec-Fetch-Dest"].ToString();
            bool navigation = HttpMethods.IsGet(context.Request.Method)
                && !context.WebSockets.IsWebSocketRequest
                && !string.Equals(context.Request.Headers["X-Requested-With"], "XMLHttpRequest", StringComparison.OrdinalIgnoreCase)
                && (dest is "document" or "iframe" || (dest.Length == 0 && context.Request.Headers.Accept.ToString().Contains("text/html", StringComparison.OrdinalIgnoreCase)));
            var tab = navigation ? registry.BeginNavigation(ownerId.Value, device, token) : null;
            if (tab != null) context.Items[DocumentKey] = tab;
            bool completed = false;
            try { await next(); completed = true; }
            finally
            {
                if (tab != null) registry.EndNavigation(ownerId.Value, device, token, tab,
                    completed && context.Response.StatusCode < 400 && !context.RequestAborted.IsCancellationRequested && context.Items.ContainsKey(RenderedKey));
            }
            return;
        }
        context.Session.Clear();
        await context.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        if (HttpMethods.IsGet(context.Request.Method) && !context.WebSockets.IsWebSocketRequest
            && context.Request.Headers.Accept.ToString().Contains("text/html", StringComparison.OrdinalIgnoreCase))
        {
            var station = context.Request.Query["cardStation"].ToString().Trim().ToLowerInvariant();
            var query = System.Text.RegularExpressions.Regex.IsMatch(station, "^[a-z0-9][a-z0-9._-]{0,63}$")
                ? QueryString.Create("cardStation", station).ToString() : "";
            context.Response.Redirect("/User/Index" + query);
        }
        else
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            await context.Response.WriteAsJsonAsync(new { code = "session", msg = "Your login session has expired. Please sign in again." });
        }
    }
}
