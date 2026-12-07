using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using BaseBusiness.BO;
using BaseBusiness.util;
using Cashiering.Services.Interfaces;
using Cashiering.Commons.Helpers;
using Microsoft.Data.SqlClient;
namespace Cashiering.Services.Implements
{
    public class CashieringService : ICashieringService
    {
        public DataTable PostingJournal(
            string cashierNo,
            string transactionCodeList,
            string roomNoList,
            DateTime fromDate,
            DateTime toDate,
            string fromProfitCode,
            string toProfitCode,
            string groupID,
            string subgroupID)
        {
            SqlParameter[] param = new SqlParameter[]
            {
                new SqlParameter("@CashierNo", cashierNo ?? ""),
                new SqlParameter("@TransactionCodeList", transactionCodeList ?? ""),
                PostingJournalRoomFilter.CreateParameter(roomNoList),
                new SqlParameter("@FromDate", fromDate),
                new SqlParameter("@ToDate", toDate),
                new SqlParameter("@FromProfitCode", fromProfitCode ),
                new SqlParameter("@ToProfitCode", toProfitCode),
                new SqlParameter("@GroupID", groupID ),
                new SqlParameter("@SubgroupID", subgroupID)
            };

            return DataTableHelper.getTableData("spSearchTransactionJournalByTotalWeb", param);
        }
        public DataTable SearchTransactionJournalByNotVatInfor(
            string cashierNo,
            string transactionCodeList,
            string roomNoList,
            DateTime fromDate,
            DateTime toDate,
            string fromProfitCode,
            string toProfitCode,
            string groupID,
            string subgroupID)
        {
            SqlParameter[] param = new SqlParameter[]
            {
                new SqlParameter("@CashierNo", cashierNo ?? ""),
                new SqlParameter("@TransactionCodeList", transactionCodeList ?? ""),
                PostingJournalRoomFilter.CreateParameter(roomNoList),
                new SqlParameter("@FromDate", fromDate),
                new SqlParameter("@ToDate", toDate),
                new SqlParameter("@FromProfitCode", fromProfitCode ),
                new SqlParameter("@ToProfitCode", toProfitCode),
                new SqlParameter("@GroupID", groupID ),
                new SqlParameter("@SubgroupID", subgroupID)
            };

            return DataTableHelper.getTableData("spSearchTransactionJournalByNotVatInforWeb", param);
        }
        public DataTable SearchTransactionJournalByVatInfor(
            string cashierNo,
            string transactionCodeList,
            string roomNoList,
            DateTime fromDate,
            DateTime toDate,
            string fromProfitCode,
            string toProfitCode,
            string groupID,
            string subgroupID)
        {
            SqlParameter[] param = new SqlParameter[]
            {
                new SqlParameter("@CashierNo", cashierNo ?? ""),
                new SqlParameter("@TransactionCodeList", transactionCodeList ?? ""),
                PostingJournalRoomFilter.CreateParameter(roomNoList),
                new SqlParameter("@FromDate", fromDate),
                new SqlParameter("@ToDate", toDate),
                new SqlParameter("@FromProfitCode", fromProfitCode ),
                new SqlParameter("@ToProfitCode", toProfitCode),
                new SqlParameter("@GroupID", groupID ),
                new SqlParameter("@SubgroupID", subgroupID)
            };

            return DataTableHelper.getTableData("spSearchTransactionJournalByVatInforWeb", param);
        }
        public DataTable CashierAudit(string userName, DateTime fromDate, DateTime toDate, string shiftID)
        {
            SqlParameter[] param = new SqlParameter[]
                {
                new SqlParameter("@UserName", userName ?? ""),
                new SqlParameter("@FromDate", fromDate),
                new SqlParameter("@ToDate", toDate),
                new SqlParameter("@ShiftID", shiftID ?? "")
                };

            return DataTableHelper.getTableData("spSearchShift", param);
        }
        public DataTable ShiftDetail(int shiftID, int type)
        {
            SqlParameter[] param = new SqlParameter[]
               {
                new SqlParameter("@ShiftID", shiftID),
                new SqlParameter("@Type", type)

               };

            return DataTableHelper.getTableData("spSearchTransactionCloseShift_New", param);
        }
        public DataTable ExchangeRate()
        {
            SqlParameter[] param = new SqlParameter[] { }; // không có tham số

            return DataTableHelper.getTableData("spSearchAllForTrans", new SqlParameter[]
            {
            new SqlParameter("@sqlCommand", @"
            SELECT a.ID, a.DateTime, a.FromCurrencyID, a.ToCurrencyID,
                   a.ExChangeRate AS BuyRate, a.ExchangeRateSell AS SellRate,
                   a.ExChangeRateMin, a.DenominationMax, a.ExChangeRateMax,
                   a.ExChangeRateMedium, a.DenominationMedium, a.DenominationMin,
                   b.LoginName AS CreateBy, c.LoginName AS UpdateBy,
                   a.CreateDate, a.UpdateDate
            FROM ExchangeRate a
            LEFT JOIN Users b ON a.UserInsertID = b.ID
            LEFT JOIN Users c ON a.UserUpdateID = c.ID
            ORDER BY a.DateTime DESC
        ")
            });
        }
        public DataTable ExchangeCurrency(string account, string passPort, string roomNo, DateTime fromDate, DateTime toDate, int isDelete)
        {
            SqlParameter[] param = new SqlParameter[]
            {
                new SqlParameter("@Account", account ?? ""),
                new SqlParameter("@PassPort", passPort ?? ""),
                new SqlParameter("@RoomNo", roomNo ?? ""),
                new SqlParameter("@FromDate", fromDate),
                new SqlParameter("@ToDate", toDate),
                new SqlParameter("@IsDelete", isDelete)
            };
            return DataTableHelper.getTableData("spExchangeCurrencySearch", param);

        }
        public DataTable FolioHistoryView(DateTime fromDate, DateTime toDate, string fromFolioID, string toFolioID, string fromRoom, string toRoom, string actionType, string user)
        {
            if (fromDate.Date < new DateTime(1753, 1, 1) || toDate.Date < fromDate.Date || toDate.Date == DateTime.MaxValue.Date)
                throw new ArgumentException("Please select a valid Business Date range.");

            var parameters = new List<SqlParameter>
            {
                new SqlParameter("@FromDate", SqlDbType.DateTime) { Value = fromDate.Date },
                new SqlParameter("@ToDateExclusive", SqlDbType.DateTime) { Value = toDate.Date.AddDays(1) }
            };
            var sql = new StringBuilder(@"
                SELECT a.Property, a.ActionText, a.TransactionDate, a.ActionDate, a.ActionUser,
                       a.Amount AS AmountIncTax,
                       CASE WHEN a.ActionType = 7 AND e.RoomNo <> ''
                            THEN a.ReasonText + ' >>> R[' + e.RoomNo + ']-F[' + CONVERT(nvarchar, c.ID) + '] ' + c.AccountName
                            WHEN a.ActionType = 7 AND e.RoomNo = ''
                            THEN a.ReasonText + ' >>> R[M]-F[' + CONVERT(nvarchar, c.ID) + '] ' + c.AccountName
                            ELSE a.ReasonText END AS MoreInformation,
                       a.Machine, a.InvoiceNo, a.ActionType,
                       a.Action_FolioID AS FromFolioID, b.AccountName AS FromName,
                       CASE WHEN d.RoomNo = '' THEN 'M' ELSE d.RoomNo END AS FromRoom,
                       a.AfterAction_FolioID AS ToFolioID, c.AccountName AS ToName,
                       CASE WHEN e.RoomNo = '' THEN 'M' ELSE e.RoomNo END AS ToRoom
                FROM PostingHistory AS a
                INNER JOIN Folio AS b ON a.Action_FolioID = b.ID
                INNER JOIN Reservation AS d ON b.ReservationID = d.ID
                INNER JOIN Folio AS c ON a.AfterAction_FolioID = c.ID
                INNER JOIN Reservation AS e ON c.ReservationID = e.ID
                WHERE a.TransactionDate >= @FromDate AND a.TransactionDate < @ToDateExclusive");

            // Keep source/destination filters separate; bind every list value as a parameter.
            void AddFilter(string column, string values, string prefix, bool numeric = false, string separator = ",")
            {
                if (string.IsNullOrWhiteSpace(values)) return;
                var tokens = values.Split(new[] { separator }, StringSplitOptions.None).Select(v => v.Trim()).ToArray();
                if (tokens.Length > 100 || tokens.Any(string.IsNullOrEmpty))
                    throw new ArgumentException("Please enter a valid filter list (up to 100 values).");
                var names = new List<string>();
                foreach (var token in tokens.Distinct())
                {
                    var name = "@" + prefix + names.Count;
                    if (numeric)
                    {
                        if (!int.TryParse(token, System.Globalization.NumberStyles.None, System.Globalization.CultureInfo.InvariantCulture, out var value))
                            throw new ArgumentException("Folio IDs and action types must be non-negative whole numbers.");
                        parameters.Add(new SqlParameter(name, SqlDbType.Int) { Value = value });
                    }
                    else
                        parameters.Add(new SqlParameter(name, SqlDbType.NVarChar, -1) { Value = token });
                    names.Add(name);
                }
                sql.Append(" AND ").Append(column).Append(" IN (").Append(string.Join(",", names)).Append(')');
            }

            AddFilter("a.Action_FolioID", fromFolioID, "FromFolio", numeric: true);
            AddFilter("a.AfterAction_FolioID", toFolioID, "ToFolio", numeric: true);
            AddFilter("CASE WHEN d.RoomNo = '' THEN 'M' ELSE d.RoomNo END", fromRoom, "FromRoom");
            AddFilter("CASE WHEN e.RoomNo = '' THEN 'M' ELSE e.RoomNo END", toRoom, "ToRoom");
            AddFilter("a.ActionType", actionType, "Action", numeric: true);
            AddFilter("a.ActionUser", user, "User", separator: "','");
            sql.Append(" ORDER BY a.Action_FolioID, a.ActionDate, a.ID");
            return DataTableHelper.ExecuteQuery(sql.ToString(), parameters.ToArray());
        }

        public DataTable SearchPostingHistoryDetail(string invoiceNo)
        {
            SqlParameter[] param = new SqlParameter[]
            {
                new SqlParameter("@InvoiceNo", invoiceNo )
            };

            DataTable myTable = DataTableHelper.getTableData("spSearchPostingHistoryDetail", param);
            return myTable;
        }
        public DataTable CashierReport(int shiftID, int mode)
        {
            SqlParameter[] param = new SqlParameter[]
            {
                new SqlParameter("@ShiftID", shiftID ),
                new SqlParameter("@Mode", mode ),
            };

            DataTable myTable = DataTableHelper.getTableData("spCashierReport", param);
            return myTable;
        }

        public DataTable ExchangeCurrencyReportData(DateTime fromDate, string cachier, string zonecode)
        {
            SqlParameter[] param = new SqlParameter[]
            {
               new SqlParameter("@TransactionDate", fromDate),
               new SqlParameter("@ShiftID", cachier),
                  new SqlParameter("@Zone", zonecode)

            };

            DataTable myTable = DataTableHelper.getTableData("spRptExchangeCurrencyByCashier", param);
            return myTable;
        }

        public DataTable ExchangeCurrencyPrint( string id)
        {
            SqlParameter[] param = new SqlParameter[]
            {
               new SqlParameter("@ID", id),


            };

            DataTable myTable = DataTableHelper.getTableData("spRptExchangeCurrencyReceipt", param);
            return myTable;
        }
    } 
}
