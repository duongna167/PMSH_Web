using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using MyTv;

namespace PmsInterface
{
    public static class InterfaceServiceCollectionExtensions
    {
        public static IServiceCollection AddPmsInterfaces(this IServiceCollection services, IConfiguration configuration)
        {
            services.Configure<MyTvOptions>(configuration.GetSection(MyTvOptions.SectionName));
            services.AddHttpClient("MyTvIptv", (sp, client) =>
            {
                var options = sp.GetRequiredService<IOptions<MyTvOptions>>().Value;
                var baseUrl = (options.BaseUrl ?? "").Trim();
                if (!string.IsNullOrEmpty(baseUrl))
                    client.BaseAddress = new Uri(baseUrl.TrimEnd('/') + "/");
                client.Timeout = TimeSpan.FromSeconds(60);
            });
            services.AddSingleton<IMyTvIptvService, MyTvIptvService>();
            services.AddHostedService<MyTvInterfacePoller>();
            return services;
        }
    }
}
