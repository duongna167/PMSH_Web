using System.Data;
using System.Text.Encodings.Web;
using System.Text.Json;
using BaseBusiness.util;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using MyTv.Dto;

namespace MyTv
{
    public class MyTvInterfacePoller : BackgroundService
    {
        private static readonly HashSet<string> PostKeys = new(StringComparer.OrdinalIgnoreCase)
        {
            "GI", "RR", "GC", "RICO", "GO", "RICI"
        };

        private static readonly HashSet<string> OccupancyChangeKeys = new(StringComparer.OrdinalIgnoreCase)
        {
            "GO", "RICI", "RR"
        };

        private readonly IMyTvIptvService _iptv;
        private readonly ILogger<MyTvInterfacePoller> _logger;
        private readonly MyTvOptions _options;
        private readonly SemaphoreSlim _tick = new(1, 1);

        public MyTvInterfacePoller(
            IMyTvIptvService iptv,
            ILogger<MyTvInterfacePoller> logger,
            IOptions<MyTvOptions> options)
        {
            _iptv = iptv;
            _logger = logger;
            _options = options.Value;
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            var interval = TimeSpan.FromSeconds(_options.IntervalSeconds > 0 ? _options.IntervalSeconds : 30);
            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    await Task.Delay(interval, stoppingToken);
                    if (!await _tick.WaitAsync(0, stoppingToken))
                    {
                        FileLog("skip tick: previous still running");
                        continue;
                    }

                    try
                    {
                        await ProcessBatchAsync(stoppingToken);
                    }
                    finally
                    {
                        _tick.Release();
                    }
                }
                catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
                {
                    break;
                }
                catch (Exception ex)
                {
                    FileLog("poller error: " + ex.Message);
                    _logger.LogError(ex, "MyTV poller error");
                }
            }
        }

        private async Task ProcessBatchAsync(CancellationToken stoppingToken)
        {
            if (!_options.Enabled)
                return;

            var cursorRow = TextUtils.Select(
                "SELECT TOP 1 KeyValue FROM ConfigSystem WITH (NOLOCK) WHERE KeyName = 'IF_IPTV'");
            if (cursorRow.Rows.Count == 0)
            {
                FileLog("IF_IPTV missing in ConfigSystem; skip (no INSERT)");
                return;
            }

            var token = _options.Token ?? "";
            var hotelId = (_options.HotelId ?? "").Trim();
            if (string.IsNullOrWhiteSpace(token) || string.IsNullOrWhiteSpace(hotelId))
            {
                FileLog("skip POST: Token or hotel-id empty (MyTv appsettings, not ConfigSystem)");
                return;
            }

            if (!long.TryParse(Convert.ToString(cursorRow.Rows[0]["KeyValue"])?.Trim(), out var cursor))
                cursor = 0;

            var batchSize = _options.BatchSize > 0 ? _options.BatchSize : 100;
            var sql = "SELECT TOP (" + batchSize + ") ID, KeyValue, Description FROM Interface WITH (NOLOCK) " +
                      "WHERE ID > " + cursor + " ORDER BY ID ASC";
            DataTable dt;
            try
            {
                dt = TextUtils.Select(sql);
            }
            catch (Exception ex)
            {
                FileLog("select Interface error: " + ex.Message);
                return;
            }

            var postedRooms = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            for (var i = 0; i < dt.Rows.Count; i++)
            {
                if (stoppingToken.IsCancellationRequested)
                    break;

                var id = Convert.ToString(dt.Rows[i]["ID"]) ?? "";
                var key = (Convert.ToString(dt.Rows[i]["KeyValue"]) ?? "").Trim();
                var description = Convert.ToString(dt.Rows[i]["Description"]) ?? "";
                var room = ParsePipeTag(description, "RN");
                var oldRoom = ParsePipeTag(description, "RO");

                try
                {
                    if (!PostKeys.Contains(key))
                    {
                        FileLog("InterfaceID=" + id + " ma=" + key + " room=" + room + " skip");
                        AdvanceCursor(id);
                        continue;
                    }

                    if (string.IsNullOrWhiteSpace(room))
                    {
                        FileLog("InterfaceID=" + id + " ma=" + key + " skip empty room");
                        AdvanceCursor(id);
                        continue;
                    }

                    if (!OccupancyChangeKeys.Contains(key) && postedRooms.Contains(room))
                    {
                        FileLog("InterfaceID=" + id + " ma=" + key + " room=" + room + " skip duplicate room this tick");
                        AdvanceCursor(id);
                        continue;
                    }

                    var guests = HydrateGuests(room);
                    await PostCheckinAsync(id, key, room, guests, hotelId, stoppingToken);
                    postedRooms.Add(room);

                    if (key.Equals("RR", StringComparison.OrdinalIgnoreCase)
                        && !string.IsNullOrWhiteSpace(oldRoom)
                        && !oldRoom.Equals(room, StringComparison.OrdinalIgnoreCase)
                        && HydrateGuests(oldRoom).Count == 0)
                    {
                        await PostCheckinAsync(id, key, oldRoom, new List<MyTvGuestDto>(), hotelId, stoppingToken);
                        postedRooms.Add(oldRoom);
                    }

                    AdvanceCursor(id);
                }
                catch (Exception ex)
                {
                    FileLog("InterfaceID=" + id + " ma=" + key + " room=" + room + " err=" + ex.Message);
                    AdvanceCursor(id);
                }
            }
        }

        private async Task PostCheckinAsync(
            string interfaceId,
            string key,
            string room,
            List<MyTvGuestDto> guests,
            string hotelId,
            CancellationToken cancellationToken)
        {
            var request = new MyTvCheckinRequest { Room = room, Guests = guests ?? new List<MyTvGuestDto>() };
            var (httpStatus, myTvCode, sendJson, resBody) = await _iptv.UpdateCheckinInfoAsync(request, hotelId, cancellationToken);
            var prefix = "InterfaceID=" + interfaceId + " ma=" + key + " room=" + room;
            FileLogTo(SendLogPath(), prefix + " " + OneLine(sendJson));
            FileLogTo(ResLogPath(), prefix + " HTTP=" + httpStatus + " MyTvCode=" + myTvCode + " " + OneLine(PrettyUtf8Json(resBody)));
        }

        internal static List<MyTvGuestDto> HydrateGuests(string roomNo)
        {
            var guests = new List<MyTvGuestDto>();
            var safeRoom = (roomNo ?? "").Replace("'", "''");
            DataTable dt;
            try
            {
                dt = TextUtils.Select(
                    "SELECT Title, LastName, FirstName, ArrivalDate, DepartureDate, MainGuest " +
                    "FROM Reservation WITH (NOLOCK) " +
                    "WHERE Status IN (1, 6) AND RoomNo = '" + safeRoom + "' " +
                    "ORDER BY CASE WHEN MainGuest = 1 THEN 0 ELSE 1 END, ID");
            }
            catch
            {
                return guests;
            }

            for (var i = 0; i < dt.Rows.Count; i++)
            {
                var lastName = Convert.ToString(dt.Rows[i]["LastName"])?.Trim() ?? "";
                var firstName = Convert.ToString(dt.Rows[i]["FirstName"])?.Trim() ?? "";
                if (string.IsNullOrEmpty(lastName) && string.IsNullOrEmpty(firstName))
                    continue;

                guests.Add(new MyTvGuestDto
                {
                    Title = Convert.ToString(dt.Rows[i]["Title"])?.Trim() ?? "",
                    LastName = lastName,
                    FirstName = firstName,
                    Arrival = FormatDate(dt.Rows[i]["ArrivalDate"]),
                    Departure = FormatDate(dt.Rows[i]["DepartureDate"])
                });
            }

            return guests;
        }

        internal static string ParseRoomNo(string description) => ParsePipeTag(description, "RN");

        internal static string ParsePipeTag(string description, string tag)
        {
            if (string.IsNullOrEmpty(description) || string.IsNullOrEmpty(tag))
                return "";

            foreach (var part in description.Split('|'))
            {
                if (part.Length > tag.Length && part.StartsWith(tag, StringComparison.OrdinalIgnoreCase))
                    return part.Substring(tag.Length).Trim();
            }

            return "";
        }

        private static string FormatDate(object value)
        {
            if (value == null || value == DBNull.Value)
                return "";
            if (value is DateTime dt && dt.Year > 1900)
                return dt.ToString("yyyy/MM/dd HH:mm:ss");
            if (DateTime.TryParse(Convert.ToString(value), out var parsed) && parsed.Year > 1900)
                return parsed.ToString("yyyy/MM/dd HH:mm:ss");
            return "";
        }

        private static void AdvanceCursor(string interfaceId)
        {
            if (string.IsNullOrWhiteSpace(interfaceId))
                return;
            var safe = interfaceId.Trim().Replace("'", "''");
            TextUtils.ExcuteSQL(
                "UPDATE ConfigSystem SET KeyValue = '" + safe + "' WHERE KeyName = 'IF_IPTV'");
        }

        private static readonly JsonSerializerOptions Utf8Json = new()
        {
            Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping
        };

        private static string PrettyUtf8Json(string? json)
        {
            if (string.IsNullOrWhiteSpace(json))
                return json ?? "";
            try
            {
                using var doc = JsonDocument.Parse(json);
                return JsonSerializer.Serialize(doc.RootElement, Utf8Json);
            }
            catch
            {
                return json;
            }
        }

        private static string OneLine(string? text)
        {
            if (string.IsNullOrEmpty(text))
                return "";
            return text.Replace("\r", " ").Replace("\n", " ").Trim();
        }

        private string SendLogPath() => SiblingLog(_options.LogPath, "log_send.log");
        private string ResLogPath() => SiblingLog(_options.LogPath, "log_res.log");

        private static string SiblingLog(string logPath, string fileName)
        {
            if (string.IsNullOrWhiteSpace(logPath))
                return Path.Combine("logs", fileName);
            var dir = Path.GetDirectoryName(logPath);
            return string.IsNullOrEmpty(dir) ? fileName : Path.Combine(dir, fileName);
        }

        private void FileLog(string line)
        {
            FileLogTo(_options.LogPath, line);
        }

        private void FileLogTo(string path, string line)
        {
            MyTvFileLog.Write(path, line);
            _logger.LogInformation("MyTV {Line}", line);
        }
    }
}
