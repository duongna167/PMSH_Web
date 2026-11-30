IF OBJECT_ID('dbo.spRptStatisticRoomTypeWeb', 'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptStatisticRoomTypeWeb
GO
CREATE PROCEDURE dbo.spRptStatisticRoomTypeWeb
    @FromDate DATETIME,
    @ToDate DATETIME,
    @RoomType NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @From DATE = CAST(@FromDate AS DATE);
    DECLARE @ToNext DATE = DATEADD(DAY, 1, CAST(@ToDate AS DATE));
    DECLARE @Bus DATE = CAST((SELECT TOP 1 BusinessDate FROM BusinessDate) AS DATE);

    SELECT b.ID AS RoomTypeID, b.Code, b.Description
    INTO #rt
    FROM RoomType b WITH (NOLOCK)
    WHERE b.Code <> 'H4'
      AND (@RoomType = '' OR b.ID IN (SELECT ID FROM dbo.function_string_to_table(@RoomType, ',')));

    SELECT DISTINCT a.[Date], CAST(a.[Date] AS DATE) AS D
    INTO #d
    FROM RoomInventory a WITH (NOLOCK)
    WHERE a.[Date] >= @From AND a.[Date] < @ToNext
    OPTION (RECOMPILE);

    SELECT b.RoomTypeID, CAST(b.RateDate AS DATE) AS D,
           SUM(CASE WHEN a.Status = 0 OR (a.Status = 5 AND CAST(b.RateDate AS DATE) >= @Bus) THEN a.NoOfRoom END) AS Pot,
           SUM(CASE WHEN a.Status IN (1, 2, 6) AND a.ArrivalDate <> a.DepartureDate THEN a.NoOfRoom END) AS Occ
    INTO #res
    FROM Reservation a WITH (NOLOCK)
         JOIN ReservationRate b WITH (NOLOCK) ON a.ID = b.ReservationID
         JOIN ReservationType c WITH (NOLOCK) ON a.ReservationTypeID = c.ID
         JOIN #rt rt ON rt.RoomTypeID = b.RoomTypeID
    WHERE b.RateDate >= @From AND b.RateDate < @ToNext
      AND a.MainGuest = 1 AND a.ReservationNo > 0 AND c.Deduct = 1
      AND a.Status IN (0, 1, 2, 5, 6)
    GROUP BY b.RoomTypeID, CAST(b.RateDate AS DATE)
    OPTION (RECOMPILE);

    SELECT d.RoomTypeID, CAST(d.RateDate AS DATE) AS D,
           SUM(CASE WHEN c.NoOfRoom = 0 THEN d.NoOfAdult ELSE d.NoOfAdult * c.NoOfRoom END) AS Prs
    INTO #pax
    FROM Reservation c WITH (NOLOCK)
         JOIN ReservationRate d WITH (NOLOCK) ON c.ID = d.ReservationID
         JOIN RoomType e WITH (NOLOCK) ON d.RoomTypeID = e.ID
         JOIN #rt rt ON rt.RoomTypeID = d.RoomTypeID
         JOIN ReservationType f WITH (NOLOCK) ON c.ReservationTypeID = f.ID
    WHERE d.RateDate >= @From AND d.RateDate < @ToNext
      AND c.Status NOT IN (3, 4, 7) AND e.IsPseudo <> 1
      AND DATEDIFF(DAY, c.ArrivalDate, c.DepartureDate) <> 0
    GROUP BY d.RoomTypeID, CAST(d.RateDate AS DATE)
    OPTION (RECOMPILE);

    SELECT a.RoomTypeID, CAST(c.TransactionDate AS DATE) AS D, SUM(c.Amount) AS Amt
    INTO #rev1
    FROM Reservation a WITH (NOLOCK)
         JOIN ReservationType b WITH (NOLOCK) ON a.ReservationTypeID = b.ID
         JOIN FolioDetail c WITH (NOLOCK) ON a.ID = c.OriginReservationID
         JOIN RoomType d WITH (NOLOCK) ON a.RoomTypeID = d.ID
         JOIN #rt rt ON rt.RoomTypeID = a.RoomTypeID
    WHERE c.TransactionDate >= @From AND c.TransactionDate < @ToNext
      AND c.TransactionDate < @Bus
      AND a.Status NOT IN (3, 4, 7) AND b.Deduct = 1
      AND c.TransactionGroupID = 6 AND c.Status = 0 AND c.IsSplit = 0
    GROUP BY a.RoomTypeID, CAST(c.TransactionDate AS DATE)
    OPTION (RECOMPILE);

    SELECT a.RoomTypeID, CAST(c.RateDate AS DATE) AS D, SUM(c.RoomRevenueBeforeTax) AS Amt
    INTO #rev2
    FROM Reservation a WITH (NOLOCK)
         JOIN ReservationType b WITH (NOLOCK) ON a.ReservationTypeID = b.ID
         JOIN ReservationRate c WITH (NOLOCK) ON a.ID = c.ReservationID
         JOIN RoomType d WITH (NOLOCK) ON c.RoomTypeID = d.ID
         JOIN #rt rt ON rt.RoomTypeID = c.RoomTypeID
    WHERE c.RateDate >= @From AND c.RateDate < @ToNext
      AND c.RateDate >= @Bus
      AND d.Code <> 'XXX' AND d.IsPseudo <> 1
      AND a.Status NOT IN (3, 4, 7) AND a.MainGuest = 1 AND a.ReservationNo > 0 AND b.Deduct = 1
    GROUP BY a.RoomTypeID, CAST(c.RateDate AS DATE)
    OPTION (RECOMPILE);

    SELECT d.[Date] AS [Date],
           rt.Code AS [Room Type],
           rt.Description AS [Description],
           CAST(ISNULL(r.Pot, 0) AS INT) AS [Potential Rms],
           CAST(ISNULL(r.Occ, 0) AS INT) AS [Rms Occ],
           CAST(ISNULL(p.Prs, 0) AS INT) AS [Prs],
           CAST(ISNULL(
               CASE WHEN v1.Amt IS NULL AND v2.Amt IS NULL THEN NULL
                    ELSE ISNULL(v1.Amt, 0) + ISNULL(v2.Amt, 0) END, 0) AS DECIMAL(38, 0)) AS [Room Revenue]
    FROM #d d
         CROSS JOIN #rt rt
         LEFT JOIN #res r ON r.RoomTypeID = rt.RoomTypeID AND r.D = d.D
         LEFT JOIN #pax p ON p.RoomTypeID = rt.RoomTypeID AND p.D = d.D
         LEFT JOIN #rev1 v1 ON v1.RoomTypeID = rt.RoomTypeID AND v1.D = d.D
         LEFT JOIN #rev2 v2 ON v2.RoomTypeID = rt.RoomTypeID AND v2.D = d.D
    ORDER BY d.[Date], rt.Code;
END
GO
