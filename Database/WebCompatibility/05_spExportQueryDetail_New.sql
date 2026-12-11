-- Compatibility implementation for the web Detail export.
-- Selection/grouping follow dbo.spExportQueryDetail (legacy Win): do not add
-- a RowState filter or include TAX, adjustments, split rows or wrapper groups.
-- Credit = positive revenue; Debit = signed payment, as in the legacy result.
-- VND and USD remain separate. The web maps this legacy direction explicitly.
CREATE OR ALTER PROCEDURE dbo.spExportQueryDetail_New
    @dtpFromDate datetime
AS
BEGIN
    SET NOCOUNT ON;
    IF @dtpFromDate IS NULL
    BEGIN
        RAISERROR('Accounting export date is required.',16,1);
        RETURN;
    END;
    DECLARE @day datetime=CONVERT(date,@dtpFromDate);
    DECLARE @nextDay datetime=DATEADD(day,1,@day);

    SELECT d.TransactionCode AS Code, d.GroupType,
           MAX(d.RoomTypeID) AS RoomTypeID,
           SUM(CASE WHEN d.GroupType<>1 AND d.Amount>0 AND d.CurrencyID='USD' THEN d.Amount ELSE 0 END) AS CreditUSD,
           SUM(CASE WHEN d.GroupType=1 AND d.CurrencyID='USD' THEN -d.Amount ELSE 0 END) AS DebitUSD,
           SUM(CASE WHEN d.GroupType<>1 AND d.Amount>0 AND d.CurrencyID='VND' THEN d.Amount ELSE 0 END) AS CreditVND,
           SUM(CASE WHEN d.GroupType=1 AND d.CurrencyID='VND' THEN -d.Amount ELSE 0 END) AS DebitVND,
           d.Description,
           SUM(CASE WHEN d.CurrencyID IS NULL OR d.CurrencyID NOT IN ('VND','USD') THEN 1 ELSE 0 END) AS UnsupportedCurrencyRows
    FROM dbo.FolioDetail d
    WHERE d.TransactionDate>=@day AND d.TransactionDate<@nextDay
      AND d.Status=0 AND d.GroupType<2 AND d.IsSplit=0 AND d.GroupCode<>'TAX'
      AND d.TransactionNo NOT IN
      (
          SELECT x.TransactionNo
          FROM
          (
              SELECT DISTINCT TransactionNo,TransactionCode FROM dbo.FolioDetail
              WHERE TransactionDate>=@day AND TransactionDate<@nextDay AND IsSplit=0
          ) x
          JOIN
          (
              SELECT DISTINCT AdjustmentCode FROM dbo.Transactions
              WHERE AdjustmentCode<>'' AND AdjustmentCode IS NOT NULL
          ) y ON x.TransactionCode=y.AdjustmentCode
      )
      AND d.TransactionNo NOT IN
      (
          SELECT DISTINCT TransactionNo FROM dbo.FolioDetail
          WHERE TransactionDate>=@day AND TransactionDate<@nextDay AND GroupType>1
      )
    GROUP BY d.TransactionCode,d.GroupType,d.Description
    ORDER BY d.GroupType DESC,d.TransactionCode,d.Description;
END;
