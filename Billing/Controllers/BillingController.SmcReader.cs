using Billing.Services.Implements;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using System.Text.RegularExpressions;

namespace Billing.Controllers;
public partial class BillingController
{
    [HttpGet]
    public async Task PaymentCardReader(string? station)
    {
        if (HttpContext.Session.GetInt32("UserID") is not > 0) { Response.StatusCode = 401; return; }
        if (!_configuration.GetValue<bool>("PmsCardReader:Enabled")) { Response.StatusCode = 503; return; }
        if (!HttpContext.WebSockets.IsWebSocketRequest) { Response.StatusCode = 400; return; }
        if (!Uri.TryCreate(Request.Headers.Origin.ToString(), UriKind.Absolute, out var origin)
            || !string.Equals(origin.Authority, Request.Host.Value, StringComparison.OrdinalIgnoreCase)
            || !string.Equals(origin.Scheme, Request.Scheme, StringComparison.OrdinalIgnoreCase))
        { Response.StatusCode = 403; return; }
        station = (string.IsNullOrWhiteSpace(station) ? _configuration["PmsCardReader:DefaultStation"] : station)?.Trim().ToLowerInvariant();
        if (station == null || !Regex.IsMatch(station, "^[a-z0-9][a-z0-9._-]{0,63}$")) { Response.StatusCode = 400; return; }
        await HttpContext.RequestServices.GetRequiredService<PmsCardReaderBroker>().SubscribeAsync(HttpContext, station);
    }
}
