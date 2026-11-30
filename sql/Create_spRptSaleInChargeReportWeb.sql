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

    SELECT a.ID AS ReservationID, e.RateDate, e.CurrencyID, e.RoomRevenueBeforeTax
    INTO #rate
    FROM dbo.Reservation a WITH (NOLOCK)
         JOIN dbo.PersonInCharge b WITH (NOLOCK) ON a.PersonInChargeID = b.ID
         JOIN dbo.PersonInChargeZone c WITH (NOLOCK) ON b.PersonInChargeZoneID = c.ID
         JOIN dbo.ReservationRate e WITH (NOLOCK) ON a.ID = e.ReservationID
    WHERE a.Status NOT IN (3, 4, 7)
      AND e.RateDate >= @From AND e.RateDate < @To
    OPTION (RECOMPILE);

    SELECT ReservationID,
           MONTH(RateDate) AS M,
           SUM(dbo.calExchangeCurrency_Market(RateDate, CurrencyID, @Currency, RoomRevenueBeforeTax)) AS Amt
    INTO #m
    FROM #rate
    GROUP BY ReservationID, MONTH(RateDate);

    SELECT ReservationID,
           SUM(CASE WHEN M = 1 THEN Amt ELSE 0 END) AS T1,
           SUM(CASE WHEN M = 2 THEN Amt ELSE 0 END) AS T2,
           SUM(CASE WHEN M = 3 THEN Amt ELSE 0 END) AS T3,
           SUM(CASE WHEN M = 4 THEN Amt ELSE 0 END) AS T4,
           SUM(CASE WHEN M = 5 THEN Amt ELSE 0 END) AS T5,
           SUM(CASE WHEN M = 6 THEN Amt ELSE 0 END) AS T6,
           SUM(CASE WHEN M = 7 THEN Amt ELSE 0 END) AS T7,
           SUM(CASE WHEN M = 8 THEN Amt ELSE 0 END) AS T8,
           SUM(CASE WHEN M = 9 THEN Amt ELSE 0 END) AS T9,
           SUM(CASE WHEN M = 10 THEN Amt ELSE 0 END) AS T10,
           SUM(CASE WHEN M = 11 THEN Amt ELSE 0 END) AS T11,
           SUM(CASE WHEN M = 12 THEN Amt ELSE 0 END) AS T12
    INTO #r
    FROM #m
    GROUP BY ReservationID;

    SELECT b.Name AS SaleInCharge,
           d.Code AS SaleInChargeGroup,
           c.Name AS [Zone],
           SUM(r.T1) AS [T1], SUM(r.T2) AS [T2], SUM(r.T3) AS [T3],
           SUM(r.T4) AS [T4], SUM(r.T5) AS [T5], SUM(r.T6) AS [T6],
           SUM(r.T7) AS [T7], SUM(r.T8) AS [T8], SUM(r.T9) AS [T9],
           SUM(r.T10) AS [T10], SUM(r.T11) AS [T11], SUM(r.T12) AS [T12],
           SUM(r.T1 + r.T2 + r.T3) AS [Q1],
           SUM(r.T4 + r.T5 + r.T6) AS [Q2],
           SUM(r.T7 + r.T8 + r.T9) AS [Q3],
           SUM(r.T10 + r.T11 + r.T12) AS [Q4],
           SUM(r.T1 + r.T2 + r.T3 + r.T4 + r.T5 + r.T6 + r.T7 + r.T8 + r.T9 + r.T10 + r.T11 + r.T12) AS [Total]
    FROM #r r
         JOIN dbo.Reservation a WITH (NOLOCK) ON a.ID = r.ReservationID
         JOIN dbo.PersonInCharge b WITH (NOLOCK) ON a.PersonInChargeID = b.ID
         JOIN dbo.PersonInChargeZone c WITH (NOLOCK) ON b.PersonInChargeZoneID = c.ID
         LEFT JOIN dbo.PersonInChargeGroup d WITH (NOLOCK) ON b.PersonInChargeGroupID = d.ID
    WHERE (r.T1 + r.T2 + r.T3 + r.T4 + r.T5 + r.T6 + r.T7 + r.T8 + r.T9 + r.T10 + r.T11 + r.T12) <> 0
    GROUP BY b.Name, d.Code, c.Name;
END
GO
