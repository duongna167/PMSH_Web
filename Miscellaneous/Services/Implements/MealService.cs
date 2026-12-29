using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using BaseBusiness.Auth;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Http;
using Microsoft.Data.SqlClient;
using Miscellaneous.Services.Interfaces;

namespace Miscellaneous.Services.Implements
{
    public class MealService : IMealService
    {
        private readonly IHttpContextAccessor _http;

        public MealService(IHttpContextAccessor http)
        {
            _http = http;
        }

        public IReadOnlyList<(int Id, string Name)> Properties() =>
            PropertyUtils.ConvertToList<PropertyModel>(PropertyBO.Instance.FindAll())
                .Where(p => p != null && !p.Inactive)
                .OrderBy(p => p.PropertyName)
                .Select(p => (p.ID, string.IsNullOrWhiteSpace(p.PropertyName) ? p.PropertyCode : p.PropertyName))
                .ToList();

        public DataTable ReportCustom(DateTime fromDate, DateTime toDate) =>
            DataTableHelper.getTableData("spMeal_SearchCustom", new[]
            {
                new SqlParameter("@FromDate", fromDate.Date),
                new SqlParameter("@ToDate", toDate.Date),
                new SqlParameter("@MealShiftID", 0),
                new SqlParameter("@RoomNo", "")
            });

        public MealSwipeResult UseMeal(string cardId)
        {
            var card = (cardId ?? "").Trim().Replace("_", "");
            if (string.IsNullOrEmpty(card))
                return Fail("invalidCard", "Card ID is required.");
            if (!System.Text.RegularExpressions.Regex.IsMatch(card, @"^\d{1,21}$"))
                return Fail("invalidCard", "Card ID must be numeric");

            if (!CanSell(card))
                return Fail("invalidCard", "This card can no longer be used");

            var now = DateTime.Now;
            var rsv = ResolveReservation(card);
            var shift = CurrentShift(now);
            if (shift.Id == 0)
            {
                return new MealSwipeResult
                {
                    Success = false,
                    Status = "outsideShift",
                    Message = "This time is not in a meal shift (Breakfast, Lunch, Dinner). Please check meal shifts.",
                    Time = now.ToString("HH:mm")
                };
            }

            if (rsv.Id <= 0)
                return Fail("invalidCard", "Guest already used this meal or the card is invalid");

            var usedAt = LastUsedAt(rsv.Id, shift.Id, card);
            if (usedAt.HasValue)
            {
                var guestUsed = LoadGuest(rsv.Id, card, rsv.RoomType);
                if (guestUsed != null) MarkUsed(guestUsed, shift.Id);
                var meal = shift.Id == 1 ? "breakfast" : shift.Id == 2 ? "lunch" : "dinner";
                return new MealSwipeResult
                {
                    Success = false,
                    Status = "alreadyUsed",
                    Message = "Guest already used " + meal + " (" + usedAt.Value.ToString("HH:mm") + ")",
                    ShiftName = shift.Label,
                    Time = now.ToString("HH:mm"),
                    Guest = guestUsed
                };
            }

            var guest = LoadGuest(rsv.Id, card, rsv.RoomType);
            if (guest == null)
                return Fail("invalidCard", "Guest already used this meal or the card is invalid");

            var entitled = Entitled(shift.Id, guest);
            if (!entitled)
            {
                return new MealSwipeResult
                {
                    Success = true,
                    Status = "invalid",
                    Message = "[INVALID]",
                    ShiftName = shift.Label,
                    Time = now.ToString("HH:mm"),
                    Guest = guest
                };
            }

            var mealConfigId = _http.HttpContext?.Session.GetInt32(MealRights.SessionKey) ?? 0;
            if (mealConfigId <= 0)
                return Fail("noRestaurant", "Please select a restaurant.");

            InsertUsing(rsv.Id, card, shift.Id, mealConfigId);
            MarkUsed(guest, shift.Id);
            var message = guest.CheckedOut
                ? "[VALID] - GUEST HAS CHECKED OUT. PLEASE COLLECT THE CARD"
                : "[VALID]";
            return new MealSwipeResult
            {
                Success = true,
                Status = "valid",
                Message = message,
                ShiftName = shift.Label,
                Time = now.ToString("HH:mm"),
                Guest = guest
            };
        }

        private static MealSwipeResult Fail(string status, string message) =>
            new() { Success = false, Status = status, Message = message };

        private static bool CanSell(string card)
        {
            var table = DataTableHelper.ExecuteQuery(
                "SELECT TOP 1 ID FROM dbo.Card WITH (NOLOCK) WHERE ID = @ID AND CanSell = 0",
                new[] { new SqlParameter("@ID", card) });
            return table.Rows.Count > 0;
        }

        private static (int Id, string RoomType) ResolveReservation(string card)
        {
            var table = DataTableHelper.getTableData("spMeal_GetRsvID", new[] { new SqlParameter("@CardID", card) });
            if (table.Rows.Count == 0 && card.Length > 8)
                table = DataTableHelper.getTableData("spMeal_GetRsvID", new[] { new SqlParameter("@CardID", card[..8]) });
            if (table.Rows.Count == 0) return (0, "");
            var id = ToInt(table.Rows[0], "ID");
            var roomType = Col(table.Rows[0], "RoomType");
            return (id, roomType);
        }

        private static (int Id, string Label) CurrentShift(DateTime now)
        {
            var table = DataTableHelper.ExecuteQuery(@"
SELECT TOP 1 ID, NAME,
       CONVERT(varchar(5), CONVERT(time, CONVERT(varchar(8), FromDate, 8)), 108) AS FromTime,
       CONVERT(varchar(5), CONVERT(time, CONVERT(varchar(8), ToDate, 8)), 108) AS ToTime
FROM dbo.MealShift WITH (NOLOCK)
WHERE CONVERT(time, @Now) BETWEEN CONVERT(time, CONVERT(varchar(8), FromDate, 8))
                             AND CONVERT(time, CONVERT(varchar(8), ToDate, 8))",
                new[] { new SqlParameter("@Now", now) });
            if (table.Rows.Count == 0) return (0, "");
            var row = table.Rows[0];
            var id = ToInt(row, "ID");
            var from = Convert.ToString(row["FromTime"]) ?? "";
            var to = Convert.ToString(row["ToTime"]) ?? "";
            return (id, $"{ShiftEnglishName(id)} ({from} - {to}) - {now:dd/MM/yyyy}");
        }

        private static string ShiftEnglishName(int shiftId) =>
            shiftId == 1 ? "Breakfast" : shiftId == 2 ? "Lunch" : shiftId == 3 ? "Dinner" : "Meal";

        private static MealSwipeGuest LoadGuest(int reservationId, string card, string roomType)
        {
            var profile = DataTableHelper.getTableData("spMeal_GetProfile_byRsvID",
                new[] { new SqlParameter("@RsvID", reservationId) });
            if (profile.Rows.Count == 0) return null;
            var row = profile.Rows[0];
            var guest = new MealSwipeGuest
            {
                ReservationId = reservationId,
                Name = Col(row, "Account"),
                RoomNo = Col(row, "RoomNo"),
                CardId = string.IsNullOrWhiteSpace(Col(row, "CardID")) ? card : Col(row, "CardID"),
                Arrival = DateText(row, "ArrivalDate", "dd/MM"),
                Departure = DateText(row, "DepartureDate", "dd/MM/yy")
            };

            if (string.Equals(roomType, "XXX", StringComparison.OrdinalIgnoreCase))
            {
                guest.Breakfast = guest.Lunch = guest.Dinner = "Yes";
            }
            else
            {
                var check = DataTableHelper.getTableData("spMeal_CheckMeal",
                    new[] { new SqlParameter("@ReservationID", reservationId) });
                if (check.Rows.Count < 1)
                {
                    guest.Breakfast = guest.Lunch = guest.Dinner = "No";
                }
                else
                {
                    guest.Breakfast = Col(check.Rows[0], "Breakfast");
                    guest.Lunch = Col(check.Rows[0], "Lunch");
                    guest.Dinner = Col(check.Rows[0], "Dinner");
                    guest.CheckedOut = ToInt(check.Rows[0], "Status") == 2;
                }
            }

            var profileId = ToInt(row, "ProfileID");
            if (profileId <= 0) profileId = ToInt(row, "ProfileIndividualID");
            var shareRoom = ToInt(row, "ShareRoom");
            guest.Photos.Add(Photo(profileId));
            var sharers = DataTableHelper.getTableData("spMeal_GetRoomSharer", new[]
            {
                new SqlParameter("@ShareRoom", shareRoom),
                new SqlParameter("@ProfileID", profileId)
            });
            for (var i = 0; i < 3; i++)
            {
                if (i < sharers.Rows.Count)
                    guest.Photos.Add(Photo(ToInt(sharers.Rows[i], "ProfileIndividualID")));
                else
                    guest.Photos.Add("");
            }
            return guest;
        }

        private static bool Entitled(int shiftId, MealSwipeGuest guest) =>
            shiftId == 1 && guest.Breakfast == "Yes"
            || shiftId == 2 && guest.Lunch == "Yes"
            || shiftId == 3 && guest.Dinner == "Yes";

        private static DateTime? LastUsedAt(int reservationId, int shiftId, string card)
        {
            var table = DataTableHelper.ExecuteQuery(@"
SELECT TOP 1 UsingDate FROM dbo.MealDailyUsing WITH (NOLOCK)
WHERE ReservationID = @RID AND MealShiftID = @Shift
  AND (CardID = @Card OR CardID = LEFT(@Card, 8))
  AND Inactive = 0
  AND (
        DATEDIFF(DAY, UsingDate, dbo.getBusinessDate()) = 0
     OR DATEDIFF(DAY, UsingDate, GETDATE()) = 0
      )
ORDER BY UsingDate DESC",
                new[]
                {
                    new SqlParameter("@RID", reservationId),
                    new SqlParameter("@Shift", shiftId),
                    new SqlParameter("@Card", card)
                });
            if (table.Rows.Count == 0 || table.Rows[0][0] == DBNull.Value) return null;
            return Convert.ToDateTime(table.Rows[0][0]);
        }

        private static void MarkUsed(MealSwipeGuest guest, int shiftId)
        {
            if (shiftId == 1) guest.UsedBreakfast = true;
            if (shiftId == 2) guest.UsedLunch = true;
            if (shiftId == 3) guest.UsedDinner = true;
        }

        public IReadOnlyList<(int Id, string Name)> MealConfigs()
        {
            var table = DataTableHelper.ExecuteQuery(@"
SELECT ID, RestaurantName
FROM dbo.MealConfig WITH (NOLOCK)
ORDER BY RestaurantName, ID");
            return table.AsEnumerable().Select(row =>
            {
                var id = ToInt(row, "ID");
                var name = Col(row, "RestaurantName").Trim();
                if (string.IsNullOrEmpty(name))
                    name = "MealConfig #" + id;
                return (id, name);
            }).ToList();
        }

        public bool TrySetMealConfig(int id)
        {
            if (id <= 0) return false;
            var table = DataTableHelper.ExecuteQuery(
                "SELECT TOP 1 ID FROM dbo.MealConfig WITH (NOLOCK) WHERE ID = @ID",
                new[] { new SqlParameter("@ID", id) });
            if (table.Rows.Count == 0) return false;
            var session = _http.HttpContext?.Session;
            if (session == null) return false;
            session.SetInt32(MealRights.SessionKey, id);
            return true;
        }

        private static void InsertUsing(int reservationId, string card, int shiftId, int mealConfigId)
        {
            var amount = 0;
            var amountTable = DataTableHelper.ExecuteQuery(
                "SELECT TOP 1 KeyValue FROM dbo.ConfigSystem WITH (NOLOCK) WHERE KeyName = N'AmountMeal'");
            if (amountTable.Rows.Count > 0)
                int.TryParse(Convert.ToString(amountTable.Rows[0][0]), out amount);

            using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
            using var command = new SqlCommand(@"
INSERT INTO dbo.MealDailyUsing (ReservationID, CardID, MealShiftID, UsingDate, Inactive, MealConfigID, AmountMeal)
VALUES (@RID, @Card, @Shift, GETDATE(), 0, @MealConfigID, @Amount)", connection);
            command.Parameters.AddWithValue("@RID", reservationId);
            command.Parameters.AddWithValue("@Card", card);
            command.Parameters.AddWithValue("@Shift", shiftId);
            command.Parameters.AddWithValue("@MealConfigID", mealConfigId);
            command.Parameters.AddWithValue("@Amount", amount);
            connection.Open();
            command.ExecuteNonQuery();
        }

        private static string Photo(int profileId)
        {
            if (profileId <= 0) return "";
            try
            {
                var table = DataTableHelper.ExecuteQuery(
                    "SELECT TOP 1 [Image] FROM dbo.Profile WITH (NOLOCK) WHERE ID = @ID",
                    new[] { new SqlParameter("@ID", profileId) });
                var url = ToPhotoUrl(table);
                if (!string.IsNullOrEmpty(url)) return url;
            }
            catch { }

            try
            {
                var table = DataTableHelper.ExecuteQuery(
                    "SELECT TOP 1 ProfileImage FROM dbo.ProfileImage WITH (NOLOCK) WHERE ProfileID = @ID",
                    new[] { new SqlParameter("@ID", profileId) });
                return ToPhotoUrl(table);
            }
            catch
            {
                return "";
            }
        }

        private static string ToPhotoUrl(DataTable table)
        {
            if (table == null || table.Rows.Count == 0 || table.Rows[0][0] == DBNull.Value)
                return "";
            var value = table.Rows[0][0];
            if (value is byte[] bytes)
            {
                if (bytes.Length == 0) return "";
                return "data:image/jpeg;base64," + Convert.ToBase64String(bytes);
            }
            var text = Convert.ToString(value)?.Trim() ?? "";
            if (text.Length == 0) return "";
            if (text.StartsWith("data:image/", StringComparison.OrdinalIgnoreCase)) return text;
            return "data:image/jpeg;base64," + text;
        }


        private static string Col(DataRow row, string name)
        {
            if (!row.Table.Columns.Contains(name) || row[name] == DBNull.Value) return "";
            return Convert.ToString(row[name]) ?? "";
        }

        private static int ToInt(DataRow row, string name)
        {
            if (!row.Table.Columns.Contains(name) || row[name] == DBNull.Value) return 0;
            return Convert.ToInt32(row[name]);
        }

        private static string DateText(DataRow row, string name, string format)
        {
            if (!row.Table.Columns.Contains(name) || row[name] == DBNull.Value) return "";
            return Convert.ToDateTime(row[name]).ToString(format);
        }
    }
}
