-- Web version of spRptOccupancyByPerson (WinForm SP unchanged).
-- Same columns and formulas; set-based aggregation on #temp tables instead of
-- a shared physical table + per-row correlated subqueries.
IF OBJECT_ID(N'dbo.spRptOccupancyByPersonWeb', N'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptOccupancyByPersonWeb;
GO
CREATE PROCEDURE dbo.spRptOccupancyByPersonWeb
    @FromDate DATE,
    @ToDate DATE,
    @RoomTypeID INT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @ToNext DATE = DATEADD(DAY, 1, @ToDate);
    DECLARE @businessDate DATETIME = (SELECT TOP 1 BusinessDate FROM BusinessDate);
    DECLARE @TotalRoom INT;

    IF @RoomTypeID = 0
        SET @TotalRoom = ISNULL((SELECT COUNT(a.ID) FROM Room a, RoomType b
                                 WHERE a.RoomTypeID = b.ID AND b.IsPseudo = 0), 0);
    ELSE
        SET @TotalRoom = ISNULL((SELECT COUNT(a.ID) FROM Room a, RoomType b
                                 WHERE a.RoomTypeID = b.ID AND b.IsPseudo = 0 AND a.RoomTypeID = @RoomTypeID), 0);

    CREATE TABLE #r (
        [RateCode] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
        [DayOfWeek] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
        [Date] DATETIME,
        [VacRo] INT NULL,
        [ResRo] INT NULL,
        [IndPax] INT NULL,
        [GrpPax] INT NULL,
        [TotalPax1] INT NULL,
        [ArrPax] INT NULL,
        [DepPax] INT NULL,
        [WaitPax] INT NULL,
        [OOORo] INT NULL,
        [TotalPax2] INT NULL,
        [%] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
        [Accom/Person] DECIMAL,
        [Accommodation] DECIMAL,
        [F&B] DECIMAL,
        [Total] DECIMAL,
        D AS CAST([Date] AS DATE)
    );

    INSERT INTO #r ([RateCode], [DayOfWeek], [Date], [VacRo], [ResRo], [IndPax], [GrpPax], [TotalPax1], [ArrPax], [DepPax], [WaitPax], [OOORo],
                    [TotalPax2], [%], [Accom/Person], [Accommodation], [F&B], [Total])
    SELECT DISTINCT b.RateCode,
           CASE
               WHEN DATEPART(dw, a.Date) = 1 THEN 'SU'
               WHEN DATEPART(dw, a.Date) = 2 THEN 'MO'
               WHEN DATEPART(dw, a.Date) = 3 THEN 'TU'
               WHEN DATEPART(dw, a.Date) = 4 THEN 'WE'
               WHEN DATEPART(dw, a.Date) = 5 THEN 'TH'
               WHEN DATEPART(dw, a.Date) = 6 THEN 'FR'
               WHEN DATEPART(dw, a.Date) = 7 THEN 'SU'
           END,
           a.Date, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, '', 0, 0, 0, 0
    FROM RoomInventory AS a, RateCode AS b
    WHERE a.Date >= @FromDate AND a.Date < @ToNext;

    SELECT R.ID,
           R.RateCode COLLATE SQL_Latin1_General_CP1_CI_AS AS RateCode,
           R.NoOfAdult + R.NoOfChild + R.NoOfChild1 AS Pax,
           CASE WHEN R.ProfileIndividualID > 0 AND R.ProfileGroupID = 0 THEN 1 ELSE 0 END AS IsInd,
           CASE WHEN R.ProfileGroupID > 0 THEN 1 ELSE 0 END AS IsGrp,
           R.DepartureDate,
           R.ReservationDate,
           R.RoomTypeID
    INTO #res
    FROM Reservation R
    WHERE R.Status <> 3 AND R.Status <> 4 AND R.ReservationNo > 0 AND R.MainGuest = 1;

    SELECT x.RateCode,
           CAST(RR.RateDate AS DATE) AS D,
           COUNT(RR.ID) AS Cnt,
           SUM(CASE WHEN x.IsInd = 1 THEN x.Pax END) AS Ind,
           SUM(CASE WHEN x.IsGrp = 1 THEN x.Pax END) AS Grp
    INTO #day
    FROM #res x
    JOIN ReservationRate RR ON RR.ReservationID = x.ID
    WHERE RR.RateDate >= @FromDate AND RR.RateDate < @ToNext
      AND (@RoomTypeID = 0 OR RR.RoomTypeID = @RoomTypeID)
    GROUP BY x.RateCode, CAST(RR.RateDate AS DATE);

    SELECT x.RateCode, COUNT(RR.ID) AS Cnt
    INTO #prior
    FROM #res x
    JOIN ReservationRate RR ON RR.ReservationID = x.ID
    WHERE RR.RateDate < @FromDate
      AND (@RoomTypeID = 0 OR RR.RoomTypeID = @RoomTypeID)
    GROUP BY x.RateCode;

    SELECT x.RateCode, CAST(x.DepartureDate AS DATE) AS D, SUM(x.Pax) AS Dep
    INTO #dep
    FROM #res x
    JOIN ReservationRate RR ON RR.ReservationID = x.ID
    WHERE x.IsGrp = 1
      AND x.DepartureDate >= @FromDate AND x.DepartureDate < @ToNext
      AND (@RoomTypeID = 0 OR RR.RoomTypeID = @RoomTypeID)
    GROUP BY x.RateCode, CAST(x.DepartureDate AS DATE);

    SELECT t.[Date],
           ISNULL((SELECT COUNT(b.ID) FROM BusinessBlock AS b, Room AS a
                   WHERE b.RoomID = a.ID
                     AND DATEDIFF(DAY, b.FromDateOOO, t.[Date]) >= 0
                     AND DATEDIFF(DAY, b.ToDateOOO, t.[Date]) <= 0
                     AND ((@RoomTypeID = 0 AND b.OOOStatus = 0)
                       OR (@RoomTypeID <> 0 AND a.RoomTypeID = @RoomTypeID))), 0) AS Cnt,
           dbo.fnGetRoomRevenueInHouseByDate(t.[Date], t.[Date], 1) AS FB
    INTO #perDate
    FROM (SELECT DISTINCT [Date] FROM #r) t;

    SELECT x.RateCode, CAST(x.ReservationDate AS DATE) AS D,
           SUM(dbo.GetTotalAmountRSV(x.ID, 'USD', @businessDate)) AS Amt
    INTO #acc
    FROM #res x
    WHERE x.ReservationDate >= @FromDate AND x.ReservationDate < @ToNext
      AND (@RoomTypeID = 0 OR x.RoomTypeID = @RoomTypeID)
      AND EXISTS (SELECT 1 FROM RateCode rc WHERE rc.RateCode COLLATE SQL_Latin1_General_CP1_CI_AS = x.RateCode)
    GROUP BY x.RateCode, CAST(x.ReservationDate AS DATE);

    UPDATE r SET
        VacRo = @TotalRoom - ISNULL(d.Cnt, 0),
        ResRo = ISNULL(d.Cnt, 0),
        IndPax = ISNULL(d.Ind, 0),
        GrpPax = ISNULL(d.Grp, 0),
        ArrPax = ISNULL(d.Grp, 0),
        DepPax = ISNULL(dp.Dep, 0),
        OOORo = ISNULL(pd.Cnt, 0),
        Accommodation = ISNULL(ac.Amt, 0),
        [F&B] = pd.FB
    FROM #r r
    LEFT JOIN #day d ON d.RateCode = r.RateCode AND d.D = r.D
    LEFT JOIN #dep dp ON dp.RateCode = r.RateCode AND dp.D = r.D
    LEFT JOIN #acc ac ON ac.RateCode = r.RateCode AND ac.D = r.D
    LEFT JOIN #perDate pd ON pd.[Date] = r.[Date];

    UPDATE #r SET TotalPax1 = OOORo + GrpPax, TotalPax2 = GrpPax + IndPax;

    UPDATE r SET [Accom/Person] = r.Accommodation /
        CASE WHEN c.Cum = 0 THEN 1 ELSE c.Cum END
    FROM #r r
    CROSS APPLY (
        SELECT ISNULL((SELECT p.Cnt FROM #prior p WHERE p.RateCode = r.RateCode), 0)
             + ISNULL((SELECT SUM(d2.Cnt) FROM #day d2 WHERE d2.RateCode = r.RateCode AND d2.D <= r.D), 0) AS Cum
    ) c;

    UPDATE #r SET [Total] = [F&B] + Accommodation;

    SELECT [RateCode], [DayOfWeek], [Date], [VacRo], [ResRo], [IndPax], [GrpPax], [TotalPax1], [ArrPax], [DepPax], [WaitPax], [OOORo],
           [TotalPax2], [%], [Accom/Person], [Accommodation], [F&B], [Total]
    FROM #r
    ORDER BY [RateCode], [Date];
END
GO
