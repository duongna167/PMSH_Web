using System.Net;
using Microsoft.AspNetCore.HttpOverrides;

namespace WebApp.Infrastructure;

public sealed class HostingSettings
{
    public string PublicOrigin { get; set; } = "";
    public bool RedirectHttpToHttps { get; set; }
    public bool UseHsts { get; set; }
    public bool TrustForwardedHeaders { get; set; }
    public string[] KnownProxies { get; set; } = [];
    public string[] KnownNetworks { get; set; } = [];
    public int ForwardLimit { get; set; } = 1;

    public Uri? Validate()
    {
        Uri? origin = null;
        if (!string.IsNullOrWhiteSpace(PublicOrigin))
        {
            if (!Uri.TryCreate(PublicOrigin, UriKind.Absolute, out origin)
                || origin.Scheme is not ("http" or "https") || origin.AbsolutePath != "/"
                || origin.UserInfo.Length > 0 || origin.Query.Length > 0 || origin.Fragment.Length > 0)
                throw new InvalidOperationException("Hosting:PublicOrigin must be an HTTP(S) origin without a path, credentials, query or fragment.");
        }
        if (RedirectHttpToHttps && origin?.Scheme != "https")
            throw new InvalidOperationException("Set Hosting:PublicOrigin to the HTTPS site origin before enabling RedirectHttpToHttps.");
        if (ForwardLimit is < 1 or > 32) throw new InvalidOperationException("Hosting:ForwardLimit must be between 1 and 32.");
        if (TrustForwardedHeaders && KnownProxies.Length + KnownNetworks.Length == 0)
            throw new InvalidOperationException("Configure Hosting:KnownProxies or KnownNetworks before trusting forwarded headers.");
        return origin;
    }
}

public static class ConfiguredHosting
{
    public static WebApplicationBuilder AddConfiguredHosting(this WebApplicationBuilder builder)
    {
        var settings = builder.Configuration.GetSection("Hosting").Get<HostingSettings>() ?? new();
        settings.Validate();
        builder.Services.AddSingleton(settings);
        return builder;
    }

    public static WebApplication UseConfiguredHosting(this WebApplication app)
    {
        var settings = app.Services.GetRequiredService<HostingSettings>();
        var origin = settings.Validate();
        if (settings.TrustForwardedHeaders)
        {
            var forwarded = new ForwardedHeadersOptions
            {
                ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto | ForwardedHeaders.XForwardedHost,
                ForwardLimit = settings.ForwardLimit
            };
            forwarded.KnownProxies.Clear();
            forwarded.KnownNetworks.Clear();
            foreach (var address in settings.KnownProxies) forwarded.KnownProxies.Add(IPAddress.Parse(address));
            foreach (var network in settings.KnownNetworks)
            {
                var parts = network.Split('/');
                if (parts.Length != 2 || !int.TryParse(parts[1], out var prefix)) throw new InvalidOperationException("Invalid Hosting:KnownNetworks CIDR.");
                forwarded.KnownNetworks.Add(new Microsoft.AspNetCore.HttpOverrides.IPNetwork(IPAddress.Parse(parts[0]), prefix));
            }
            // Runs before authentication, discovery, Origin checks and redirection.
            app.UseForwardedHeaders(forwarded);
        }
        if (settings.UseHsts) app.UseHsts();
        if (settings.RedirectHttpToHttps)
        {
            app.Use(async (context, next) =>
            {
                if (!context.Request.IsHttps)
                {
                    context.Response.StatusCode = StatusCodes.Status307TemporaryRedirect;
                    context.Response.Headers.Location = origin!.GetLeftPart(UriPartial.Authority)
                        + context.Request.PathBase + context.Request.Path + context.Request.QueryString;
                    return;
                }
                await next();
            });
        }
        return app;
    }
}
