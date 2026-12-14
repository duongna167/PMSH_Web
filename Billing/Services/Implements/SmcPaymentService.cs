using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using System.Data;

namespace Billing.Services.Implements;

/// <summary>Uses the existing SMC ledger on the same SQL Server, in the PMS payment transaction.</summary>
public sealed class SmcPaymentService
{
    private readonly string smc;
    private readonly string booking;
    private readonly string bookingName;
    public string PaymentCode { get; }
    public SmcPaymentService(IConfiguration configuration)
    {
        if (!configuration.GetValue<bool>("SmcPayment:Enabled")) throw new InvalidOperationException("Card payments are currently disabled.");
        static string Quote(string? name) => !string.IsNullOrWhiteSpace(name) ? "[" + name.Replace("]", "]]") + "]" : throw new InvalidOperationException("The card account databases have not been configured.");
        smc = Quote(configuration["SmcPayment:SsmcDatabase"]);
        bookingName = configuration["SmcPayment:BookingDatabase"] ?? "";
        booking = Quote(bookingName);
        PaymentCode = configuration["SmcPayment:PaymentCode"] ?? "9402";
    }
    private static SqlCommand Command(SqlConnection connection, SqlTransaction? transaction, string sql, params (string, object)[] values)
    {
        var command = new SqlCommand(sql, connection, transaction) { CommandTimeout = 30 };
        foreach (var (name, value) in values) command.Parameters.AddWithValue(name, value);
        return command;
    }
    public static string Card(string? card)
    {
        card = card?.Trim() ?? "";
        if (card.Length == 0 || card.Length > 21 || card.Any(c => !char.IsAsciiDigit(c)))
            throw new InvalidOperationException("The card number must contain 1 to 21 digits.");
        return card;
    }
    public sealed record CardBalance(int AccountId, string CardNo, decimal Balance);
    public CardBalance Lookup(SqlConnection connection, SqlTransaction? transaction, string card)
    {
        card = Card(card);
        var locks = transaction == null ? "" : " WITH (UPDLOCK,HOLDLOCK)";
        using var command = Command(connection, transaction, $"""
            IF NOT EXISTS(SELECT 1 FROM {smc}.dbo.IdentityKey{locks} WHERE ID=@card AND Status=1)
                THROW 50001,N'The card does not exist or is inactive.',1;
            DECLARE @account int,@total decimal(18,2);
            SELECT @account=ID,@total=TotalAmount FROM {booking}.dbo.Account{locks}
            WHERE IdentityKeyCode=@card AND Status=1;
            IF @account IS NULL THROW 50001,N'The card has no active account.',1;
            IF (SELECT COUNT(*) FROM {booking}.dbo.Account WHERE IdentityKeyCode=@card AND Status=1)<>1
                THROW 50001,N'The card has multiple active accounts. Please contact an administrator.',1;
            SELECT @account AS AccountId, ISNULL(@total,0) - ISNULL(SUM(CASE
              WHEN fd.PostType=1 AND f.Status=1 AND fd.Status NOT IN (3,4)
                AND (f.AccountCode>0 OR ztac.FolioID IS NOT NULL) THEN fd.TotalMoney
              WHEN fd.PostType=2 AND fd.Status<>4 AND ISNULL(fd.TransactionCode,N'')<>N'8001' THEN -fd.TotalMoney
              WHEN fd.PostType=2 AND fd.Status<>4 AND fd.TransactionCode=N'8001' THEN fd.TotalMoney ELSE 0 END),0) AS Balance
            FROM {smc}.dbo.FolioDetail fd{locks}
            LEFT JOIN {smc}.dbo.Folio f ON f.ID=fd.FolioID
            LEFT JOIN (SELECT DISTINCT FolioID FROM {smc}.dbo.FolioPaymentType WHERE PaymentTypeCode=N'ZTAC') ztac ON ztac.FolioID=f.ID
            WHERE fd.AccountCode=@account;
            """, ("@card", card));
        using var reader = command.ExecuteReader();
        reader.Read();
        return new CardBalance(reader.GetInt32(0), card, reader.GetDecimal(1));
    }
    public static void LockRequest(SqlConnection connection, SqlTransaction transaction, Guid request)
    {
        using var command = Command(connection, transaction, "DECLARE @r int; EXEC @r=sys.sp_getapplock @Resource=@key,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=15000; IF @r<0 THROW 50001,N'This payment is being processed. Please try again.',1;", ("@key", "PMS_SMC:" + request.ToString("N")));
        command.ExecuteNonQuery();
    }
    public void EnsureLedgerConfiguration(SqlConnection connection, SqlTransaction transaction)
    {
        using var command = Command(connection, transaction, $"""
            IF EXISTS (
                SELECT 1 FROM {smc}.sys.triggers t
                JOIN {smc}.sys.sql_expression_dependencies d ON d.referencing_id=t.object_id
                WHERE t.name=N'tg_FolioDetail_UpdateAccCode' AND t.is_disabled=0
                  AND d.referenced_entity_name=N'Account'
                  AND ISNULL(d.referenced_database_name,N'')<>@booking
            ) OR EXISTS (
                SELECT 1 FROM {smc}.sys.triggers t
                LEFT JOIN {smc}.sys.sql_modules m ON m.object_id=t.object_id
                WHERE t.name=N'tg_FolioDetail_UpdateAccCode' AND t.is_disabled=0 AND m.definition IS NULL
            ) THROW 50001,N'The card account trigger configuration is invalid or cannot be verified. No payment has been made. Please contact an administrator.',1;
            IF NOT EXISTS(SELECT 1 FROM {smc}.dbo.PaymentType WHERE Code=N'ZTAC' AND Status=1)
                THROW 50001,N'The card account payment type ZTAC has not been configured.',1;
            """, ("@booking", bookingName));
        command.ExecuteNonQuery();
    }
    public int Debit(SqlConnection connection, SqlTransaction transaction, CardBalance card, decimal amount, int pmsFolio, int reservation, string actor, Guid request)
    {
        if (amount <= 0 || decimal.Round(amount, 2) != amount) throw new InvalidOperationException("The payment amount must be greater than zero with at most two decimal places.");
        if (amount > card.Balance) throw new InvalidOperationException("Insufficient card balance. Payment cannot be completed.");
        EnsureLedgerConfiguration(connection, transaction);
        using var command = Command(connection, transaction, $"""
            DECLARE @code nvarchar(50),@group nvarchar(50),@sub nvarchar(50),@gid int,@sid int;
            SELECT @code=CONVERT(nvarchar(50),KeyValue) FROM {smc}.dbo.ConfigSystem WHERE KeyName='PMS_SERVICE';
            SELECT @group=GroupCode,@sub=SubGroupCode,@gid=TransactionGroupID,@sid=TransactionSubGroupID
              FROM {smc}.dbo.Transactions WHERE TransCode=@code AND Status=1;
            IF @gid IS NULL THROW 50001,N'The PMS_SERVICE card payment service is not configured correctly.',1;
            DECLARE @computer int,@session int,@number varchar(10),@folio int,@now datetime=GETDATE();
            SELECT @computer=ID FROM {smc}.dbo.Computer WITH(UPDLOCK,HOLDLOCK) WHERE Name='PMS_WEB';
            IF @computer IS NULL BEGIN
                INSERT {smc}.dbo.Computer(Name,Description,Status,CreatedBy,UpdatedBy)
                VALUES('PMS_WEB',N'Internal card payments from PMS Web',1,@actor,@actor);
                SET @computer=SCOPE_IDENTITY();
            END;
            SELECT @session=ID FROM {smc}.dbo.Session WITH(UPDLOCK,HOLDLOCK) WHERE ComputerID=@computer AND UserID IS NULL AND Status=0;
            IF @session IS NULL BEGIN
                INSERT {smc}.dbo.Session(ComputerID,UserID,StartTime,EndTime,Status) VALUES(@computer,NULL,@now,@now,0);
                SET @session=SCOPE_IDENTITY();
            END;
            EXEC {smc}.dbo.spGetNextFolioNo_Web @FolioNo=@number OUTPUT,@ReturnResult=0;
            INSERT {smc}.dbo.Folio(TransactionDate,FolioCode,FolioCodeOrigin,SessionID,TotalMoney,AmountBeforTax,AmountAfterTax,AccountCode,BookingID,NonRevenue,Status,Note,CreatedBy,CreatedDate,UpdatedBy,UpdatedDate)
            VALUES(@now,@number,'',@session,@amount,@amount,@amount,@account,0,0,1,@note,@actor,@now,@actor,@now);
            SET @folio=SCOPE_IDENTITY();
            INSERT {smc}.dbo.FolioPaymentType(FolioID,PaymentTypeCode,Amount,References_,CreatedBy,CreatedDate,UpdatedBy,UpdatedDate)
            VALUES(@folio,N'ZTAC',@amount,@note,@actor,@now,@actor,@now);
            INSERT {smc}.dbo.FolioDetail(FolioID,PackageCode,TransactionCode,IdentityKeyCode,IssuedDate,ExpirationDate,FromTime,ToTime,AccountCode,TotalMoney,AmountBeforTax,AmountAfterTax,Status,PostType,RowState,IsSplit,OriginFolioDetailID,Description,TransactionGroupID,GroupCode,TransactionSubGroupID,SubGroupCode,GroupType,Rsv_ID,CreatedBy,CreatedDate,UpdatedBy,UpdatedDate,Quantity)
            VALUES(@folio,'',@code,@card,@now,@now,@now,@now,@account,@amount,@amount,@amount,1,1,0,0,0,@note,@gid,@group,@sid,@sub,1,@reservation,@actor,@now,@actor,@now,1);
            IF EXISTS(SELECT 1 FROM {smc}.dbo.FolioDetail WHERE FolioID=@folio AND AccountCode<>@account)
                OR EXISTS(SELECT 1 FROM {smc}.dbo.Folio WHERE ID=@folio AND AccountCode<>@account)
                THROW 50001,N'The card account trigger linked the wrong account. The payment has been rolled back.',1;
            SELECT @folio;
            """, ("@card", card.CardNo), ("@account", card.AccountId), ("@amount", amount), ("@reservation", reservation),
            ("@actor", actor.Length > 20 ? actor[..20] : actor), ("@note", $"PMS Folio:{pmsFolio}; Request:{request:N}"));
        return Convert.ToInt32(command.ExecuteScalar());
    }
}
