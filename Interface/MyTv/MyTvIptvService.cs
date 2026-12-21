using System.Net.Http.Headers;
using System.Text;
using System.Text.Encodings.Web;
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

        public Task<(int HttpStatus, int MyTvCode, string SendJson, string ResBody)> UpdateCheckinInfoAsync(
            MyTvCheckinRequest request,
            string hotelId,
            CancellationToken cancellationToken) =>
            PostAsync("api/IPTV/updateCheckinInfo", SerializeRequest(request), hotelId, cancellationToken);

        public Task<(int HttpStatus, int MyTvCode, string SendJson, string ResBody)> UpdateMessageInfoAsync(
            MyTvMessageRequest request,
            string hotelId,
            CancellationToken cancellationToken) =>
            PostAsync("api/IPTV/updateMessageInfo", SerializeRequest(request), hotelId, cancellationToken);

        private async Task<(int HttpStatus, int MyTvCode, string SendJson, string ResBody)> PostAsync(
            string path,
            string json,
            string hotelId,
            CancellationToken cancellationToken)
        {
            var client = _httpClientFactory.CreateClient("MyTvIptv");
            using var httpRequest = new HttpRequestMessage(HttpMethod.Post, path);
            httpRequest.Headers.TryAddWithoutValidation("pms-token", _options.Token ?? "");
            httpRequest.Headers.TryAddWithoutValidation("hotel-id", hotelId ?? "");
            httpRequest.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
            httpRequest.Content = new StringContent(json, Encoding.UTF8, "application/json");

            using var response = await client.SendAsync(httpRequest, cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            var httpStatus = (int)response.StatusCode;
            var myTvCode = ParseMyTvCode(body) ?? 0;
            return (httpStatus, myTvCode, json, body ?? "");
        }

        private static readonly JsonSerializerOptions JsonUtf8 = new()
        {
            Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping
        };

        internal static string SerializeRequest(MyTvCheckinRequest request) =>
            JsonSerializer.Serialize(request, JsonUtf8);

        internal static string SerializeRequest(MyTvMessageRequest request) =>
            JsonSerializer.Serialize(request, JsonUtf8);

        internal static int? ParseMyTvCode(string? body)
        {
            if (string.IsNullOrWhiteSpace(body))
                return null;

            try
            {
                using var doc = JsonDocument.Parse(body);
                var root = doc.RootElement;
                var asInt = ReadInt32(root);
                if (asInt.HasValue)
                    return asInt;

                if (root.ValueKind == JsonValueKind.Object)
                {
                    foreach (var name in new[] { "result", "Result", "code", "Code", "resultCode", "ResultCode" })
                    {
                        if (root.TryGetProperty(name, out var p))
                        {
                            var c = ReadInt32(p);
                            if (c.HasValue)
                                return c;
                        }
                    }
                }
            }
            catch (JsonException)
            {
                if (int.TryParse(body.Trim(), out var plain))
                    return plain;
            }

            return null;
        }

        private static int? ReadInt32(JsonElement p)
        {
            if (p.ValueKind == JsonValueKind.Number && p.TryGetInt32(out var n))
                return n;
            if (p.ValueKind == JsonValueKind.String && int.TryParse(p.GetString(), out var s))
                return s;
            return null;
        }
    }
}
