/*
  Chay trong DB PMS cua website (du lieu da doi chieu: oneSPMS_new).
  Sua @SmcDb neu ten DB deploy khac.
  Chi bo sung mapping uu dai 3225 -> 3225 trong SMC.
  3225 da la ma 'Dieu chinh giam le tiec Banquet- Uong', active, nhom F&B.
  Benefit ghi so AM vao chinh ma dieu chinh nay. Khong doi phi 567000,
  khong tao lai thanh toan 113399, khong sua so du vi.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @SmcDb sysname=N'oneSSMC_NewModel_WEB';
IF DB_NAME()<>N'oneSPMS_new' THROW 51000,N'Chon dung DB PMS oneSPMS_new.',1;
IF DB_ID(@SmcDb) IS NULL THROW 51000,N'Kiem tra ten DB SMC.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.Transactions t JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID
              WHERE t.Code='3225' AND t.IsActive=1 AND t.GroupCode='F&B' AND g.Code='F&B'
                AND t.Description LIKE N'Điều chỉnh giảm%')
    THROW 51000,N'Ma 3225 khong con dung cau hinh da doi chieu. Dung lai de kiem tra.',1;
DECLARE @sql nvarchar(max)=N'
IF OBJECT_ID(N'''+REPLACE(QUOTENAME(@SmcDb),'''','''''')+N'.dbo.SmcBenefitPmsTransactionMap'',''U'') IS NULL
 THROW 51000,N''Thieu bang mapping uu dai PMS.'',1;
BEGIN TRY
 BEGIN TRANSACTION;
 IF EXISTS(SELECT 1 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap WITH(UPDLOCK,HOLDLOCK)
           WHERE SourceTransactionCode=''3225'' AND NULLIF(LTRIM(RTRIM(AdjustmentCode)),'''') IS NOT NULL AND AdjustmentCode<>''3225'')
  THROW 51000,N''3225 da co mapping khac. Khong tu ghi de.'',1;
 IF EXISTS(SELECT 1 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap WHERE SourceTransactionCode=''3225'')
  UPDATE '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap SET AdjustmentCode=''3225'',IsActive=1 WHERE SourceTransactionCode=''3225'';
 ELSE
  INSERT '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap(SourceTransactionCode,BenefitGroupCode,AdjustmentCode,IsActive)
   VALUES(''3225'',''STAY'',''3225'',1);
 COMMIT;
 SELECT SourceTransactionCode,BenefitGroupCode,AdjustmentCode,IsActive
 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap WHERE SourceTransactionCode=''3225'';
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
END CATCH;';
EXEC sys.sp_executesql @sql;
