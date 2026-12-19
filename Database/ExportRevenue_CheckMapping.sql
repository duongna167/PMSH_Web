/* Read-only diagnosis. Run on the PMS database used by DefaultConnection.
   Set the date to the business date selected in Export Revenue.
   Configure missing accounts in Night Audit > Map Transaction Code with Account Code.
   Account codes must come from the property's approved chart of accounts. */
SET NOCOUNT ON;
DECLARE @BusinessDate date = '20261215';

IF OBJECT_ID(N'dbo.FolioDetail', N'U') IS NULL
    OR OBJECT_ID(N'dbo.InterfaceToAcc', N'U') IS NULL
    OR OBJECT_ID(N'dbo.Transactions', N'U') IS NULL
BEGIN
    RAISERROR(N'Select the PMS database containing FolioDetail, Transactions and InterfaceToAcc.', 16, 1);
    RETURN;
END;

EXEC sys.sp_executesql N'
SELECT DISTINCT f.TransactionCode, t.Description AS TransactionDescription, t.GroupType,
    CASE WHEN EXISTS (SELECT 1 FROM dbo.InterfaceToAcc m WHERE m.TransactionCode = f.TransactionCode)
        THEN ''Account Code is blank'' ELSE ''No mapping row'' END AS MappingIssue
FROM dbo.FolioDetail f
LEFT JOIN dbo.Transactions t ON t.Code = f.TransactionCode
WHERE f.TransactionDate >= @BusinessDate
    AND f.TransactionDate < DATEADD(day, 1, @BusinessDate)
    AND NOT EXISTS (SELECT 1 FROM dbo.InterfaceToAcc m
        WHERE m.TransactionCode = f.TransactionCode
          AND NULLIF(LTRIM(RTRIM(m.AccountCode)), '''') IS NOT NULL)
ORDER BY f.TransactionCode;

SELECT m.* FROM dbo.InterfaceToAcc m
WHERE m.TransactionCode IN (''1018'', ''4204'', ''9099'')
ORDER BY m.TransactionCode, m.ID;',
    N'@BusinessDate date', @BusinessDate;
