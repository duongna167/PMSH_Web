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

        private readonly IMyTvIptvService _iptv;
        private readonly ILogger<MyTvInterfacePoller> _logger;
        private readonly MyTvOptions _options;
        private readonly string _contentRoot;
        private readonly SemaphoreSlim _tick = new(1, 1);
        private readonly MyTvRetryQueue _retries;
        private readonly MyTvBirthdaySent _birthdays;

        public MyTvInterfacePoller(
            IMyTvIptvService iptv,
            ILogger<MyTvInterfacePoller> logger,
            IOptions<MyTvOptions> options,
            IHostEnvironment env)
        {
            _iptv = iptv;
            _logger = logger;
            _options = options.Value;
            _contentRoot = string.IsNullOrWhiteSpace(env.ContentRootPath)
                ? AppContext.BaseDirectory
                : env.ContentRootPath;
            _retries = new MyTvRetryQueue(RetryFilePath(), FileLog);
            _birthdays = new MyTvBirthdaySent(BirthdaySentPath(), FileLog);
        }

        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            var interval = TimeSpan.FromSeconds(_options.IntervalSeconds > 0 ? _options.IntervalSeconds : 30);
            FileLog("started enabled=" + _options.Enabled + " log=" + LogRoot());
            while (!stoppingToken.IsCancellationRequested)
            {
                try
                {
                    if (!await _tick.WaitAsync(0, stoppingToken))
                    {
                        FileLog("skip tick: previous still running");
                    }
                    else
                    {
                        try
                        {
                            await ProcessBatchAsync(stoppingToken);
                        }
                        finally
                        {
                            _tick.Release();
                        }
                    }

                    await Task.Delay(interval, stoppingToken);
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
            {
                FileLog("skip: MyTv.Enabled=false");
                return;
            }

            var token = _options.Token ?? "";
            var hotelId = (_options.HotelId ?? "").Trim();
            if (string.IsNullOrWhiteSpace(token) || string.IsNullOrWhiteSpace(hotelId))
            {
                FileLog("skip POST: Token or hotel-id empty (MyTv appsettings, not ConfigSystem)");
                return;
            }

            await ProcessRetriesAsync(hotelId, stoppingToken);
            await ProcessBirthdaysAsync(hotelId, stoppingToken);

            var cursorRow = TextUtils.Select(
                "SELECT TOP 1 KeyValue FROM ConfigSystem WITH (NOLOCK) WHERE KeyName = 'IF_IPTV'");
            if (cursorRow.Rows.Count == 0)
            {
                FileLog("IF_IPTV missing in ConfigSystem; skip (no INSERT)");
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

                    var roomSuperseded = LaterEventTouchesRoom(dt, i, room);
                    var oldSuperseded = key.Equals("RR", StringComparison.OrdinalIgnoreCase)
                        && !string.IsNullOrWhiteSpace(oldRoom)
                        && !oldRoom.Equals(room, StringComparison.OrdinalIgnoreCase)
                        && LaterEventTouchesRoom(dt, i, oldRoom);

                    if (roomSuperseded)
                    {
                        FileLog("InterfaceID=" + id + " ma=" + key + " room=" + room
                            + " skip superseded by later event this tick");
                    }
                    else
                    {
                        await SyncRoomAsync(id, key, room, hotelId, 1, stoppingToken);
                    }

                    if (key.Equals("RR", StringComparison.OrdinalIgnoreCase)
                        && !string.IsNullOrWhiteSpace(oldRoom)
                        && !oldRoom.Equals(room, StringComparison.OrdinalIgnoreCase)
                        && !oldSuperseded)
                    {
                        await SyncRoomAsync(id, key, oldRoom, hotelId, 1, stoppingToken);
                    }

                    AdvanceCursor(id);
                }
                catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
                {
                    throw;
                }
                catch (Exception ex)
                {
                    FileLog("InterfaceID=" + id + " ma=" + key + " room=" + room + " err=" + ex.Message);
                    _logger.LogError(ex, "MyTV could not finish interface event {InterfaceId} ({Key}, room {Room})", id, key, room);
                    // Replay this event if the cursor update or a retry queue write failed.
                    return;
                }
            }
        }

        private async Task ProcessRetriesAsync(string hotelId, CancellationToken stoppingToken)
        {
            var due = _retries.DueNow(DateTime.UtcNow);
            var max = MaxAttempts();

            foreach (var item in due)
            {
                if (stoppingToken.IsCancellationRequested)
                    break;

                var attempt = item.Attempts + 1;
                if (attempt > max)
                {
                    FileLog("InterfaceID=" + item.LastInterfaceId + " ma=" + item.Key + " room=" + item.Room
                        + " retry drop attempts=" + item.Attempts + "/" + max);
                    _retries.Remove(item.Room);
                    continue;
                }

                await SyncRoomAsync(item.LastInterfaceId, item.Key, item.Room, hotelId, attempt, stoppingToken);
            }
        }

        private async Task ProcessBirthdaysAsync(string hotelId, CancellationToken stoppingToken)
        {
            DateTime biz;
            try
            {
                var bizRow = TextUtils.Select("SELECT TOP 1 BusinessDate FROM BusinessDate WITH (NOLOCK)");
                if (bizRow.Rows.Count == 0 || !DateTime.TryParse(Convert.ToString(bizRow.Rows[0][0]), out biz) || biz.Year <= 1900)
                {
                    FileLog("BDAY skip: BusinessDate missing");
                    return;
                }
            }
            catch (Exception ex)
            {
                FileLog("BDAY BusinessDate error: " + ex.Message);
                return;
            }

            var dateKey = biz.ToString("yyyy-MM-dd");
            DataTable dt;
            try
            {
                dt = TextUtils.Select(
                    "SELECT r.RoomNo, r.Title, r.LastName, r.FirstName, r.ID " +
                    "FROM Reservation r WITH (NOLOCK) " +
                    "INNER JOIN Profile p WITH (NOLOCK) ON p.ID = r.ProfileIndividualID " +
                    "WHERE r.Status = 1 AND ISNULL(r.RoomNo,'') <> '' " +
                    "AND p.DateOfBirth IS NOT NULL AND p.DateOfBirth > '19000101' " +
                    "AND DAY(p.DateOfBirth) = " + biz.Day + " AND MONTH(p.DateOfBirth) = " + biz.Month + " " +
                    "ORDER BY r.RoomNo, CASE WHEN r.MainGuest = 1 THEN 0 ELSE 1 END, r.ID");
            }
            catch (Exception ex)
            {
                FileLog("BDAY select error: " + ex.Message);
                return;
            }

            var byRoom = new Dictionary<string, List<MyTvMessageDto>>(StringComparer.OrdinalIgnoreCase);
            var enterTime = DateTime.Now.ToString("yyyy/MM/dd HH:mm:ss");
            for (var i = 0; i < dt.Rows.Count; i++)
            {
                var room = (Convert.ToString(dt.Rows[i]["RoomNo"]) ?? "").Trim();
                if (string.IsNullOrEmpty(room))
                    continue;
                var display = FormatBirthdayDisplay(
                    Convert.ToString(dt.Rows[i]["Title"]),
                    Convert.ToString(dt.Rows[i]["LastName"]),
                    Convert.ToString(dt.Rows[i]["FirstName"]));
                if (string.IsNullOrEmpty(display))
                    continue;
                if (!byRoom.TryGetValue(room, out var list))
                {
                    list = new List<MyTvMessageDto>();
                    byRoom[room] = list;
                }

                list.Add(new MyTvMessageDto
                {
                    Title = "Happy birthday",
                    Message = "Happy birthday, " + display,
                    MessagesEnterTime = enterTime
                });
            }

            foreach (var kv in byRoom)
            {
                if (stoppingToken.IsCancellationRequested)
                    break;

                var room = kv.Key;
                var prefix = "BDAY room=" + room;
                if (_birthdays.WasSent(room, dateKey))
                {
                    FileLog(prefix + " skip already sent " + dateKey);
                    continue;
                }

                var request = new MyTvMessageRequest { Room = room, Messages = kv.Value };
                try
                {
                    FileLogTo(SendLogPath(), prefix + " " + OneLine(MyTvIptvService.SerializeRequest(request)));
                    var (httpStatus, myTvCode, _, resBody) =
                        await _iptv.UpdateMessageInfoAsync(request, hotelId, stoppingToken);
                    FileLogTo(ResLogPath(), prefix + " HTTP=" + httpStatus + " MyTvCode=" + myTvCode
                        + " " + OneLine(PrettyUtf8Json(resBody)));

                    if (httpStatus >= 200 && httpStatus <= 299 && myTvCode == 1)
                    {
                        _birthdays.MarkSent(room, dateKey);
                        FileLog(prefix + " POST ok guests=" + kv.Value.Count);
                    }
                    else if (httpStatus is 0 or 408 or 429 || httpStatus >= 500
                        || (httpStatus >= 200 && httpStatus <= 299 && MyTvIptvService.ParseMyTvCode(resBody) is null))
                    {
                        LogBirthdayFail(room, dateKey, prefix,
                            "POST transient HTTP=" + httpStatus + " MyTvCode=" + myTvCode);
                    }
                    else
                    {
                        LogBirthdayFail(room, dateKey, prefix,
                            "POST business HTTP=" + httpStatus + " MyTvCode=" + myTvCode);
                    }
                }
                catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
                {
                    throw;
                }
                catch (Exception ex)
                {
                    LogBirthdayFail(room, dateKey, prefix, "err=" + ex.Message);
                }
            }
        }

        internal static string FormatBirthdayDisplay(string? title, string? pmsLastName, string? pmsFirstName)
        {
            var (firstName, lastName) = ToMyTvName(pmsLastName, pmsFirstName);
            var name = (firstName + " " + lastName).Trim();
            if (string.IsNullOrEmpty(name))
                return "";
            var t = (title ?? "").Trim().TrimEnd('.');
            return t.Length > 0 ? t + ". " + name : name;
        }

        private async Task SyncRoomAsync(
            string interfaceId,
            string key,
            string room,
            string hotelId,
            int attempt,
            CancellationToken cancellationToken)
        {
            var prefix = "InterfaceID=" + interfaceId + " ma=" + key + " room=" + room;
            var max = MaxAttempts();
            var attemptPrefix = attempt > 1 ? prefix + " retry attempt=" + attempt + "/" + max : prefix;
            var outcome = await TrySyncRoomAsync(room, hotelId, key, attemptPrefix, cancellationToken);
            if (outcome == PostOutcome.Success)
            {
                _retries.Remove(room);
                return;
            }

            if (outcome == PostOutcome.Business)
            {
                FileLog(attemptPrefix + " drop business");
                if (attempt > 1)
                    _retries.Remove(room);
                return;
            }

            if (attempt >= max)
            {
                _retries.Remove(room);
                FileLog(prefix + " retry drop attempt=" + attempt + "/" + max);
                return;
            }

            var queued = _retries.Enqueue(room, key, interfaceId, attempt, BackoffSeconds());
            FileLog(prefix + " retry attempt=" + queued.Attempts + "/" + max
                + " due=" + queued.NextUtc.ToString("yyyy-MM-dd HH:mm:ss") + "Z");
        }

        private async Task<PostOutcome> TrySyncRoomAsync(
            string room,
            string hotelId,
            string key,
            string prefix,
            CancellationToken cancellationToken)
        {
            cancellationToken.ThrowIfCancellationRequested();
            List<MyTvGuestDto> guests;
            try
            {
                guests = HydrateGuests(room, key);
            }
            catch (Exception ex)
            {
                FileLog(prefix + " Reservation read error: " + ex.Message);
                return PostOutcome.Transient;
            }

            var request = new MyTvCheckinRequest { Room = room, Guests = guests };
            cancellationToken.ThrowIfCancellationRequested();
            try
            {
                FileLogTo(SendLogPath(), prefix + " " + OneLine(MyTvIptvService.SerializeRequest(request)));
                var (httpStatus, myTvCode, _, resBody) =
                    await _iptv.UpdateCheckinInfoAsync(request, hotelId, cancellationToken);
                FileLogTo(ResLogPath(), prefix + " HTTP=" + httpStatus + " MyTvCode=" + myTvCode + " " + OneLine(PrettyUtf8Json(resBody)));

                if (httpStatus >= 200 && httpStatus <= 299)
                {
                    if (MyTvIptvService.ParseMyTvCode(resBody) is null)
                    {
                        FileLog(prefix + " invalid MyTV response: missing or malformed result code");
                        return PostOutcome.Transient;
                    }

                    return myTvCode == 1 ? PostOutcome.Success : PostOutcome.Business;
                }

                if (httpStatus is 0 or 408 or 429 || httpStatus >= 500)
                    return PostOutcome.Transient;

                return PostOutcome.Business;
            }
            catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
            {
                throw;
            }
            catch (Exception ex)
            {
                FileLog(prefix + " err=" + ex.Message);
                return PostOutcome.Transient;
            }
        }

        private int MaxAttempts() => _options.RetryMaxAttempts > 0 ? _options.RetryMaxAttempts : 3;
        private int BackoffSeconds() => _options.RetryBackoffSeconds > 0 ? _options.RetryBackoffSeconds : 30;

        private void LogBirthdayFail(string room, string dateKey, string prefix, string detail)
        {
            var max = MaxAttempts();
            var n = _birthdays.NoteFailure(room, dateKey, max);
            FileLog(prefix + " " + detail + " attempt=" + n + "/" + max);
            if (n >= max)
                FileLog(prefix + " retry drop attempt=" + n + "/" + max);
        }

        internal static List<MyTvGuestDto> HydrateGuests(string roomNo, string? interfaceKey = null)
        {
            var guests = new List<MyTvGuestDto>();
            var safeRoom = (roomNo ?? "").Replace("'", "''");
            var dt = TextUtils.Select(
                "SELECT Title, LastName, FirstName, ArrivalDate, DepartureDate, MainGuest " +
                "FROM Reservation " +
                "WHERE Status IN (1, 6) AND RoomNo = '" + safeRoom + "' " +
                "ORDER BY CASE WHEN MainGuest = 1 THEN 0 ELSE 1 END, ID");
            var liveNow = string.Equals(interfaceKey, "RICO", StringComparison.OrdinalIgnoreCase)
                || string.Equals(interfaceKey, "RICI", StringComparison.OrdinalIgnoreCase)
                ? DateTime.Now
                : (DateTime?)null;

            for (var i = 0; i < dt.Rows.Count; i++)
            {
                var (firstName, lastName) = ToMyTvName(
                    Convert.ToString(dt.Rows[i]["LastName"]),
                    Convert.ToString(dt.Rows[i]["FirstName"]));
                if (string.IsNullOrEmpty(lastName) && string.IsNullOrEmpty(firstName))
                    continue;

                var (arrival, departure) = FormatStayDates(
                    dt.Rows[i]["ArrivalDate"],
                    dt.Rows[i]["DepartureDate"],
                    liveNow);

                guests.Add(new MyTvGuestDto
                {
                    Title = (Convert.ToString(dt.Rows[i]["Title"]) ?? "").Trim().TrimEnd('.'),
                    LastName = lastName,
                    FirstName = firstName,
                    Arrival = arrival,
                    Departure = departure
                });
            }

            return guests;
        }

        /// <summary>
        /// PMS LastName is "Họ Đệm, Tên"; FirstName is "Tên".
        /// MyTV check-in / birthday: firstName = họ đệm (trước phẩy), lastName = tên (sau phẩy).
        /// Comma is not sent. Title dots stripped at check-in. No comma: FirstName / LastName as stored.
        /// </summary>
        internal static (string FirstName, string LastName) ToMyTvName(string? pmsLastName, string? pmsFirstName)
        {
            var full = (pmsLastName ?? "").Trim();
            var given = (pmsFirstName ?? "").Trim();
            var comma = full.IndexOf(',');
            if (comma < 0)
                return (given, full);

            var family = full.Substring(0, comma).Trim();
            var afterComma = full.Substring(comma + 1).Trim();
            return (family, afterComma.Length > 0 ? afterComma : given);
        }

        private bool LaterEventTouchesRoom(DataTable dt, int index, string room)
        {
            if (dt == null || string.IsNullOrWhiteSpace(room))
                return false;

            for (var j = index + 1; j < dt.Rows.Count; j++)
            {
                var laterKey = (Convert.ToString(dt.Rows[j]["KeyValue"]) ?? "").Trim();
                if (!PostKeys.Contains(laterKey))
                    continue;

                var laterDesc = Convert.ToString(dt.Rows[j]["Description"]) ?? "";
                var laterRoom = ParsePipeTag(laterDesc, "RN");
                if (room.Equals(laterRoom, StringComparison.OrdinalIgnoreCase))
                    return true;

                if (laterKey.Equals("RR", StringComparison.OrdinalIgnoreCase))
                {
                    var laterOld = ParsePipeTag(laterDesc, "RO");
                    if (room.Equals(laterOld, StringComparison.OrdinalIgnoreCase))
                        return true;
                }
            }

            return false;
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

        /// <summary>
        /// RICO / RICI: arrival = now. Departure = web departure date at 12:00, or next day 12:00 if same/earlier.
        /// </summary>
        internal static (string Arrival, string Departure) FormatStayDates(
            object arrivalValue,
            object departureValue,
            DateTime? liveNow)
        {
            var arrival = ToDateTime(arrivalValue);
            var departure = ToDateTime(departureValue);

            if (liveNow.HasValue)
            {
                arrival = liveNow.Value;
                var depDate = departure.HasValue && departure.Value.Date > arrival.Value.Date
                    ? departure.Value.Date
                    : arrival.Value.Date.AddDays(1);
                departure = depDate.AddHours(12);
            }

            return (
                arrival.HasValue ? arrival.Value.ToString("yyyy/MM/dd HH:mm:ss") : "",
                departure.HasValue ? departure.Value.ToString("yyyy/MM/dd HH:mm:ss") : "");
        }

        private static DateTime? ToDateTime(object value)
        {
            if (value == null || value == DBNull.Value)
                return null;
            if (value is DateTime dt && dt.Year > 1900)
                return dt;
            if (DateTime.TryParse(Convert.ToString(value), out var parsed) && parsed.Year > 1900)
                return parsed;
            return null;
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

        private string SendLogPath() => DailyLogPath("log_send");
        private string ResLogPath() => DailyLogPath("log_res");
        private string RetryFilePath() => Path.Combine(LogRoot(), "mytv_retry.json");
        private string BirthdaySentPath() => Path.Combine(LogRoot(), "mytv_birthday_sent.json");

        private string LogRoot()
        {
            var configured = (_options.LogPath ?? "").Trim().Replace('\\', '/');
            if (string.IsNullOrEmpty(configured)
                || configured.Equals("logs", StringComparison.OrdinalIgnoreCase)
                || configured.Equals("logs/mytv.log", StringComparison.OrdinalIgnoreCase)
                || configured.EndsWith("/mytv.log", StringComparison.OrdinalIgnoreCase))
                configured = Path.Combine("logs", "mytv");
            configured = configured.TrimEnd('/', '\\');
            return Path.IsPathRooted(configured)
                ? configured
                : Path.GetFullPath(configured, _contentRoot);
        }

        private string DailyLogPath(string kind)
        {
            var stamp = DateTime.Now.ToString("ddMMyyyy");
            return Path.Combine(LogRoot(), kind, kind + "_" + stamp + ".log");
        }

        private void FileLog(string line)
        {
            FileLogTo(DailyLogPath("mytv_log"), line);
        }

        private void FileLogTo(string path, string line)
        {
            MyTvFileLog.Write(path, line);
            _logger.LogInformation("MyTV {Line}", line);
        }

        private enum PostOutcome
        {
            Success,
            Transient,
            Business
        }
    }
}
