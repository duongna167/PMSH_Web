using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Data;
using System.Globalization;
using System.Linq;
using System.Net;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace Billing.Controllers
{
    /// <summary>
    /// Billing > Settlement: Interim Bill và Early Departure, theo BillingUtils của WinForms
    /// (ProcessFolioBalance, CheckOut, CloseReservation, CloseReservationInRoom, ChangeMainGuest, CloseFolio).
    /// Thanh toán từng folio vẫn đi qua /Billing/PostPayment.
    /// </summary>
    public class SettlementController : Controller
    {
        private static readonly ConcurrentDictionary<int, object> _locks = new();

        /// <summary>sharerChoice: 0 = chưa chọn; -1 = check out cả phòng; &gt; 0 = chuyển main guest cho khách này.</summary>
        private enum CheckOutKind { Single, TransferMainGuest, WholeRoom }

        private sealed class Plan
        {
            public DataRow Rsv = null!;
            public CheckOutKind Kind;
            public bool AskSharer;
            public bool LastRoomInGroup;
            public int NewMainGuestId;
            public List<(int Id, string Name)> Sharers = new();
        }

        private sealed class FolioDue
        {
            public int Id { get; set; }
            public int FolioNo { get; set; }
            public int ReservationId { get; set; }
            public string AccountName { get; set; } = "";
            public decimal BalanceVND { get; set; }
            public decimal BalanceUSD { get; set; }
        }

        /// <param name="mode">"interim" hoặc "early"</param>
        [HttpGet]
        public IActionResult Info(int reservationID, string mode, int sharerChoice = 0)
        {
            try
            {
                if (mode != "early")
                {
                    var rsv = LoadReservation(reservationID);
                    if (rsv == null) return Json(new { success = false, message = "Could not find Reservation." });
                    return Json(new { success = true, askSharer = false, folios = FoliosWithBalance($"ReservationID = {reservationID}") });
                }

                var plan = BuildPlan(reservationID, sharerChoice, out string error);
                if (plan == null) return Json(new { success = false, message = error });
                if (plan.AskSharer)
                    return Json(new
                    {
                        success = true,
                        askSharer = true,
                        sharers = plan.Sharers.Select(s => new { id = s.Id, name = s.Name }),
                        folios = new List<FolioDue>()
                    });

                return Json(new { success = true, askSharer = false, folios = FoliosWithBalance(FolioFilter(plan)) });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        [HttpPost]
        public IActionResult EarlyDeparture(int reservationID, int sharerChoice)
        {
            var gate = _locks.GetOrAdd(reservationID, _ => new object());
            lock (gate)
            {
                try
                {
                    var plan = BuildPlan(reservationID, sharerChoice, out string error);
                    if (plan == null) return Json(new { success = false, message = error });
                    if (plan.AskSharer) return Json(new { success = false, message = "Please choose how to handle the room sharers." });

                    string filter = FolioFilter(plan);
                    if (FoliosWithBalance(filter).Count > 0)
                        return Json(new { success = false, message = "Outstanding balance. Please make payment before check out." });

                    return Json(new { success = true, message = CheckOut(plan, filter) });
                }
                catch (Exception ex)
                {
                    return Json(new { success = false, message = ex.Message });
                }
            }
        }

        private static DataRow? LoadReservation(int reservationID)
        {
            DataTable t = TextUtils.Select(
                "SELECT ID, ReservationNo, ConfirmationNo, MainGuest, RoomID, RoomNo, ShareRoom, Status, LastName, ProfileIndividualID, DepartureDate " +
                $"FROM Reservation WITH (NOLOCK) WHERE ID = {reservationID}");
            return t.Rows.Count == 0 ? null : t.Rows[0];
        }

        private static string Quote(object value) => "'" + value.ToString()!.Replace("'", "''") + "'";

        private static Plan? BuildPlan(int reservationID, int sharerChoice, out string error)
        {
            error = "";
            var rsv = LoadReservation(reservationID);
            if (rsv == null) { error = "Could not find Reservation."; return null; }

            int status = Convert.ToInt32(rsv["Status"]);
            if (status != 1 && status != 6)
            {
                error = status == 2 ? "This booking has already been checked out." : "Early Departure is only available for a checked-in booking.";
                return null;
            }

            var plan = new Plan { Rsv = rsv, Kind = CheckOutKind.Single };
            // Booking Master hoặc room sharer: chỉ check out một mình
            if (rsv["ReservationNo"].ToString() == "0" || !Convert.ToBoolean(rsv["MainGuest"])) return plan;

            int roomId = Convert.ToInt32(rsv["RoomID"]);
            string conf = Quote(rsv["ConfirmationNo"]);
            DataTable sharers = TextUtils.Select(
                "SELECT ID, LastName FROM Reservation WITH (NOLOCK) WHERE (Status = 1 OR Status = 6) " +
                $"AND RoomID = {roomId} AND MainGuest = 0 AND ConfirmationNo = {conf} AND ShareRoom = {Convert.ToInt32(rsv["ShareRoom"])}");
            plan.Sharers = sharers.AsEnumerable().Select(r => (Convert.ToInt32(r["ID"]), r["LastName"].ToString() ?? "")).ToList();

            if (plan.Sharers.Count > 0 && sharerChoice == 0)
            {
                plan.AskSharer = true;
                return plan;
            }
            if (plan.Sharers.Count > 0 && sharerChoice > 0)
            {
                if (plan.Sharers.All(s => s.Id != sharerChoice)) { error = "The selected sharer is no longer in this room."; return null; }
                plan.Kind = CheckOutKind.TransferMainGuest;
                plan.NewMainGuestId = sharerChoice;
                return plan;
            }

            plan.Kind = CheckOutKind.WholeRoom;
            plan.LastRoomInGroup = TextUtils.Select(
                $"SELECT RoomID FROM Reservation WITH (NOLOCK) WHERE ConfirmationNo = {conf} " +
                "AND ReservationNo > 0 AND (Status = 1 OR Status = 6) GROUP BY RoomID").Rows.Count == 1;
            return plan;
        }

        /// <summary>Các folio phải hết số dư (và sẽ bị khóa) khi check out.</summary>
        private static string FolioFilter(Plan plan)
        {
            int id = Convert.ToInt32(plan.Rsv["ID"]);
            if (plan.Kind != CheckOutKind.WholeRoom) return $"ReservationID = {id}";

            string conf = Quote(plan.Rsv["ConfirmationNo"]);
            string inRoom = "ReservationID IN (SELECT ID FROM Reservation WITH (NOLOCK) " +
                            $"WHERE RoomID = {Convert.ToInt32(plan.Rsv["RoomID"])} AND ReservationNo > 0 AND ConfirmationNo = {conf})";
            // Phòng cuối của đoàn: thanh toán luôn folio Master
            return plan.LastRoomInGroup
                ? $"([Status] = 0 AND {inRoom}) OR (ConfirmationNo = {conf} AND FolioNo < 0)"
                : inRoom;
        }

        private static List<FolioDue> FoliosWithBalance(string filter)
        {
            DataTable t = TextUtils.Select(
                "SELECT ID, FolioNo, ReservationID, AccountName, " +
                "ISNULL(dbo.getBalanceOfFolio(ID, 'VND'), 0) AS Vnd, ISNULL(dbo.getBalanceOfFolio(ID, 'USD'), 0) AS Usd " +
                $"FROM Folio WITH (NOLOCK) WHERE {filter}");
            return t.AsEnumerable()
                .Select(r => new FolioDue
                {
                    Id = Convert.ToInt32(r["ID"]),
                    FolioNo = Convert.ToInt32(r["FolioNo"]),
                    ReservationId = Convert.ToInt32(r["ReservationID"]),
                    AccountName = r["AccountName"].ToString() ?? "",
                    BalanceVND = Convert.ToDecimal(r["Vnd"]),
                    BalanceUSD = Convert.ToDecimal(r["Usd"])
                })
                .Where(f => f.BalanceVND != 0 || f.BalanceUSD != 0)
                .ToList();
        }

        private string CheckOut(Plan plan, string folioFilter)
        {
            DataRow rsv = plan.Rsv;
            int rsvId = Convert.ToInt32(rsv["ID"]);
            int roomId = Convert.ToInt32(rsv["RoomID"]);
            string conf = Quote(rsv["ConfirmationNo"]);
            int userId = HttpContext.Session.GetInt32("UserID") ?? 0;
            string userName = HttpContext.Session.GetString("LoginName") ?? "";

            DateTime busDateTime = TextUtils.GetBusinessDateTime();
            string bd = busDateTime.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
            string bdTime = busDateTime.ToString("yyyy-MM-ddTHH:mm:ss", CultureInfo.InvariantCulture);
            string stamp = $"UserUpdateID = {userId}, UpdateDate = GETDATE()";

            // Đọc hết trước khi mở transaction để không tự chờ khóa của chính mình
            DataTable folios = TextUtils.Select($"SELECT ID, FolioNo FROM Folio WITH (NOLOCK) WHERE {folioFilter}");

            string leavingFilter = plan.Kind == CheckOutKind.WholeRoom
                ? $"(Status = 1 OR Status = 6) AND ConfirmationNo = {conf} AND RoomID = {roomId} AND ShareRoom = {Convert.ToInt32(rsv["ShareRoom"])}"
                : $"ID = {rsvId}";
            DataTable leaving = TextUtils.Select(
                $"SELECT ID, ProfileIndividualID, RoomNo, MainGuest, DepartureDate FROM Reservation WITH (NOLOCK) WHERE {leavingFilter}");

            DataTable room = TextUtils.Select($"SELECT RoomNo, HKStatusID FROM Room WITH (NOLOCK) WHERE ID = {roomId}");

            // Status = 2, số đêm, ngày trả = ngày nghiệp vụ (dùng chung cho các kiểu check out)
            string closeSet =
                "Status = 2, " +
                $"NoOfNight = CASE WHEN DATEDIFF(day, ArrivalDate, '{bd}') = 0 THEN 1 ELSE DATEDIFF(day, ArrivalDate, '{bd}') END, " +
                $"CheckOutDate = '{bdTime}', " +
                $"DepartureDate = CASE WHEN DATEDIFF(day, DepartureDate, '{bd}') <> 0 THEN '{bd}' ELSE DepartureDate END, " +
                stamp;

            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();

                if (plan.Kind == CheckOutKind.TransferMainGuest)
                {
                    int newId = plan.NewMainGuestId;
                    // Khách ở lại nhận vai trò main guest cùng số người và giá của main guest cũ
                    pt.UpdateCommand(
                        "UPDATE r SET r.MainGuest = 1, r.NoOfRoom = 1, " +
                        "r.NoOfAdult = CASE WHEN m.NoOfAdult - 1 > 0 THEN m.NoOfAdult - 1 ELSE 1 END, " +
                        "r.NoOfChild = m.NoOfChild, r.NoOfChild1 = m.NoOfChild1, r.NoOfChild2 = m.NoOfChild2, " +
                        "r.Rate = m.Rate, r.RateAfterTax = m.RateAfterTax, r.DiscountRate = m.DiscountRate, " +
                        "r.DiscountAmount = m.DiscountAmount, r.DiscountReason = m.DiscountReason, " +
                        $"r.UserUpdateID = {userId}, r.UpdateDate = GETDATE() " +
                        $"FROM Reservation r CROSS JOIN Reservation m WHERE r.ID = {newId} AND m.ID = {rsvId}");
                    pt.UpdateCommand(
                        "UPDATE x SET x.NoOfAdult = r.NoOfAdult, x.NoOfChild = r.NoOfChild, x.NoOfChild1 = r.NoOfChild1, x.NoOfChild2 = r.NoOfChild2, " +
                        "x.Rate = r.Rate, x.RateAfterTax = r.RateAfterTax, x.DiscountRate = r.DiscountRate, x.DiscountAmount = r.DiscountAmount " +
                        $"FROM ReservationRate x INNER JOIN Reservation r ON r.ID = x.ReservationID WHERE r.ID = {newId} AND DATEDIFF(day, x.RateDate, '{bd}') <= 0");
                    pt.UpdateCommand(
                        $"UPDATE Reservation SET Status = 2, CheckOutDate = '{bdTime}', DepartureDate = '{bd}', MainGuest = 0, NoOfRoom = 0, " +
                        "NoOfAdult = 0, NoOfChild = 0, NoOfChild1 = 0, NoOfChild2 = 0, Rate = 0, RateAfterTax = 0, " +
                        "DiscountRate = 0, DiscountAmount = 0, DiscountReason = '', BalanceVND = 0, BalanceUSD = 0, " +
                        $"{stamp} WHERE ID = {rsvId}");
                    CloseFolios(pt, folios, conf, stamp);
                }
                else if (plan.Kind == CheckOutKind.Single)
                {
                    pt.UpdateCommand($"UPDATE Reservation SET BalanceVND = 0, BalanceUSD = 0, {closeSet} WHERE ID = {rsvId}");
                    pt.UpdateCommand(
                        $"DELETE x FROM ReservationRate x INNER JOIN Reservation r ON r.ID = x.ReservationID WHERE r.ID = {rsvId} " +
                        $"AND DATEDIFF(day, x.RateDate, '{bd}') <= 0 AND DATEDIFF(day, r.ArrivalDate, '{bd}') <> 0");
                    CloseFolios(pt, folios, conf, stamp);
                }
                else
                {
                    CloseFolios(pt, folios, conf, stamp);

                    // Phòng về Vacant Dirty
                    pt.UpdateCommand($"UPDATE Room SET FOStatus = 0, HKFOStatus = 0, RoomStatus = 2, HKStatusID = 2, {stamp} WHERE ID = {roomId}");
                    if (room.Rows.Count > 0)
                    {
                        pt.Insert(new RoomStatusHistoryModel
                        {
                            ObjectID = roomId,
                            TableName = "Room",
                            ChangeDate = DateTime.Now,
                            OldValue = room.Rows[0]["HKStatusID"].ToString(),
                            NewValue = "2",
                            RoomNo = room.Rows[0]["RoomNo"].ToString(),
                            ComputerName = Dns.GetHostName(),
                            UserName = userName,
                            Action = "Check Out"
                        });
                    }

                    foreach (DataRow row in leaving.Rows)
                    {
                        int id = Convert.ToInt32(row["ID"]);
                        pt.UpdateCommand($"UPDATE Reservation SET {closeSet} WHERE ID = {id}");
                        // Xóa dòng giá các đêm không còn ở
                        pt.UpdateCommand(
                            $"DELETE x FROM ReservationRate x INNER JOIN Reservation r ON r.ID = x.ReservationID WHERE r.ID = {id} AND (" +
                            $"(DATEDIFF(day, r.ArrivalDate, r.DepartureDate) = 0 AND DATEDIFF(day, x.RateDate, '{bd}') < 0) OR " +
                            $"(DATEDIFF(day, r.ArrivalDate, r.DepartureDate) <> 0 AND DATEDIFF(day, x.RateDate, '{bd}') <= 0 AND DATEDIFF(day, r.ArrivalDate, '{bd}') <> 0))");
                    }

                    if (plan.LastRoomInGroup)
                    {
                        pt.UpdateCommand(
                            $"UPDATE Reservation SET Status = 2, DepartureDate = '{bd}', CheckOutDate = '{bd}', " +
                            $"ArrivalDate = ISNULL((SELECT MIN(s.ArrivalDate) FROM Reservation s WHERE s.ConfirmationNo = {conf} AND s.ReservationNo <> '0' AND s.Status <> 3), '{bd}'), " +
                            $"{stamp} WHERE ReservationNo = '0' AND ConfirmationNo = {conf}");
                        pt.UpdateCommand(
                            $"UPDATE Folio SET Status = 1, {stamp} WHERE ReservationID IN " +
                            $"(SELECT ID FROM Reservation WHERE ReservationNo = '0' AND ConfirmationNo = {conf})");
                    }
                }

                // Keep the checkout audit in the same transaction as the folio close.
                foreach (DataRow folioRow in folios.Rows)
                {
                    int folioId = Convert.ToInt32(folioRow["ID"]);
                    pt.Insert(new PostingHistoryModel
                    {
                        ActionType = 3,
                        ActionText = "[EARLY_CHECKOUT] - Early Departure",
                        ActionDate = DateTime.Now,
                        TransactionDate = busDateTime,
                        ActionUser = userName,
                        Action_FolioID = folioId,
                        AfterAction_FolioID = folioId,
                        Amount = 0,
                        InvoiceNo = "", Code = "", Description = "Early Departure",
                        Supplement = "", ReasonCode = "", ReasonText = "", Terminal = "",
                        Machine = Environment.MachineName,
                        Property = "PMS"
                    });
                }

                foreach (DataRow row in leaving.Rows)
                {
                    bool dueOut = Convert.ToDateTime(row["DepartureDate"]).Date == busDateTime.Date;
                    pt.Insert(new ActivityLogModel
                    {
                        TableName = "Reservation",
                        ObjectID = Convert.ToInt32(row["ID"]),
                        UserID = userId,
                        UserName = userName,
                        ChangeDate = DateTime.Now,
                        Change = "Status",
                        OldValue = dueOut ? "DUE OUT" : "CHECKED IN",
                        NewValue = "CHECKED OUT",
                        Description = "Early Departure"
                    });
                }

                pt.CommitTransaction();
            }
            catch
            {
                pt.RollBack();
                throw;
            }
            finally
            {
                pt.CloseConnection();
            }

            // Báo ra hệ thống ngoài (tổng đài, khóa, IPTV): đã check out xong nên lỗi ở đây không hoàn tác
            try
            {
                foreach (DataRow row in leaving.Rows)
                    ReservationUtil.IF_GO(Convert.ToInt32(row["ID"]), Convert.ToInt32(row["ProfileIndividualID"]),
                        row["RoomNo"].ToString(), Convert.ToBoolean(row["MainGuest"]));
                if (plan.Kind == CheckOutKind.WholeRoom)
                    TextUtils.ExcuteSQL("INSERT INTO TelephoneSwitch (RoomNo, GuestName, Status, CreateDate) " +
                                        $"VALUES (N{Quote(rsv["RoomNo"])}, N{Quote(rsv["LastName"])}, 0, GETDATE())");
            }
            catch (Exception ex)
            {
                return "Checked Out. <" + ex.Message + ">";
            }
            return "Checked Out.";
        }

        private static void CloseFolios(ProcessTransactions pt, DataTable folios, string conf, string stamp)
        {
            if (folios.Rows.Count == 0) return;
            string ids = string.Join(",", folios.AsEnumerable().Select(r => Convert.ToInt32(r["ID"])));
            pt.UpdateCommand($"UPDATE Folio SET Status = 1, {stamp} WHERE ID IN ({ids})");
            if (folios.AsEnumerable().Any(r => Convert.ToInt32(r["FolioNo"]) < 0))
                pt.UpdateCommand($"UPDATE Reservation SET Status = 2, {stamp} WHERE ReservationNo = '0' AND ConfirmationNo = {conf}");
        }
    }
}
