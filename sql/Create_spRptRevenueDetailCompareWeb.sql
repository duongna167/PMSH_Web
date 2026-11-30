IF OBJECT_ID(N'dbo.spRptRevenueDetailCompareWeb', N'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptRevenueDetailCompareWeb;
GO
CREATE PROCEDURE dbo.spRptRevenueDetailCompareWeb
    @dtpFromDate datetime
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @cyEnd date = CONVERT(date, @dtpFromDate);
    DECLARE @cyStart date = DATEFROMPARTS(YEAR(@cyEnd), 1, 1);
    DECLARE @cyMonthStart date = DATEFROMPARTS(YEAR(@cyEnd), MONTH(@cyEnd), 1);
    DECLARE @pyEnd date = DATEADD(year, -1, @cyEnd);
    DECLARE @pyStart date = DATEFROMPARTS(YEAR(@pyEnd), 1, 1);
    DECLARE @pyMonthStart date = DATEFROMPARTS(YEAR(@pyEnd), MONTH(@pyEnd), 1);
    DECLARE @cyTo datetime = DATEADD(day, 1, CONVERT(datetime, @cyEnd));
    DECLARE @pyTo datetime = DATEADD(day, 1, CONVERT(datetime, @pyEnd));

    SELECT
        d.Seq,
        e.Seq AS Sub_Seq,
        c.TransactionCode,
        b.Description AS TransactionName,
        c.CurrencyID,
        d.Code AS GroupCode,
        d.Description AS GroupDescription,
        SUM(CASE WHEN CONVERT(date, c.TransactionDate) = @cyEnd THEN c.AmountGross ELSE 0 END) AS CyDay,
        SUM(CASE WHEN c.TransactionDate >= @cyMonthStart AND c.TransactionDate < @cyTo THEN c.AmountGross ELSE 0 END) AS CyMonth,
        SUM(CASE WHEN c.TransactionDate >= @cyStart AND c.TransactionDate < @cyTo THEN c.AmountGross ELSE 0 END) AS CyYear,
        SUM(CASE WHEN CONVERT(date, c.TransactionDate) = @pyEnd THEN c.AmountGross ELSE 0 END) AS PyDay,
        SUM(CASE WHEN c.TransactionDate >= @pyMonthStart AND c.TransactionDate < @pyTo THEN c.AmountGross ELSE 0 END) AS PyMonth,
        SUM(CASE WHEN c.TransactionDate >= @pyStart AND c.TransactionDate < @pyTo THEN c.AmountGross ELSE 0 END) AS PyYear
    FROM dbo.FolioDetail AS c WITH (NOLOCK)
    INNER JOIN dbo.Transactions AS b WITH (NOLOCK) ON b.Code = c.TransactionCode
    INNER JOIN dbo.TransactionGroup AS d WITH (NOLOCK) ON d.ID = c.TransactionGroupID
    INNER JOIN dbo.TransactionSubGroup AS e WITH (NOLOCK) ON e.ID = b.TransactionSubGroupID
    WHERE c.Amount <> 0
      AND c.Status = 0
      AND d.Type <> 1
      AND c.GroupType <> 1
      AND c.TransactionGroupID <> 8
      AND ((c.PostType = 3 AND c.RowState = 2) OR (c.PostType = 2 AND c.RowState = 1) OR (c.PostType = 1 AND c.RowState = 1))
      AND (
            (c.TransactionDate >= @cyStart AND c.TransactionDate < @cyTo)
         OR (c.TransactionDate >= @pyStart AND c.TransactionDate < @pyTo)
      )
    GROUP BY d.Seq, e.Seq, c.TransactionCode, b.Description, c.CurrencyID, d.Code, d.Description
    HAVING SUM(CASE WHEN c.TransactionDate >= @cyStart AND c.TransactionDate < @cyTo THEN c.AmountGross ELSE 0 END) <> 0
        OR SUM(CASE WHEN c.TransactionDate >= @pyStart AND c.TransactionDate < @pyTo THEN c.AmountGross ELSE 0 END) <> 0
    ORDER BY d.Seq, e.Seq;
END
GO
