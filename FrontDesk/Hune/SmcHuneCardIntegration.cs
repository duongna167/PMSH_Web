using System.Data;
using System.Globalization;
using FrontDesk.Controllers;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

namespace FrontDesk.Hune;

internal static class SmcHuneCardIntegration
{
    internal static string Database(IConfiguration configuration)
    {
        var name = configuration["SmcPayment:SsmcDatabase"] ?? "";
        if (string.IsNullOrWhiteSpace(name)) throw new InvalidOperationException("Configure the SMC database before issuing a shared card.");
        return "[" + name.Replace("]", "]]") + "]";
    }

    internal static string CardCode(SqlConnection db, SqlTransaction? tx, string smc, string serial)
    {
        using var cmd = new SqlCommand("SELECT " + smc + ".dbo.fnSmcCardCodeFromSerial(@serial)", db, tx);
        cmd.Parameters.Add("@serial", SqlDbType.VarChar, 32).Value = serial;
        return Convert.ToString(cmd.ExecuteScalar()) is { Length: 8 } card ? card : throw new InvalidOperationException("Cannot map the Hune serial to an SMC card.");
    }

    internal static void Prepare(SqlConnection db, SqlTransaction tx, string smc, FrontDeskController.HuneBatchJob job, string serial, int owner)
    {
        RequireStay(db, tx, job);
        string card = CardCode(db, tx, smc, serial);
        using var cmd = new SqlCommand($"""
            EXEC {smc}.dbo.spSmcAssertCardWriteSafe @card,'ROOM';
            IF EXISTS(SELECT 1 FROM {smc}.dbo.vwSmcPmsCardPeriod WHERE CardCode=@card AND ReservationID<>@reservation AND OutAt>SYSDATETIME())
             THROW 51000,N'Thẻ đang có quyền phòng khác. Không được ghi đè.',1;
            IF @old<>'' AND @old<>@card BEGIN
             IF ISNULL((SELECT TOP(1) {smc}.dbo.fnSmcCardCodeFromSerial(Serial) FROM dbo.HuneReservationKeyIssue WHERE ReservationID=@reservation ORDER BY ID DESC),'')<>@old
              THROW 51000,N'Thẻ cũ đã thay đổi. Cần tải lại danh sách trước khi cấp lại.',1;
             EXEC {smc}.dbo.spSmcAssertCardWriteSafe @old,'ROOM';
             EXEC {smc}.dbo.spSmcPrepareCardReplacement @operation,@old,@card,@actor;
            END;
            IF EXISTS(SELECT 1 FROM {smc}.dbo.SmcCardReplacement WHERE State='Prepared'
             AND (OldCardCode=@card OR NewCardCode=@card) AND OperationID<>@operation)
             THROW 51000,N'Thẻ đang có thao tác cấp lại chưa hoàn tất.',1;
            """, db, tx);
        cmd.Parameters.AddWithValue("@card", card);
        cmd.Parameters.AddWithValue("@old", job.ReplaceCardCode);
        cmd.Parameters.AddWithValue("@reservation", job.ReservationId);
        cmd.Parameters.AddWithValue("@operation", job.OperationId);
        cmd.Parameters.AddWithValue("@actor", owner.ToString(System.Globalization.CultureInfo.InvariantCulture));
        cmd.ExecuteNonQuery();
    }

    internal static void Record(SqlConnection db, SqlTransaction tx, string smc, FrontDeskController.HuneBatchJob job, string serial, DateTime physicalExpiry)
    {
        RequireStay(db, tx, job);
        string card = CardCode(db, tx, smc, serial);
        using var cmd = new SqlCommand($"""
            IF @old<>'' AND @old<>@card EXEC {smc}.dbo.spSmcCompleteCardReplacement @operation;
            DECLARE @issue bigint=(SELECT ID FROM dbo.HuneReservationKeyIssue WHERE OperationID=@operation);
            IF @issue IS NULL THROW 51000,N'Chưa ghi nhận khóa phòng đã xác minh.',1;
            EXEC {smc}.dbo.spSmcBindPmsKey @issue,@card,@physicalExpiry;
            EXEC {smc}.dbo.spSmcArchiveExpiredCardServices @card,@operation;
            """, db, tx);
        cmd.Parameters.AddWithValue("@operation", job.OperationId);
        cmd.Parameters.AddWithValue("@card", card);
        cmd.Parameters.AddWithValue("@old", job.ReplaceCardCode);
        cmd.Parameters.AddWithValue("@physicalExpiry", physicalExpiry);
        cmd.ExecuteNonQuery();
    }

    private static void RequireStay(SqlConnection db, SqlTransaction tx, FrontDeskController.HuneBatchJob job)
    {
        using var cmd = new SqlCommand("SELECT ArrivalDate,DepartureDate,ETA,ETD FROM dbo.Reservation WITH(UPDLOCK,HOLDLOCK) WHERE ID=@id AND RoomNo=@room AND Status IN(0,1,5,6)", db, tx);
        cmd.Parameters.AddWithValue("@id", job.ReservationId);
        cmd.Parameters.AddWithValue("@room", job.Room);
        using var row = cmd.ExecuteReader();
        static DateTime At(object day, object clock) => TimeSpan.TryParse(Convert.ToString(clock), CultureInfo.InvariantCulture, out var time)
            && time >= TimeSpan.Zero && time < TimeSpan.FromDays(1) ? Convert.ToDateTime(day).Date.Add(time) : Convert.ToDateTime(day);
        if (!row.Read() || At(row[0],row[2]) != DateTime.Parse(job.InAt,CultureInfo.InvariantCulture)
            || At(row[1],row[3]) != DateTime.Parse(job.OutAt,CultureInfo.InvariantCulture))
            throw new InvalidOperationException("Reservation dates or room changed. Inspect any written key and prepare again; no automatic rewrite.");
    }
}
