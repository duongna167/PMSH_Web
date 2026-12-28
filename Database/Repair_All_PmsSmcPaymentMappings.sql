/*
 PMS card benefits always use STAY. Run in the configured PMS database.
 Preview by default. Set @Apply=1 to apply the reviewed repair atomically.
 The companion PowerShell runner saves the full before-state and exact plan.
 Existing leaf adjustment codes map to themselves. A fee without a suitable
 adjustment receives a dedicated CB<source> code retaining its revenue/tax metadata.
 No folio, receipt, benefit usage or wallet balance is modified here.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Apply bit = 0;
DECLARE @SmcDb sysname=N'oneSSMC_NewModel_WEB';
DECLARE @Actor nvarchar(50)=N'PMS_CARD_MAPPING_REPAIR';
IF DB_NAME()<>N'oneSPMS_new' THROW 51000,N'Run in the reviewed PMS database oneSPMS_new.',1;
IF DB_ID(@SmcDb) IS NULL THROW 51000,N'The configured SMC database is unavailable.',1;
CREATE TABLE #Plan(SourceCode nvarchar(50) PRIMARY KEY,SourceDescription nvarchar(200),
 TargetCode nvarchar(50),PlanKind varchar(30),SourceGroup nvarchar(50),SourceSubgroup nvarchar(50));
DECLARE @sql nvarchar(max)=N'
INSERT #Plan
SELECT src.Code,src.Description,
 CASE WHEN src.Code=''1009'' THEN ''1050'' WHEN src.Code=''2958'' THEN ''2943''
      WHEN src.Code=''3215'' THEN ''3239''
      WHEN EXISTS(SELECT 1 FROM dbo.Transactions parent WHERE parent.AdjustmentCode=src.Code)
        OR src.Code IN(''2141'',''2707'',''2839'',''2843'',''2943'',''2945'',''3231'',''4605'',''8190'')
        THEN src.Code ELSE ''CB''+src.Code END,
 CASE WHEN src.Code IN(''1009'',''2958'',''3215'') THEN ''USE_EXISTING''
      WHEN EXISTS(SELECT 1 FROM dbo.Transactions parent WHERE parent.AdjustmentCode=src.Code)
        OR src.Code IN(''2141'',''2707'',''2839'',''2843'',''2943'',''2945'',''3231'',''4605'',''8190'')
        THEN ''SELF_ADJUSTMENT'' ELSE ''CREATE_DEDICATED'' END,
 src.GroupCode,src.SubgroupCode
FROM dbo.Transactions src
LEFT JOIN dbo.Transactions adj ON adj.Code=NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),'''')
LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap tm ON tm.SourceTransactionCode=src.Code AND tm.IsActive=1
LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap gm
 ON gm.SourceGroupCode=CASE WHEN src.GroupCode=''PKG'' THEN adj.GroupCode ELSE src.GroupCode END AND gm.IsActive=1
WHERE src.IsActive=1 AND src.GroupCode NOT IN(''PAY'',''Other'')
 AND COALESCE(NULLIF(LTRIM(RTRIM(tm.AdjustmentCode)),''''),NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),''''),NULLIF(LTRIM(RTRIM(gm.AdjustmentCode)),'''')) IS NULL;';
EXEC sys.sp_executesql @sql;
INSERT #Plan SELECT Code,Description,CASE Code WHEN '2245' THEN '2237' ELSE '3437' END,
 'CORRECT_EXISTING',GroupCode,SubgroupCode FROM dbo.Transactions WHERE Code IN('2245','3445');

-- Do not replace a hand-edited catalogue with an unreviewed value.
IF (SELECT COUNT(*) FROM #Plan WHERE PlanKind='CORRECT_EXISTING')<>2
 THROW 51000,N'The two reviewed restaurant source codes are missing.',1;
IF EXISTS(SELECT 1 FROM #Plan p JOIN dbo.Transactions s ON s.Code=p.SourceCode
 WHERE p.PlanKind='CORRECT_EXISTING' AND ISNULL(s.AdjustmentCode,'') NOT IN('1002',p.TargetCode))
 THROW 51000,N'A restaurant adjustment changed since review. Inspect it before applying.',1;
IF EXISTS(SELECT 1 FROM #Plan p JOIN dbo.Transactions s ON s.Code=p.SourceCode
 LEFT JOIN dbo.TransactionGroup g ON g.ID=s.TransactionGroupID
 WHERE s.IsActive<>1 OR ISNULL(g.Code,'')<>s.GroupCode OR s.GroupCode IN('PAY','Other'))
 THROW 51000,N'A source has inconsistent or inactive revenue metadata.',1;
IF EXISTS(SELECT 1 FROM #Plan p JOIN dbo.Transactions s ON s.Code=p.SourceCode
 LEFT JOIN dbo.Transactions t ON t.Code=p.TargetCode
 LEFT JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID
 WHERE p.PlanKind<>'CREATE_DEDICATED' AND (t.ID IS NULL OR t.IsActive<>1
   OR t.GroupCode IN('PAY','Other') OR ISNULL(g.Code,'')<>t.GroupCode
   OR t.GroupCode<>s.GroupCode OR t.TransactionSubGroupID<>s.TransactionSubGroupID
   OR ISNULL(t.VatTypeID,0)<>ISNULL(s.VatTypeID,0) OR ISNULL(t.ARNo,'')<>ISNULL(s.ARNo,'')))
 THROW 51000,N'A proposed adjustment does not match the source revenue subgroup/VAT/account.',1;
IF EXISTS(SELECT 1 FROM #Plan p JOIN dbo.Transactions t ON t.Code=p.TargetCode WHERE p.PlanKind='CREATE_DEDICATED')
 THROW 51000,N'A dedicated CB code already exists. Inspect the collision instead of overwriting it.',1;
IF EXISTS(SELECT 1 FROM #Plan WHERE DATALENGTH(TargetCode)>COL_LENGTH('dbo.Transactions','Code')
 OR DATALENGTH(TargetCode)>COL_LENGTH('dbo.FolioDetail','TransactionCode'))
 THROW 51000,N'A generated code would exceed a transaction-code column length.',1;

SELECT 'REPAIR_PLAN' ResultSet,*,'STAY' EffectiveBenefitGroup FROM #Plan ORDER BY SourceCode;
SELECT 'REPAIR_PLAN_SUMMARY' ResultSet,PlanKind,COUNT(*) CodeCount FROM #Plan GROUP BY PlanKind;
IF @Apply=0 RETURN;

BEGIN TRY
 BEGIN TRANSACTION;
 DECLARE @lock int;
 EXEC @lock=sys.sp_getapplock @Resource=N'PMS_SMC_MAPPING_REPAIR',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
 IF @lock<0 THROW 51000,N'Another mapping repair is in progress.',1;

 INSERT dbo.Transactions(Code,OldCode,AdjustmentCode,Description,TransactionGroupID,GroupCode,
  TransactionSubGroupID,SubgroupCode,GroupType,GenerateID,DefaultPrice,CurrencyID,TransactionType,
  ManualPosting,Paidout,FOPayments,ARPayments,DepositPayments,PaymentType,IsActive,TaxInclude,
  RevenueGroup,CreateDate,UpdateDate,UserInsertID,UserUpdateID,VatTypeID,ARNo,CreatedBy,UpdatedBy)
 SELECT p.TargetCode,'',p.TargetCode,LEFT(N'Ưu đãi thẻ PMS - '+COALESCE(s.Description,s.Code),200),
  s.TransactionGroupID,s.GroupCode,s.TransactionSubGroupID,s.SubgroupCode,s.GroupType,0,0,
  COALESCE(NULLIF(s.CurrencyID,''),'VND'),s.TransactionType,0,0,0,0,0,0,1,s.TaxInclude,
  s.RevenueGroup,GETDATE(),GETDATE(),0,0,s.VatTypeID,s.ARNo,@Actor,@Actor
 FROM #Plan p JOIN dbo.Transactions s ON s.Code=p.SourceCode WHERE p.PlanKind='CREATE_DEDICATED';

 UPDATE s SET AdjustmentCode=p.TargetCode,UpdateDate=GETDATE(),UpdatedBy=@Actor,UserUpdateID=0
 FROM dbo.Transactions s JOIN #Plan p ON p.SourceCode=s.Code WHERE p.PlanKind='CORRECT_EXISTING';

 SET @sql=N'
 UPDATE m SET AdjustmentCode=p.TargetCode,BenefitGroupCode=''STAY'',IsActive=1
 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap m JOIN #Plan p ON p.SourceCode=m.SourceTransactionCode;
 INSERT '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap(SourceTransactionCode,BenefitGroupCode,AdjustmentCode,IsActive)
 SELECT p.SourceCode,''STAY'',p.TargetCode,1 FROM #Plan p
 WHERE NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap m WHERE m.SourceTransactionCode=p.SourceCode);
 -- These tables are PMS-specific. Keep their policy labels consistent with the PMS service.
 UPDATE '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap SET BenefitGroupCode=''STAY'' WHERE IsActive=1 AND BenefitGroupCode<>''STAY'';
 UPDATE '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap SET BenefitGroupCode=''STAY'' WHERE IsActive=1 AND BenefitGroupCode<>''STAY'';
 IF EXISTS(SELECT 1 FROM #Plan p
  LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap m ON m.SourceTransactionCode=p.SourceCode
  LEFT JOIN dbo.Transactions t ON t.Code=m.AdjustmentCode
  LEFT JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID
  WHERE m.IsActive<>1 OR m.BenefitGroupCode<>''STAY'' OR t.ID IS NULL OR t.IsActive<>1
   OR t.GroupCode IN(''PAY'',''Other'') OR ISNULL(g.Code,'''')<>t.GroupCode)
  THROW 51000,N''Post-repair validation failed.'',1;';
 EXEC sys.sp_executesql @sql;
 COMMIT;
 SELECT 'REPAIR_APPLIED' ResultSet,COUNT(*) RepairedSourceCodes,
  SUM(CASE WHEN PlanKind='CREATE_DEDICATED' THEN 1 ELSE 0 END) DedicatedAdjustmentCodes FROM #Plan;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
END CATCH;
