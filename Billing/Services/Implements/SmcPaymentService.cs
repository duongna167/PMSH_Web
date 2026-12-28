using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using System.Data;
using System.Xml.Linq;
using BaseBusiness.Model;
using BaseBusiness.bc;
using BaseBusiness.util;

namespace Billing.Services.Implements;

/// <summary>Transport to SMC. SMC alone reads balances, creates its document and allocates funds.</summary>
public sealed class SmcPaymentService
{
    private readonly string smc;
    private readonly string bookingName;
    public string PaymentCode { get; }

    public SmcPaymentService(IConfiguration configuration)
    {
        if (!configuration.GetValue<bool>("SmcPayment:Enabled")) throw new InvalidOperationException("Card payments are currently disabled.");
        string name = configuration["SmcPayment:SsmcDatabase"] ?? "";
        bookingName = configuration["SmcPayment:BookingDatabase"] ?? "";
        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(bookingName))
            throw new InvalidOperationException("The card account databases have not been configured.");
        smc = "[" + name.Replace("]", "]]") + "]";
        PaymentCode = configuration["SmcPayment:PaymentCode"] ?? "9402";
    }

    public static string Card(string? card)
    {
        card = card?.Trim() ?? "";
        if (card.Length == 0 || card.Length > 21 || card.Any(c => !char.IsAsciiDigit(c)))
            throw new InvalidOperationException("The card number must contain 1 to 21 digits.");
        return card;
    }

    public sealed record CardBalance(int AccountId, string CardNo, decimal Balance);

    private void CheckDatabase(SqlDataReader reader)
    {
        if (!string.Equals(reader.GetString(reader.GetOrdinal("BookingDatabase")), bookingName, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("The PMS card account database does not match the SMC configuration.");
    }

    public CardBalance Lookup(SqlConnection connection, SqlTransaction? transaction, string card)
    {
        card = Card(card);
        RequireUsable(connection, transaction, card);
        using var command = new SqlCommand(smc + ".dbo.spSmcCardBalance_Web", connection, transaction) { CommandType = CommandType.StoredProcedure };
        command.Parameters.Add("@CardCode", SqlDbType.VarChar, 21).Value = card;
        using var reader = command.ExecuteReader();
        if (!reader.Read()) throw new InvalidOperationException("SMC did not return a card balance.");
        CheckDatabase(reader);
        return new CardBalance(reader.GetInt32(reader.GetOrdinal("AccountId")), card, reader.GetDecimal(reader.GetOrdinal("Balance")));
    }

    private void RequireUsable(SqlConnection connection, SqlTransaction? transaction, string card)
    {
        using var gate = new SqlCommand(smc + ".dbo.spSmcAssertCardUsable", connection, transaction) { CommandType = CommandType.StoredProcedure };
        gate.Parameters.Add("@CardCode", SqlDbType.VarChar, 21).Value = card;
        gate.ExecuteNonQuery();
    }

    public static void LockRequest(SqlConnection connection, SqlTransaction transaction, Guid request)
    {
        using var command = new SqlCommand("DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=@key,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=15000; IF @r<0 THROW 50001,N'This payment is being processed. Please try again.',1;", connection, transaction);
        command.Parameters.AddWithValue("@key", "PMS_SMC:" + request.ToString("N"));
        command.ExecuteNonQuery();
    }

    private int Submit(SqlConnection connection, SqlTransaction transaction, string card, int? account, decimal amount,
        int pmsFolio, int reservation, string actor, Guid request, bool verifyOnly)
    {
        if (amount <= 0 || decimal.Round(amount, 2) != amount) throw new InvalidOperationException("Invalid card payment amount.");
        using var command = new SqlCommand(smc + ".dbo.spSmcCardPay_Web", connection, transaction) { CommandType = CommandType.StoredProcedure };
        command.Parameters.Add("@SourceSystem", SqlDbType.VarChar, 3).Value = "PMS";
        command.Parameters.Add("@SourceDocumentID", SqlDbType.Int).Value = pmsFolio;
        command.Parameters.Add("@ReservationID", SqlDbType.Int).Value = reservation;
        command.Parameters.Add("@CardCode", SqlDbType.VarChar, 21).Value = Card(card);
        var money = command.Parameters.Add("@Amount", SqlDbType.Decimal); money.Precision = 18; money.Scale = 2; money.Value = amount;
        command.Parameters.Add("@Actor", SqlDbType.VarChar, 20).Value = actor.Length > 20 ? actor[..20] : actor;
        command.Parameters.Add("@RequestID", SqlDbType.UniqueIdentifier).Value = request;
        command.Parameters.Add("@ExpectedAccountID", SqlDbType.Int).Value = (object?)account ?? DBNull.Value;
        command.Parameters.Add("@VerifyOnly", SqlDbType.Bit).Value = verifyOnly;
        using var reader = command.ExecuteReader();
        if (!reader.Read()) throw new InvalidOperationException("SMC did not confirm the card payment.");
        CheckDatabase(reader);
        return reader.GetInt32(reader.GetOrdinal("FolioID"));
    }

    public int Debit(SqlConnection connection, SqlTransaction transaction, CardBalance card, decimal amount, int pmsFolio,
        int reservation, string actor, Guid request) => Submit(connection, transaction, card.CardNo, card.AccountId, amount, pmsFolio, reservation, actor, request, false);

    public int VerifyPayment(SqlConnection connection, SqlTransaction transaction, string card, decimal amount, int pmsFolio,
        int reservation, string actor, Guid request) => Submit(connection, transaction, card, null, amount, pmsFolio, reservation, actor, request, true);

    public sealed class BenefitGroup
    {
        public string GroupCode { get; set; } = "";
        public decimal DiscountPercent { get; set; }
        public decimal DiscountAmount { get; set; }
        public int? RemainingUses { get; set; }
        public bool Applied { get; set; }
    }
    public sealed class BenefitQuote
    {
        public string CardType { get; set; } = "";
        public decimal Balance { get; set; }
        public decimal GrossAmount { get; set; }
        public decimal DiscountAmount { get; set; }
        public decimal NetAmount { get; set; }
        public List<BenefitGroup> Groups { get; set; } = new();
    }
    private string BenefitSourceJoin => @"
 LEFT JOIN dbo.Transactions src ON src.Code=d.TransactionCode
 LEFT JOIN dbo.Transactions adj ON adj.Code=NULLIF(src.AdjustmentCode,'')
 LEFT JOIN " + smc + @".dbo.SmcBenefitPmsGroupMap gm ON gm.SourceGroupCode=CASE WHEN d.GroupCode='PKG' THEN adj.GroupCode ELSE d.GroupCode END AND gm.IsActive=1
 LEFT JOIN " + smc + @".dbo.SmcBenefitPmsTransactionMap tm ON tm.SourceTransactionCode=d.TransactionCode AND tm.IsActive=1
 -- PMS payments use STAY regardless of the original charge group.
 -- Keep each source transaction's adjustment code for correct revenue/tax posting.
 CROSS APPLY(SELECT CAST('STAY' AS varchar(20)) BenefitGroupCode,
  COALESCE(NULLIF(LTRIM(RTRIM(tm.AdjustmentCode)),''),NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),''),NULLIF(LTRIM(RTRIM(gm.AdjustmentCode)),'')) AdjustmentCode) map ";

    public BenefitQuote EvaluateBenefit(SqlConnection connection, SqlTransaction? transaction, string card, int folioId, int reservationId,
        bool consume = false, Guid? request = null, decimal? expectedNet = null, string actor = "")
    {
        using var total = new SqlCommand(@"
SELECT CONVERT(decimal(18,2),dbo.getBalanceOfFolio(f.ID,'VND'))
FROM dbo.Folio f WITH(UPDLOCK,HOLDLOCK) WHERE f.ID=@id AND f.ReservationID=@rsv;", connection, transaction);
        total.Parameters.AddWithValue("@id", folioId); total.Parameters.AddWithValue("@rsv", reservationId);
        var value = total.ExecuteScalar();
        if (value == null) throw new InvalidOperationException("The selected folio does not belong to this reservation.");
        decimal gross = Convert.ToDecimal(value);
        // A folio can already contain deposits/other payments. Only the remaining
        // share of its charges is eligible; never discount an amount already paid.
        decimal chargeBase;
        using (var charges = new SqlCommand(@"
SELECT ISNULL(SUM(CASE WHEN g.Amount>0 THEN g.Amount ELSE 0 END),0) FROM (
 SELECT GroupCode,SUM(AmountMaster) Amount FROM dbo.FolioDetail WITH(UPDLOCK,HOLDLOCK)
 WHERE FolioID=@id AND ReservationID=@rsv AND CurrencyMaster='VND' AND Status=0 AND RowState=1
  AND GroupCode NOT IN('PAY','Other') GROUP BY GroupCode) g;", connection, transaction)) {
            charges.Parameters.AddWithValue("@id",folioId);charges.Parameters.AddWithValue("@rsv",reservationId);
            chargeBase=Convert.ToDecimal(charges.ExecuteScalar());
        }
        decimal factor=chargeBase>0 ? Math.Min(1,Math.Max(0,gross)/chargeBase) : 0,available=Math.Max(0,gross);
        var xml = new XElement("groups");
        using (var grouped = new SqlCommand(@"
SELECT map.BenefitGroupCode,SUM(d.AmountMaster) Amount
FROM dbo.FolioDetail d WITH(UPDLOCK,HOLDLOCK) " + BenefitSourceJoin + @"
WHERE d.FolioID=@id AND d.ReservationID=@rsv AND d.CurrencyMaster='VND' AND d.Status=0 AND d.RowState=1
 AND d.GroupCode NOT IN('PAY','Other')
GROUP BY map.BenefitGroupCode HAVING SUM(d.AmountMaster)>0;", connection, transaction)) {
            grouped.Parameters.AddWithValue("@id", folioId); grouped.Parameters.AddWithValue("@rsv", reservationId);
            using var reader = grouped.ExecuteReader();
            while (reader.Read()) {
                decimal eligible=Math.Min(available,decimal.Round(Convert.ToDecimal(reader[1])*factor,2,MidpointRounding.AwayFromZero));
                available-=eligible;
                xml.Add(new XElement("group", new XAttribute("code", Convert.ToString(reader[0])!), new XAttribute("amount",eligible)));
            }
        }
        using var command = new SqlCommand(smc + ".dbo.spSmcBenefitEvaluate_Web", connection, transaction) { CommandType = CommandType.StoredProcedure };
        command.Parameters.AddWithValue("@CardCode", Card(card)); command.Parameters.AddWithValue("@SourceSystem", "PMS");
        command.Parameters.AddWithValue("@SourceDatabase", connection.Database); command.Parameters.AddWithValue("@SourceDocumentID", folioId);
        command.Parameters.AddWithValue("@GrossAmount", gross); command.Parameters.AddWithValue("@Groups", xml.ToString(SaveOptions.DisableFormatting));
        command.Parameters.AddWithValue("@Consume", consume); command.Parameters.AddWithValue("@RequestID", (object?)request ?? DBNull.Value);
        command.Parameters.AddWithValue("@ExpectedNet", (object?)expectedNet ?? DBNull.Value); command.Parameters.AddWithValue("@Actor", actor);
        using var result = command.ExecuteReader();
        if (!result.Read()) throw new InvalidOperationException("SMC did not return a benefit quote.");
        var quote = new BenefitQuote { CardType = Convert.ToString(result["CardType"])!, Balance = Convert.ToDecimal(result["Balance"]),
            GrossAmount = Convert.ToDecimal(result["GrossAmount"]), DiscountAmount = Convert.ToDecimal(result["DiscountAmount"]), NetAmount = Convert.ToDecimal(result["NetAmount"]) };
        if (result.NextResult()) while (result.Read()) quote.Groups.Add(new BenefitGroup {
            GroupCode = Convert.ToString(result["GroupCode"])!, DiscountPercent = Convert.ToDecimal(result["DiscountPercent"]),
            DiscountAmount = Convert.ToDecimal(result["DiscountAmount"]), RemainingUses = result["RemainingUses"] == DBNull.Value ? null : Convert.ToInt32(result["RemainingUses"]), Applied = Convert.ToBoolean(result["Applied"])
        });
        result.Close();
        // Reject invalid mappings while reading the card as well as on Post.
        // Existing-request verification must not revalidate subsequently changed charges/config.
        if (!consume) BuildBenefitPlan(connection, transaction, quote, folioId, reservationId);
        return quote;
    }
    public void AttachBenefit(SqlConnection connection, SqlTransaction transaction, Guid request, int folio)
    {
        using var command = new SqlCommand(smc + ".dbo.spSmcBenefitAttachFolio_Web", connection, transaction) { CommandType = CommandType.StoredProcedure };
        command.Parameters.AddWithValue("@RequestID", request); command.Parameters.AddWithValue("@SmcFolioID", folio); command.ExecuteNonQuery();
    }
    // Post real negative adjustment rows, including proportional original tax/svc
    // components, so the PMS folio settles to zero with the discounted wallet debit.
    public void PostBenefitAdjustments(ProcessTransactions pt, BenefitQuote quote, int folio, int reservation,
        int shift, int user, string actor, Guid request)
    {
        foreach (var plan in BuildBenefitPlan(pt.Connection, pt.Transaction, quote, folio, reservation)) {
                var original = plan.Original;
                decimal reduction = plan.Reduction;
                var adjustment = plan.Adjustment;
                var childrenTable = new DataTable();
                using (var children = new SqlCommand("SELECT * FROM dbo.FolioDetail WHERE FolioID=@folio AND TransactionNo=@number AND RowState<>1 AND Status=0 ORDER BY ID", pt.Connection, pt.Transaction)) {
                    children.Parameters.AddWithValue("@folio", folio); children.Parameters.AddWithValue("@number", original.TransactionNo);
                    using var reader = children.ExecuteReader(); childrenTable.Load(reader);
                }
                using (var ambiguous = new SqlCommand("SELECT COUNT(*) FROM dbo.FolioDetail WHERE FolioID=@folio AND TransactionNo=@number AND RowState=1 AND Status=0", pt.Connection, pt.Transaction)) {
                    ambiguous.Parameters.AddWithValue("@folio", folio); ambiguous.Parameters.AddWithValue("@number", original.TransactionNo);
                    if (Convert.ToInt32(ambiguous.ExecuteScalar()) != 1) throw new InvalidOperationException("The charge has an ambiguous tax group. Reconcile this folio before applying card benefits.");
                }
                var line = CloneBenefitLine(original, reduction, shift, user, actor, request);
                line.TransactionCode = adjustment.Code;
                line.TransactionGroupID = adjustment.TransactionGroupID; line.GroupCode = adjustment.GroupCode;
                line.TransactionSubgroupID = adjustment.TransactionSubGroupID; line.SubgroupCode = adjustment.SubgroupCode;
                line.GroupType = adjustment.GroupType;
                line.Description = "Card benefit " + quote.CardType + " " + plan.Benefit.DiscountPercent + "%";
                line.ID = (int)pt.Insert(line); line.TransactionNo = line.ID.ToString(); pt.Update(line);
                var childrenList = ReadFolioLines(childrenTable);
                decimal childAllocated = 0;
                for (int n = 0; n < childrenList.Count; n++) {
                    var child = childrenList[n];
                    decimal part = n == childrenList.Count - 1 ? reduction - childAllocated : decimal.Round(reduction * child.AmountMaster / original.AmountMaster, 2, MidpointRounding.AwayFromZero);
                    childAllocated += part;
                    var adjustmentChild = CloneBenefitLine(child, part, shift, user, actor, request);
                    adjustmentChild.TransactionNo = line.TransactionNo; pt.Insert(adjustmentChild);
                }
        }
    }

    private sealed record BenefitPosting(FolioDetailModel Original, TransactionsModel Adjustment, BenefitGroup Benefit, decimal Reduction);

    private List<BenefitPosting> BuildBenefitPlan(SqlConnection connection, SqlTransaction? transaction, BenefitQuote quote, int folio, int reservation)
    {
        var plan = new List<BenefitPosting>();
        foreach (var benefit in quote.Groups.Where(x => x.Applied && x.DiscountAmount > 0)) {
            using var select = new SqlCommand(@"
SELECT d.*,map.AdjustmentCode BenefitAdjustmentCode
FROM dbo.FolioDetail d WITH(UPDLOCK,HOLDLOCK) " + BenefitSourceJoin + @"
WHERE d.FolioID=@folio AND d.ReservationID=@rsv AND d.Status=0 AND d.RowState=1 AND d.AmountMaster>0
 AND d.CurrencyMaster='VND' AND d.GroupCode NOT IN('PAY','Other') AND map.BenefitGroupCode=@group ORDER BY d.ID;", connection, transaction);
            select.Parameters.AddWithValue("@folio", folio); select.Parameters.AddWithValue("@rsv", reservation); select.Parameters.AddWithValue("@group", benefit.GroupCode);
            var table = new DataTable(); using (var reader = select.ExecuteReader()) table.Load(reader);
            var originals = ReadFolioLines(table);
            if (originals.Count == 0) throw new InvalidOperationException("No source charges for the selected benefit.");
            var reductions = AllocateDiscount(benefit.DiscountAmount, originals.Select(x => x.AmountMaster).ToArray());
            for (int i = 0; i < originals.Count; i++) {
                var original = originals[i];
                decimal reduction = reductions[i];
                if (reduction == 0) continue;
                string adjustment = Convert.ToString(table.Rows[i]["BenefitAdjustmentCode"])!;
                using var trans = new SqlCommand(@"SELECT t.*,g.Code ActualGroupCode FROM dbo.Transactions t
LEFT JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID WHERE t.Code=@code;", connection, transaction);
                trans.Parameters.AddWithValue("@code", adjustment);
                using var reader = trans.ExecuteReader();
                bool found = reader.Read();
                ValidateAdjustment(original.ID, original.TransactionCode, adjustment, found,
                    found && Convert.ToBoolean(reader["IsActive"]), found ? Convert.ToString(reader["GroupCode"]) : null,
                    found ? Convert.ToString(reader["ActualGroupCode"]) : null, PaymentCode);
                var target = new TransactionsModel { Code = adjustment,
                    TransactionGroupID = Convert.ToInt32(reader["TransactionGroupID"]), GroupCode = Convert.ToString(reader["GroupCode"])!,
                    TransactionSubGroupID = Convert.ToInt32(reader["TransactionSubGroupID"]), SubgroupCode = Convert.ToString(reader["SubgroupCode"])!,
                    GroupType = Convert.ToInt32(reader["GroupType"]) };
                plan.Add(new BenefitPosting(original, target, benefit, reduction));
            }
        }
        return plan;
    }

    internal static void ValidateAdjustment(int line, string source, string adjustment, bool found, bool active, string? group, string? actualGroup, string paymentCode)
    {
        string? reason = string.IsNullOrWhiteSpace(adjustment) ? "chưa cấu hình mã điều chỉnh ưu đãi"
            : !found ? $"mã điều chỉnh {adjustment} không tồn tại"
            : !active ? $"mã điều chỉnh {adjustment} đã ngừng hoạt động"
            : adjustment == paymentCode || group is "PAY" or "Other" || actualGroup is "PAY" or "Other"
                ? $"mã điều chỉnh {adjustment} thuộc nhóm thanh toán/Other"
            : string.IsNullOrWhiteSpace(group) || string.IsNullOrWhiteSpace(actualGroup) ? $"mã điều chỉnh {adjustment} thiếu nhóm giao dịch hợp lệ" : null;
        if (reason != null) throw new InvalidOperationException($"Không thể thanh toán thẻ: dòng {line}, mã phí {source}: {reason}. Kiểm tra AdjustmentCode hoặc mapping ưu đãi PMS trong SMC. Chưa trừ tiền ví.");
    }

    internal static decimal[] AllocateDiscount(decimal discount, decimal[] amounts)
    {
        decimal total = amounts.Sum();
        if (discount < 0 || discount > total || amounts.Any(x => x <= 0))
            throw new InvalidOperationException("The benefit discount exceeds its source charges.");
        var result = new decimal[amounts.Length];
        decimal remaining = discount, future = total;
        for (int i = 0; i < amounts.Length; i++) {
            future -= amounts[i];
            decimal share = i == amounts.Length - 1 ? remaining : decimal.Round(discount * amounts[i] / total, 2, MidpointRounding.AwayFromZero);
            result[i] = Math.Clamp(share, Math.Max(0, remaining - future), Math.Min(amounts[i], remaining));
            remaining -= result[i];
        }
        return result;
    }
    private static List<FolioDetailModel> ReadFolioLines(DataTable table)
    {
        var lines = new List<FolioDetailModel>();
        foreach (DataRow row in table.Rows) {
            var line = new FolioDetailModel();
            foreach (var property in typeof(FolioDetailModel).GetProperties().Where(x => x.CanWrite)) {
                if (!table.Columns.Contains(property.Name) || row[property.Name] == DBNull.Value) continue;
                property.SetValue(line, Convert.ChangeType(row[property.Name], Nullable.GetUnderlyingType(property.PropertyType) ?? property.PropertyType));
            }
            lines.Add(line);
        }
        return lines;
    }
    private static FolioDetailModel CloneBenefitLine(FolioDetailModel source, decimal reduction, int shift, int user, string actor, Guid request)
    {
        var line = System.Text.Json.JsonSerializer.Deserialize<FolioDetailModel>(System.Text.Json.JsonSerializer.Serialize(source))!;
        decimal ratio = source.AmountMaster == 0 ? 0 : reduction / source.AmountMaster;
        line.ID = 0; line.Quantity = 1; line.Price = line.Amount = line.AmountMaster = -reduction;
        line.AmountGross = line.AmountMasterGross = -reduction;
        line.AmountBeforeTax = -decimal.Round(source.AmountBeforeTax * ratio, 2, MidpointRounding.AwayFromZero);
        line.AmountMasterBeforeTax = -decimal.Round(source.AmountMasterBeforeTax * ratio, 2, MidpointRounding.AwayFromZero);
        line.Reference = "SMCB:" + request.ToString("N") + ":" + source.ID;
        line.Supplement = "Automatic card benefit"; line.ShiftID = shift; line.UserID = line.UserInsertID = line.UserUpdateID = user;
        line.UserName = actor; line.CreateDate = line.UpdateDate = DateTime.Now; line.TransactionDate = DateTime.Now;
        line.IsPostedAR = false; line.ARTransID = 0; line.IsPrintVAT = 0;
        return line;
    }

    public void ReverseBenefitPayment(ProcessTransactions pt, FolioDetailModel payment, int user, string actor, decimal requestedAmount)
    {
        if (Math.Abs(requestedAmount) != Math.Abs(payment.AmountMaster))
            throw new InvalidOperationException("Only the full original card payment can be reversed with its benefit uses.");
        if (payment.UserID != user || payment.CurrencyMaster != "VND" || payment.Status)
            throw new InvalidOperationException("Only the original cashier can reverse an active VND card payment.");
        var parts = (payment.Reference ?? "").Split(':');
        if (parts.Length != 4 || parts[0] != "SMC" || !Guid.TryParseExact(parts[1], "N", out var request))
            throw new InvalidOperationException("Legacy card payment requires reconciliation.");
        using (var guard = new SqlCommand("SELECT State FROM " + smc + ".dbo.SmcBenefitApplication WITH(UPDLOCK,HOLDLOCK) WHERE RequestID=@id", pt.Connection, pt.Transaction)) {
            guard.Parameters.AddWithValue("@id", request);
            var state = guard.ExecuteScalar();
            if (state == null || Convert.ToInt32(state) != 1) throw new InvalidOperationException("This payment has already been reversed or lacks benefit proof.");
        }
        using (var reverse = new SqlCommand(smc + ".dbo.spSmcBenefitReverse_Web", pt.Connection, pt.Transaction) { CommandType = CommandType.StoredProcedure }) {
            reverse.Parameters.AddWithValue("@RequestID", request); reverse.Parameters.AddWithValue("@SourceSystem", "PMS");
            reverse.Parameters.AddWithValue("@SourceDatabase", pt.Connection.Database); reverse.Parameters.AddWithValue("@SourceDocumentID", payment.FolioID);
            reverse.Parameters.AddWithValue("@Actor", actor); reverse.ExecuteNonQuery();
        }
        var adjustments = new DataTable();
        using (var select = new SqlCommand("SELECT * FROM dbo.FolioDetail WITH(UPDLOCK,HOLDLOCK) WHERE FolioID=@folio AND Reference LIKE @prefix AND Status=0 ORDER BY RowState,ID", pt.Connection, pt.Transaction)) {
            select.Parameters.AddWithValue("@folio", payment.FolioID); select.Parameters.AddWithValue("@prefix", "SMCB:" + request.ToString("N") + ":%");
            using var reader = select.ExecuteReader(); adjustments.Load(reader);
        }
        var transactionNumbers = new Dictionary<string, string>();
        foreach (var source in ReadFolioLines(adjustments)) {
            var line = CloneBenefitLine(source, source.AmountMaster, payment.ShiftID, user, actor, request);
            line.Reference = "SMCBREV:" + request.ToString("N") + ":" + source.ID;
            if (source.RowState == 1) {
                line.ID = (int)pt.Insert(line); line.TransactionNo = line.ID.ToString(); pt.Update(line);
                transactionNumbers[source.TransactionNo] = line.TransactionNo;
            } else {
                if (!transactionNumbers.TryGetValue(source.TransactionNo, out var number)) throw new InvalidOperationException("Missing benefit tax group.");
                line.TransactionNo = number; pt.Insert(line);
            }
        }
        var refund = CloneBenefitLine(payment, payment.AmountMaster, payment.ShiftID, user, actor, request);
        refund.Reference = "SMCBREV:" + request.ToString("N") + ":" + payment.ID;
        refund.Description = "Reverse internal card payment";
        refund.ID = (int)pt.Insert(refund); refund.TransactionNo = refund.ID.ToString(); pt.Update(refund);
    }
}
