using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using System.Data;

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
        using var command = new SqlCommand(smc + ".dbo.spSmcCardBalance_Web", connection, transaction) { CommandType = CommandType.StoredProcedure };
        command.Parameters.Add("@CardCode", SqlDbType.VarChar, 21).Value = card;
        using var reader = command.ExecuteReader();
        if (!reader.Read()) throw new InvalidOperationException("SMC did not return a card balance.");
        CheckDatabase(reader);
        return new CardBalance(reader.GetInt32(reader.GetOrdinal("AccountId")), card, reader.GetDecimal(reader.GetOrdinal("Balance")));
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
}
