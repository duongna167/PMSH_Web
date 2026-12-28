using System.Data;
using BaseBusiness.util;
using Microsoft.Data.SqlClient;

namespace Billing.Services.Implements;

/// <summary>Posting may append charges, but must never rewrite existing receipts.</summary>
internal sealed class PostingPaymentSnapshot
{
    private readonly int folio;
    private readonly DataTable receipts;

    private PostingPaymentSnapshot(int folio, DataTable receipts)
    {
        this.folio = folio;
        this.receipts = receipts;
    }

    public static PostingPaymentSnapshot Capture(ProcessTransactions pt, int folio)
    {
        using var command = new SqlCommand(@"
SELECT d.* FROM dbo.FolioDetail d WITH(UPDLOCK,HOLDLOCK)
WHERE d.FolioID=@folio AND (
 d.GroupCode='PAY' OR d.Reference LIKE 'SMC:%' OR d.Reference LIKE 'SMCBREV:%'
 OR EXISTS(SELECT 1 FROM dbo.Transactions t
           JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID
           WHERE t.Code=d.TransactionCode AND g.Code='PAY'));", pt.Connection, pt.Transaction);
        command.Parameters.AddWithValue("@folio", folio);
        var table = new DataTable();
        using (var reader = command.ExecuteReader()) table.Load(reader);
        return new PostingPaymentSnapshot(folio, table);
    }

    public void AssertUnchanged(ProcessTransactions pt)
    {
        if (receipts.Rows.Count == 0) return;
        using var command = new SqlCommand("SELECT * FROM dbo.FolioDetail WHERE FolioID=@folio", pt.Connection, pt.Transaction);
        command.Parameters.AddWithValue("@folio", folio);
        var current = new DataTable();
        using (var reader = command.ExecuteReader()) current.Load(reader);
        AssertUnchanged(receipts, current, folio);
    }

    internal static void AssertUnchanged(DataTable before, DataTable after, int folio)
    {
        var byId = after.Rows.Cast<DataRow>().ToDictionary(row => Convert.ToInt32(row["ID"]));
        foreach (DataRow receipt in before.Rows)
        {
            int id = Convert.ToInt32(receipt["ID"]);
            if (!byId.TryGetValue(id, out var row) || before.Columns.Cast<DataColumn>().Any(column =>
                !EqualValue(receipt[column], row[column.ColumnName])))
                throw new InvalidOperationException($"Posting đã bị hủy vì làm thay đổi dòng thanh toán {id} của folio {folio}. Kiểm tra trigger FolioDetail; khoản thanh toán cũ được giữ nguyên.");
        }
    }

    private static bool EqualValue(object before, object after) => before is byte[] a && after is byte[] b
        ? a.AsSpan().SequenceEqual(b) : Equals(before, after);
}
