using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using User.Services;

namespace WebApp.Infrastructure;

public static class SingleDeviceLoginGuard
{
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
        if (ownerId.HasValue && (!userId.HasValue || userId == ownerId)
            && (!pending.HasValue || pending == ownerId)
            && registry.ValidateAndTouch(ownerId.Value, context.Request.Cookies[SingleDeviceLoginRegistry.DeviceCookie], context.Session.GetString(SingleDeviceLoginRegistry.LeaseTokenKey)))
        { await next(); return; }

        context.Session.Clear();
        await context.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        if (HttpMethods.IsGet(context.Request.Method) && !context.WebSockets.IsWebSocketRequest
            && context.Request.Headers.Accept.ToString().Contains("text/html", StringComparison.OrdinalIgnoreCase))
        {
            var station = context.Request.Query["cardStation"].ToString().Trim().ToLowerInvariant();
            var stationQuery = System.Text.RegularExpressions.Regex.IsMatch(station, "^[a-z0-9][a-z0-9._-]{0,63}$")
                ? QueryString.Create("cardStation", station).ToString() : "";
            context.Response.Redirect("/User/Index" + stationQuery);
        }
        else {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            await context.Response.WriteAsJsonAsync(new { code = -1, msg = "Your login session has expired. Please sign in again." });
        }
    }
}
