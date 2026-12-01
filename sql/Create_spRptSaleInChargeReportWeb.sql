IF OBJECT_ID('dbo.spRptSaleInChargeReportWeb', 'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptSaleInChargeReportWeb
GO
CREATE PROCEDURE dbo.spRptSaleInChargeReportWeb
    @Year DATETIME,
    @Currency VARCHAR(3)
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @From DATE = DATEFROMPARTS(YEAR(@Year), 1, 1);
    DECLARE @To DATE = DATEADD(YEAR, 1, @From);

    SELECT CAST([DateTime] AS DATE) AS D,
           FromCurrencyID,
           ToCurrencyID,
           ExchangeRate
    INTO #fx
    FROM (
        SELECT [DateTime], FromCurrencyID, ToCurrencyID, ExchangeRate,
               ROW_NUMBER() OVER (
                   PARTITION BY CAST([DateTime] AS DATE), FromCurrencyID, ToCurrencyID
                   ORDER BY ID DESC) AS rn
        FROM dbo.ExchangeRate WITH (NOLOCK)
        WHERE [DateTime] >= @From AND [DateTime] < @To
    ) x
    WHERE rn = 1;

    SELECT b.Name AS SaleInCharge,
           d.Code AS SaleInChargeGroup,
           c.Name AS [Zone],
           e.RateDate,
           e.CurrencyID,
           CONVERT(decimal(18, 3), e.RoomRevenueBeforeTax) AS Amt0
    INTO #rate
    FROM dbo.Reservation a WITH (NOLOCK)
         JOIN dbo.PersonInCharge b WITH (NOLOCK) ON a.PersonInChargeID = b.ID
         JOIN dbo.PersonInChargeZone c WITH (NOLOCK) ON b.PersonInChargeZoneID = c.ID
         LEFT JOIN dbo.PersonInChargeGroup d WITH (NOLOCK) ON b.PersonInChargeGroupID = d.ID
         JOIN dbo.ReservationRate e WITH (NOLOCK) ON a.ID = e.ReservationID
    WHERE a.Status NOT IN (3, 4, 7)
      AND e.RateDate >= @From AND e.RateDate < @To
    OPTION (RECOMPILE);

    SELECT SaleInCharge,
           SaleInChargeGroup,
           [Zone],
           SUM(CASE WHEN M = 1 THEN Amt ELSE 0 END) AS [T1],
           SUM(CASE WHEN M = 2 THEN Amt ELSE 0 END) AS [T2],
           SUM(CASE WHEN M = 3 THEN Amt ELSE 0 END) AS [T3],
           SUM(CASE WHEN M = 4 THEN Amt ELSE 0 END) AS [T4],
           SUM(CASE WHEN M = 5 THEN Amt ELSE 0 END) AS [T5],
           SUM(CASE WHEN M = 6 THEN Amt ELSE 0 END) AS [T6],
           SUM(CASE WHEN M = 7 THEN Amt ELSE 0 END) AS [T7],
           SUM(CASE WHEN M = 8 THEN Amt ELSE 0 END) AS [T8],
           SUM(CASE WHEN M = 9 THEN Amt ELSE 0 END) AS [T9],
           SUM(CASE WHEN M = 10 THEN Amt ELSE 0 END) AS [T10],
           SUM(CASE WHEN M = 11 THEN Amt ELSE 0 END) AS [T11],
           SUM(CASE WHEN M = 12 THEN Amt ELSE 0 END) AS [T12],
           SUM(CASE WHEN M IN (1, 2, 3) THEN Amt ELSE 0 END) AS [Q1],
           SUM(CASE WHEN M IN (4, 5, 6) THEN Amt ELSE 0 END) AS [Q2],
           SUM(CASE WHEN M IN (7, 8, 9) THEN Amt ELSE 0 END) AS [Q3],
           SUM(CASE WHEN M IN (10, 11, 12) THEN Amt ELSE 0 END) AS [Q4],
           SUM(Amt) AS [Total]
    FROM (
        SELECT r.SaleInCharge,
               r.SaleInChargeGroup,
               r.[Zone],
               MONTH(r.RateDate) AS M,
               CONVERT(decimal(18, 3),
                   CASE
                       WHEN r.CurrencyID = @Currency THEN r.Amt0
                       WHEN fwd.ExchangeRate IS NOT NULL THEN r.Amt0 * fwd.ExchangeRate
                       WHEN inv.ExchangeRate IS NOT NULL AND inv.ExchangeRate <> 0 THEN r.Amt0 / inv.ExchangeRate
                       WHEN r.CurrencyID = 'VND' THEN r.Amt0 / 21000
                       ELSE r.Amt0 * 21000
                   END) AS Amt
        FROM #rate r
             LEFT JOIN #fx fwd ON fwd.D = CAST(r.RateDate AS DATE)
                              AND fwd.FromCurrencyID = r.CurrencyID
                              AND fwd.ToCurrencyID = @Currency
             LEFT JOIN #fx inv ON inv.D = CAST(r.RateDate AS DATE)
                              AND inv.FromCurrencyID = @Currency
                              AND inv.ToCurrencyID = r.CurrencyID
    ) x
    GROUP BY SaleInCharge, SaleInChargeGroup, [Zone]
    HAVING SUM(Amt) <> 0;
END
GO
