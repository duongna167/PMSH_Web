using System.Data;
using System.Globalization;
using Microsoft.Data.SqlClient;

namespace NightAudit.Services.Implements;

/// <summary>One automatic charge per source reservation, business day and charge source.
/// The application lock and ledger writes must share the caller's SQL transaction.</summary>
public static class NightAuditPostingGuard
{
    // Keep markers short for legacy databases (CheckNo may only allow five characters).
    // PackageID supplies the package source identity separately.
    public static string RoomKey => "NAR";
    public static string PackageKey => "NAP";

    public static bool AlreadyPosted(SqlConnection connection, SqlTransaction transaction,
        int originReservationId, DateTime businessDate, string key, string headerCode,
        string description, int packageId, IEnumerable<string> componentCodes)
    {
        using var command = new SqlCommand("""
            DECLARE @result int;
            EXEC @result = sys.sp_getapplock @Resource=@resource, @LockMode='Exclusive',
                @LockOwner='Transaction', @LockTimeout=30000;
            IF @result < 0 THROW 51000, 'Cannot acquire the automatic posting lock. Retry later.', 1;
            SELECT ID, InvoiceNo, TransactionCode, Description, PackageID, CheckNo, Amount, AmountMaster
            FROM dbo.FolioDetail
            WHERE OriginReservationID=@reservation AND TransactionDate>=@day AND TransactionDate<@next
                AND RowState=1 AND PostType=3 AND (UserName='$$' OR CheckNo IN ('NAR','NAP'));
            """, connection, transaction);
        command.Parameters.AddWithValue("@resource", $"PMS:NightPosting:{originReservationId}:{businessDate.ToString("yyyyMMdd", CultureInfo.InvariantCulture)}");
        command.Parameters.AddWithValue("@reservation", originReservationId);
        command.Parameters.Add("@day", SqlDbType.DateTime).Value = businessDate.Date;
        command.Parameters.Add("@next", SqlDbType.DateTime).Value = businessDate.Date.AddDays(1);
        using var adapter = new SqlDataAdapter(command);
        var headers = new DataTable();
        adapter.Fill(headers);

        // CheckNo is an internal source marker on automatic posting headers only.
        // Do not filter on destination folio, room, price or Status: routing, room moves,
        // corrections and price edits must not silently cause another nightly charge.
        if (headers.AsEnumerable().Any(row => row.Field<string>("CheckNo") == key
            && row.Field<int>("PackageID") == packageId)) return true;

        var legacy = headers.AsEnumerable().Where(row =>
            string.IsNullOrEmpty(row.Field<string>("CheckNo"))).ToList();
        var candidates = legacy.Where(row => key == RoomKey
            ? row.Field<int>("PackageID") == 0 && (row.Field<string>("Description") ?? "").StartsWith("Tiền phòng/Room Charge")
            : row.Field<int>("PackageID") == packageId
                || (row.Field<int>("PackageID") == 0 && row.Field<string>("TransactionCode") == headerCode
                    && row.Field<string>("Description") == description)).ToList();
        foreach (var header in candidates)
        {
            if (!IsComplete(connection, transaction, header))
                throw new InvalidOperationException($"Incomplete legacy automatic invoice {header["ID"]} for reservation {originReservationId}. Review it before retrying; no duplicate was posted.");
        }
        if (candidates.Count > 0) return true;

        // Old versions grouped several different packages under one header with PackageID=0.
        // A shared component code alone cannot identify which package it belongs to.
        // Stop rather than either skip an unpaid package or duplicate a paid one.
        if (key != RoomKey)
        {
            var codes = componentCodes.Where(code => !string.IsNullOrEmpty(code)).ToHashSet(StringComparer.OrdinalIgnoreCase);
            foreach (var header in headers.AsEnumerable().Where(row => row.Field<int>("PackageID") == 0
                && string.IsNullOrEmpty(row.Field<string>("CheckNo"))
                && !(row.Field<string>("Description") ?? "").StartsWith("Tiền phòng/Room Charge")))
            {
                using var details = new SqlCommand("SELECT TransactionCode FROM dbo.FolioDetail WHERE InvoiceNo=@invoice AND RowState=2 AND PostType=3 AND OriginReservationID=@reservation AND TransactionDate>=@day AND TransactionDate<@next", connection, transaction);
                details.Parameters.AddWithValue("@invoice", header["InvoiceNo"]);
                details.Parameters.AddWithValue("@reservation", originReservationId);
                details.Parameters.Add("@day", SqlDbType.DateTime).Value = businessDate.Date;
                details.Parameters.Add("@next", SqlDbType.DateTime).Value = businessDate.Date.AddDays(1);
                using var reader = details.ExecuteReader();
                while (reader.Read())
                    if (codes.Contains(reader.GetString(0)))
                        throw new InvalidOperationException($"Legacy invoice {header["ID"]} may already contain package {packageId} for reservation {originReservationId}. Review its package allocation before retrying; no duplicate was posted.");
            }
        }
        return false;
    }

    private static bool IsComplete(SqlConnection connection, SqlTransaction transaction, DataRow header)
    {
        using var command = new SqlCommand("""
            SELECT CASE WHEN COUNT(*)>0 AND ABS(SUM(Amount)-@amount)<0.01
                AND ABS(SUM(AmountMaster)-@master)<0.01
                AND NOT EXISTS (
                    SELECT 1 FROM dbo.FolioDetail sub
                    OUTER APPLY (SELECT COUNT(*) n, SUM(d.Amount) amount, SUM(d.AmountMaster) master
                        FROM dbo.FolioDetail d WHERE d.InvoiceNo=sub.InvoiceNo
                        AND d.TransactionNo=sub.TransactionNo AND d.RowState=3) detail
                    WHERE sub.InvoiceNo=@invoice AND sub.RowState=2 AND sub.IsSplit=1
                        AND (detail.n=0 OR ABS(sub.Amount-detail.amount)>=0.01 OR ABS(sub.AmountMaster-detail.master)>=0.01)
                ) THEN 1 ELSE 0 END
            FROM dbo.FolioDetail WHERE InvoiceNo=@invoice AND RowState=2;
            """, connection, transaction);
        command.Parameters.AddWithValue("@invoice", header["InvoiceNo"]);
        command.Parameters.AddWithValue("@amount", header["Amount"]);
        command.Parameters.AddWithValue("@master", header["AmountMaster"]);
        return Convert.ToInt32(command.ExecuteScalar()) == 1;
    }
}
