using System.Data;
using System.Reflection;
using System.Text.Json;
using BaseBusiness.Model;
using BaseBusiness.util;
using Billing.Controllers;
using Billing.Services.Implements;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

internal static class MappingPaymentChecks
{
    public static void Run()
    {
        string connectionString = Environment.GetEnvironmentVariable("SMC_PAYMENT_TEST_CONNECTION")
            ?? throw new Exception("SMC_PAYMENT_TEST_CONNECTION is required.");
        string planPath = Environment.GetEnvironmentVariable("PMS_PAYMENT_REPAIR_PLAN")
            ?? throw new Exception("PMS_PAYMENT_REPAIR_PLAN is required.");
        string smc = Environment.GetEnvironmentVariable("PMS_PAYMENT_SMC_DB") ?? "oneSSMC_NewModel_WEB";
        string booking = Environment.GetEnvironmentVariable("PMS_PAYMENT_BOOKING_DB") ?? "oneSWebBooking_NewModel_WEB";
        // These names are configured by the application, not supplied by test data.
        string bookingSql = "[" + booking.Replace("]", "]]") + "]";
        string planJson = File.ReadAllText(planPath);
        using var planDocument = JsonDocument.Parse(planJson);
        string[] sourceCodes = planDocument.RootElement.EnumerateArray().Select(x => x.GetProperty("SourceCode").GetString()!).ToArray();
        int expectedSources = sourceCodes.Length;
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?> {
            ["SmcPayment:Enabled"] = "true", ["SmcPayment:SsmcDatabase"] = smc,
            ["SmcPayment:BookingDatabase"] = booking, ["SmcPayment:PaymentCode"] = "9099"
        }).Build();
        var service = new SmcPaymentService(config);
        using var baseline = new SqlConnection(connectionString);
        baseline.Open();
        object Scalar(string sql) { using var c = new SqlCommand(sql, baseline); return c.ExecuteScalar()!; }
        var before = service.Lookup(baseline, null, "22739004");
        long walletRows = Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM {bookingSql}.dbo.AccountWalletEntry WHERE AccountID={before.AccountId}"));
        var pt = new ProcessTransactions(connectionString);
        Guid request = Guid.NewGuid();
        int temporaryFolio = 0, temporaryReceipt = 0, smcFolio = 0;
        try
        {
            pt.OpenConnection(); pt.BeginTransaction();
            DataTable Table(string sql, Action<SqlParameterCollection>? parameters = null)
            {
                using var command = new SqlCommand(sql, pt.Connection, pt.Transaction);
                parameters?.Invoke(command.Parameters);
                using var reader = command.ExecuteReader();
                var table = new DataTable(); table.Load(reader); return table;
            }
            var folioTable = Table("SELECT * FROM dbo.Folio WHERE ID=66");
            var folio = (FolioModel)ProcessTransactions.PopulateModel(folioTable.Rows[0], nameof(FolioModel));
            folio.ID = 0; folio.FolioNo = 32000; folio.AccountName = "PMS mapping regression - ROLLBACK ONLY";
            folio.BalanceVND = folio.BalanceUSD = 0; folio.IsPrintVAT = false;
            temporaryFolio = folio.ID = (int)pt.Insert(folio);
            var receiptTable = Table(@"SELECT TOP(1) * FROM dbo.FolioDetail WHERE FolioID=66 AND TransactionCode='9099'
 AND Status=0 AND RowState=1 AND Reference LIKE 'SMC:%:22739004:%' ORDER BY ID DESC;");
            var readLines = typeof(SmcPaymentService).GetMethod("ReadFolioLines", BindingFlags.NonPublic | BindingFlags.Static)!;
            var receiptTemplate = ((List<FolioDetailModel>)readLines.Invoke(null, new object[] { receiptTable })!)[0];
            var parameterNames = sourceCodes.Select((_, i) => "@code" + i).ToArray();
            var sources = Table("SELECT * FROM dbo.Transactions WHERE Code IN(" + string.Join(",", parameterNames) + ") ORDER BY Code;",
                p => { for (int i = 0; i < sourceCodes.Length; i++) p.AddWithValue(parameterNames[i], sourceCodes[i]); });
            Check(sources.Rows.Count == expectedSources, "every repaired source exists in the live catalogue");
            var shift = Table("SELECT TOP(1) ID,UserID,UserName FROM dbo.Shift WHERE Status=0 AND UserName='ones' ORDER BY ID DESC;");
            Check(shift.Rows.Count == 1, "the test uses an existing open cashier shift");
            int shiftId = Convert.ToInt32(shift.Rows[0]["ID"]), user = Convert.ToInt32(shift.Rows[0]["UserID"]);
            FolioDetailModel Clone() => JsonSerializer.Deserialize<FolioDetailModel>(JsonSerializer.Serialize(receiptTemplate))!;
            foreach (DataRow source in sources.Rows)
            {
                var charge = Clone();
                charge.ID = 0; charge.FolioID = charge.OriginFolioID = folio.ID;
                charge.ReservationID = charge.OriginReservationID = folio.ReservationID;
                charge.TransactionCode = Convert.ToString(source["Code"])!;
                charge.TransactionGroupID = Convert.ToInt32(source["TransactionGroupID"]);
                charge.TransactionSubgroupID = Convert.ToInt32(source["TransactionSubGroupID"]);
                charge.GroupCode = Convert.ToString(source["GroupCode"])!;
                charge.SubgroupCode = Convert.ToString(source["SubgroupCode"])!;
                charge.GroupType = Convert.ToInt32(source["GroupType"]);
                charge.PostType = 2; charge.RowState = 1; charge.IsSplit = false;
                charge.InvoiceNo = charge.TransactionNo = "0"; charge.ReceiptNo = "";
                charge.Description = "Mapping regression - rollback only " + charge.TransactionCode;
                charge.Reference = "TEST-MAPPING-ROLLBACK"; charge.Supplement = "ROLLBACK ONLY";
                charge.ShiftID = shiftId; charge.UserID = charge.UserInsertID = charge.UserUpdateID = user;
                charge.UserName = "ones";
                charge.Amount = charge.AmountMaster = charge.Price = charge.AmountBeforeTax =
                    charge.AmountMasterBeforeTax = charge.AmountGross = charge.AmountMasterGross = 100;
                charge.ID = (int)pt.Insert(charge);
                charge.InvoiceNo = charge.TransactionNo = charge.ID.ToString(); pt.Update(charge);
            }
            SmcPaymentService.LockRequest(pt.Connection, pt.Transaction, request);
            var quote = service.EvaluateBenefit(pt.Connection, pt.Transaction, "22739004", folio.ID, folio.ReservationID);
            Check(quote.GrossAmount == expectedSources * 100 && quote.DiscountAmount > 0,
                $"all {expectedSources} repaired codes contribute to the real benefit quote");
            Check(quote.Groups.Count > 0 && quote.Groups.All(g => g.GroupCode == "STAY"),
                "every PMS source group, including food, tax and packages, is quoted as STAY");
            var benefit = service.EvaluateBenefit(pt.Connection, pt.Transaction, "22739004", folio.ID,
                folio.ReservationID, true, request, quote.NetAmount, "ones");
            service.PostBenefitAdjustments(pt, benefit, folio.ID, folio.ReservationID, shiftId, user, "ones", request);
            var adjusted = Table("SELECT COUNT(*) N FROM dbo.FolioDetail WHERE FolioID=@folio AND RowState=1 AND Reference LIKE @prefix;",
                p => { p.AddWithValue("@folio", folio.ID); p.AddWithValue("@prefix", "SMCB:" + request.ToString("N") + ":%"); });
            Check(Convert.ToInt32(adjusted.Rows[0][0]) == expectedSources, "each repaired code creates its valid discount posting");
            var card = service.Lookup(pt.Connection, pt.Transaction, "22739004");
            smcFolio = service.Debit(pt.Connection, pt.Transaction, card, benefit.NetAmount, folio.ID, folio.ReservationID, "ones", request);
            service.AttachBenefit(pt.Connection, pt.Transaction, request, smcFolio);
            var payment = Clone();
            payment.ID = 0; payment.FolioID = payment.OriginFolioID = folio.ID;
            payment.ReservationID = payment.OriginReservationID = folio.ReservationID;
            payment.InvoiceNo = payment.TransactionNo = "0"; payment.ReceiptNo = smcFolio.ToString();
            payment.ShiftID = shiftId; payment.UserID = payment.UserInsertID = payment.UserUpdateID = user;
            payment.Reference = $"SMC:{request:N}:22739004:{smcFolio}";
            payment.Amount = payment.AmountMaster = payment.Price = payment.AmountBeforeTax =
                payment.AmountMasterBeforeTax = payment.AmountGross = payment.AmountMasterGross = -benefit.NetAmount;
            temporaryReceipt = payment.ID = (int)pt.Insert(payment);
            payment.InvoiceNo = payment.TransactionNo = payment.ID.ToString(); pt.Update(payment);
            typeof(BillingController).GetMethod("InsertPostingHistory", BindingFlags.NonPublic | BindingFlags.Static)!
                .Invoke(null, new object[] { pt, payment, "[PAY]", 9 });
            string error = "";
            Check(CasheringUtils.UpdateBalance(folio.ReservationID, folio.ID, pt, ref error), "the real PMS balance update succeeds: " + error);
            var due = Table("SELECT BalanceVND FROM dbo.Folio WHERE ID=@folio", p => p.AddWithValue("@folio", folio.ID));
            Check(Convert.ToDecimal(due.Rows[0][0]) == 0, "the full payment pipeline settles the regression folio to zero");
            Check(service.VerifyPayment(pt.Connection, pt.Transaction, "22739004", benefit.NetAmount, folio.ID,
                folio.ReservationID, "ones", request) == smcFolio, "the SMC request retry verifies the same debit");
            Check(service.Lookup(pt.Connection, pt.Transaction, "22739004").Balance == before.Balance - benefit.NetAmount,
                "wallet debit equals the discounted PMS payment within the test transaction");
            Console.WriteLine($"PASS: full STAY payment for {expectedSources} sources; gross={benefit.GrossAmount}, discount={benefit.DiscountAmount}, net={benefit.NetAmount}; rolling back");
        }
        finally
        {
            if (pt.Transaction?.Connection != null) pt.RollBack();
            pt.CloseConnection();
        }
        Check(service.Lookup(baseline, null, "22739004").Balance == before.Balance, "the card balance is unchanged after rollback");
        Check(Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM {bookingSql}.dbo.AccountWalletEntry WHERE AccountID={before.AccountId}")) == walletRows,
            "no extra wallet entry is retained");
        Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Folio WHERE ID={temporaryFolio}")) == 0
            && Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.FolioDetail WHERE ID={temporaryReceipt}")) == 0,
            "the temporary folio, fees and payment receipt are not retained");
        Check(Convert.ToDecimal(Scalar("SELECT dbo.getBalanceOfFolio(66,'VND')")) == 0
            && Convert.ToInt32(Scalar("SELECT COUNT(*) FROM dbo.FolioDetail WHERE ID=258 AND Status=0 AND RowState=1 AND AmountMaster=-340199")) == 1,
            "the user's settled folio and original receipt remain intact");
    }

    private static void Check(bool ok, string description)
    {
        if (!ok) throw new InvalidOperationException(description);
        Console.WriteLine("PASS: " + description);
    }
}
