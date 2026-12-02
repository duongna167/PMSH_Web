-- Web Revenue Report Chart only. Does not ALTER dbo.spRptRevenue.
-- Same Type filters as spRptRevenue, but date-range + one total row (no GROUP BY transaction).
IF OBJECT_ID(N'dbo.spRptRevenueChartWeb', N'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptRevenueChartWeb;
GO
CREATE PROCEDURE dbo.spRptRevenueChartWeb
    @dtpFromDate datetime,
    @Type int = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @dayStart datetime = CONVERT(date, @dtpFromDate);
    DECLARE @dayEnd datetime = DATEADD(day, 1, @dayStart);
    DECLARE @monthStart datetime = DATEFROMPARTS(YEAR(@dayStart), MONTH(@dayStart), 1);
    DECLARE @yearStart datetime = DATEFROMPARTS(YEAR(@dayStart), 1, 1);

    IF (@Type = 0) -- Revenue
    BEGIN
        SELECT
            SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeForeTax,
            SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGross,
            SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxM,
            SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossM,
            SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxY,
            SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossY
        FROM dbo.FolioDetail AS c WITH (NOLOCK)
        INNER JOIN dbo.Transactions AS b WITH (NOLOCK) ON b.Code = c.TransactionCode
        INNER JOIN dbo.TransactionGroup AS d WITH (NOLOCK) ON d.ID = c.TransactionGroupID
        WHERE c.Amount <> 0
          AND c.Status = 0
          AND d.Type <> 1
          AND c.GroupType <> 1
          AND c.TransactionGroupID <> 8
          AND ((c.PostType = 3 AND c.RowState = 2) OR (c.PostType = 2 AND c.RowState = 1) OR (c.PostType = 1 AND c.RowState = 1))
          AND c.TransactionDate >= @yearStart
          AND c.TransactionDate < @dayEnd;
        RETURN;
    END

    IF (@Type = 1) -- Payment
    BEGIN
        SELECT
            SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeForeTax,
            SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGross,
            SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxM,
            SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossM,
            SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxY,
            SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossY
        FROM dbo.FolioDetail AS c WITH (NOLOCK)
        INNER JOIN dbo.Transactions AS b WITH (NOLOCK) ON b.Code = c.TransactionCode
        WHERE c.Amount <> 0
          AND c.Status = 0
          AND c.GroupType = 1
          AND c.TransactionGroupID <> 8
          AND ((c.PostType = 3 AND c.RowState = 2) OR (c.PostType = 2 AND c.RowState = 1) OR (c.PostType = 1 AND c.RowState = 1))
          AND c.TransactionDate >= @yearStart
          AND c.TransactionDate < @dayEnd;
        RETURN;
    END

    IF (@Type = 2) -- NonRevenue
    BEGIN
        SELECT
            SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeForeTax,
            SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGross,
            SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxM,
            SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossM,
            SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxY,
            SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossY
        FROM dbo.FolioDetail AS c WITH (NOLOCK)
        INNER JOIN dbo.Transactions AS b WITH (NOLOCK) ON b.Code = c.TransactionCode
        WHERE c.Amount <> 0
          AND c.Status = 0
          AND b.RevenueGroup = 0
          AND c.TransactionDate >= @yearStart
          AND c.TransactionDate < @dayEnd;
        RETURN;
    END

    -- Type = 3 All
    SELECT
        SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeForeTax,
        SUM(CASE WHEN c.TransactionDate >= @dayStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGross,
        SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxM,
        SUM(CASE WHEN c.TransactionDate >= @monthStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossM,
        SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountBeforeTax ELSE 0 END) AS AmountBeforeTaxY,
        SUM(CASE WHEN c.TransactionDate >= @yearStart AND c.TransactionDate < @dayEnd THEN c.AmountGross ELSE 0 END) AS AmountGrossY
    FROM dbo.FolioDetail AS c WITH (NOLOCK)
    WHERE c.Amount <> 0
      AND c.Status = 0
      AND c.TransactionGroupID <> 8
      AND ((c.PostType = 3 AND c.RowState = 2) OR (c.PostType = 2 AND c.RowState = 1) OR (c.PostType = 1 AND c.RowState = 1))
      AND c.TransactionDate >= @yearStart
      AND c.TransactionDate < @dayEnd;
END
GO
