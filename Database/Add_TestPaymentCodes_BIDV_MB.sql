-- Add test FO payment methods using the existing Bank Transfer definition.
-- No payment, balance or revenue transactions are posted.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF (SELECT COUNT(*) FROM dbo.Transactions WHERE Code=N'9118' AND GroupCode=N'PAY' AND FOPayments=1)<>1
BEGIN
    ROLLBACK TRANSACTION;
    RAISERROR('Expected exactly one Bank Transfer payment template (9118).',16,1);
    RETURN;
END;
DECLARE @codes TABLE(Code nvarchar(20));
INSERT INTO @codes VALUES(N'BIDV'),(N'MB');
INSERT INTO dbo.Transactions
 (Code,OldCode,AdjustmentCode,Description,TransactionGroupID,GroupCode,
  TransactionSubGroupID,SubgroupCode,GroupType,GenerateID,DefaultPrice,CurrencyID,
  TransactionType,ManualPosting,Paidout,FOPayments,ARPayments,DepositPayments,
  PaymentType,IsActive,TaxInclude,RevenueGroup,CreateDate,UpdateDate,
  UserInsertID,UserUpdateID,VatTypeID,ARNo,CreatedBy,UpdatedBy)
SELECT p.Code,N'',t.AdjustmentCode,p.Code+N' - Bank Transfer (TEST)',
 t.TransactionGroupID,t.GroupCode,t.TransactionSubGroupID,t.SubgroupCode,
 t.GroupType,t.GenerateID,0,t.CurrencyID,t.TransactionType,t.ManualPosting,
 t.Paidout,1,t.ARPayments,t.DepositPayments,t.PaymentType,1,t.TaxInclude,
 t.RevenueGroup,GETDATE(),GETDATE(),0,0,t.VatTypeID,t.ARNo,N'CODEX_TEST',N'CODEX_TEST'
FROM @codes p CROSS JOIN dbo.Transactions t
WHERE t.Code=N'9118' AND t.GroupCode=N'PAY'
  AND NOT EXISTS(SELECT 1 FROM dbo.Transactions existing WITH(UPDLOCK,HOLDLOCK) WHERE existing.Code=p.Code);
IF (SELECT COUNT(*) FROM dbo.Transactions t JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID
    WHERE t.Code IN (N'BIDV',N'MB') AND g.Code=N'PAY' AND t.IsActive=1 AND t.FOPayments=1)<>2
BEGIN
    ROLLBACK TRANSACTION;
    RAISERROR('BIDV/MB payment definitions are not valid or already conflict.',16,1);
    RETURN;
END;
COMMIT TRANSACTION;
SELECT ID,Code,Description,CurrencyID,PaymentType,IsActive,FOPayments
FROM dbo.Transactions WHERE Code IN (N'BIDV',N'MB');
