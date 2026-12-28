using System.Data;
using System.Reflection;
using BaseBusiness.bc;
using BaseBusiness.Model;
using BaseBusiness.util;
using Billing.Services.Implements;
using Microsoft.Data.SqlClient;

static void Check(bool value, string description)
{
    if (!value) throw new Exception(description);
    Console.WriteLine("PASS: " + description);
}
static object? Invoke(MethodInfo method, params object[] args)
{
    try { return method.Invoke(null, args); }
    catch (TargetInvocationException ex) { throw ex.InnerException!; }
}
static void Reject(Action action, params string[] text)
{
    try { action(); }
    catch (InvalidOperationException ex) when (text.All(ex.Message.Contains)) { return; }
    throw new Exception("Expected rejection: " + string.Join(", ", text));
}
var service = typeof(SmcPaymentService);
var validate = service.GetMethod("ValidateAdjustment", BindingFlags.NonPublic | BindingFlags.Static)!;
void Validate(string code, bool found, bool active, string group, string actualGroup) =>
    Invoke(validate, 198, "3225", code, found, active, group, actualGroup, "9099");
Reject(() => Validate("", false, false, "", ""), "198", "3225", "chưa cấu hình", "Chưa trừ tiền ví");
Reject(() => Validate("3224", false, false, "", ""), "3224", "không tồn tại");
Reject(() => Validate("3224", true, false, "F&B", "F&B"), "ngừng hoạt động");
Reject(() => Validate("9099", true, true, "F&B", "F&B"), "thanh toán/Other");
Reject(() => Validate("3224", true, true, "F&B", "PAY"), "thanh toán/Other");
Reject(() => Validate("3224", true, true, "PAY", "F&B"), "thanh toán/Other");
Reject(() => Validate("3224", true, true, "F&B", ""), "thiếu nhóm");
Validate("3211", true, true, "F&B", "F&B");
Check(true, "missing/inactive/payment adjustments identify the source line and never pass validation");

var allocate = service.GetMethod("AllocateDiscount", BindingFlags.NonPublic | BindingFlags.Static)!;
void Allocation(decimal discount, decimal[] amounts)
{
    var parts = (decimal[])Invoke(allocate, discount, amounts)!;
    Check(parts.Sum() == discount && parts.Zip(amounts).All(p => p.First >= 0 && p.First <= p.Second),
        $"discount {discount} reconciles exactly across {amounts.Length} charges without negative allocations");
}
Allocation(340199.5m, new[] { 113399m, 567000m });
Allocation(0.02m, new[] { 0.01m, 0.01m, 0.01m });
Allocation(0.01m, Enumerable.Repeat(0.01m, 100).ToArray());
Allocation(0, new[] { 113399m });
Allocation(680399, new[] { 113399m, 567000m });
Reject(() => Invoke(allocate, 680400m, new[] { 113399m, 567000m }), "exceeds");

var snapshot = service.Assembly.GetType("Billing.Services.Implements.PostingPaymentSnapshot")!;
var assert = snapshot.GetMethod("AssertUnchanged", BindingFlags.NonPublic | BindingFlags.Static)!;
var before = new DataTable();
before.Columns.Add("ID", typeof(int)); before.Columns.Add("Amount", typeof(decimal));
before.Columns.Add("RowState", typeof(int)); before.Columns.Add("Reference", typeof(string));
before.Rows.Add(194, -113399m, 1, "SMC:original-payment:22739004:100");
var after = before.Copy(); after.Rows.Add(198, 567000m, 1, "new charge");
Invoke(assert, before, after, 66);
Check(true, "posting 567000 preserves the existing 113399 receipt");
foreach (var field in new[] { "Amount", "RowState", "Reference" })
{
    var changed = after.Copy();
    changed.Rows[0][field] = field switch { "Amount" => 0m, "RowState" => 2, _ => "overwritten" };
    Reject(() => Invoke(assert, before, changed, 66), "194", "66");
}
var deleted = after.Copy(); deleted.Rows.RemoveAt(0);
Reject(() => Invoke(assert, before, deleted, 66), "194", "66");
Check(true, "deleting, hiding, or overwriting an old receipt aborts posting");

string insert = DBUtils.SQLInsert(new SmcIdentityProbeModel());
Check(insert.Contains("SCOPE_IDENTITY()") && !insert.Contains("@@IDENTITY"), "insert returns the identity from its own scope");

if (args.Contains("--mapping-payment")) MappingPaymentChecks.Run();

// Integration check on the explicitly requested folio. Every temporary charge,
// folio balance and audit change stays in the transaction and is rolled back.
if (args.Contains("--receipt-preservation"))
{
    string ledgerConnection = Environment.GetEnvironmentVariable("SMC_PAYMENT_TEST_CONNECTION")
        ?? throw new Exception("Set SMC_PAYMENT_TEST_CONNECTION for the authorized folio check.");
    using var ledger = new SqlConnection(ledgerConnection);
    ledger.Open();
    using var find = new SqlCommand(@"SELECT TOP(1) * FROM dbo.FolioDetail
WHERE FolioID=66 AND TransactionCode='9099' AND RowState=1 AND Status=0
 AND Reference LIKE 'SMC:%:22739004:%' ORDER BY ID DESC;", ledger);
    var receiptTable = new DataTable();
    using (var reader = find.ExecuteReader()) receiptTable.Load(reader);
    Check(receiptTable.Rows.Count == 1, "the authorized folio has a committed receipt for the requested card");
    var read = service.GetMethod("ReadFolioLines", BindingFlags.NonPublic | BindingFlags.Static)!;
    var receipt = ((List<FolioDetailModel>)Invoke(read, receiptTable)!)[0];
    var pt = new ProcessTransactions(ledgerConnection);
    try
    {
        pt.OpenConnection(); pt.BeginTransaction();
        var capture = snapshot.GetMethod("Capture", BindingFlags.Public | BindingFlags.Static)!;
        var captured = capture.Invoke(null, new object[] { pt, 66 })!;
        var charge = System.Text.Json.JsonSerializer.Deserialize<FolioDetailModel>(System.Text.Json.JsonSerializer.Serialize(receipt))!;
        charge.ID = 0; charge.TransactionCode = "3213"; charge.GroupCode = "F&B"; charge.PostType = 2;
        using (var catalogue = new SqlCommand("SELECT TransactionGroupID,TransactionSubGroupID,GroupCode,SubgroupCode,GroupType FROM dbo.Transactions WHERE Code='3213'", pt.Connection, pt.Transaction))
        using (var source = catalogue.ExecuteReader())
        {
            Check(source.Read(), "the temporary charge uses the existing transaction catalogue");
            charge.TransactionGroupID = Convert.ToInt32(source["TransactionGroupID"]);
            charge.TransactionSubgroupID = Convert.ToInt32(source["TransactionSubGroupID"]);
            charge.GroupCode = Convert.ToString(source["GroupCode"])!;
            charge.SubgroupCode = Convert.ToString(source["SubgroupCode"])!;
            charge.GroupType = Convert.ToInt32(source["GroupType"]);
        }
        charge.Description = "Receipt preservation integration check (rolled back)";
        charge.Reference = "TEST-ROLLBACK-ONLY"; charge.InvoiceNo = charge.TransactionNo = "0";
        charge.Amount = charge.AmountMaster = charge.Price = charge.AmountBeforeTax = charge.AmountMasterBeforeTax =
            charge.AmountGross = charge.AmountMasterGross = 567000;
        charge.ID = (int)pt.Insert(charge);
        charge.InvoiceNo = charge.TransactionNo = charge.ID.ToString(); pt.Update(charge);
        using var recalculate = new SqlCommand("UPDATE dbo.Folio SET BalanceVND=dbo.getBalanceOfFolio(ID,'VND') WHERE ID=66; SELECT BalanceVND FROM dbo.Folio WHERE ID=66;", pt.Connection, pt.Transaction);
        Check(Convert.ToDecimal(recalculate.ExecuteScalar()) == 567000, "a subsequent 567000 charge changes only the amount still due");
        snapshot.GetMethod("AssertUnchanged", BindingFlags.Public | BindingFlags.Instance)!.Invoke(captured, new object[] { pt });
        Check(true, "the real posting receipt guard preserves the committed PMS receipt after a real SQL insert");
        pt.RollBack();
    }
    finally { pt.CloseConnection(); }
    using var verify = new SqlCommand("SELECT dbo.getBalanceOfFolio(66,'VND');", ledger);
    Check(Convert.ToDecimal(verify.ExecuteScalar()) == 0, "rolling back the check leaves the settled folio unchanged");
}

// Optional SQL Server regression. All probe tables/triggers are rolled back.
// Supply a TEST connection via SMC_PAYMENT_TEST_CONNECTION; no production data is used.
if (!args.Contains("--database")) return;
string connectionString = Environment.GetEnvironmentVariable("SMC_PAYMENT_TEST_CONNECTION")
    ?? throw new Exception("Set SMC_PAYMENT_TEST_CONNECTION to a disposable test database.");
using var connection = new SqlConnection(connectionString);
connection.Open();
using var transaction = connection.BeginTransaction();
string suffix = Guid.NewGuid().ToString("N");
string probe = "dbo.[CodexIdentityProbe_" + suffix + "]", audit = "dbo.[CodexIdentityAudit_" + suffix + "]";
void Execute(string sql) { using var command = new SqlCommand(sql, connection, transaction); command.ExecuteNonQuery(); }
try
{
    Execute($"CREATE TABLE {probe}(ID int IDENTITY PRIMARY KEY, Value int NOT NULL); CREATE TABLE {audit}(ID int IDENTITY(10000,1) PRIMARY KEY, Value int NOT NULL);");
    Execute($"CREATE TRIGGER dbo.[CodexIdentityTrigger_{suffix}] ON {probe} AFTER INSERT AS BEGIN SET NOCOUNT ON; INSERT {audit}(Value) SELECT Value FROM inserted; END;");
    using var command = new SqlCommand(insert.Replace("INSERT INTO SmcIdentityProbe", "INSERT INTO " + probe), connection, transaction);
    command.Parameters.AddWithValue("@Value", 1);
    int returned = Convert.ToInt32(command.ExecuteScalar());
    Check(returned == 1, "a trigger inserting audit ID 10000 cannot replace the new folio row ID 1");
}
finally { transaction.Rollback(); }

public sealed class SmcIdentityProbeModel : BaseModel
{
    public int ID { get; set; }
    public int Value { get; set; }
}
