/*
 CHI DOC. Chay trong DB PMS dang deploy, gui tat ca ket qua P01..P10 va C01..C04.
 Bat Results to Grid trong SSMS; bang rong cung la ket qua can bao lai.
 Khong cai audit, khong tao thanh toan, khong doi mapping hay so du.
 P06 doi chieu ca cac DB PMS khac tren CUNG SQL Server de tim nham DB/nham folio.
 SQL khong the khoi phuc lich su DELETE/ROLLBACK neu server chua luu audit/log tu truoc.
*/
SET NOCOUNT ON;
DECLARE @SmcDb sysname=N'oneSSMC_NewModel_WEB';
DECLARE @BookingDb sysname=N'oneSWebBooking_NewModel_WEB';
DECLARE @Card varchar(21)='22739004';
DECLARE @Folio int=66,@Reservation int=129;
DECLARE @From datetime='2026-12-26T09:35:00',@To datetime='2026-12-26T10:05:00';
DECLARE @ScanOtherPmsDatabases bit=1;
DECLARE @PaymentCode nvarchar(50)=N'9099';
IF OBJECT_ID('dbo.PostingHistory','U') IS NULL OR COL_LENGTH('dbo.FolioDetail','AmountMaster') IS NULL
 THROW 51000,N'Chon dung DB PMS dang deploy.',1;

SELECT 'P01_SERVER_AND_MODULES' ResultSet,@@SERVERNAME ServerName,DB_NAME() PmsDb,
 ORIGINAL_LOGIN() LoginName,SERVERPROPERTY('ProductVersion') SqlVersion,
 d.create_date,d.is_read_committed_snapshot_on,d.snapshot_isolation_state_desc
FROM sys.databases d WHERE d.database_id=DB_ID();
SELECT 'P01_MODULE_VERSION' ResultSet,o.name,o.modify_date,m.definition
FROM sys.objects o LEFT JOIN sys.sql_modules m ON m.object_id=o.object_id
WHERE o.object_id=OBJECT_ID('dbo.spSearchTransactionInFolioByDev');

-- Khong gioi han folio: receipt co the da duoc chuyen hay tao cho booking khac.
SELECT TOP(300) 'P02_GLOBAL_PAYMENT_AND_ID_GAP' ResultSet,d.ID,d.FolioID,d.ReservationID,
 f.ConfirmationNo,f.FolioNo,d.OriginFolioID,d.OriginReservationID,d.TransactionCode,
 d.Description,d.Amount,d.AmountMaster,d.RowState,d.Status,d.GroupCode,d.PostType,
 d.InvoiceNo,d.TransactionNo,d.Reference,d.Supplement,d.UserName,d.CreateDate,d.UpdateDate
FROM dbo.FolioDetail d LEFT JOIN dbo.Folio f ON f.ID=d.FolioID
WHERE d.ID BETWEEN 190 AND 201
 OR d.Reference LIKE 'SMC:%:'+@Card+':%'
 OR ((d.CreateDate>=@From AND d.CreateDate<@To OR d.UpdateDate>=@From AND d.UpdateDate<@To)
     AND (d.GroupCode='PAY' OR d.TransactionCode=@PaymentCode
       OR ABS(d.AmountMaster) IN(113399,56699,56700) OR d.Reference LIKE 'SMCB%'))
ORDER BY d.ID;

SELECT TOP(300) 'P03_GLOBAL_HISTORY' ResultSet,h.* FROM dbo.PostingHistory h
WHERE h.ActionDate>=@From AND h.ActionDate<@To
 AND (h.Action_FolioID=@Folio OR h.AfterAction_FolioID=@Folio OR h.ActionType=9
      OR h.Code=@PaymentCode OR ABS(h.Amount) IN(113399,56699,56700)
      OR h.ActionText LIKE '%PAY%' OR h.ActionText LIKE '%DELET%' OR h.ActionText LIKE '%TRANSFER%')
ORDER BY h.ID;

SELECT 'P04_ID_STATE' ResultSet,IDENT_CURRENT('dbo.FolioDetail') LastAllocatedID,
 (SELECT MAX(ID) FROM dbo.FolioDetail) MaxExistingID,
 (SELECT COUNT(*) FROM dbo.FolioDetail WHERE ID BETWEEN 194 AND 197) ExistingRows194To197;
SELECT 'P04_RECEIPTS_BY_FOLIO' ResultSet,FolioID,ReservationID,TransactionCode,Status,RowState,
 COUNT(*) Rows,SUM(AmountMaster) AmountMaster
FROM dbo.FolioDetail WHERE FolioID=@Folio OR OriginFolioID=@Folio OR ReservationID=@Reservation
GROUP BY FolioID,ReservationID,TransactionCode,Status,RowState;

-- Chi lay metadata cac bang log; chua doc bang khong biet schema.
SELECT 'P05_AUDIT_TABLE_SCHEMA' ResultSet,t.name TableName,c.name ColumnName,TYPE_NAME(c.user_type_id) DataType
FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
WHERE t.name LIKE '%Log%' OR t.name LIKE '%Audit%' OR t.name LIKE '%History%'
ORDER BY t.name,c.column_id;
SELECT 'P05_POSSIBLE_MUTATING_MODULES' ResultSet,OBJECT_SCHEMA_NAME(o.object_id) ModuleSchema,o.name,o.type_desc,
 SUBSTRING(m.definition,CASE WHEN CHARINDEX('DELETE',UPPER(m.definition))>200
   THEN CHARINDEX('DELETE',UPPER(m.definition))-200 ELSE 1 END,1200) DeleteContext
FROM sys.objects o JOIN sys.sql_modules m ON m.object_id=o.object_id
WHERE o.is_ms_shipped=0 AND m.definition LIKE '%FolioDetail%'
 AND (m.definition LIKE '%DELETE%' OR m.definition LIKE '%TRUNCATE%')
ORDER BY o.name;

DECLARE @db sysname,@sql nvarchar(max);
IF @ScanOtherPmsDatabases=1
BEGIN
 DECLARE dbs CURSOR LOCAL FAST_FORWARD FOR
  SELECT name FROM sys.databases WHERE database_id>4 AND state=0 AND HAS_DBACCESS(name)=1;
 OPEN dbs; FETCH NEXT FROM dbs INTO @db;
 WHILE @@FETCH_STATUS=0
 BEGIN
  BEGIN TRY
   IF OBJECT_ID(QUOTENAME(@db)+'.dbo.PostingHistory','U') IS NOT NULL
      AND COL_LENGTH(QUOTENAME(@db)+'.dbo.FolioDetail','AmountMaster') IS NOT NULL
   BEGIN
    SET @sql=N'SELECT TOP(100) ''P06_CROSS_DATABASE_RECEIPTS'' ResultSet,@dbname DatabaseName,
      d.ID,d.FolioID,d.ReservationID,d.TransactionCode,d.Description,d.AmountMaster,
      d.Status,d.RowState,d.Reference,d.UserName,d.CreateDate,d.UpdateDate
      FROM '+QUOTENAME(@db)+N'.dbo.FolioDetail d
      WHERE d.Reference LIKE ''SMC:%:''+@card+'':%''
       OR ((d.CreateDate>=@from AND d.CreateDate<@to OR d.UpdateDate>=@from AND d.UpdateDate<@to)
        AND (d.GroupCode=''PAY'' OR d.TransactionCode=@payment OR d.Reference LIKE ''SMCB%''
          OR d.AmountMaster<0 AND ABS(d.AmountMaster) IN(113399,56699,56700))) ORDER BY d.ID;';
    EXEC sys.sp_executesql @sql,N'@dbname sysname,@card varchar(21),@from datetime,@to datetime,@payment nvarchar(50)',
      @db,@Card,@From,@To,@PaymentCode;
   END
  END TRY
  BEGIN CATCH
   SELECT 'P06_DATABASE_READ_ERROR' ResultSet,@db DatabaseName,ERROR_MESSAGE() ErrorMessage;
  END CATCH;
  FETCH NEXT FROM dbs INTO @db;
 END;
 CLOSE dbs; DEALLOCATE dbs;
END;

IF DB_ID(@SmcDb) IS NOT NULL AND HAS_DBACCESS(@SmcDb)=1
BEGIN
 SET @sql=N'
 SELECT TOP(150) ''P07_SMC_DOCUMENTS_EVEN_WITHOUT_WALLET'' ResultSet,
  f.ID SmcFolioID,f.FolioCode,f.TotalMoney,f.AccountCode,f.Status,f.Note,f.CreatedBy,f.CreatedDate,
  d.ID DetailID,d.IdentityKeyCode,d.Rsv_ID,d.TransactionCode,d.PostType,d.Status DetailStatus
 FROM '+QUOTENAME(@SmcDb)+N'.dbo.Folio f
 LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.FolioDetail d ON d.FolioID=f.ID
 WHERE (d.IdentityKeyCode=@card AND f.CreatedDate>=@from AND f.CreatedDate<@to)
   OR f.Note LIKE ''%PMS Folio:''+CONVERT(varchar(20),@folio)+'';%''
 ORDER BY f.ID,d.ID;
 SELECT ''P08_BENEFIT_ATTEMPTS_COMMITTED'' ResultSet,a.*
 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitApplication a
 WHERE a.CardCode=@card OR (a.SourceSystem=''PMS'' AND a.SourceDocumentID=@folio)
 ORDER BY a.ID;';
 EXEC sys.sp_executesql @sql,N'@card varchar(21),@folio int,@from datetime,@to datetime',@Card,@Folio,@From,@To;

 -- Audit toan bo danh muc; STAY la nhom tinh uu dai, KHONG phai ma hach toan giam gia.
 SET @sql=N'
 SELECT ''C01_ALL_PMS_ADJUSTMENT_MAPPING'' ResultSet,src.Code SourceCode,src.Description,src.IsActive SourceActive,
  src.GroupCode SourceRevenueGroup,src.ManualPosting,CAST(''STAY'' AS varchar(20)) EffectiveBenefitGroup,
  src.AdjustmentCode CatalogueAdjustment,tm.AdjustmentCode ExplicitAdjustment,gm.AdjustmentCode GroupAdjustment,
  chosen.AdjustmentCode ResolvedAdjustment,target.IsActive TargetActive,target.GroupCode TargetGroup,g.Code ActualTargetGroup,
  CASE WHEN NULLIF(chosen.AdjustmentCode,'''') IS NULL THEN ''MISSING_ADJUSTMENT_CODE''
       WHEN target.ID IS NULL THEN ''TARGET_NOT_FOUND'' WHEN target.IsActive<>1 THEN ''TARGET_INACTIVE''
       WHEN target.GroupCode IN(''PAY'',''Other'') OR g.Code IN(''PAY'',''Other'') OR target.Code=@payment THEN ''TARGET_IS_PAYMENT_OR_OTHER''
       WHEN NULLIF(target.GroupCode,'''') IS NULL OR NULLIF(g.Code,'''') IS NULL THEN ''TARGET_GROUP_MISSING'' ELSE ''OK'' END Diagnostic,
  CASE WHEN EXISTS(SELECT 1 FROM dbo.Transactions parent WHERE parent.AdjustmentCode=src.Code) THEN 1 ELSE 0 END IsConfiguredAdjustmentOfAnotherCode,
  (SELECT COUNT(*) FROM dbo.FolioDetail d WHERE d.TransactionCode=src.Code AND d.RowState=1 AND d.Status=0 AND d.AmountMaster>0) ActivePositiveSourceRows,
  (SELECT COUNT(*) FROM dbo.FolioDetail d WHERE d.TransactionCode=src.Code AND d.RowState=1 AND d.Status=0 AND d.AmountMaster>0
    AND EXISTS(SELECT 1 FROM dbo.Folio f WHERE f.ID=d.FolioID AND f.Status=0)) OpenFolioPositiveRows
 FROM dbo.Transactions src
 LEFT JOIN dbo.Transactions adj ON adj.Code=NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),'''')
 LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap tm ON tm.SourceTransactionCode=src.Code AND tm.IsActive=1
 LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap gm
  ON gm.SourceGroupCode=CASE WHEN src.GroupCode=''PKG'' THEN adj.GroupCode ELSE src.GroupCode END AND gm.IsActive=1
 CROSS APPLY(SELECT COALESCE(NULLIF(LTRIM(RTRIM(tm.AdjustmentCode)),''''),
  NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),''''),NULLIF(LTRIM(RTRIM(gm.AdjustmentCode)),'''')) AdjustmentCode) chosen
 LEFT JOIN dbo.Transactions target ON target.Code=chosen.AdjustmentCode
 LEFT JOIN dbo.TransactionGroup g ON g.ID=target.TransactionGroupID
 WHERE (src.IsActive=1 OR EXISTS(SELECT 1 FROM dbo.FolioDetail d WHERE d.TransactionCode=src.Code
    AND d.RowState=1 AND d.Status=0 AND d.AmountMaster>0)) AND src.GroupCode NOT IN(''PAY'',''Other'')
 ORDER BY CASE WHEN target.ID IS NULL OR target.IsActive<>1 THEN 0 ELSE 1 END,src.Code;
 SELECT ''C02_DECLARED_MAPPING_FOR_REFERENCE'' ResultSet,SourceGroupCode,BenefitGroupCode,AdjustmentCode,IsActive
 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap ORDER BY SourceGroupCode;
 SELECT ''C03_STAY_BENEFIT_RULES'' ResultSet,b.* FROM '+QUOTENAME(@SmcDb)+N'.dbo.CardGroupBenefit b WHERE b.GroupCode=''STAY'';
 SELECT ''C04_EXPLICIT_PMS_MAPPING'' ResultSet,m.* FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap m ORDER BY m.SourceTransactionCode;
 SELECT ''C05_CHARGES_MISSING_FROM_CATALOGUE'' ResultSet,d.ID,d.FolioID,d.TransactionCode,d.AmountMaster
 FROM dbo.FolioDetail d LEFT JOIN dbo.Transactions t ON t.Code=d.TransactionCode
 WHERE t.ID IS NULL AND d.RowState=1 AND d.Status=0 AND d.AmountMaster>0 AND d.GroupCode NOT IN(''PAY'',''Other'');';
 EXEC sys.sp_executesql @sql,N'@payment nvarchar(50)',@PaymentCode;
END
ELSE SELECT 'P07_SMC_DB_UNAVAILABLE' ResultSet,@SmcDb RequestedDatabase;

IF DB_ID(@BookingDb) IS NOT NULL AND HAS_DBACCESS(@BookingDb)=1
BEGIN
 SET @sql=N'
 SELECT ''P09_ACCOUNT_AND_WALLET_TIMELINE'' ResultSet,a.ID AccountID,a.IdentityKeyCode,a.Status,
  w.ID WalletTransactionID,w.RequestID,w.TransactionType,w.OccurredAt,w.SourceDatabaseName,
  w.FolioID SmcFolioID,w.OriginalTransactionID,w.Note,e.ID EntryID,e.Amount,e.FolioDetailID
 FROM '+QUOTENAME(@BookingDb)+N'.dbo.Account a
 LEFT JOIN '+QUOTENAME(@BookingDb)+N'.dbo.AccountWalletEntry e ON e.AccountID=a.ID
 LEFT JOIN '+QUOTENAME(@BookingDb)+N'.dbo.AccountWalletTransaction w ON w.ID=e.TransactionID
 WHERE a.IdentityKeyCode=@card ORDER BY a.ID,w.ID,e.ID;
 SELECT ''P10_IDENTITY_CARD_ACCOUNTS'' ResultSet,a.ID,a.IdentityKeyCode,a.Status,a.EmployeeID
 FROM '+QUOTENAME(@BookingDb)+N'.dbo.Account a WHERE a.IdentityKeyCode=@card;';
 EXEC sys.sp_executesql @sql,N'@card varchar(21)',@Card;
END
ELSE SELECT 'P09_BOOKING_DB_UNAVAILABLE' ResultSet,@BookingDb RequestedDatabase;
