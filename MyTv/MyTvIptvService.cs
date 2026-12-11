using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Options;
using MyTv.Dto;

namespace MyTv
{
    public class MyTvIptvService : IMyTvIptvService
    {
        private readonly IHttpClientFactory _httpClientFactory;
        private readonly MyTvOptions _options;

        public MyTvIptvService(IHttpClientFactory httpClientFactory, IOptions<MyTvOptions> options)
        {
            _httpClientFactory = httpClientFactory;
            _options = options.Value;
        }

        public async Task<(int HttpStatus, int MyTvCode, string Error)> UpdateCheckinInfoAsync(
            MyTvCheckinRequest request,
            string hotelId,
            CancellationToken cancellationToken)
        {
            var client = _httpClientFactory.CreateClient("MyTvIptv");
            using var httpRequest = new HttpRequestMessage(HttpMethod.Post, "api/IPTV/updateCheckinInfo");
            httpRequest.Headers.TryAddWithoutValidation("pms-token", _options.Token ?? "");
            httpRequest.Headers.TryAddWithoutValidation("hotel-id", hotelId ?? "");
            httpRequest.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));

            var json = JsonSerializer.Serialize(request);
            httpRequest.Content = new StringContent(json, Encoding.UTF8, "application/json");

            using var response = await client.SendAsync(httpRequest, cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            var httpStatus = (int)response.StatusCode;
            var myTvCode = ParseMyTvCode(body);
            var error = myTvCode == 1 ? "" : Truncate(body);
            return (httpStatus, myTvCode, error);
        }

        private static int ParseMyTvCode(string body)
        {
            if (string.IsNullOrWhiteSpace(body))
                return 0;

            try
            {
                using var doc = JsonDocument.Parse(body);
                var root = doc.RootElement;
                if (root.ValueKind == JsonValueKind.Number && root.TryGetInt32(out var n))
                    return n;
                if (root.ValueKind != JsonValueKind.Object)
                    return 0;
                foreach (var name in new[] { "code", "Code", "resultCode", "ResultCode" })
                {
                    if (root.TryGetProperty(name, out var p) && p.TryGetInt32(out var c))
                        return c;
                }
            }
            catch
            {
                if (int.TryParse(body.Trim(), out var plain))
                    return plain;
            }

            return 0;
        }

        private static string Truncate(string? text)
        {
            if (string.IsNullOrEmpty(text))
                return "";
            text = text.Replace("\r", " ").Replace("\n", " ").Trim();
            return text.Length <= 300 ? text : text.Substring(0, 300);
        }
    }
}
