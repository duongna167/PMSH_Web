using System.Data;
using BaseBusiness.util;

namespace WebApp.Infrastructure
{
    /// <summary>
    /// Khi đang chạy Night Audit (ConfigSystem RunNightAudit = 1) thì chỉ trình duyệt đang chạy được thao tác,
    /// mọi người khác bị chặn và nhận cảnh báo.
    /// Trình duyệt đang chạy được nhận diện bằng cookie riêng, không dùng session để việc kiểm tra trạng thái
    /// không kéo dài phiên đăng nhập.
    /// Bị kẹt khóa (web tắt giữa chừng khi đang chạy): chạy file sql/Unlock_RunNightAudit.sql.
    /// </summary>
    public static class NightAuditLock
    {
        public const string Message = "Night Audit is running. You cannot perform any operation until it is finished.";

        private const string CookieName = "pmsh_night_audit";
        private const string StartStep = "/NightAudit/RunNightAuditProcess";

        private static readonly HashSet<string> Steps = new(StringComparer.OrdinalIgnoreCase)
        {
            StartStep,
            "/NightAudit/CheckInNotCI",
            "/NightAudit/CheckOutNotCO",
            "/NightAudit/Preprocess",
            "/NightAudit/CloseShift",
            "/NightAudit/PostingRoomCharge",
            "/NightAudit/ChangeRoomStatus",
            "/NightAudit/UpdateInformationSystem",
            "/NightAudit/ChangeBusinessDate",
            "/NightAudit/RecheckingSystem",
            "/NightAudit/EndNightAudit"
        };

        // Người chạy đóng trình duyệt giữa chừng: sau khoảng thời gian này không có bước nào thì tự mở khóa
        private static readonly TimeSpan AbandonedAfter = TimeSpan.FromMinutes(5);
        private static readonly TimeSpan FlagCacheTime = TimeSpan.FromSeconds(3);

        private static readonly object Gate = new();
        private static string? _owner;
        private static DateTime _lastActivity;
        private static int _runningSteps;
        private static bool _flag;
        private static DateTime _flagReadAt;

        /// <summary>Trình duyệt giao diện hỏi định kỳ xem mình có đang bị khóa không.</summary>
        public static async Task StatusEndpoint(HttpContext context, Func<Task> next)
        {
            if (!context.Request.Path.Equals("/NightAudit/LockStatus", StringComparison.OrdinalIgnoreCase))
            {
                await next();
                return;
            }

            context.Response.Headers.CacheControl = "no-store";
            string? token = context.Request.Cookies[CookieName];
            // Cấp mã ngay từ lần hỏi đầu: người bấm Run đã có mã sẵn, không tự khóa màn của mình
            // trong lúc bước đầu tiên còn đang chạy
            if (string.IsNullOrEmpty(token)) token = IssueToken(context);
            await context.Response.WriteAsJsonAsync(new
            {
                locked = IsBlocked(token),
                message = Message
            });
        }

        /// <summary>Chặn mọi yêu cầu của người khác khi Night Audit đang chạy.</summary>
        public static async Task Enforce(HttpContext context, Func<Task> next)
        {
            string path = context.Request.Path.Value ?? "/";
            string? token = context.Request.Cookies[CookieName];

            if (path.Equals(StartStep, StringComparison.OrdinalIgnoreCase))
            {
                if (string.IsNullOrEmpty(token)) token = IssueToken(context);
                if (!TryStart(token))
                {
                    await Reject(context);
                    return;
                }
            }
            else if (IsBlocked(token))
            {
                // Vẫn cho đăng nhập / đăng xuất và mở khung trang (giao diện sẽ phủ lớp chặn lên trên)
                if (IsAlwaysAllowed(path) || IsPageNavigation(context.Request))
                    await next();
                else
                    await Reject(context);
                return;
            }

            if (!Steps.Contains(path))
            {
                await next();
                return;
            }

            BeginStep(token);
            try
            {
                await next();
            }
            finally
            {
                EndStep(token);
            }
        }

        private static string IssueToken(HttpContext context)
        {
            string token = Guid.NewGuid().ToString("N");
            context.Response.Cookies.Append(CookieName, token,
                new CookieOptions { HttpOnly = true, SameSite = SameSiteMode.Lax, IsEssential = true });
            return token;
        }

        private static bool IsBlocked(string? token)
        {
            lock (Gate)
            {
                if (_owner != null)
                {
                    if (_owner == token) return false;
                    if (_runningSteps > 0 || DateTime.UtcNow - _lastActivity < AbandonedAfter) return true;
                    ReleaseAbandoned();
                    return false;
                }

                // Không biết ai đang chạy (ví dụ đang chạy từ WinForms) thì chặn theo cờ trong DB
                if (DateTime.UtcNow - _flagReadAt >= FlagCacheTime) ReadFlag();
                return _flag;
            }
        }

        private static bool TryStart(string token)
        {
            lock (Gate)
            {
                if (_owner == null) _flagReadAt = default; // đọc lại cờ, không dùng giá trị cũ
                if (IsBlocked(token)) return false;
                _owner = token;
                _lastActivity = DateTime.UtcNow;
                return true;
            }
        }

        private static void BeginStep(string? token)
        {
            lock (Gate)
            {
                if (_owner == null || _owner != token) return;
                _runningSteps++;
                _lastActivity = DateTime.UtcNow;
            }
        }

        private static void EndStep(string? token)
        {
            lock (Gate)
            {
                if (_owner == null || _owner != token) return;
                if (_runningSteps > 0) _runningSteps--;
                _lastActivity = DateTime.UtcNow;

                // Bước vừa xong đã hạ cờ (hoàn tất hoặc lỗi) thì mở khóa
                if (ReadFlag() && !_flag)
                {
                    _owner = null;
                    _runningSteps = 0;
                }
            }
        }

        private static void ReleaseAbandoned()
        {
            try
            {
                TextUtils.ExcuteSQL("Update ConfigSystem Set KeyValue = 0 Where KeyName ='RunNightAudit'");
            }
            catch
            {
                return; // chưa hạ được cờ thì lần sau thử lại
            }
            _owner = null;
            _flag = false;
            _flagReadAt = DateTime.UtcNow;
        }

        /// <summary>Đọc cờ RunNightAudit; trả về false nếu không đọc được.</summary>
        private static bool ReadFlag()
        {
            try
            {
                DataTable table = TextUtils.Select("Select KeyValue From ConfigSystem with (nolock) Where KeyName ='RunNightAudit'");
                _flag = table.Rows.Count > 0 && table.Rows[0]["KeyValue"].ToString()?.Trim() == "1";
                _flagReadAt = DateTime.UtcNow;
                return true;
            }
            catch
            {
                _flag = false;
                _flagReadAt = DateTime.UtcNow;
                return false;
            }
        }

        private static bool IsAlwaysAllowed(string path) =>
            path == "/"
            || path.StartsWith("/User/", StringComparison.OrdinalIgnoreCase)
            || path.Equals("/User", StringComparison.OrdinalIgnoreCase)
            || path.Equals("/Home/Error", StringComparison.OrdinalIgnoreCase);

        private static bool IsPageNavigation(HttpRequest request) =>
            HttpMethods.IsGet(request.Method)
            && string.IsNullOrEmpty(request.Headers["X-Requested-With"])
            && request.Headers.Accept.ToString().Contains("application/xhtml+xml", StringComparison.OrdinalIgnoreCase);

        private static async Task Reject(HttpContext context)
        {
            context.Response.StatusCode = StatusCodes.Status423Locked;
            await context.Response.WriteAsJsonAsync(new
            {
                success = false,
                code = StatusCodes.Status423Locked,
                nightAuditRunning = true,
                msg = Message,
                message = Message
            });
        }
    }
}
