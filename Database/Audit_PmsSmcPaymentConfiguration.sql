/*
 Chi doc du lieu nghiep vu; cac bang # chi ton tai trong phien SSMS.
 Chay trong DB PMS dang deploy. STAY la nhom uu dai mac dinh cua PMS.
 Dieu kien resolve AdjustmentCode giong SmcPaymentService hien tai.
 Khong tu gan ma hach toan phong cho tat ca phi F&B/EVT/MIS/PKG.
*/
SET NOCOUNT ON;
DECLARE @SmcDb sysname=N'oneSSMC_NewModel_WEB';
DECLARE @PaymentCode nvarchar(50)=N'9099';
IF OBJECT_ID('dbo.PostingHistory','U') IS NULL THROW 51000,N'Chon dung DB PMS.',1;
IF DB_ID(@SmcDb) IS NULL THROW 51000,N'Khong tim thay DB SMC da cau hinh.',1;

CREATE TABLE #MappingAudit (
 SourceCode nvarchar(50),Description nvarchar(500),SourceActive bit,ManualPosting bit,
 SourceGroup nvarchar(50),EffectiveBenefitGroup varchar(20),CatalogueAdjustment nvarchar(50),
 ExplicitAdjustment nvarchar(50),GroupAdjustment nvarchar(50),ResolvedAdjustment nvarchar(50),
 TargetActive bit,TargetGroup nvarchar(50),ActualTargetGroup nvarchar(50),Diagnostic varchar(50),
 ReferencedAsAdjustment bit,OpenPositiveRows int,RowsOnFoliosWithBalanceDue int,
 GroupWarning varchar(70)
);
DECLARE @sql nvarchar(max)=N'
;WITH usage AS (
 SELECT d.TransactionCode,COUNT(*) OpenRows,
   SUM(CASE WHEN dbo.getBalanceOfFolio(f.ID,''VND'')>0 THEN 1 ELSE 0 END) DueRows
 FROM dbo.FolioDetail d JOIN dbo.Folio f ON f.ID=d.FolioID
 WHERE f.Status=0 AND d.Status=0 AND d.RowState=1 AND d.AmountMaster>0 AND d.CurrencyMaster=''VND''
 GROUP BY d.TransactionCode
)
INSERT #MappingAudit
SELECT src.Code,src.Description,src.IsActive,src.ManualPosting,src.GroupCode,''STAY'',
 src.AdjustmentCode,tm.AdjustmentCode,gm.AdjustmentCode,chosen.AdjustmentCode,
 target.IsActive,target.GroupCode,tg.Code,
 CASE WHEN chosen.AdjustmentCode IS NULL THEN ''MISSING_ADJUSTMENT_CODE''
      WHEN target.ID IS NULL THEN ''TARGET_NOT_FOUND''
      WHEN target.IsActive<>1 THEN ''TARGET_INACTIVE''
      WHEN target.Code=@payment OR target.GroupCode IN(''PAY'',''Other'') OR tg.Code IN(''PAY'',''Other'') THEN ''TARGET_IS_PAYMENT_OR_OTHER''
      WHEN NULLIF(target.GroupCode,'''') IS NULL OR NULLIF(tg.Code,'''') IS NULL THEN ''TARGET_GROUP_MISSING''
      ELSE ''OK'' END,
 CONVERT(bit,CASE WHEN EXISTS(SELECT 1 FROM dbo.Transactions p WHERE p.AdjustmentCode=src.Code) THEN 1 ELSE 0 END),
 ISNULL(u.OpenRows,0),ISNULL(u.DueRows,0),
 CASE WHEN target.GroupCode<>tg.Code THEN ''TARGET_GROUP_METADATA_MISMATCH''
      WHEN src.GroupCode<>''PKG'' AND target.GroupCode<>src.GroupCode THEN ''CROSS_REVENUE_GROUP_REVIEW'' ELSE NULL END
FROM dbo.Transactions src
LEFT JOIN usage u ON u.TransactionCode=src.Code
LEFT JOIN dbo.Transactions adj ON adj.Code=NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),'''')
LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsTransactionMap tm ON tm.SourceTransactionCode=src.Code AND tm.IsActive=1
LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.SmcBenefitPmsGroupMap gm
 ON gm.SourceGroupCode=CASE WHEN src.GroupCode=''PKG'' THEN adj.GroupCode ELSE src.GroupCode END AND gm.IsActive=1
CROSS APPLY(SELECT COALESCE(NULLIF(LTRIM(RTRIM(tm.AdjustmentCode)),''''),
 NULLIF(LTRIM(RTRIM(src.AdjustmentCode)),''''),NULLIF(LTRIM(RTRIM(gm.AdjustmentCode)),'''')) AdjustmentCode) chosen
LEFT JOIN dbo.Transactions target ON target.Code=chosen.AdjustmentCode
LEFT JOIN dbo.TransactionGroup tg ON tg.ID=target.TransactionGroupID
WHERE src.GroupCode NOT IN(''PAY'',''Other'') AND (src.IsActive=1 OR ISNULL(u.OpenRows,0)>0);';
EXEC sys.sp_executesql @sql,N'@payment nvarchar(50)',@PaymentCode;

SELECT 'A01_SUMMARY' ResultSet,@@SERVERNAME ServerName,DB_NAME() PmsDatabase,
 COUNT(*) CatalogueCodes,
 SUM(CASE WHEN Diagnostic<>'OK' AND RowsOnFoliosWithBalanceDue>0 THEN 1 ELSE 0 END) BlockingCodesWithAmountDue,
 SUM(CASE WHEN Diagnostic<>'OK' AND OpenPositiveRows>0 THEN 1 ELSE 0 END) InvalidCodesUsedOnOpenFolios,
 SUM(CASE WHEN Diagnostic<>'OK' AND SourceActive=1 AND ManualPosting=1 THEN 1 ELSE 0 END) InvalidManualPostingCodes,
 SUM(CASE WHEN Diagnostic<>'OK' AND SourceActive=1 AND ManualPosting=0 THEN 1 ELSE 0 END) InvalidNonManualCodes,
 SUM(CASE WHEN GroupWarning IS NOT NULL THEN 1 ELSE 0 END) RevenueMappingsToReview
FROM #MappingAudit;
SELECT 'A02_USED_OR_MANUAL_INVALID' ResultSet,* FROM #MappingAudit
WHERE Diagnostic<>'OK' AND (OpenPositiveRows>0 OR SourceActive=1 AND ManualPosting=1)
ORDER BY RowsOnFoliosWithBalanceDue DESC,OpenPositiveRows DESC,SourceCode;
SELECT 'A03_OTHER_INVALID' ResultSet,* FROM #MappingAudit
WHERE Diagnostic<>'OK' AND OpenPositiveRows=0 AND (SourceActive<>1 OR ManualPosting<>1)
ORDER BY ReferencedAsAdjustment DESC,SourceCode;
SELECT 'A04_REVENUE_MAPPING_REVIEW' ResultSet,* FROM #MappingAudit
WHERE GroupWarning IS NOT NULL ORDER BY SourceCode;
SELECT 'A05_PAYMENT_CODE' ResultSet,t.Code,t.Description,t.IsActive,t.GroupCode,g.Code ActualGroup,
 CASE WHEN t.IsActive=1 AND t.GroupCode='PAY' AND g.Code='PAY' THEN 'OK' ELSE 'INVALID_PAYMENT_CODE' END Diagnostic
FROM dbo.Transactions t LEFT JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID WHERE t.Code=@PaymentCode;
IF NOT EXISTS(SELECT 1 FROM dbo.Transactions WHERE Code=@PaymentCode)
 SELECT 'A05_PAYMENT_CODE_MISSING' ResultSet,@PaymentCode PaymentCode;
SELECT 'A06_UNCATALOGUED_OPEN_CHARGES' ResultSet,d.ID,d.FolioID,d.TransactionCode,d.AmountMaster
FROM dbo.FolioDetail d JOIN dbo.Folio f ON f.ID=d.FolioID
LEFT JOIN dbo.Transactions t ON t.Code=d.TransactionCode
WHERE f.Status=0 AND d.Status=0 AND d.RowState=1 AND d.AmountMaster>0 AND d.CurrencyMaster='VND'
 AND d.GroupCode NOT IN('PAY','Other') AND t.ID IS NULL;

SET @sql=N'
SELECT ''A07_SMC_PAYMENT_SERVICE'' ResultSet,c.KeyName,c.KeyValue,t.TransCode,t.Description,t.Status,
 CASE WHEN t.TransCode IS NOT NULL AND t.Status=1 THEN ''OK'' ELSE ''INVALID_SMC_SERVICE_CODE'' END Diagnostic
FROM '+QUOTENAME(@SmcDb)+N'.dbo.ConfigSystem c
LEFT JOIN '+QUOTENAME(@SmcDb)+N'.dbo.Transactions t ON t.TransCode=CONVERT(nvarchar(50),c.KeyValue)
WHERE c.KeyName=''PMS_SERVICE'';
IF NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@SmcDb)+N'.dbo.ConfigSystem WHERE KeyName=''PMS_SERVICE'')
 SELECT ''A07_PMS_SERVICE_MISSING'' ResultSet;
SELECT ''A08_SMC_WALLET_PAYMENT_TYPE'' ResultSet,Code,Status FROM '+QUOTENAME(@SmcDb)+N'.dbo.PaymentType WHERE Code=''ZTAC'';
IF NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@SmcDb)+N'.dbo.PaymentType WHERE Code=''ZTAC'' AND Status=1)
 SELECT ''A08_ZTAC_MISSING_OR_INACTIVE'' ResultSet;
SELECT ''A09_STAY_BENEFITS'' ResultSet,ID,RankEmployeeID,GroupCode,DiscountPercent,Status
FROM '+QUOTENAME(@SmcDb)+N'.dbo.CardGroupBenefit WHERE GroupCode=''STAY'' ORDER BY RankEmployeeID,ID;
SELECT ''A10_OVERLAPPING_STAY_RULES'' ResultSet,RankEmployeeID,COUNT(*) ActiveRuleCount
FROM '+QUOTENAME(@SmcDb)+N'.dbo.CardGroupBenefit WHERE GroupCode=''STAY'' AND Status=1 GROUP BY RankEmployeeID HAVING COUNT(*)>1;
SELECT ''A11_SMC_PAYMENT_AMOUNT_SCHEMA'' ResultSet,c.name,ty.name DataType,c.precision,c.scale
FROM '+QUOTENAME(@SmcDb)+N'.sys.columns c JOIN '+QUOTENAME(@SmcDb)+N'.sys.types ty ON ty.user_type_id=c.user_type_id
JOIN '+QUOTENAME(@SmcDb)+N'.sys.tables t ON t.object_id=c.object_id
WHERE t.name=''FolioPaymentType'' AND c.name=''Amount'';';
EXEC sys.sp_executesql @sql;
DROP TABLE #MappingAudit;
