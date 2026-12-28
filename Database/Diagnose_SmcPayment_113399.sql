/*
  CHI DOC. Chay trong DB PMS cua website dang gap loi (SSMS: Results to Grid).
  Sua 2 ten DB ben duoi theo appsettings.json CUA BAN DANG DEPLOY.
  Gui ket qua R01..R12, ke ca bang rong va thong bao loi neu co.
  Khong chay tren DB SMC thay cho DB PMS. Khong tu cap nhat so du/thanh toan.
*/
SET NOCOUNT ON;
DECLARE @ConfirmationNo nvarchar(50)=N'48';
DECLARE @Card varchar(21)='22739004';
DECLARE @SmcDb sysname=N'oneSSMC_NewModel_WEB'; -- sua neu DB deploy khac
DECLARE @BookingDb sysname=N'oneSWebBooking_NewModel_WEB'; -- sua neu khac
DECLARE @PaymentCode nvarchar(50)=N'9099'; -- SmcPayment:PaymentCode cua ban deploy

SELECT 'R01_CONTEXT' ResultSet, @@SERVERNAME ServerName, DB_NAME() PmsDatabase,
       @SmcDb SmcDatabase, @BookingDb BookingDatabase, @PaymentCode PaymentCode;
IF OBJECT_ID('dbo.FolioDetail','U') IS NULL OR OBJECT_ID('dbo.PostingHistory','U') IS NULL
    THROW 51000,N'Hay chon dung DB PMS trong SSMS roi chay lai.',1;

SELECT 'R02_FOLIOS' ResultSet,f.ID FolioID,f.ReservationID,f.FolioNo,f.ConfirmationNo,
       f.Status,f.BalanceVND,dbo.getBalanceOfFolio(f.ID,'VND') CalculatedBalanceVND
FROM dbo.Folio f WHERE CONVERT(nvarchar(50),f.ConfirmationNo)=@ConfirmationNo
ORDER BY f.ID;

-- Khong loc Status/RowState: tim ca thanh toan da an, chuyen folio, doi trang thai.
SELECT 'R03_ALL_LINES' ResultSet,d.ID,d.FolioID,d.ReservationID,d.OriginFolioID,
       d.OriginReservationID,d.TransactionCode,d.Description,d.Amount,d.AmountMaster,
       d.CurrencyID,d.CurrencyMaster,d.GroupCode,d.PostType,d.RowState,d.Status,
       d.IsSplit,d.InvoiceNo,d.TransactionNo,d.Reference,d.Supplement,d.UserName,
       d.CreateDate,d.UpdateDate
FROM dbo.FolioDetail d
WHERE EXISTS(SELECT 1 FROM dbo.Folio f WHERE CONVERT(nvarchar(50),f.ConfirmationNo)=@ConfirmationNo
             AND (f.ID=d.FolioID OR f.ID=d.OriginFolioID))
   OR d.Reference LIKE 'SMC:%:'+@Card+':%'
ORDER BY d.ID;

SELECT 'R04_POSTING_HISTORY' ResultSet,h.*
FROM dbo.PostingHistory h
WHERE EXISTS(SELECT 1 FROM dbo.Folio f WHERE CONVERT(nvarchar(50),f.ConfirmationNo)=@ConfirmationNo
             AND (f.ID=h.Action_FolioID OR f.ID=h.AfterAction_FolioID))
ORDER BY h.ID;

SELECT 'R05_TRANSACTION_CONFIG' ResultSet,t.ID,t.Code,t.Description,t.AdjustmentCode,
       t.IsActive,t.GroupCode,t.TransactionGroupID,g.Code ActualGroupCode,
       a.Code TargetCode,a.IsActive TargetActive,a.GroupCode TargetGroup
FROM dbo.Transactions t
LEFT JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID
LEFT JOIN dbo.Transactions a ON a.Code=NULLIF(LTRIM(RTRIM(t.AdjustmentCode)),'')
WHERE t.Code IN('3213','3225',@PaymentCode)
   OR EXISTS(SELECT 1 FROM dbo.FolioDetail d JOIN dbo.Folio f ON f.ID=d.FolioID
             WHERE CONVERT(nvarchar(50),f.ConfirmationNo)=@ConfirmationNo AND d.TransactionCode=t.Code)
ORDER BY t.Code;

SELECT 'R06_PMS_MODULES' ResultSet,o.name,m.definition
FROM sys.objects o LEFT JOIN sys.sql_modules m ON m.object_id=o.object_id
WHERE o.object_id IN(OBJECT_ID('dbo.spSearchTransactionInFolioByDev'),
                    OBJECT_ID('dbo.getBalanceOfFolio'),OBJECT_ID('dbo.getBalanceOfGih'));
SELECT 'R07_PMS_TRIGGERS' ResultSet,OBJECT_SCHEMA_NAME(t.parent_id) TableSchema,
       OBJECT_NAME(t.parent_id) TableName,t.name,t.is_disabled,t.is_instead_of_trigger,m.definition
FROM sys.triggers t LEFT JOIN sys.sql_modules m ON m.object_id=t.object_id
WHERE t.parent_id IN(OBJECT_ID('dbo.FolioDetail'),OBJECT_ID('dbo.Folio'),OBJECT_ID('dbo.PostingHistory'));

-- SQL dong chi de quote dung ten DB, tat ca lenh ben trong la SELECT.
DECLARE @sql nvarchar(max);
IF DB_ID(@SmcDb) IS NOT NULL AND HAS_DBACCESS(@SmcDb)=1
BEGIN
  SET @sql=N'
  SELECT ''R08_SMC_MODULES'' ResultSet,o.name,m.definition
  FROM '+QUOTENAME(@SmcDb)+N'.sys.objects o
  LEFT JOIN '+QUOTENAME(@SmcDb)+N'.sys.sql_modules m ON m.object_id=o.object_id
  WHERE o.name IN(''spSmcCardPay_Web'',''spSmcCardResolve_Web'',''spSmcBenefitEvaluate_Web'');';
  EXEC sys.sp_executesql @sql;

  IF OBJECT_ID(QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap','U') IS NOT NULL
     AND OBJECT_ID(QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap','U') IS NOT NULL
  BEGIN
    SET @sql=N'
    SELECT ''R09_RESOLVED_ADJUSTMENT'' ResultSet,d.ID SourceLineID,d.TransactionCode,
      d.AmountMaster,src.AdjustmentCode CatalogueAdjustment,tm.AdjustmentCode ExplicitAdjustment,
      gm.AdjustmentCode GroupAdjustment,map.AdjustmentCode ResolvedAdjustment,
      target.IsActive TargetActive,target.GroupCode TargetGroup,tg.Code ActualTargetGroup,
      CASE WHEN NULLIF(LTRIM(RTRIM(map.AdjustmentCode)),'''') IS NULL THEN ''MISSING_ADJUSTMENT_CODE''
           WHEN target.ID IS NULL THEN ''TARGET_NOT_FOUND''
           WHEN target.IsActive<>1 THEN ''TARGET_INACTIVE''
           WHEN target.GroupCode IN(''PAY'',''Other'') OR tg.Code IN(''PAY'',''Other'')
                OR target.Code=@payment THEN ''TARGET_IS_PAYMENT_OR_OTHER''
           ELSE ''OK'' END Diagnostic
    FROM dbo.FolioDetail d
    JOIN dbo.Folio f ON f.ID=d.FolioID
    JOIN dbo.Transactions src ON src.Code=d.TransactionCode
    LEFT JOIN dbo.Transactions adj ON adj.Code=NULLIF(src.AdjustmentCode,'''')
    LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap gm
      ON gm.SourceGroupCode=CASE WHEN d.GroupCode=''PKG'' THEN adj.GroupCode ELSE d.GroupCode END AND gm.IsActive=1
    LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap tm
      ON tm.SourceTransactionCode=d.TransactionCode AND tm.IsActive=1
    CROSS APPLY(SELECT COALESCE(NULLIF(tm.AdjustmentCode,''''),NULLIF(src.AdjustmentCode,''''),gm.AdjustmentCode) AdjustmentCode) map
    LEFT JOIN dbo.Transactions target ON target.Code=map.AdjustmentCode
    LEFT JOIN dbo.TransactionGroup tg ON tg.ID=target.TransactionGroupID
    WHERE CONVERT(nvarchar(50),f.ConfirmationNo)=@confirmation AND d.Status=0 AND d.RowState=1
      AND d.AmountMaster>0 AND d.CurrencyMaster=''VND'' AND d.GroupCode NOT IN(''PAY'',''Other'')
    ORDER BY d.ID;';
    EXEC sys.sp_executesql @sql,N'@confirmation nvarchar(50),@payment nvarchar(50)',@ConfirmationNo,@PaymentCode;
  END
  ELSE SELECT 'R09_MAPPING_TABLE_MISSING' ResultSet;

  IF OBJECT_ID(QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitApplication','U') IS NOT NULL
  BEGIN
    SET @sql=N'SELECT ''R10_BENEFIT_APPLICATIONS'' ResultSet,a.* FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitApplication a
      WHERE a.CardCode=@card OR (a.SourceSystem=''PMS'' AND a.SourceDatabase=DB_NAME() AND EXISTS(
        SELECT 1 FROM dbo.Folio f WHERE CONVERT(nvarchar(50),f.ConfirmationNo)=@confirmation AND f.ID=a.SourceDocumentID)) ORDER BY a.ID;';
    EXEC sys.sp_executesql @sql,N'@card varchar(21),@confirmation nvarchar(50)',@Card,@ConfirmationNo;
  END
END
ELSE SELECT 'R08_SMC_DB_UNAVAILABLE' ResultSet,@SmcDb RequestedDatabase,name AvailableDatabase FROM sys.databases WHERE state=0;

IF DB_ID(@BookingDb) IS NOT NULL AND HAS_DBACCESS(@BookingDb)=1
   AND OBJECT_ID(QUOTENAME(@BookingDb)+N'.dbo.AccountWalletTransaction','U') IS NOT NULL
BEGIN
  SET @sql=N'
  SELECT ''R11_WALLET_TRANSACTIONS'' ResultSet,w.*
  FROM '+QUOTENAME(@BookingDb)+N'.dbo.AccountWalletTransaction w
  WHERE EXISTS(SELECT 1 FROM '+QUOTENAME(@BookingDb)+N'.dbo.AccountWalletEntry e
    JOIN '+QUOTENAME(@BookingDb)+N'.dbo.Account a ON a.ID=e.AccountID
    WHERE e.TransactionID=w.ID AND a.IdentityKeyCode=@card) ORDER BY w.ID;
  SELECT ''R12_WALLET_ENTRIES'' ResultSet,e.*
  FROM '+QUOTENAME(@BookingDb)+N'.dbo.AccountWalletEntry e
  JOIN '+QUOTENAME(@BookingDb)+N'.dbo.Account a ON a.ID=e.AccountID
  WHERE a.IdentityKeyCode=@card ORDER BY e.ID;';
  EXEC sys.sp_executesql @sql,N'@card varchar(21)',@Card;
END
ELSE SELECT 'R11_BOOKING_DB_OR_WALLET_UNAVAILABLE' ResultSet,@BookingDb RequestedDatabase;
