using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Text;
using BaseBusiness.util;
using Microsoft.Data.SqlClient;

namespace Cashiering.Services.Implements
{
    // Cashier Audit and Close Shift use the same signed receipts and deposit exclusions.
    internal static class ShiftAuditData
    {
        internal const string Receipts = @"
            WITH Receipts AS (
                SELECT a.ShiftID, CASE WHEN a.Property = 'PMS_EXCHANGE' THEN 'Exchange Currency' ELSE ' Payment' END AS [*],
                       c.ConfirmationNo, a.UserName, a.FolioID, a.UserID, c.RoomNo, c.LastName AS Account,
                       a.Reference, a.Supplement, a.TransactionCode, a.TransactionDate, a.Description,
                       -a.Amount AS Amount, a.CurrencyID
                FROM FolioDetail a INNER JOIN Reservation c ON c.ID = a.ReservationID
                WHERE a.GroupType = 1 AND a.Status = 0 AND a.Property IS NOT NULL
                UNION ALL
                SELECT a.ShiftID, ' Payment', c.ConfirmationNo, a.UserName, 0, a.UserID, c.RoomNo, c.LastName,
                       a.Reference, a.Supplement, a.TransactionCode, a.TransactionDate, a.Description,
                       -a.Amount, a.CurrencyID
                FROM DepositPayment a INNER JOIN Reservation c ON c.ID = a.ReservationID
                WHERE a.IsProcess = 0
                  AND a.TransactionCode <> dbo.fnGetConfigsystem('DEPOSIT')
                  AND a.TransactionCode <> dbo.fnGetConfigsystem('CheckedInDepositCode')
            ) ";

        internal static DataTable Details(int shiftId, int type)
        {
            if (type != 0 && type != 1) throw new ArgumentException("Invalid shift detail type.");
            return DataTableHelper.ExecuteQuery(Receipts + @"
                SELECT *, '' AS GroupByAmount, '' AS GroupByCurrencyID,
                       '' AS GroupTotalAmount, '' AS GroupTotalCurrencyID,
                       CASE WHEN CurrencyID = 'VND' THEN Amount ELSE 0 END AS AmountVND,
                       CASE WHEN CurrencyID = 'USD' THEN Amount ELSE 0 END AS AmountUSD
                FROM Receipts WHERE ShiftID = @ShiftID
                  AND [*] = CASE WHEN @Type = 1 THEN 'Exchange Currency' ELSE ' Payment' END
                ORDER BY TransactionCode, TransactionDate",
                new[] { new SqlParameter("@ShiftID", shiftId), new SqlParameter("@Type", type) });
        }

        internal static DataTable Header(int shiftId) => DataTableHelper.ExecuteQuery(@"
            SELECT u.CashierNo, s.ID AS ShiftNo, s.LoginTime AS ShiftDate, s.UserName,
                   CONCAT(u.FirstName, ' ', u.MiddleName, ' ', u.LastName) AS FullName,
                   s.LoginTime, s.LogoutTime
            FROM Shift s LEFT JOIN Users u ON u.ID = s.UserID WHERE s.ID = @ShiftID",
            new[] { new SqlParameter("@ShiftID", shiftId) });

        internal static DataTable Search(string userName, DateTime fromDate, DateTime toDate, string shiftIds)
        {
            if (fromDate.Date > toDate.Date || toDate.Date == DateTime.MaxValue.Date)
                throw new ArgumentException("Please select a valid shift date range.");
            var parameters = new List<SqlParameter> {
                new SqlParameter("@FromDate", fromDate.Date),
                new SqlParameter("@ToDate", toDate.Date.AddDays(1))
            };
            var sql = new StringBuilder(Receipts + @"
                SELECT s.LoginTime AS Date, s.ID, CONVERT(nvarchar, s.ID) AS ShiftNo,
                       CONCAT(u.FirstName, ' ', u.MiddleName, ' ', u.LastName) AS FullName, u.CashierNo,
                       s.UserName, CONVERT(nvarchar(8), s.LoginTime, 108) AS LoginTime,
                       CASE WHEN s.Status = 1 THEN CONVERT(nvarchar, s.LogoutTime, 108) ELSE 'N/A' END AS LogoutTime,
                       COALESCE(SUM(CASE WHEN r.CurrencyID = 'VND' THEN r.Amount ELSE 0 END), 0) AS AmountVND,
                       COALESCE(SUM(CASE WHEN r.CurrencyID = 'USD' THEN r.Amount ELSE 0 END), 0) AS AmountUSD,
                       COUNT(r.ShiftID) AS CountTransaction,
                       CASE WHEN s.Status = 0 THEN 'OPEN' ELSE 'CLOSED' END AS Status
                FROM Shift s LEFT JOIN Users u ON u.ID = s.UserID
                LEFT JOIN Receipts r ON r.ShiftID = s.ID
                WHERE s.LoginTime >= @FromDate AND s.LoginTime < @ToDate");
            void Filter(string value, string separator, string column, bool numeric)
            {
                if (string.IsNullOrWhiteSpace(value)) return;
                var tokens = value.Split(new[] { separator }, StringSplitOptions.None).Select(v => v.Trim()).Distinct().ToArray();
                if (tokens.Length > 100 || tokens.Any(string.IsNullOrEmpty)) throw new ArgumentException("Invalid shift filter.");
                var names = new List<string>();
                foreach (var token in tokens)
                {
                    var name = "@Filter" + parameters.Count;
                    if (numeric) {
                        if (!int.TryParse(token, out var id) || id <= 0) throw new ArgumentException("Shift IDs must be positive whole numbers.");
                        parameters.Add(new SqlParameter(name, id));
                    } else parameters.Add(new SqlParameter(name, token));
                    names.Add(name);
                }
                sql.Append(" AND ").Append(column).Append(" IN (").Append(string.Join(",", names)).Append(')');
            }
            Filter(userName, "','", "s.UserName", false);
            Filter(shiftIds, ",", "s.ID", true);
            sql.Append(@" GROUP BY s.LoginTime, s.ID, s.UserName, s.LogoutTime, s.Status,
                         u.FirstName, u.MiddleName, u.LastName, u.CashierNo ORDER BY s.ID DESC");
            return DataTableHelper.ExecuteQuery(sql.ToString(), parameters.ToArray());
        }
    }
}