using System.Data;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using NightAudit.Controllers;
using NightAudit.Services.Implements;

internal static class NightAuditPostingChecks
{
    public static void Run()
    {
        var config = new ConfigurationBuilder().SetBasePath(Directory.GetCurrentDirectory()).AddJsonFile("appsettings.json").Build();
        using var connection = new SqlConnection(config.GetConnectionString("DefaultConnection"));
        connection.Open();
        object Scalar(string sql)
        {
            using var cmd = new SqlCommand(sql, connection);
            return cmd.ExecuteScalar()!;
        }
        void Execute(string sql)
        {
            using var cmd = new SqlCommand(sql, connection);
            cmd.ExecuteNonQuery();
        }
        void Check(bool success, string message)
        {
            if (!success) throw new Exception(message);
            Console.WriteLine("PASS: " + message);
        }
        Check((string)Scalar("SELECT DB_NAME()") == "oneSPMS_new", "posting checks target the test database only");
        var beforeDate = Scalar("SELECT TOP(1) BusinessDate FROM dbo.BusinessDate");
        using (var legacyCommand = new SqlCommand("SELECT OriginReservationID,TransactionDate,TransactionCode,Description FROM dbo.FolioDetail WHERE RowState=1 AND PostType=3 AND UserName='$$' AND TransactionDate='20261227' AND Description LIKE N'Tiền phòng/Room Charge%'", connection))
        {
            var legacyRooms = new DataTable();
            using (var adapter = new SqlDataAdapter(legacyCommand)) adapter.Fill(legacyRooms);
            using var transaction = connection.BeginTransaction();
            foreach (DataRow room in legacyRooms.Rows)
                Check(NightAuditPostingGuard.AlreadyPosted(connection, transaction, room.Field<int>("OriginReservationID"),
                    room.Field<DateTime>("TransactionDate"), NightAuditPostingGuard.RoomKey,
                    room.Field<string>("TransactionCode")!, room.Field<string>("Description")!, 0, Array.Empty<string>()),
                    $"existing room invoice for reservation {room["OriginReservationID"]} on 27/12 is recognized without writes");
            transaction.Rollback();
        }
        var template = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.Reservation WHERE MainGuest=1 ORDER BY ID")));
        var fixture = (ReservationModel)template.Snapshot();
        fixture.ID = 0;
        fixture.ConfirmationNo = (ReservationBO.GetTopConfirmationNo() + 100000).ToString();
        fixture.ReservationNo = "0"; // Never eligible for an actual Night Audit.
        fixture.LastName = "Codex night posting retry fixture";
        fixture.Status = 0;
        fixture.RoomId = 0;
        fixture.RoomNo = "";
        fixture.BalanceVND = fixture.BalanceUSD = 0;
        var day = new DateTime(2098, 12, 27);
        string headerCode = Convert.ToString(Scalar("SELECT KeyValue FROM ConfigSystem WHERE KeyName='RoomCharge_P'"))!;
        string detailCode = Convert.ToString(Scalar("SELECT TOP(1) Code FROM dbo.Transactions WHERE Code='1003'"))!;
        int fixtureId = 0;
        try
        {
            fixtureId = Convert.ToInt32(ReservationBO.Instance.Insert(fixture));
            bool Post(string key, DateTime date, int packageId = 0, string[]? codes = null, int window = 0, string? description = null, decimal amount = 100000m)
            {
                codes ??= new[] { detailCode };
                int count = codes.Length;
                decimal result = 0;
                string error = "";
                var postingController = new NightAuditController(null!, null!, config, null!, null!, null!);
                bool ok = postingController.PostingPackage(true, DateTime.Now, date, 0, "", fixture.ConfirmationNo,
                    fixtureId, 0, fixtureId, 0, fixture.ProfileIndividualId, fixture.LastName, window,
                    packageId, headerCode, codes, Enumerable.Repeat("", count).ToArray(),
                    Enumerable.Repeat(amount, count).ToArray(), Enumerable.Repeat(true, count).ToArray(),
                    Enumerable.Repeat(1, count).ToArray(), Enumerable.Repeat("VND", count).ToArray(), "VND",
                    Enumerable.Repeat("Codex retry check", count).ToArray(), Enumerable.Repeat("", count).ToArray(),
                    ref result, ref error, description ?? "Tiền phòng/Room Charge - RT: TEST", fixture.RoomTypeId,
                    fixture.RoomType, fixture.UserInsertId, "CodexRetryCheck", key);
                if (!ok) Console.WriteLine("Expected/actual posting error: " + error);
                return ok;
            }
            long Rows() => Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM dbo.FolioDetail WHERE OriginReservationID={fixtureId}"));
            decimal Balance() => Convert.ToDecimal(Scalar($"SELECT BalanceVND FROM dbo.Reservation WHERE ID={fixtureId}"));
            Check(Post(NightAuditPostingGuard.RoomKey, day, codes: new[] { detailCode, detailCode }), "initial room invoice with included components posts successfully");
            long roomRows = Rows();
            decimal roomBalance = Balance();
            Check(roomRows >= 3 && roomBalance == 200000m, "room, included components and reservation balance committed together");
            Check(Post(NightAuditPostingGuard.RoomKey, day, window: 1) && Rows() == roomRows && Balance() == roomBalance,
                "same-day room retry with a different destination folio creates no duplicate");
            string p1 = NightAuditPostingGuard.PackageKey, p2 = NightAuditPostingGuard.PackageKey;
            Check(Post(p1, day, 991001, description: "Retry package A"), "missing standalone package posts even when room was already posted");
            long p1Rows = Rows();
            Check(Post(p1, day, 991001, description: "Retry package A") && Rows() == p1Rows, "same-day package retry is skipped");
            Check(Post(p2, day, 991002, description: "Retry package B") && Rows() > p1Rows,
                "a second package with the same transaction code posts independently");
            long beforeZero = Rows();
            Check(Post(NightAuditPostingGuard.PackageKey, day, 991005, description: "Zero package", amount: 0) && Rows() == beforeZero,
                "zero-priced packages do not leave completed empty invoices");
            Check(Post(NightAuditPostingGuard.PackageKey, day, 991005, description: "Zero package") && Rows() > beforeZero,
                "a formerly zero-priced package remains chargeable once a price is entered");
            long beforeFailure = Rows();
            decimal balanceBeforeFailure = Balance();
            long historyBeforeFailure = Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM dbo.PostingHistory WHERE Action_FolioID IN (SELECT ID FROM dbo.Folio WHERE ReservationID={fixtureId})"));
            string p3 = NightAuditPostingGuard.PackageKey;
            Check(!Post(p3, day, 991003, new[] { detailCode, "CODEX_INVALID_TRANSACTION" }, description: "Failing package"),
                "failure after the first valid component is reported");
            Check(Rows() == beforeFailure && Balance() == balanceBeforeFailure
                && historyBeforeFailure == Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM dbo.PostingHistory WHERE Action_FolioID IN (SELECT ID FROM dbo.Folio WHERE ReservationID={fixtureId})")),
                "failed package rolls back header, details, taxes, balance and posting history");
            Check(Post(p3, day, 991003, description: "Recovered package"), "retry posts the previously failed package");
            using (var start = new ManualResetEventSlim(false))
            {
                var attempts = Enumerable.Range(0, 2).Select(_ => Task.Run(() =>
                {
                    start.Wait();
                    return Post(NightAuditPostingGuard.PackageKey, day, 991004, description: "Concurrent package");
                })).ToArray();
                start.Set();
                Task.WaitAll(attempts);
                Check(attempts.All(attempt => attempt.Result)
                    && Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.FolioDetail WHERE OriginReservationID={fixtureId} AND PackageID=991004 AND RowState=1")) == 1,
                    "two simultaneous attempts commit one package invoice");
            }
            Check(Post(NightAuditPostingGuard.RoomKey, day.AddDays(1)), "the following business day remains chargeable");

            Execute($"UPDATE dbo.FolioDetail SET CheckNo='',PackageID=0 WHERE OriginReservationID={fixtureId} AND PackageID=991001");
            long beforeLegacyPackage = Rows();
            Check(Post(p1, day, 991001, description: "Retry package A") && Rows() == beforeLegacyPackage,
                "complete legacy standalone package without a PackageID marker is recognized");

            // Legacy invoices have no source marker. Keep their ledger and confirm retry recognition.
            Execute($"UPDATE dbo.FolioDetail SET CheckNo='' WHERE OriginReservationID={fixtureId} AND RowState=1 AND CheckNo='NAR'");
            long beforeLegacy = Rows();
            Check(Post(NightAuditPostingGuard.RoomKey, day) && Rows() == beforeLegacy, "complete room invoices created before this fix are recognized");
            Execute($"UPDATE dbo.FolioDetail SET Amount=0,AmountMaster=0 WHERE OriginReservationID={fixtureId} AND TransactionDate='20981227' AND RowState=1 AND PackageID=0");
            Check(!Post(NightAuditPostingGuard.RoomKey, day) && Rows() == beforeLegacy,
                "incomplete legacy invoice stops for review instead of being duplicated or treated as complete");
            Check(Equals(beforeDate, Scalar("SELECT TOP(1) BusinessDate FROM dbo.BusinessDate")), "checks do not change the business date");
        }
        finally
        {
            if (fixtureId > 0)
            {
                Execute($"DELETE FROM dbo.PostingHistory WHERE Action_FolioID IN (SELECT ID FROM dbo.Folio WHERE ReservationID={fixtureId}); DELETE FROM dbo.FolioDetail WHERE OriginReservationID={fixtureId}; DELETE FROM dbo.Folio WHERE ReservationID={fixtureId}; DELETE FROM dbo.Reservation WHERE ID={fixtureId};");
                Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={fixtureId}")) == 0, "isolated posting fixture removed");
            }
        }
    }
}
