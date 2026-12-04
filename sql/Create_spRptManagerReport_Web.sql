-- Create the stub on first deployment so ALTER works on SQL Server 2014
-- and preserves the existing procedure's permissions.
IF OBJECT_ID(N'dbo.spRptManagerReport_Web', N'P') IS NULL
    EXEC(N'CREATE PROCEDURE dbo.spRptManagerReport_Web AS RETURN 0;');
GO
ALTER PROCEDURE [dbo].[spRptManagerReport_Web]
    @BusinessDate        DATETIME,
    @CurrentBusinessDate DATETIME,
    @LastBusinessDate    DATETIME,
    @Tomorrow            DATETIME,
    @TomorrowLastYear    DATETIME,
    @FirstDateYEAR       DATETIME,
    @Currency            VARCHAR(3)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @BD_Start     DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @BusinessDate), 0);
    DECLARE @BD_Next      DATETIME = DATEADD(DAY, 1, @BD_Start);
    DECLARE @BD_MStart    DATETIME = DATEFROMPARTS(YEAR(@BD_Start), MONTH(@BD_Start), 1);
    DECLARE @BD_MNext     DATETIME = DATEADD(MONTH, 1, @BD_MStart);
    DECLARE @BD_YStart    DATETIME = DATEFROMPARTS(YEAR(@BD_Start), 1, 1);
    DECLARE @BD_YNext     DATETIME = DATEADD(YEAR, 1, @BD_YStart);

    DECLARE @BDm1_Start   DATETIME = DATEADD(DAY, -1, @BD_Start);
    DECLARE @BDm1_Next    DATETIME = @BD_Start;
    DECLARE @BDm1_MStart  DATETIME = DATEFROMPARTS(YEAR(@BDm1_Start), MONTH(@BDm1_Start), 1);
    DECLARE @BDm1_MNext   DATETIME = DATEADD(MONTH, 1, @BDm1_MStart);
    DECLARE @BDm1_YStart  DATETIME = DATEFROMPARTS(YEAR(@BDm1_Start), 1, 1);
    DECLARE @BDm1_YNext   DATETIME = DATEADD(YEAR, 1, @BDm1_YStart);

    DECLARE @CBD_Start    DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @CurrentBusinessDate), 0);
    DECLARE @CBD_Next     DATETIME = DATEADD(DAY, 1, @CBD_Start);
    DECLARE @CBD_MStart   DATETIME = DATEFROMPARTS(YEAR(@CBD_Start), MONTH(@CBD_Start), 1);
    DECLARE @CBD_MNext    DATETIME = DATEADD(MONTH, 1, @CBD_MStart);
    DECLARE @CBD_YStart   DATETIME = DATEFROMPARTS(YEAR(@CBD_Start), 1, 1);
    DECLARE @CBD_YNext     DATETIME = DATEADD(YEAR, 1, @CBD_YStart);

    DECLARE @CBDLY_Start  DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, DATEADD(YEAR, -1, @CurrentBusinessDate)), 0);
    DECLARE @CBDLY_Next   DATETIME = DATEADD(DAY, 1, @CBDLY_Start);

    DECLARE @LBD_Start    DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @LastBusinessDate), 0);
    DECLARE @LBD_Next     DATETIME = DATEADD(DAY, 1, @LBD_Start);
    DECLARE @LBD_MStart   DATETIME = DATEFROMPARTS(YEAR(@LBD_Start), MONTH(@LBD_Start), 1);
    DECLARE @LBD_MNext    DATETIME = DATEADD(MONTH, 1, @LBD_MStart);
    DECLARE @LBD_YStart   DATETIME = DATEFROMPARTS(YEAR(@LBD_Start), 1, 1);
    DECLARE @LBD_YNext    DATETIME = DATEADD(YEAR, 1, @LBD_YStart);

    DECLARE @LBDm1_Start  DATETIME = DATEADD(DAY, -1, @LBD_Start);
    DECLARE @LBDm1_Next   DATETIME = @LBD_Start;
    DECLARE @LBDm1_MStart DATETIME = DATEFROMPARTS(YEAR(@LBDm1_Start), MONTH(@LBDm1_Start), 1);
    DECLARE @LBDm1_MNext  DATETIME = DATEADD(MONTH, 1, @LBDm1_MStart);
    DECLARE @LBDm1_YStart DATETIME = DATEFROMPARTS(YEAR(@LBDm1_Start), 1, 1);
    DECLARE @LBDm1_YNext  DATETIME = DATEADD(YEAR, 1, @LBDm1_YStart);

    DECLARE @TMR_Start    DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @Tomorrow), 0);
    DECLARE @TMR_Next     DATETIME = DATEADD(DAY, 1, @TMR_Start);
    DECLARE @TMR_MStart   DATETIME = DATEFROMPARTS(YEAR(@TMR_Start), MONTH(@TMR_Start), 1);
    DECLARE @TMR_MNext    DATETIME = DATEADD(MONTH, 1, @TMR_MStart);
    DECLARE @TMR_YStart   DATETIME = DATEFROMPARTS(YEAR(@TMR_Start), 1, 1);
    DECLARE @TMR_YNext    DATETIME = DATEADD(YEAR, 1, @TMR_YStart);

    DECLARE @TMR6_Start   DATETIME = DATEADD(DAY, 6, @TMR_Start);
    DECLARE @TMR6_Next    DATETIME = DATEADD(DAY, 7, @TMR_Start);
    DECLARE @TMR30_Start  DATETIME = DATEADD(DAY, 30, @TMR_Start);
    DECLARE @TMR30_Next   DATETIME = DATEADD(DAY, 31, @TMR_Start);
    DECLARE @TMR365_Start DATETIME = DATEADD(DAY, 365, @TMR_Start);
    DECLARE @TMR365_Next  DATETIME = DATEADD(DAY, 366, @TMR_Start);

    DECLARE @TMRLY_Start  DATETIME = DATEADD(DAY, DATEDIFF(DAY, 0, @TomorrowLastYear), 0);
    DECLARE @TMRLY_Next   DATETIME = DATEADD(DAY, 1, @TMRLY_Start);
    DECLARE @TMRLY_MStart DATETIME = DATEFROMPARTS(YEAR(@TMRLY_Start), MONTH(@TMRLY_Start), 1);
    DECLARE @TMRLY_MNext  DATETIME = DATEADD(MONTH, 1, @TMRLY_MStart);
    DECLARE @TMRLY_YStart DATETIME = DATEFROMPARTS(YEAR(@TMRLY_Start), 1, 1);
    DECLARE @TMRLY_YNext  DATETIME = DATEADD(YEAR, 1, @TMRLY_YStart);

    DECLARE @MinYearStart DATETIME = @LBDm1_YStart;
    IF @LBD_YStart < @MinYearStart SET @MinYearStart = @LBD_YStart;
    IF @TMRLY_YStart < @MinYearStart SET @MinYearStart = @TMRLY_YStart;

    DECLARE @Rpt TABLE (
        ID           INT,
        Code         INT NOT NULL PRIMARY KEY CLUSTERED,
        ItemName     NVARCHAR(500),
        CurrentDay   DECIMAL(18, 2),
        CurrentMonth DECIMAL(18, 2),
        CurrentYear  DECIMAL(18, 2),
        LastDay      DECIMAL(18, 2),
        LastMonth    DECIMAL(18, 2),
        LastYear     DECIMAL(18, 2),
        Sequence     INT,
        GroupBy      INT
    );

    INSERT INTO @Rpt (ID, Code, ItemName, CurrentDay, CurrentMonth, CurrentYear, LastDay, LastMonth, LastYear, Sequence, GroupBy)
    SELECT ID, Code, ItemName, CurrentDay, CurrentMonth, CurrentYear, LastDay, LastMonth, LastYear, Sequence, GroupBy
    FROM dbo.RptManagerReport WITH (NOLOCK);

    DECLARE @CntRoomType BIGINT = (SELECT COUNT(*) FROM dbo.RoomType WITH (NOLOCK));
    DECLARE @CntMarket   BIGINT = (SELECT COUNT(*) FROM dbo.Market WITH (NOLOCK));

    DECLARE @Hist_NoOfRoom_LBDm1  BIGINT = 0, @Hist_NoOfRoom_LBD  BIGINT = 0;
    DECLARE @Hist_NoOfAdult_LBDm1 BIGINT = 0, @Hist_NoOfAdult_LBD BIGINT = 0;
    DECLARE @Hist_Children3_LBDm1 BIGINT = 0, @Hist_Children3_LBD BIGINT = 0;
    DECLARE @Hist_Persons4_LBDm1  BIGINT = 0, @Hist_Persons4_LBD  BIGINT = 0;
    DECLARE @Hist_Child1_LBDm1    BIGINT = 0, @Hist_Child1_LBD    BIGINT = 0;
    DECLARE @Hist_Child2_LBDm1    BIGINT = 0, @Hist_Child2_LBD    BIGINT = 0;
    DECLARE @Hist_CntID_LBDm1     BIGINT = 0, @Hist_CntID_LBD     BIGINT = 0;

    SELECT
        @Hist_NoOfRoom_LBDm1  = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(a.NoOfRoom AS BIGINT) ELSE 0 END), 0),
        @Hist_NoOfAdult_LBDm1 = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(a.NoOfAdult AS BIGINT) ELSE 0 END), 0),
        @Hist_Children3_LBDm1 = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 AS BIGINT) ELSE 0 END), 0),
        @Hist_Persons4_LBDm1  = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 AS BIGINT) ELSE 0 END), 0),
        @Hist_Child1_LBDm1    = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(a.NoOfChild1 AS BIGINT) ELSE 0 END), 0),
        @Hist_Child2_LBDm1    = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(a.NoOfChild2 AS BIGINT) ELSE 0 END), 0),
        @Hist_CntID_LBDm1     = ISNULL(SUM(CASE WHEN a.DepartureDate < @LBDm1_Next THEN CAST(1 AS BIGINT) ELSE 0 END), 0),
        @Hist_NoOfRoom_LBD    = ISNULL(SUM(CAST(a.NoOfRoom AS BIGINT)), 0),
        @Hist_NoOfAdult_LBD   = ISNULL(SUM(CAST(a.NoOfAdult AS BIGINT)), 0),
        @Hist_Children3_LBD   = ISNULL(SUM(CAST(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 AS BIGINT)), 0),
        @Hist_Persons4_LBD    = ISNULL(SUM(CAST(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 AS BIGINT)), 0),
        @Hist_Child1_LBD      = ISNULL(SUM(CAST(a.NoOfChild1 AS BIGINT)), 0),
        @Hist_Child2_LBD      = ISNULL(SUM(CAST(a.NoOfChild2 AS BIGINT)), 0),
        @Hist_CntID_LBD       = ISNULL(COUNT_BIG(a.ID), 0)
    FROM dbo.Reservation a WITH (NOLOCK)
    WHERE a.DepartureDate < @LBD_Next;


    CREATE TABLE #FolioDaily (
        TransactionDate    DATETIME NOT NULL,
        TransactionGroupID INT,
        PostType           INT,
        RowState           INT,
        Amount             DECIMAL(38, 3)
    );

    CREATE TABLE #RevByRes (
        OriginReservationID INT,
        TransactionGroupID  INT,
        Amt_BDm1Day    DECIMAL(38, 3),
        Amt_BDMonth    DECIMAL(38, 3),
        Amt_BDm1Month  DECIMAL(38, 3),
        Amt_BDm1Year   DECIMAL(38, 3),
        Amt_LBDDay     DECIMAL(38, 3),
        Amt_LBDMonth   DECIMAL(38, 3),
        Amt_LBDYear    DECIMAL(38, 3)
    );

    INSERT INTO #FolioDaily (TransactionDate, TransactionGroupID, PostType, RowState, Amount)
    SELECT
        DATEADD(DAY, DATEDIFF(DAY, 0, b.TransactionDate), 0),
        b.TransactionGroupID,
        b.PostType,
        b.RowState,
        SUM(b.Amount)
    FROM dbo.FolioDetail b WITH (NOLOCK)
    WHERE b.[Status] = 0
      AND b.TransactionDate >= @MinYearStart
      AND b.TransactionDate >= @BDm1_YStart
      AND b.TransactionDate < @BDm1_Next
      AND b.TransactionGroupID <> 8
      AND ((b.PostType = 3 AND b.RowState = 2) OR (b.PostType IN (1, 2) AND b.RowState = 1))      AND (b.CurrencyID = @Currency OR b.CurrencyID = N'' OR b.CurrencyID IS NULL)
    GROUP BY
        DATEADD(DAY, DATEDIFF(DAY, 0, b.TransactionDate), 0),
        b.TransactionGroupID,
        b.PostType,
        b.RowState;

    -- Postings in the same interval contribute to the same report periods.
    ;WITH RevenueBoundaries AS (
        SELECT BoundaryDate
        FROM (VALUES (@BDm1_Start), (@BDm1_Next), (@BD_MStart), (@BD_MNext), (@BD_Next),
                     (@BDm1_MStart), (@BDm1_MNext), (@BDm1_YStart), (@BDm1_YNext),
                     (@LBD_Start), (@LBD_Next), (@LBD_MStart), (@LBD_MNext), (@LBD_YStart), (@LBD_YNext)) AS v (BoundaryDate)
        GROUP BY BoundaryDate
    ), RevenueIntervals AS (
        SELECT BoundaryDate AS StartDate, LEAD(BoundaryDate) OVER (ORDER BY BoundaryDate) AS EndDate
        FROM RevenueBoundaries
    ), RevenueByInterval AS (
        SELECT b.OriginReservationID, b.TransactionGroupID, period.StartDate AS TransactionDate,
               SUM(CAST(b.Amount AS DECIMAL(18, 3))) AS Amount
        FROM RevenueIntervals period
        INNER JOIN dbo.FolioDetail b WITH (NOLOCK)
            ON b.TransactionDate >= period.StartDate AND b.TransactionDate < period.EndDate
        WHERE b.[Status] = 0
          AND b.TransactionDate >= @MinYearStart
          AND (b.CurrencyID = @Currency OR b.CurrencyID = N'' OR b.CurrencyID IS NULL)
          AND b.IsSplit = 0
          AND b.TransactionGroupID IN (1, 2, 3, 4, 6)
          AND ((period.StartDate >= @BDm1_YStart AND period.StartDate < @BDm1_Next)
            OR (period.StartDate >= @BD_MStart AND period.StartDate < @BD_Next)
            OR (period.StartDate >= @LBD_YStart AND period.StartDate < @LBD_Next))
        GROUP BY b.OriginReservationID, b.TransactionGroupID, period.StartDate
    )
    INSERT INTO #RevByRes (OriginReservationID, TransactionGroupID,
        Amt_BDm1Day, Amt_BDMonth, Amt_BDm1Month, Amt_BDm1Year, Amt_LBDDay, Amt_LBDMonth, Amt_LBDYear)
    SELECT
        b.OriginReservationID,
        b.TransactionGroupID,
        SUM(CASE WHEN b.TransactionDate >= @BDm1_Start AND b.TransactionDate < @BDm1_Next THEN b.Amount ELSE 0 END),
        SUM(CASE WHEN b.TransactionDate >= @BD_MStart AND b.TransactionDate < @BD_MNext AND b.TransactionDate < @BD_Next THEN b.Amount ELSE 0 END),
        SUM(CASE WHEN b.TransactionDate >= @BDm1_MStart AND b.TransactionDate < @BDm1_MNext AND b.TransactionDate < @BDm1_Next THEN b.Amount ELSE 0 END),
        SUM(CASE WHEN b.TransactionDate >= @BDm1_YStart AND b.TransactionDate < @BDm1_YNext AND b.TransactionDate < @BDm1_Next THEN b.Amount ELSE 0 END),
        SUM(CASE WHEN b.TransactionDate >= @LBD_Start AND b.TransactionDate < @LBD_Next THEN b.Amount ELSE 0 END),
        SUM(CASE WHEN b.TransactionDate >= @LBD_MStart AND b.TransactionDate < @LBD_MNext AND b.TransactionDate < @LBD_Next THEN b.Amount ELSE 0 END),
        SUM(CASE WHEN b.TransactionDate >= @LBD_YStart AND b.TransactionDate < @LBD_YNext AND b.TransactionDate < @LBD_Next THEN b.Amount ELSE 0 END)
    FROM RevenueByInterval b
    GROUP BY b.OriginReservationID, b.TransactionGroupID;

    CREATE CLUSTERED INDEX IX_TmpFolioDaily_Date ON #FolioDaily (TransactionDate, TransactionGroupID);
    CREATE CLUSTERED INDEX IX_TmpRevByRes ON #RevByRes (TransactionGroupID, OriginReservationID);

    CREATE TABLE #ResRate (
        RateDate      DATETIME NOT NULL,
        ReservationID INT NOT NULL
    );
    INSERT INTO #ResRate (RateDate, ReservationID)
    SELECT rr.RateDate, rr.ReservationID
    FROM dbo.ReservationRate rr WITH (NOLOCK)
    WHERE rr.RateDate >= @MinYearStart
    UNION ALL
    SELECT rr.RateDate, rr.ReservationID
    FROM dbo.Reservation r0 WITH (NOLOCK)
    INNER JOIN dbo.ReservationRate rr WITH (NOLOCK) ON rr.ReservationID = r0.ID
    WHERE r0.ArrivalDate >= @LBDm1_YStart
      AND r0.ArrivalDate < @LBDm1_Next
      AND (rr.RateDate < @MinYearStart OR rr.RateDate IS NULL);

    CREATE CLUSTERED INDEX IX_TmpRR_Res ON #ResRate (ReservationID, RateDate);

    CREATE TABLE #ExtraResIDs (ID INT NOT NULL PRIMARY KEY CLUSTERED);
    -- Reservation eligibility includes postings outside the revenue periods.
    INSERT INTO #ExtraResIDs (ID)
    SELECT rr1.ReservationID FROM #ResRate rr1 WHERE rr1.ReservationID > 0
    UNION
    SELECT DISTINCT f1.OriginReservationID
    FROM dbo.FolioDetail f1 WITH (NOLOCK)
    WHERE f1.[Status] = 0
      AND f1.TransactionDate >= @MinYearStart
      AND (f1.CurrencyID = @Currency OR f1.CurrencyID = N'' OR f1.CurrencyID IS NULL)
      AND f1.OriginReservationID > 0
    UNION
    SELECT rc1.ReservationID FROM dbo.ReservationCancellation rc1 WITH (NOLOCK)
    WHERE rc1.CancellationDate >= @MinYearStart AND rc1.ReservationID > 0;

    CREATE TABLE #Res (
        ID                    INT NOT NULL,
        AllotmentID           INT,
        ArrivalDate           DATETIME,
        BusinessBlockID       INT,
        CheckOutDate          DATETIME,
        Country               NVARCHAR(50),
        DepartureDate         DATETIME,
        IsWalkIn              BIT,
        MainGuest             BIT,
        MarketID              INT,
        MemberNo              NVARCHAR(100),
        MemberType            NVARCHAR(100),
        NoOfAdult             INT,
        NoOfChild             INT,
        NoOfChild1            INT,
        NoOfChild2            INT,
        NoOfRoom              INT,
        NoShowStatus          INT,
        OriginalArrivalDate   DATETIME,
        OriginalDepartureDate DATETIME,
        ProfileAgentID        INT,
        ProfileCompanyID      INT,
        ProfileGroupID        INT,
        ProfileIndividualID   INT,
        ProfileSourceID       INT,
        ReservationDate       DATETIME,
        ReservationNo         NVARCHAR(60),
        ReservationTypeID     INT,
        RoomID                INT,
        RoomTypeID            INT,
        [Status]              INT,
        UpdateDate            DATETIME,
        VIPID                 INT,
        IsPseudo              BIT,
        HasBoundaryInReportMonth               BIT NOT NULL,
        HasBoundaryInReportYear                BIT NOT NULL,
        HasBoundaryInComparisonMonth           BIT NOT NULL,
        HasBoundaryInPreviousComparisonMonth   BIT NOT NULL,
        HasBoundaryInComparisonYear            BIT NOT NULL,
        HasBoundaryInPreviousComparisonYear    BIT NOT NULL
    );

    -- Record whether the arrival or departure falls in each period once per reservation.
    INSERT INTO #Res
    SELECT
        a.ID, a.AllotmentID, a.ArrivalDate, a.BusinessBlockID, a.CheckOutDate, a.Country,
        a.DepartureDate, a.IsWalkIn, a.MainGuest, a.MarketID, a.MemberNo, a.MemberType,
        a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2, a.NoOfRoom, a.NoShowStatus,
        a.OriginalArrivalDate, a.OriginalDepartureDate, a.ProfileAgentID, a.ProfileCompanyID,
        a.ProfileGroupID, a.ProfileIndividualID, a.ProfileSourceID, a.ReservationDate,
        a.ReservationNo, a.ReservationTypeID, a.RoomID, a.RoomTypeID, a.[Status],
        a.UpdateDate, a.VIPID,
        CAST(ISNULL(rt.IsPseudo, 0) AS BIT),
        CASE WHEN (dates.ArrivalDate >= @BDm1_MStart AND dates.ArrivalDate < @BDm1_MNext)
                   OR (dates.DepartureDate >= @BDm1_MStart AND dates.DepartureDate < @BDm1_MNext)
             THEN 1 ELSE 0 END,
        CASE WHEN (dates.ArrivalDate >= @BDm1_YStart AND dates.ArrivalDate < @BDm1_YNext)
                   OR (dates.DepartureDate >= @BDm1_YStart AND dates.DepartureDate < @BDm1_YNext)
             THEN 1 ELSE 0 END,
        CASE WHEN (dates.ArrivalDate >= @LBD_MStart AND dates.ArrivalDate < @LBD_MNext)
                   OR (dates.DepartureDate >= @LBD_MStart AND dates.DepartureDate < @LBD_MNext)
             THEN 1 ELSE 0 END,
        CASE WHEN (dates.ArrivalDate >= @LBDm1_MStart AND dates.ArrivalDate < @LBDm1_MNext)
                   OR (dates.DepartureDate >= @LBDm1_MStart AND dates.DepartureDate < @LBDm1_MNext)
             THEN 1 ELSE 0 END,
        CASE WHEN (dates.ArrivalDate >= @LBD_YStart AND dates.ArrivalDate < @LBD_YNext)
                   OR (dates.DepartureDate >= @LBD_YStart AND dates.DepartureDate < @LBD_YNext)
             THEN 1 ELSE 0 END,
        CASE WHEN (dates.ArrivalDate >= @LBDm1_YStart AND dates.ArrivalDate < @LBDm1_YNext)
                   OR (dates.DepartureDate >= @LBDm1_YStart AND dates.DepartureDate < @LBDm1_YNext)
             THEN 1 ELSE 0 END
    FROM dbo.Reservation a WITH (NOLOCK)
    LEFT JOIN dbo.RoomType rt WITH (NOLOCK) ON rt.ID = a.RoomTypeID
    LEFT JOIN #ExtraResIDs ex ON ex.ID = a.ID
    CROSS APPLY (VALUES (CAST(a.ArrivalDate AS DATETIME), CAST(a.DepartureDate AS DATETIME))) dates (ArrivalDate, DepartureDate)
    WHERE ex.ID IS NOT NULL
       OR a.ArrivalDate >= DATEADD(DAY, -2, @MinYearStart)
       OR a.DepartureDate >= @MinYearStart
       OR a.OriginalDepartureDate >= @MinYearStart
       OR a.ReservationDate >= @MinYearStart
       OR a.UpdateDate >= @MinYearStart
       OR a.[Status] IN (1, 6);

    CREATE UNIQUE CLUSTERED INDEX IX_Res_ID ON #Res (ID);
    CREATE NONCLUSTERED INDEX IX_TmpRes_Arr ON #Res (ArrivalDate) INCLUDE (DepartureDate, RoomTypeID, ReservationTypeID, MarketID, [Status], MainGuest, NoOfRoom, NoOfAdult, NoOfChild, NoOfChild1, NoOfChild2);
    CREATE NONCLUSTERED INDEX IX_TmpRes_Dep ON #Res (DepartureDate) INCLUDE (ArrivalDate, RoomTypeID, ReservationTypeID, MarketID, [Status], MainGuest, NoOfRoom, CheckOutDate, OriginalDepartureDate);

    -- Daily metrics use only the selected date and its previous day in each year.
    -- The cumulative room-occupancy calculation reads #ResRate directly.
    SELECT c.RateDate, a.ID, a.NoOfRoom,
           a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2,
           a.[Status], a.MainGuest, a.ArrivalDate, a.DepartureDate, a.MarketID,
           a.OriginalDepartureDate, a.Country, a.VIPID, a.BusinessBlockID,
           a.ProfileAgentID, a.ProfileCompanyID, a.ProfileGroupID, a.ProfileIndividualID,
           a.ProfileSourceID, a.MemberNo, a.MemberType, a.ReservationNo, a.RoomID, a.IsPseudo,
           a.HasBoundaryInReportMonth, a.HasBoundaryInReportYear, a.HasBoundaryInComparisonMonth,
           a.HasBoundaryInPreviousComparisonMonth, a.HasBoundaryInComparisonYear, a.HasBoundaryInPreviousComparisonYear
    INTO #Stay
    FROM #Res a
    INNER JOIN #ResRate c ON c.ReservationID = a.ID
    WHERE a.[Status] IN (1, 2, 6)
      AND a.IsPseudo = 0
      AND ((c.RateDate >= @BDm1_Start AND c.RateDate < @BD_Next)
        OR (c.RateDate >= @LBDm1_Start AND c.RateDate < @LBD_Next));
    CREATE CLUSTERED INDEX IX_Stay_Rate ON #Stay (RateDate, ID);



		DECLARE @CurrentDayOOO int
		DECLARE @CurrentMonthOOO int
		DECLARE @CurrentYearOOO int
		DECLARE @LastDayOOO int
		DECLARE @LastMonthOOO int
		DECLARE @LastYearOOO INT
		DECLARE @MONTH INT
		DECLARE @YEAR INT
		DECLARE @LastMonth INT
		DECLARE @LastYear INT
		SET @MONTH =datepart(day,@BusinessDate-1)
		SET @YEAR =DATEDIFF(day,@FirstDateYEAR,@BusinessDate)
		SET @LastMonth =datepart(day,@LastBusinessDate-1)
		SET @LastYear =DATEDIFF(day,DATEADD(YEAR,-1,@FirstDateYEAR),@LastBusinessDate)
DECLARE @TotalRooms int
SET @TotalRooms = ISNULL((select count(a.ID) as TotalPhysicalRoom FROM Room AS a WITH (NOLOCK), RoomType as b WHERE
	 a.RoomTypeID = b.ID and b.IsPseudo <> 1),0)
DECLARE @TotalRooms1 int
SET @TotalRooms1 = ISNULL((SELECT SUM(a.TotalRoom) FROM dbo.RoomInventory as a  WITH (NOLOCK), RoomType as b  WITH (NOLOCK) WHERE a.RoomTypeID = b.ID AND b.IsPseudo <> 1 AND (a.Date >= @CBDLY_Start AND a.Date < @CBDLY_Next)),0)

DECLARE @_m1 DECIMAL(38, 6) = 0;
    DECLARE @_m2 DECIMAL(38, 6) = 0;
    DECLARE @_m3 DECIMAL(38, 6) = 0;
    DECLARE @_m4 DECIMAL(38, 6) = 0;
    DECLARE @_m5 DECIMAL(38, 6) = 0;
    DECLARE @_m6 DECIMAL(38, 6) = 0;
    SELECT @_m1 = ISNULL(COUNT(DISTINCT CASE WHEN (((FROMDateOOO < @BDm1_Next)) AND (DATEDIFF(DAY,@BusinessDate-1,ToDateOOO)>=0)) THEN RoomID END), 0), @_m2 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @BDm1_MStart AND FROMDateOOO < @BDm1_MNext) OR (ToDateOOO >= @BDm1_MStart AND ToDateOOO < @BDm1_MNext))) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m3 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @BDm1_YStart AND FROMDateOOO < @BDm1_YNext) OR DATEDIFF(YEAR,@BusinessDate-1,ToDateOOO)=0)) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m4 = ISNULL(COUNT(DISTINCT CASE WHEN (((FROMDateOOO < @LBDm1_Next)) AND (DATEDIFF(DAY,@LastBusinessDate-1,ToDateOOO)>=0)) THEN RoomID END), 0), @_m5 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @LBDm1_MStart AND FROMDateOOO < @LBDm1_MNext) OR (ToDateOOO >= @LBDm1_MStart AND ToDateOOO < @LBDm1_MNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m6 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @LBDm1_YStart AND FROMDateOOO < @LBDm1_YNext) OR (ToDateOOO >= @LBDm1_YStart AND ToDateOOO < @LBDm1_YNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM BusinessBlock WITH (NOLOCK)
    WHERE (OOOStatus = 1) AND (RoomID > 0) AND ((((FROMDateOOO < @BDm1_Next)) AND (DATEDIFF(DAY,@BusinessDate-1,ToDateOOO)>=0)) OR ((((FROMDateOOO >= @BDm1_MStart AND FROMDateOOO < @BDm1_MNext) OR (ToDateOOO >= @BDm1_MStart AND ToDateOOO < @BDm1_MNext))) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) OR ((((FROMDateOOO >= @BDm1_YStart AND FROMDateOOO < @BDm1_YNext) OR DATEDIFF(YEAR,@BusinessDate-1,ToDateOOO)=0)) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) OR (((FROMDateOOO < @LBDm1_Next)) AND (DATEDIFF(DAY,@LastBusinessDate-1,ToDateOOO)>=0)) OR ((((FROMDateOOO >= @LBDm1_MStart AND FROMDateOOO < @LBDm1_MNext) OR (ToDateOOO >= @LBDm1_MStart AND ToDateOOO < @LBDm1_MNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))) OR ((((FROMDateOOO >= @LBDm1_YStart AND FROMDateOOO < @LBDm1_YNext) OR (ToDateOOO >= @LBDm1_YStart AND ToDateOOO < @LBDm1_YNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))));
    UPDATE  @Rpt
SET		CurrentDay  = @TotalRooms,
		CurrentMonth= @TotalRooms*@MONTH,
		CurrentYear = @TotalRooms*@YEAR,
		LastDay		= @TotalRooms1,
		LastMonth	= @TotalRooms1*@LastMonth,
		LastYear	= @TotalRooms1*@LastYear
WHERE   Code = 1
SET @CurrentDayOOO	= @_m1
SET @CurrentMonthOOO= @_m2
SET @CurrentYearOOO = @_m3
SET @LastDayOOO		= @_m4
SET @LastMonthOOO	= @_m5
SET @LastYearOOO	= @_m6

DECLARE @_m7 DECIMAL(38, 6) = 0;
    DECLARE @_m8 DECIMAL(38, 6) = 0;
    DECLARE @_m9 DECIMAL(38, 6) = 0;
    DECLARE @_m10 DECIMAL(38, 6) = 0;
    DECLARE @_m11 DECIMAL(38, 6) = 0;
    DECLARE @_m12 DECIMAL(38, 6) = 0;
    SELECT @_m7 = ISNULL(SUM(CASE WHEN (((rr.RateDate >= @BDm1_Start AND rr.RateDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m8 = ISNULL(SUM(CASE WHEN (((rr.RateDate >= @BD_MStart AND rr.RateDate < @BD_MNext)) AND ((rr.RateDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m9 = ISNULL(SUM(CASE WHEN (((rr.RateDate >= @BDm1_YStart AND rr.RateDate < @BDm1_YNext)) AND ((rr.RateDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m10 = ISNULL(SUM(CASE WHEN (((rr.RateDate >= @LBDm1_Start AND rr.RateDate < @LBDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m11 = ISNULL(SUM(CASE WHEN (((rr.RateDate >= @LBDm1_MStart AND rr.RateDate < @LBDm1_MNext)) AND (DATEDIFF(DAY,rr.RateDate,@LastBusinessDate-1) > = 0)) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m12 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBDm1_YStart AND a.ArrivalDate < @LBDm1_YNext)) AND ((a.ArrivalDate < @LBDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a
    INNER JOIN #ResRate rr ON rr.ReservationID = a.ID
    WHERE (a.status IN (1,2,6)) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND ((((rr.RateDate >= @BDm1_Start AND rr.RateDate < @BDm1_Next))) OR (((rr.RateDate >= @BD_MStart AND rr.RateDate < @BD_MNext)) AND ((rr.RateDate < @BDm1_Next))) OR (((rr.RateDate >= @BDm1_YStart AND rr.RateDate < @BDm1_YNext)) AND ((rr.RateDate < @BDm1_Next))) OR (((rr.RateDate >= @LBDm1_Start AND rr.RateDate < @LBDm1_Next))) OR (((rr.RateDate >= @LBDm1_MStart AND rr.RateDate < @LBDm1_MNext)) AND (DATEDIFF(DAY,rr.RateDate,@LastBusinessDate-1) > = 0)) OR (((a.ArrivalDate >= @LBDm1_YStart AND a.ArrivalDate < @LBDm1_YNext)) AND ((a.ArrivalDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m7 ,
		CurrentMonth= @_m8,
		CurrentYear =  @_m9 ,
		LastDay		= @_m10,
		LastMonth	= @_m11,
		LastYear	= @_m12
WHERE	Code = 2

UPDATE  @Rpt
SET		CurrentDay  = @TotalRooms
					- @CurrentDayOOO,
		CurrentMonth= (@TotalRooms * @MONTH)
					- @CurrentMonthOOO,
		CurrentYear = (@TotalRooms * @YEAR)
					 - @CurrentYearOOO,
		LastDay		= @TotalRooms1
				- @LastDayOOO,
		LastMonth	= (@TotalRooms1 * @LastMonth)
					- @LastMonthOOO,
		LastYear	= (@TotalRooms1 * @LastYear)
					- @LastYearOOO
WHERE   Code = 3

DECLARE @_r13_1_CurrentDay DECIMAL(18, 2) = 0, @_r13_1_CurrentMonth DECIMAL(18, 2) = 0, @_r13_1_CurrentYear DECIMAL(18, 2) = 0, @_r13_1_LastDay DECIMAL(18, 2) = 0, @_r13_1_LastMonth DECIMAL(18, 2) = 0, @_r13_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r13_1_CurrentDay = ISNULL(CurrentDay, 0), @_r13_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r13_1_CurrentYear = ISNULL(CurrentYear, 0), @_r13_1_LastDay = ISNULL(LastDay, 0), @_r13_1_LastMonth = ISNULL(LastMonth, 0), @_r13_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r13_2_CurrentDay DECIMAL(18, 2) = 0, @_r13_2_CurrentMonth DECIMAL(18, 2) = 0, @_r13_2_CurrentYear DECIMAL(18, 2) = 0, @_r13_2_LastDay DECIMAL(18, 2) = 0, @_r13_2_LastMonth DECIMAL(18, 2) = 0, @_r13_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r13_2_CurrentDay = ISNULL(CurrentDay, 0), @_r13_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r13_2_CurrentYear = ISNULL(CurrentYear, 0), @_r13_2_LastDay = ISNULL(LastDay, 0), @_r13_2_LastMonth = ISNULL(LastMonth, 0), @_r13_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    UPDATE  @Rpt
SET		CurrentDay  = @_r13_1_CurrentDay
					- @_r13_2_CurrentDay,
		CurrentMonth= @_r13_1_CurrentMonth
					- @_r13_2_CurrentMonth,
		CurrentYear = @_r13_1_CurrentYear
					- @_r13_2_CurrentYear,
		LastDay		= @_r13_1_LastDay
					- @_r13_2_LastDay,
		LastMonth	= @_r13_1_LastMonth
					- @_r13_2_LastMonth,
		LastYear	= @_r13_1_LastYear
					- @_r13_2_LastYear
WHERE   Code = 4

DECLARE @_r14_1_CurrentDay DECIMAL(18, 2) = 0, @_r14_1_CurrentMonth DECIMAL(18, 2) = 0, @_r14_1_CurrentYear DECIMAL(18, 2) = 0, @_r14_1_LastDay DECIMAL(18, 2) = 0, @_r14_1_LastMonth DECIMAL(18, 2) = 0, @_r14_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r14_1_CurrentDay = ISNULL(CurrentDay, 0), @_r14_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r14_1_CurrentYear = ISNULL(CurrentYear, 0), @_r14_1_LastDay = ISNULL(LastDay, 0), @_r14_1_LastMonth = ISNULL(LastMonth, 0), @_r14_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r14_2_CurrentDay DECIMAL(18, 2) = 0, @_r14_2_CurrentMonth DECIMAL(18, 2) = 0, @_r14_2_CurrentYear DECIMAL(18, 2) = 0, @_r14_2_LastDay DECIMAL(18, 2) = 0, @_r14_2_LastMonth DECIMAL(18, 2) = 0, @_r14_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r14_2_CurrentDay = ISNULL(CurrentDay, 0), @_r14_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r14_2_CurrentYear = ISNULL(CurrentYear, 0), @_r14_2_LastDay = ISNULL(LastDay, 0), @_r14_2_LastMonth = ISNULL(LastMonth, 0), @_r14_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    UPDATE  @Rpt
SET		CurrentDay  = @_r14_1_CurrentDay
					- @_r14_2_CurrentDay
					- @CurrentDayOOO,
		CurrentMonth= @_r14_1_CurrentMonth
					- @_r14_2_CurrentMonth
					- @CurrentMonthOOO,
		CurrentYear = @_r14_1_CurrentYear
					- @_r14_2_CurrentYear
					- @CurrentYearOOO,
		LastDay		= @_r14_1_LastDay
					- @_r14_2_LastDay
					- @LastDayOOO,
		LastMonth	= @_r14_1_LastMonth
					- @_r14_2_LastMonth
					- @LastMonthOOO,
		LastYear	= @_r14_1_LastYear
					- @_r14_2_LastYear
					- @LastYearOOO
WHERE   Code = 5

DECLARE @_m15 DECIMAL(38, 6) = 0;
    DECLARE @_m16 DECIMAL(38, 6) = 0;
    SELECT @_m15 = ISNULL(SUM(CASE WHEN ((a.MarketID=m.ID) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m16 = ISNULL(SUM(CASE WHEN ((a.MarketID=m.ID) AND ((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK), Market m WITH (NOLOCK)
    WHERE (a.MainGuest = 1) AND (( m.MarketTypeID = 1)) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND (((a.MarketID=m.ID) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR ((a.MarketID=m.ID) AND ((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m17 DECIMAL(38, 6) = 0;
    DECLARE @_m18 DECIMAL(38, 6) = 0;
    DECLARE @_m19 DECIMAL(38, 6) = 0;
    SELECT @_m17 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 1)) AND (a.status in (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m18 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (m.GroupType = 3) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m19 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1) AND a.IsPseudo <> 1 AND a.status in (1,2,6) AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 1)) AND (a.status in (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (m.GroupType = 3) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1) AND a.IsPseudo <> 1 AND a.status in (1,2,6) AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET		CurrentDay  = @_m15,
		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom)
							  FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK),Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1)
							  AND a.IsPseudo <> 1
							  AND a.status in (1,2,6)
							  AND (a.HasBoundaryInReportMonth = 1)
							  AND ((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next))), 0),
		CurrentYear = @_m17,
		LastDay		= @_m16,
		LastMonth	= @_m18,
		LastYear	= ((@CntRoomType * @CntMarket) * @Hist_NoOfRoom_LBDm1 + @_m19)
WHERE Code = 6

DECLARE @_m20 DECIMAL(38, 6) = 0;
    DECLARE @_m21 DECIMAL(38, 6) = 0;
    SELECT @_m20 = ISNULL(SUM(CASE WHEN ((a.status in (1,2,6,8)) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m21 = ISNULL(SUM(CASE WHEN ((a.status in (1,2,6)) AND ((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK), Market m WITH (NOLOCK)
    WHERE (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.IsPseudo <> 1) AND (((a.status in (1,2,6,8)) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR ((a.status in (1,2,6)) AND ((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m22 DECIMAL(38, 6) = 0;
    DECLARE @_m23 DECIMAL(38, 6) = 0;
    DECLARE @_m24 DECIMAL(38, 6) = 0;
    DECLARE @_m25 DECIMAL(38, 6) = 0;
    SELECT @_m22 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m23 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.status in (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m24 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m25 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15) AND a.IsPseudo <> 1 AND a.status in (1,2,6) AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.status in (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.MarketID=m.ID) AND (( m.MarketTypeID = 15)) AND (a.IsPseudo <> 1) AND (a.status in (1,2,6)) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15) AND a.IsPseudo <> 1 AND a.status in (1,2,6) AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET		CurrentDay  = @_m20,
		CurrentMonth= @_m22,
		CurrentYear = @_m23,
		LastDay		= @_m21,
		LastMonth	= @_m24,
		LastYear	= ((@CntRoomType * @CntMarket) * @Hist_NoOfRoom_LBDm1 + @_m25)
WHERE Code = 7

DECLARE @_r26_2_CurrentDay DECIMAL(18, 2) = 0, @_r26_2_CurrentMonth DECIMAL(18, 2) = 0, @_r26_2_CurrentYear DECIMAL(18, 2) = 0, @_r26_2_LastDay DECIMAL(18, 2) = 0, @_r26_2_LastMonth DECIMAL(18, 2) = 0, @_r26_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r26_2_CurrentDay = ISNULL(CurrentDay, 0), @_r26_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r26_2_CurrentYear = ISNULL(CurrentYear, 0), @_r26_2_LastDay = ISNULL(LastDay, 0), @_r26_2_LastMonth = ISNULL(LastMonth, 0), @_r26_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    UPDATE  @Rpt
SET		CurrentDay  =	@_r26_2_CurrentDay -
						ISNULL((SELECT SUM(Currentday) FROM @Rpt WHERE Code IN (6,7)),0),
		CurrentMonth =	@_r26_2_CurrentMonth -
						ISNULL((SELECT SUM(CurrentMonth) FROM @Rpt WHERE Code IN (6,7)),0),
		CurrentYear =	@_r26_2_CurrentYear -
						ISNULL((SELECT SUM(CurrentYear) FROM @Rpt WHERE Code IN (6,7)),0),
		LastDay		=	@_r26_2_LastDay -
						ISNULL((SELECT SUM(LastDay) FROM @Rpt WHERE Code IN (6,7)),0),
		LastMonth	=	@_r26_2_LastMonth -
						ISNULL((SELECT SUM(LastMonth) FROM @Rpt WHERE Code IN (6,7)),0),
		LastYear	=	@_r26_2_LastYear -
						ISNULL((SELECT SUM(LastYear) FROM @Rpt WHERE Code IN (6,7)),0)
WHERE Code = 8

DECLARE @_r27_2_CurrentDay DECIMAL(18, 2) = 0, @_r27_2_CurrentMonth DECIMAL(18, 2) = 0, @_r27_2_CurrentYear DECIMAL(18, 2) = 0, @_r27_2_LastDay DECIMAL(18, 2) = 0, @_r27_2_LastMonth DECIMAL(18, 2) = 0, @_r27_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r27_2_CurrentDay = ISNULL(CurrentDay, 0), @_r27_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r27_2_CurrentYear = ISNULL(CurrentYear, 0), @_r27_2_LastDay = ISNULL(LastDay, 0), @_r27_2_LastMonth = ISNULL(LastMonth, 0), @_r27_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    DECLARE @_r27_7_CurrentDay DECIMAL(18, 2) = 0, @_r27_7_CurrentMonth DECIMAL(18, 2) = 0, @_r27_7_CurrentYear DECIMAL(18, 2) = 0, @_r27_7_LastDay DECIMAL(18, 2) = 0, @_r27_7_LastMonth DECIMAL(18, 2) = 0, @_r27_7_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r27_7_CurrentDay = ISNULL(CurrentDay, 0), @_r27_7_CurrentMonth = ISNULL(CurrentMonth, 0), @_r27_7_CurrentYear = ISNULL(CurrentYear, 0), @_r27_7_LastDay = ISNULL(LastDay, 0), @_r27_7_LastMonth = ISNULL(LastMonth, 0), @_r27_7_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 7;
    UPDATE  @Rpt
SET		CurrentDay  =	@_r27_2_CurrentDay -
						@_r27_7_CurrentDay,
		CurrentMonth =	@_r27_2_CurrentMonth -
						@_r27_7_CurrentMonth,
		CurrentYear =	@_r27_2_CurrentYear -
						@_r27_7_CurrentYear,
		LastDay		=	@_r27_2_LastDay -
						@_r27_7_LastDay,
		LastMonth	=	@_r27_2_LastMonth -
						@_r27_7_LastMonth,
		LastYear	=	@_r27_2_LastYear -
						@_r27_7_LastYear
WHERE Code = 9

DECLARE @_r28_2_CurrentDay DECIMAL(18, 2) = 0, @_r28_2_CurrentMonth DECIMAL(18, 2) = 0, @_r28_2_CurrentYear DECIMAL(18, 2) = 0, @_r28_2_LastDay DECIMAL(18, 2) = 0, @_r28_2_LastMonth DECIMAL(18, 2) = 0, @_r28_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r28_2_CurrentDay = ISNULL(CurrentDay, 0), @_r28_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r28_2_CurrentYear = ISNULL(CurrentYear, 0), @_r28_2_LastDay = ISNULL(LastDay, 0), @_r28_2_LastMonth = ISNULL(LastMonth, 0), @_r28_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    DECLARE @_r28_6_CurrentDay DECIMAL(18, 2) = 0, @_r28_6_CurrentMonth DECIMAL(18, 2) = 0, @_r28_6_CurrentYear DECIMAL(18, 2) = 0, @_r28_6_LastDay DECIMAL(18, 2) = 0, @_r28_6_LastMonth DECIMAL(18, 2) = 0, @_r28_6_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r28_6_CurrentDay = ISNULL(CurrentDay, 0), @_r28_6_CurrentMonth = ISNULL(CurrentMonth, 0), @_r28_6_CurrentYear = ISNULL(CurrentYear, 0), @_r28_6_LastDay = ISNULL(LastDay, 0), @_r28_6_LastMonth = ISNULL(LastMonth, 0), @_r28_6_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 6;
    UPDATE  @Rpt
SET		CurrentDay  =	@_r28_2_CurrentDay -
						@_r28_6_CurrentDay,
		CurrentMonth =	@_r28_2_CurrentMonth -
						@_r28_6_CurrentMonth,
		CurrentYear =	@_r28_2_CurrentYear -
						@_r28_6_CurrentYear,
		LastDay		=	@_r28_2_LastDay -
						@_r28_6_LastDay,
		LastMonth	=	@_r28_2_LastMonth -
						@_r28_6_LastMonth,
		LastYear	=	@_r28_2_LastYear -
						@_r28_6_LastYear
WHERE Code = 10

DECLARE @_m29 DECIMAL(38, 6) = 0;
    DECLARE @_m30 DECIMAL(38, 6) = 0;
    SELECT @_m29 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BD_Start AND a.RateDate < @BD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m30 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (a.status NOT IN (3,4,7)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND ((((a.RateDate >= @BD_Start AND a.RateDate < @BD_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m31 DECIMAL(38, 6) = 0;
    DECLARE @_m32 DECIMAL(38, 6) = 0;
    DECLARE @_m33 DECIMAL(38, 6) = 0;
    DECLARE @_m34 DECIMAL(38, 6) = 0;
    SELECT @_m31 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (a.status NOT IN (3,4,7)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m32 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status NOT IN (3,4,7)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND (((a.ArrivalDate >= @BD_YStart AND a.ArrivalDate < @BD_YNext) OR (a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m33 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (a.status NOT IN (3,4,7)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext) OR (a.DepartureDate >= @LBDm1_MStart AND a.DepartureDate < @LBDm1_MNext))) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m34 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.IsPseudo <> 1 AND a.status NOT IN (3,4,7) AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0 AND ((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext) OR (a.DepartureDate >= @LBDm1_YStart AND a.DepartureDate < @LBDm1_YNext)) AND (a.ArrivalDate < @LBD_Next)))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (a.status NOT IN (3,4,7)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status NOT IN (3,4,7)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND (((a.ArrivalDate >= @BD_YStart AND a.ArrivalDate < @BD_YNext) OR (a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (a.status NOT IN (3,4,7)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0) AND (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext) OR (a.DepartureDate >= @LBDm1_MStart AND a.DepartureDate < @LBDm1_MNext))) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.IsPseudo <> 1 AND a.status NOT IN (3,4,7) AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0 AND ((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext) OR (a.DepartureDate >= @LBDm1_YStart AND a.DepartureDate < @LBDm1_YNext)) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET		CurrentDay  = @_m29,
		CurrentMonth= @_m31,
		CurrentYear = @_m32,
		LastDay		= @_m30,
		LastMonth	= @_m33,
		LastYear	= (@CntRoomType * @Hist_NoOfRoom_LBDm1 + @_m34)
WHERE Code = 11

UPDATE  @Rpt
SET		CurrentDay  = @CurrentDayOOO,
		CurrentMonth= @CurrentMonthOOO,
		CurrentYear = @CurrentYearOOO,
		LastDay		= @LastDayOOO,
		LastMonth	= @LastMonthOOO,
		LastYear	= @LastYearOOO
WHERE Code = 12

DECLARE @_m35 DECIMAL(38, 6) = 0;
    DECLARE @_m36 DECIMAL(38, 6) = 0;
    DECLARE @_m37 DECIMAL(38, 6) = 0;
    DECLARE @_m38 DECIMAL(38, 6) = 0;
    DECLARE @_m39 DECIMAL(38, 6) = 0;
    DECLARE @_m40 DECIMAL(38, 6) = 0;
    SELECT @_m35 = ISNULL(COUNT(DISTINCT CASE WHEN (((FROMDateOOO < @BDm1_Next)) AND (DATEDIFF(DAY,@BusinessDate-1,ToDateOOO)>=0)) THEN RoomID END), 0), @_m36 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @BDm1_MStart AND FROMDateOOO < @BDm1_MNext) OR (ToDateOOO >= @BDm1_MStart AND ToDateOOO < @BDm1_MNext))) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m37 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @BDm1_YStart AND FROMDateOOO < @BDm1_YNext) OR DATEDIFF(YEAR,@BusinessDate-1,ToDateOOO)=0)) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m38 = ISNULL(COUNT(DISTINCT CASE WHEN (((FROMDateOOO < @LBDm1_Next)) AND (DATEDIFF(DAY,@LastBusinessDate-1,ToDateOOO)>=0)) THEN RoomID END), 0), @_m39 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @LBDm1_MStart AND FROMDateOOO < @LBDm1_MNext) OR (ToDateOOO >= @LBDm1_MStart AND ToDateOOO < @LBDm1_MNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m40 = ISNULL(SUM(CASE WHEN ((((FROMDateOOO >= @LBDm1_YStart AND FROMDateOOO < @LBDm1_YNext) OR (ToDateOOO >= @LBDm1_YStart AND ToDateOOO < @LBDm1_YNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))) AND (RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM BusinessBlock WITH (NOLOCK)
    WHERE (OOOStatus = 2) AND (RoomID > 0) AND ((((FROMDateOOO < @BDm1_Next)) AND (DATEDIFF(DAY,@BusinessDate-1,ToDateOOO)>=0)) OR ((((FROMDateOOO >= @BDm1_MStart AND FROMDateOOO < @BDm1_MNext) OR (ToDateOOO >= @BDm1_MStart AND ToDateOOO < @BDm1_MNext))) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) OR ((((FROMDateOOO >= @BDm1_YStart AND FROMDateOOO < @BDm1_YNext) OR DATEDIFF(YEAR,@BusinessDate-1,ToDateOOO)=0)) AND (((FROMDateOOO < @BDm1_Next) OR (ToDateOOO < @BDm1_Next)))) OR (((FROMDateOOO < @LBDm1_Next)) AND (DATEDIFF(DAY,@LastBusinessDate-1,ToDateOOO)>=0)) OR ((((FROMDateOOO >= @LBDm1_MStart AND FROMDateOOO < @LBDm1_MNext) OR (ToDateOOO >= @LBDm1_MStart AND ToDateOOO < @LBDm1_MNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))) OR ((((FROMDateOOO >= @LBDm1_YStart AND FROMDateOOO < @LBDm1_YNext) OR (ToDateOOO >= @LBDm1_YStart AND ToDateOOO < @LBDm1_YNext))) AND (((FROMDateOOO < @LBDm1_Next) OR (ToDateOOO < @LBDm1_Next)))));
    UPDATE  @Rpt
SET		CurrentDay  = @_m35,
		CurrentMonth= @_m36,
		CurrentYear = @_m37,
		LastDay		= @_m38,
		LastMonth	= @_m39,
		LastYear	= @_m40
WHERE Code = 13

DECLARE @_m41 DECIMAL(38, 6) = 0;
    DECLARE @_m42 DECIMAL(38, 6) = 0;
DECLARE @_m47 DECIMAL(38, 6) = 0;
    DECLARE @_m48 DECIMAL(38, 6) = 0;
    SELECT
        @_m41 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult ELSE 0 END), 0),
        @_m42 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfAdult ELSE 0 END), 0),
        @_m47 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m48 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m43 DECIMAL(38, 6) = 0;
    DECLARE @_m44 DECIMAL(38, 6) = 0;
    DECLARE @_m45 DECIMAL(38, 6) = 0;
    DECLARE @_m46 DECIMAL(38, 6) = 0;
    DECLARE @_m49 DECIMAL(38, 6) = 0;
    DECLARE @_m50 DECIMAL(38, 6) = 0;
    DECLARE @_m51 DECIMAL(38, 6) = 0;
    DECLARE @_m52 DECIMAL(38, 6) = 0;
    SELECT
        @_m43 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult ELSE 0 END), 0),
        @_m44 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult ELSE 0 END), 0),
        @_m45 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfAdult ELSE 0 END), 0),
        @_m46 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfAdult ELSE 0 END), 0),
        @_m49 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m50 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m51 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m52 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m41,
		CurrentMonth= @_m43,
		CurrentYear =  @_m44,
		LastDay		= @_m42,
		LastMonth	= @_m45,
		LastYear	= (@CntRoomType * @Hist_NoOfAdult_LBDm1 + @_m46)
WHERE Code = 14

    UPDATE  @Rpt
SET     CurrentDay	= @_m47,
		CurrentMonth= @_m49,
		CurrentYear =  @_m50,
		LastDay		= @_m48,
		LastMonth	= @_m51,
		LastYear	= (@CntRoomType * @Hist_Children3_LBDm1 + @_m52)
WHERE Code = 15

DECLARE @_r53_14_CurrentDay DECIMAL(18, 2) = 0, @_r53_14_CurrentMonth DECIMAL(18, 2) = 0, @_r53_14_CurrentYear DECIMAL(18, 2) = 0, @_r53_14_LastDay DECIMAL(18, 2) = 0, @_r53_14_LastMonth DECIMAL(18, 2) = 0, @_r53_14_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r53_14_CurrentDay = ISNULL(CurrentDay, 0), @_r53_14_CurrentMonth = ISNULL(CurrentMonth, 0), @_r53_14_CurrentYear = ISNULL(CurrentYear, 0), @_r53_14_LastDay = ISNULL(LastDay, 0), @_r53_14_LastMonth = ISNULL(LastMonth, 0), @_r53_14_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 14;
    DECLARE @_r53_15_CurrentDay DECIMAL(18, 2) = 0, @_r53_15_CurrentMonth DECIMAL(18, 2) = 0, @_r53_15_CurrentYear DECIMAL(18, 2) = 0, @_r53_15_LastDay DECIMAL(18, 2) = 0, @_r53_15_LastMonth DECIMAL(18, 2) = 0, @_r53_15_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r53_15_CurrentDay = ISNULL(CurrentDay, 0), @_r53_15_CurrentMonth = ISNULL(CurrentMonth, 0), @_r53_15_CurrentYear = ISNULL(CurrentYear, 0), @_r53_15_LastDay = ISNULL(LastDay, 0), @_r53_15_LastMonth = ISNULL(LastMonth, 0), @_r53_15_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 15;
    UPDATE  @Rpt
SET     CurrentDay	= @_r53_14_CurrentDay
					+ @_r53_15_CurrentDay,
		CurrentMonth= @_r53_14_CurrentMonth
					+ @_r53_15_CurrentMonth,
		CurrentYear = @_r53_14_CurrentYear
					+ @_r53_15_CurrentYear,
		LastDay		= @_r53_14_LastDay
					+ @_r53_15_LastDay,
		LastMonth	= @_r53_14_LastMonth
					+ @_r53_15_LastMonth,
		LastYear	= @_r53_14_LastYear
					+ @_r53_15_LastYear
WHERE Code = 16

DECLARE @_m54 DECIMAL(38, 6) = 0;
    DECLARE @_m55 DECIMAL(38, 6) = 0;
    SELECT @_m54 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m55 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m56 DECIMAL(38, 6) = 0;
    DECLARE @_m57 DECIMAL(38, 6) = 0;
    DECLARE @_m58 DECIMAL(38, 6) = 0;
    DECLARE @_m59 DECIMAL(38, 6) = 0;
    SELECT @_m56 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m57 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m58 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m59 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m54,
		CurrentMonth= @_m56,
		CurrentYear =  @_m57,
		LastDay		= @_m55,
		LastMonth	= @_m58,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBDm1 + @_m59)
WHERE Code = 17

DECLARE @_m60 DECIMAL(38, 6) = 0;
    DECLARE @_m61 DECIMAL(38, 6) = 0;
    SELECT @_m60 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m61 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m62 DECIMAL(38, 6) = 0;
    DECLARE @_m63 DECIMAL(38, 6) = 0;
    DECLARE @_m64 DECIMAL(38, 6) = 0;
    DECLARE @_m65 DECIMAL(38, 6) = 0;
    SELECT @_m62 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m63 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m64 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m65 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0) AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0) AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m60,
		CurrentMonth= @_m62,
		CurrentYear =  @_m63,
		LastDay		= @_m61,
		LastMonth	= @_m64,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBDm1 + @_m65)
WHERE Code = 18

DECLARE @_m66 DECIMAL(38, 6) = 0;
    DECLARE @_m67 DECIMAL(38, 6) = 0;
    SELECT @_m66 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m67 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m68 DECIMAL(38, 6) = 0;
    DECLARE @_m69 DECIMAL(38, 6) = 0;
    DECLARE @_m70 DECIMAL(38, 6) = 0;
    DECLARE @_m71 DECIMAL(38, 6) = 0;
    SELECT @_m68 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m69 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m70 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m71 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MemberType <> '' AND a.MemberNo <> '' AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MemberType <> '' AND a.MemberNo <> '' AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m66,
		CurrentMonth= @_m68,
		CurrentYear =  @_m69,
		LastDay		= @_m67,
		LastMonth	= @_m70,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBDm1 + @_m71)
WHERE Code = 19

DECLARE @_m72 DECIMAL(38, 6) = 0;
    DECLARE @_m73 DECIMAL(38, 6) = 0;
    SELECT @_m72 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m73 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m74 DECIMAL(38, 6) = 0;
    DECLARE @_m75 DECIMAL(38, 6) = 0;
    DECLARE @_m76 DECIMAL(38, 6) = 0;
    DECLARE @_m77 DECIMAL(38, 6) = 0;
    SELECT @_m74 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m75 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m76 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m77 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.VIPID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.VIPID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.VIPID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m72,
		CurrentMonth= @_m74,
		CurrentYear =  @_m75,
		LastDay		= @_m73,
		LastMonth	= @_m76,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBDm1 + @_m77)
WHERE Code = 20

DECLARE @_m78 DECIMAL(38, 6) = 0;
    DECLARE @_m79 DECIMAL(38, 6) = 0;
    SELECT @_m78 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m79 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m80 DECIMAL(38, 6) = 0;
    DECLARE @_m81 DECIMAL(38, 6) = 0;
    DECLARE @_m82 DECIMAL(38, 6) = 0;
    DECLARE @_m83 DECIMAL(38, 6) = 0;
    SELECT @_m80 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m81 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m82 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m83 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.BusinessBlockID = 0) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID = 0) AND (a.ProfileGroupID = 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m78,
		CurrentMonth= @_m80,
		CurrentYear =  @_m81,
		LastDay		= @_m79,
		LastMonth	= @_m82,
		LastYear	= (@CntRoomType * @Hist_CntID_LBDm1 + @_m83)
WHERE Code = 21

DECLARE @_m84 DECIMAL(38, 6) = 0;
    DECLARE @_m85 DECIMAL(38, 6) = 0;
    SELECT @_m84 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m85 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m86 DECIMAL(38, 6) = 0;
    DECLARE @_m87 DECIMAL(38, 6) = 0;
    DECLARE @_m88 DECIMAL(38, 6) = 0;
    DECLARE @_m89 DECIMAL(38, 6) = 0;
    SELECT @_m86 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m87 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m88 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m89 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0) AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND ((a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0) AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m84,
		CurrentMonth= @_m86,
		CurrentYear =  @_m87,
		LastDay		= @_m85,
		LastMonth	= @_m88,
		LastYear	= (@CntRoomType * @Hist_CntID_LBDm1 + @_m89)
WHERE Code = 22

DECLARE @_m90 DECIMAL(38, 6) = 0;
    DECLARE @_m91 DECIMAL(38, 6) = 0;
    SELECT @_m90 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m91 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m92 DECIMAL(38, 6) = 0;
    DECLARE @_m93 DECIMAL(38, 6) = 0;
    DECLARE @_m94 DECIMAL(38, 6) = 0;
    DECLARE @_m95 DECIMAL(38, 6) = 0;
    SELECT @_m92 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m93 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m94 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m95 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileSourceID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileSourceID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileSourceID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m90,
		CurrentMonth= @_m92,
		CurrentYear =  @_m93,
		LastDay		= @_m91,
		LastMonth	= @_m94,
		LastYear	= (@CntRoomType * @Hist_CntID_LBDm1 + @_m95)
WHERE Code = 23

DECLARE @_m96 DECIMAL(38, 6) = 0;
    DECLARE @_m97 DECIMAL(38, 6) = 0;
    SELECT @_m96 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m97 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m98 DECIMAL(38, 6) = 0;
    DECLARE @_m99 DECIMAL(38, 6) = 0;
    DECLARE @_m100 DECIMAL(38, 6) = 0;
    DECLARE @_m101 DECIMAL(38, 6) = 0;
    SELECT @_m98 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m99 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m100 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m101 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileCompanyID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileCompanyID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileCompanyID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m96,
		CurrentMonth= @_m98,
		CurrentYear =  @_m99,
		LastDay		= @_m97,
		LastMonth	= @_m100,
		LastYear	= (@CntRoomType * @Hist_CntID_LBDm1 + @_m101)
WHERE Code = 24

DECLARE @_m102 DECIMAL(38, 6) = 0;
    DECLARE @_m103 DECIMAL(38, 6) = 0;
    SELECT @_m102 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m103 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBDm1_Start AND a.RateDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m104 DECIMAL(38, 6) = 0;
    DECLARE @_m105 DECIMAL(38, 6) = 0;
    DECLARE @_m106 DECIMAL(38, 6) = 0;
    DECLARE @_m107 DECIMAL(38, 6) = 0;
    SELECT @_m104 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m105 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m106 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m107 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileAgentID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileAgentID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInPreviousComparisonMonth = 1)) AND (((a.ArrivalDate < @LBDm1_Next) OR (a.DepartureDate < @LBDm1_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBDm1_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileAgentID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInPreviousComparisonYear = 1) AND (a.ArrivalDate < @LBDm1_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m102,
		CurrentMonth= @_m104,
		CurrentYear =  @_m105,
		LastDay		= @_m103,
		LastMonth	= @_m106,
		LastYear	= (@CntRoomType * @Hist_CntID_LBDm1 + @_m107)
WHERE Code = 25

DECLARE @_m108 DECIMAL(38, 6) = 0;
    DECLARE @_m109 DECIMAL(38, 6) = 0;
    SELECT @_m108 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m109 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m110 DECIMAL(38, 6) = 0;
    DECLARE @_m111 DECIMAL(38, 6) = 0;
    DECLARE @_m112 DECIMAL(38, 6) = 0;
    DECLARE @_m113 DECIMAL(38, 6) = 0;
    SELECT @_m110 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m111 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m112 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m113 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileGroupID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.MainGuest = 1) AND (a.ProfileGroupID <> 0) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.MainGuest = 1 AND a.ProfileGroupID <> 0 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m108,
		CurrentMonth= @_m110,
		CurrentYear =  @_m111,
		LastDay		= @_m109,
		LastMonth	= @_m112,
		LastYear	= (@CntRoomType * @Hist_CntID_LBD + @_m113)
WHERE Code = 26

UPDATE  @Rpt
SET		CurrentDay  = 0,
		CurrentMonth= 0,
		CurrentYear = 0,
		LastDay		= 0,
		LastMonth	= 0,
		LastYear	= 0
WHERE Code = 27

DECLARE @_m114 DECIMAL(38, 6) = 0;
    DECLARE @_m115 DECIMAL(38, 6) = 0;
    SELECT @_m114 = ISNULL(SUM(CASE WHEN ((DATEPART(DAY,d.DateOfBirth) = DATEPART(DAY, @BusinessDate-1)) AND (DATEPART(MONTH, d.DateOfBirth) = DATEPART(MONTH, @BusinessDate-1)) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m115 = ISNULL(SUM(CASE WHEN ((DATEPART(DAY,d.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, d.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND ((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) AND (a.RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK), dbo.Profile d WITH (NOLOCK)
    WHERE (a.ProfileIndividualID = d.ID) AND (a.status IN (1,2,6)) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY, d.DateOfBirth,'01/01/1900') <> 0) AND (((DATEPART(DAY,d.DateOfBirth) = DATEPART(DAY, @BusinessDate-1)) AND (DATEPART(MONTH, d.DateOfBirth) = DATEPART(MONTH, @BusinessDate-1)) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR ((DATEPART(DAY,d.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, d.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND ((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m116 DECIMAL(38, 6) = 0;
    DECLARE @_m117 DECIMAL(38, 6) = 0;
    DECLARE @_m118 DECIMAL(38, 6) = 0;
    DECLARE @_m119 DECIMAL(38, 6) = 0;
    SELECT @_m116 = ISNULL(SUM(CASE WHEN ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate-1)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate-1)) AND (((a.ArrivalDate >= @BD_MStart AND a.ArrivalDate < @BD_MNext) OR (a.DepartureDate >= @BD_MStart AND a.DepartureDate < @BD_MNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BD_Next)))) AND (a.RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m117 = ISNULL(SUM(CASE WHEN ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND (((a.ArrivalDate >= @BD_YStart AND a.ArrivalDate < @BD_YNext) OR (a.DepartureDate >= @BD_YStart AND a.DepartureDate < @BD_YNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BD_Next)))) AND (a.RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m118 = ISNULL(SUM(CASE WHEN ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) AND (a.RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m119 = ISNULL(SUM(CASE WHEN ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND ((a.HasBoundaryInComparisonYear = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) AND (a.RoomID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Profile c WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.ProfileIndividualID = c.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY, c.DateOfBirth,'01/01/1900') <> 0) AND (((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate-1)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate-1)) AND (((a.ArrivalDate >= @BD_MStart AND a.ArrivalDate < @BD_MNext) OR (a.DepartureDate >= @BD_MStart AND a.DepartureDate < @BD_MNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BD_Next)))) OR ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND (((a.ArrivalDate >= @BD_YStart AND a.ArrivalDate < @BD_YNext) OR (a.DepartureDate >= @BD_YStart AND a.DepartureDate < @BD_YNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BD_Next)))) OR ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR ((DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate)) AND (DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)) AND ((a.HasBoundaryInComparisonYear = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next))))) OPTION (HASH JOIN, KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m114,
		CurrentMonth = @_m116,
		CurrentYear =  @_m117,
		LastDay		= @_m115,
		LastMonth	= @_m118,
		LastYear	= @_m119
WHERE Code = 28

DECLARE @_r120_1_CurrentDay DECIMAL(18, 2) = 0, @_r120_1_CurrentMonth DECIMAL(18, 2) = 0, @_r120_1_CurrentYear DECIMAL(18, 2) = 0, @_r120_1_LastDay DECIMAL(18, 2) = 0, @_r120_1_LastMonth DECIMAL(18, 2) = 0, @_r120_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r120_1_CurrentDay = ISNULL(CurrentDay, 0), @_r120_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r120_1_CurrentYear = ISNULL(CurrentYear, 0), @_r120_1_LastDay = ISNULL(LastDay, 0), @_r120_1_LastMonth = ISNULL(LastMonth, 0), @_r120_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r120_2_CurrentDay DECIMAL(18, 2) = 0, @_r120_2_CurrentMonth DECIMAL(18, 2) = 0, @_r120_2_CurrentYear DECIMAL(18, 2) = 0, @_r120_2_LastDay DECIMAL(18, 2) = 0, @_r120_2_LastMonth DECIMAL(18, 2) = 0, @_r120_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r120_2_CurrentDay = ISNULL(CurrentDay, 0), @_r120_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r120_2_CurrentYear = ISNULL(CurrentYear, 0), @_r120_2_LastDay = ISNULL(LastDay, 0), @_r120_2_LastMonth = ISNULL(LastMonth, 0), @_r120_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r120_1_CurrentDay = 0 THEN 0 ELSE
							 (@_r120_2_CurrentDay
							/ @_r120_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r120_1_CurrentMonth = 0 THEN 0 ELSE
							 (@_r120_2_CurrentMonth
							/ @_r120_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r120_1_CurrentYear = 0 THEN 0 ELSE
							 (@_r120_2_CurrentYear
							/ @_r120_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r120_1_LastDay = 0 THEN 0 ELSE
							 (@_r120_2_LastDay
							/ @_r120_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r120_1_LastMonth = 0 THEN 0 ELSE
							 (@_r120_2_LastMonth
							/ @_r120_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r120_1_LastYear = 0 THEN 0 ELSE
							 (@_r120_2_LastYear
							/ @_r120_1_LastYear)*100
					  END
WHERE Code = 29

DECLARE @_r121_1_CurrentDay DECIMAL(18, 2) = 0, @_r121_1_CurrentMonth DECIMAL(18, 2) = 0, @_r121_1_CurrentYear DECIMAL(18, 2) = 0, @_r121_1_LastDay DECIMAL(18, 2) = 0, @_r121_1_LastMonth DECIMAL(18, 2) = 0, @_r121_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r121_1_CurrentDay = ISNULL(CurrentDay, 0), @_r121_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r121_1_CurrentYear = ISNULL(CurrentYear, 0), @_r121_1_LastDay = ISNULL(LastDay, 0), @_r121_1_LastMonth = ISNULL(LastMonth, 0), @_r121_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r121_8_CurrentDay DECIMAL(18, 2) = 0, @_r121_8_CurrentMonth DECIMAL(18, 2) = 0, @_r121_8_CurrentYear DECIMAL(18, 2) = 0, @_r121_8_LastDay DECIMAL(18, 2) = 0, @_r121_8_LastMonth DECIMAL(18, 2) = 0, @_r121_8_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r121_8_CurrentDay = ISNULL(CurrentDay, 0), @_r121_8_CurrentMonth = ISNULL(CurrentMonth, 0), @_r121_8_CurrentYear = ISNULL(CurrentYear, 0), @_r121_8_LastDay = ISNULL(LastDay, 0), @_r121_8_LastMonth = ISNULL(LastMonth, 0), @_r121_8_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 8;
    UPDATE  @Rpt
SET     CurrentDay	=CASE
						WHEN @_r121_1_CurrentDay = 0 THEN 0 ELSE
							 (@_r121_8_CurrentDay
							/ @_r121_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r121_1_CurrentMonth = 0 THEN 0 ELSE
							 (@_r121_8_CurrentMonth
							/ @_r121_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r121_1_CurrentYear = 0 THEN 0 ELSE
							 (@_r121_8_CurrentYear
							/ @_r121_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r121_1_LastDay = 0 THEN 0 ELSE
							 (@_r121_8_LastDay
							/ @_r121_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r121_1_LastMonth = 0 THEN 0 ELSE
							 (@_r121_8_LastMonth
							/ @_r121_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r121_1_LastYear = 0 THEN 0 ELSE
							 (@_r121_8_LastYear
							/ @_r121_1_LastYear)*100
					  END
WHERE Code = 30

DECLARE @_r122_1_CurrentDay DECIMAL(18, 2) = 0, @_r122_1_CurrentMonth DECIMAL(18, 2) = 0, @_r122_1_CurrentYear DECIMAL(18, 2) = 0, @_r122_1_LastDay DECIMAL(18, 2) = 0, @_r122_1_LastMonth DECIMAL(18, 2) = 0, @_r122_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r122_1_CurrentDay = ISNULL(CurrentDay, 0), @_r122_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r122_1_CurrentYear = ISNULL(CurrentYear, 0), @_r122_1_LastDay = ISNULL(LastDay, 0), @_r122_1_LastMonth = ISNULL(LastMonth, 0), @_r122_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r122_8_CurrentDay DECIMAL(18, 2) = 0, @_r122_8_CurrentMonth DECIMAL(18, 2) = 0, @_r122_8_CurrentYear DECIMAL(18, 2) = 0, @_r122_8_LastDay DECIMAL(18, 2) = 0, @_r122_8_LastMonth DECIMAL(18, 2) = 0, @_r122_8_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r122_8_CurrentDay = ISNULL(CurrentDay, 0), @_r122_8_CurrentMonth = ISNULL(CurrentMonth, 0), @_r122_8_CurrentYear = ISNULL(CurrentYear, 0), @_r122_8_LastDay = ISNULL(LastDay, 0), @_r122_8_LastMonth = ISNULL(LastMonth, 0), @_r122_8_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 8;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r122_1_CurrentDay = 0 THEN 0 ELSE
							 ((@_r122_8_CurrentDay - @CurrentDayOOO)
							/ @_r122_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r122_1_CurrentMonth = 0 THEN 0 ELSE
							 ((@_r122_8_CurrentMonth - @CurrentMonthOOO)
							/ @_r122_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r122_1_CurrentYear = 0 THEN 0 ELSE
							 ((@_r122_8_CurrentYear - @CurrentYearOOO)
							/ @_r122_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r122_1_LastDay = 0 THEN 0 ELSE
							 ((@_r122_8_LastDay - @LastDayOOO)
							/ @_r122_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r122_1_LastMonth = 0 THEN 0 ELSE
							 ((@_r122_8_LastMonth - @LastMonthOOO)
							/ @_r122_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r122_1_LastYear = 0 THEN 0 ELSE
							 ((@_r122_8_LastYear - @LastYearOOO)
							/ @_r122_1_LastYear)*100
					  END
WHERE Code = 31

DECLARE @_r123_1_CurrentDay DECIMAL(18, 2) = 0, @_r123_1_CurrentMonth DECIMAL(18, 2) = 0, @_r123_1_CurrentYear DECIMAL(18, 2) = 0, @_r123_1_LastDay DECIMAL(18, 2) = 0, @_r123_1_LastMonth DECIMAL(18, 2) = 0, @_r123_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r123_1_CurrentDay = ISNULL(CurrentDay, 0), @_r123_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r123_1_CurrentYear = ISNULL(CurrentYear, 0), @_r123_1_LastDay = ISNULL(LastDay, 0), @_r123_1_LastMonth = ISNULL(LastMonth, 0), @_r123_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r123_10_CurrentDay DECIMAL(18, 2) = 0, @_r123_10_CurrentMonth DECIMAL(18, 2) = 0, @_r123_10_CurrentYear DECIMAL(18, 2) = 0, @_r123_10_LastDay DECIMAL(18, 2) = 0, @_r123_10_LastMonth DECIMAL(18, 2) = 0, @_r123_10_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r123_10_CurrentDay = ISNULL(CurrentDay, 0), @_r123_10_CurrentMonth = ISNULL(CurrentMonth, 0), @_r123_10_CurrentYear = ISNULL(CurrentYear, 0), @_r123_10_LastDay = ISNULL(LastDay, 0), @_r123_10_LastMonth = ISNULL(LastMonth, 0), @_r123_10_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 10;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r123_1_CurrentDay = 0 THEN 0 ELSE
							 (@_r123_10_CurrentDay
							/ @_r123_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r123_1_CurrentMonth = 0 THEN 0 ELSE
							 (@_r123_10_CurrentMonth
							/ @_r123_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r123_1_CurrentYear = 0 THEN 0 ELSE
							 (@_r123_10_CurrentYear
							/ @_r123_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r123_1_LastDay = 0 THEN 0 ELSE
							 (@_r123_10_LastDay
							/ @_r123_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r123_1_LastMonth = 0 THEN 0 ELSE
							 (@_r123_10_LastMonth
							/ @_r123_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r123_1_LastYear = 0 THEN 0 ELSE
							 (@_r123_10_LastYear
							/ @_r123_1_LastYear)*100
					  END
WHERE Code = 32

DECLARE @_r124_1_CurrentDay DECIMAL(18, 2) = 0, @_r124_1_CurrentMonth DECIMAL(18, 2) = 0, @_r124_1_CurrentYear DECIMAL(18, 2) = 0, @_r124_1_LastDay DECIMAL(18, 2) = 0, @_r124_1_LastMonth DECIMAL(18, 2) = 0, @_r124_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r124_1_CurrentDay = ISNULL(CurrentDay, 0), @_r124_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r124_1_CurrentYear = ISNULL(CurrentYear, 0), @_r124_1_LastDay = ISNULL(LastDay, 0), @_r124_1_LastMonth = ISNULL(LastMonth, 0), @_r124_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r124_9_CurrentDay DECIMAL(18, 2) = 0, @_r124_9_CurrentMonth DECIMAL(18, 2) = 0, @_r124_9_CurrentYear DECIMAL(18, 2) = 0, @_r124_9_LastDay DECIMAL(18, 2) = 0, @_r124_9_LastMonth DECIMAL(18, 2) = 0, @_r124_9_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r124_9_CurrentDay = ISNULL(CurrentDay, 0), @_r124_9_CurrentMonth = ISNULL(CurrentMonth, 0), @_r124_9_CurrentYear = ISNULL(CurrentYear, 0), @_r124_9_LastDay = ISNULL(LastDay, 0), @_r124_9_LastMonth = ISNULL(LastMonth, 0), @_r124_9_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 9;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r124_1_CurrentDay = 0 THEN 0 ELSE
							 (@_r124_9_CurrentDay
							/ @_r124_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r124_1_CurrentMonth = 0 THEN 0 ELSE
							 (@_r124_9_CurrentMonth
							/ @_r124_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r124_1_CurrentYear = 0 THEN 0 ELSE
							 (@_r124_9_CurrentYear
							/ @_r124_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r124_1_LastDay = 0 THEN 0 ELSE
							 (@_r124_9_LastDay
							/ @_r124_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r124_1_LastMonth = 0 THEN 0 ELSE
							 (@_r124_9_LastMonth
							/ @_r124_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r124_1_LastYear = 0 THEN 0 ELSE
							 (@_r124_9_LastYear
							/ @_r124_1_LastYear)*100
					  END
WHERE Code = 33

DECLARE @_r125_1_CurrentDay DECIMAL(18, 2) = 0, @_r125_1_CurrentMonth DECIMAL(18, 2) = 0, @_r125_1_CurrentYear DECIMAL(18, 2) = 0, @_r125_1_LastDay DECIMAL(18, 2) = 0, @_r125_1_LastMonth DECIMAL(18, 2) = 0, @_r125_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r125_1_CurrentDay = ISNULL(CurrentDay, 0), @_r125_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r125_1_CurrentYear = ISNULL(CurrentYear, 0), @_r125_1_LastDay = ISNULL(LastDay, 0), @_r125_1_LastMonth = ISNULL(LastMonth, 0), @_r125_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r125_10_CurrentDay DECIMAL(18, 2) = 0, @_r125_10_CurrentMonth DECIMAL(18, 2) = 0, @_r125_10_CurrentYear DECIMAL(18, 2) = 0, @_r125_10_LastDay DECIMAL(18, 2) = 0, @_r125_10_LastMonth DECIMAL(18, 2) = 0, @_r125_10_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r125_10_CurrentDay = ISNULL(CurrentDay, 0), @_r125_10_CurrentMonth = ISNULL(CurrentMonth, 0), @_r125_10_CurrentYear = ISNULL(CurrentYear, 0), @_r125_10_LastDay = ISNULL(LastDay, 0), @_r125_10_LastMonth = ISNULL(LastMonth, 0), @_r125_10_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 10;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r125_1_CurrentDay = 0 THEN 0 ELSE
							 ((@_r125_10_CurrentDay-@CurrentDayOOO)
							/ @_r125_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r125_1_CurrentMonth = 0 THEN 0 ELSE
							 ((@_r125_10_CurrentMonth-@CurrentMonthOOO)
							/ @_r125_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r125_1_CurrentYear = 0 THEN 0 ELSE
							 ((@_r125_10_CurrentYear-@CurrentYearOOO)
							/ @_r125_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r125_1_LastDay = 0 THEN 0 ELSE
							 ((@_r125_10_LastDay-@LastDayOOO)
							/ @_r125_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r125_1_LastMonth = 0 THEN 0 ELSE
							 ((@_r125_10_LastMonth-@LastMonthOOO)
							/ @_r125_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r125_1_LastYear = 0 THEN 0 ELSE
							 ((@_r125_10_LastYear-@LastYearOOO)
							/ @_r125_1_LastYear)*100
					  END
WHERE Code = 34

DECLARE @_r126_1_CurrentDay DECIMAL(18, 2) = 0, @_r126_1_CurrentMonth DECIMAL(18, 2) = 0, @_r126_1_CurrentYear DECIMAL(18, 2) = 0, @_r126_1_LastDay DECIMAL(18, 2) = 0, @_r126_1_LastMonth DECIMAL(18, 2) = 0, @_r126_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r126_1_CurrentDay = ISNULL(CurrentDay, 0), @_r126_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r126_1_CurrentYear = ISNULL(CurrentYear, 0), @_r126_1_LastDay = ISNULL(LastDay, 0), @_r126_1_LastMonth = ISNULL(LastMonth, 0), @_r126_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r126_9_CurrentDay DECIMAL(18, 2) = 0, @_r126_9_CurrentMonth DECIMAL(18, 2) = 0, @_r126_9_CurrentYear DECIMAL(18, 2) = 0, @_r126_9_LastDay DECIMAL(18, 2) = 0, @_r126_9_LastMonth DECIMAL(18, 2) = 0, @_r126_9_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r126_9_CurrentDay = ISNULL(CurrentDay, 0), @_r126_9_CurrentMonth = ISNULL(CurrentMonth, 0), @_r126_9_CurrentYear = ISNULL(CurrentYear, 0), @_r126_9_LastDay = ISNULL(LastDay, 0), @_r126_9_LastMonth = ISNULL(LastMonth, 0), @_r126_9_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 9;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r126_1_CurrentDay = 0 THEN 0 ELSE
							 ((@_r126_9_CurrentDay-@CurrentDayOOO)
							/ @_r126_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r126_1_CurrentMonth = 0 THEN 0 ELSE
							 ((@_r126_9_CurrentMonth-@CurrentMonthOOO)
							/ @_r126_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r126_1_CurrentYear = 0 THEN 0 ELSE
							 ((@_r126_9_CurrentYear-@CurrentYearOOO)
							/ @_r126_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r126_1_LastDay = 0 THEN 0 ELSE
							 ((@_r126_9_LastDay-@LastDayOOO)
							/ @_r126_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r126_1_LastMonth = 0 THEN 0 ELSE
							 ((@_r126_9_LastMonth-@LastMonthOOO)
							/ @_r126_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r126_1_LastYear = 0 THEN 0 ELSE
							 ((@_r126_9_LastYear-@LastYearOOO)
							/ @_r126_1_LastYear)*100
					  END
WHERE Code = 35

DECLARE @_r127_1_CurrentDay DECIMAL(18, 2) = 0, @_r127_1_CurrentMonth DECIMAL(18, 2) = 0, @_r127_1_CurrentYear DECIMAL(18, 2) = 0, @_r127_1_LastDay DECIMAL(18, 2) = 0, @_r127_1_LastMonth DECIMAL(18, 2) = 0, @_r127_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r127_1_CurrentDay = ISNULL(CurrentDay, 0), @_r127_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r127_1_CurrentYear = ISNULL(CurrentYear, 0), @_r127_1_LastDay = ISNULL(LastDay, 0), @_r127_1_LastMonth = ISNULL(LastMonth, 0), @_r127_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r127_2_CurrentDay DECIMAL(18, 2) = 0, @_r127_2_CurrentMonth DECIMAL(18, 2) = 0, @_r127_2_CurrentYear DECIMAL(18, 2) = 0, @_r127_2_LastDay DECIMAL(18, 2) = 0, @_r127_2_LastMonth DECIMAL(18, 2) = 0, @_r127_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r127_2_CurrentDay = ISNULL(CurrentDay, 0), @_r127_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r127_2_CurrentYear = ISNULL(CurrentYear, 0), @_r127_2_LastDay = ISNULL(LastDay, 0), @_r127_2_LastMonth = ISNULL(LastMonth, 0), @_r127_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    UPDATE  @Rpt
SET     CurrentDay	= CASE
						WHEN @_r127_1_CurrentDay = 0 THEN 0 ELSE
							 ((@_r127_2_CurrentDay-@CurrentDayOOO)
							/ @_r127_1_CurrentDay)*100
					  END,
		CurrentMonth= CASE
						WHEN @_r127_1_CurrentMonth = 0 THEN 0 ELSE
							 ((@_r127_2_CurrentMonth-@CurrentMonthOOO)
							/ @_r127_1_CurrentMonth)*100
					  END,
		CurrentYear = CASE
						WHEN @_r127_1_CurrentYear = 0 THEN 0 ELSE
							 ((@_r127_2_CurrentYear-@CurrentYearOOO)
							/ @_r127_1_CurrentYear)*100
					  END,
		LastDay		= CASE
						WHEN @_r127_1_LastDay = 0 THEN 0 ELSE
							 ((@_r127_2_LastDay-@LastDayOOO)
							/ @_r127_1_LastDay)*100
					  END,
		LastMonth	= CASE
						WHEN @_r127_1_LastMonth = 0 THEN 0 ELSE
							 ((@_r127_2_LastMonth-@LastMonthOOO)
							/ @_r127_1_LastMonth)*100
					  END,
		LastYear	= CASE
						WHEN @_r127_1_LastYear = 0 THEN 0 ELSE
							 ((@_r127_2_LastYear-@LastYearOOO)
							/ @_r127_1_LastYear)*100
					  END
WHERE Code = 36

DECLARE @_m128 DECIMAL(38, 6) = 0;
    DECLARE @_m129 DECIMAL(38, 6) = 0;
    DECLARE @_m130 DECIMAL(38, 6) = 0;
    DECLARE @_m131 DECIMAL(38, 6) = 0;
    DECLARE @_m132 DECIMAL(38, 6) = 0;
    DECLARE @_m133 DECIMAL(38, 6) = 0;
DECLARE @_m134 DECIMAL(38, 6) = 0;
    DECLARE @_m135 DECIMAL(38, 6) = 0;
    DECLARE @_m136 DECIMAL(38, 6) = 0;
    DECLARE @_m137 DECIMAL(38, 6) = 0;
    DECLARE @_m138 DECIMAL(38, 6) = 0;
    DECLARE @_m139 DECIMAL(38, 6) = 0;
    SELECT
        @_m128 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m129 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m130 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m131 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m132 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m133 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m134 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m135 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m136 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m137 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m138 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m139 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status <> 4) AND (a.status <> 3) AND (a.Status <> 7) AND (a.IsPseudo <> 1) AND ((((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m128,
		CurrentMonth= @_m129,
		CurrentYear =  @_m130,
		LastDay		= @_m131,
		LastMonth	= @_m132,
		LastYear	= @_m133
WHERE	Code = 37

    UPDATE  @Rpt
SET     CurrentDay	= @_m134,
		CurrentMonth= @_m135,
		CurrentYear =  @_m136,
		LastDay		= @_m137,
		LastMonth	= @_m138,
		LastYear	= @_m139
WHERE	Code = 38

DECLARE @_m140 DECIMAL(38, 6) = 0;
    DECLARE @_m141 DECIMAL(38, 6) = 0;
    DECLARE @_m142 DECIMAL(38, 6) = 0;
    DECLARE @_m143 DECIMAL(38, 6) = 0;
    DECLARE @_m144 DECIMAL(38, 6) = 0;
    DECLARE @_m145 DECIMAL(38, 6) = 0;
    SELECT @_m140 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m141 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m142 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m143 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m144 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m145 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.ReservationTypeID = c.ID) AND (a.MainGuest = 1) AND (a.status <> 4) AND (a.status <> 3) AND (a.Status <> 7) AND (a.IsPseudo <> 1) AND (c.Deduct = 1) AND ((((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m140,
		CurrentMonth= @_m141,
		CurrentYear =  @_m142,
		LastDay		= @_m143,
		LastMonth	= @_m144,
		LastYear	= @_m145
WHERE	Code = 39

DECLARE @_m146 DECIMAL(38, 6) = 0;
    DECLARE @_m147 DECIMAL(38, 6) = 0;
    DECLARE @_m148 DECIMAL(38, 6) = 0;
    DECLARE @_m149 DECIMAL(38, 6) = 0;
    DECLARE @_m150 DECIMAL(38, 6) = 0;
    DECLARE @_m151 DECIMAL(38, 6) = 0;
    SELECT @_m146 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m147 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m148 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m149 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m150 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m151 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.ReservationTypeID = c.ID) AND (a.MainGuest = 1) AND (a.status <> 4) AND (a.status <> 3) AND (a.Status <> 7) AND (a.IsPseudo <> 1) AND (c.Deduct = 0) AND ((((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportMonth = 1)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportYear = 1)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonMonth = 1)) AND ((a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonYear = 1)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m146,
		CurrentMonth= @_m147,
		CurrentYear =  @_m148,
		LastDay		= @_m149,
		LastMonth	= @_m150,
		LastYear	= @_m151
WHERE	Code = 40

DECLARE @_m152 DECIMAL(38, 6) = 0;
    DECLARE @_m153 DECIMAL(38, 6) = 0;
    DECLARE @_m154 DECIMAL(38, 6) = 0;
    DECLARE @_m155 DECIMAL(38, 6) = 0;
    DECLARE @_m156 DECIMAL(38, 6) = 0;
    DECLARE @_m157 DECIMAL(38, 6) = 0;
DECLARE @_m158 DECIMAL(38, 6) = 0;
    DECLARE @_m159 DECIMAL(38, 6) = 0;
    DECLARE @_m160 DECIMAL(38, 6) = 0;
    DECLARE @_m161 DECIMAL(38, 6) = 0;
    DECLARE @_m162 DECIMAL(38, 6) = 0;
    DECLARE @_m163 DECIMAL(38, 6) = 0;
    SELECT
        @_m152 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m153 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m154 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m155 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m156 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m157 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m158 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m159 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m160 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m161 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m162 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m163 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.ReservationTypeID = c.ID) AND (a.MarketID = d.ID) AND (a.MainGuest = 1) AND (a.status <> 4) AND (a.status <> 3) AND (a.Status <> 7) AND (a.IsPseudo <> 1) AND (c.Deduct = 1) AND ((a.IsWalkIn = 1 OR d.GroupType = 4)) AND ((((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR (((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR (((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) OR (((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.HasBoundaryInComparisonYear = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m152,
		CurrentMonth= @_m153,
		CurrentYear =  @_m154,
		LastDay		= @_m155,
		LastMonth	= @_m156,
		LastYear	= @_m157
WHERE	Code = 41

    UPDATE  @Rpt
SET     CurrentDay	= @_m158,
		CurrentMonth= @_m159,
		CurrentYear =  @_m160,
		LastDay		= @_m161,
		LastMonth	= @_m162,
		LastYear	= @_m163
WHERE	Code = 42

DECLARE @_m164 DECIMAL(38, 6) = 0;
    DECLARE @_m165 DECIMAL(38, 6) = 0;
    DECLARE @_m166 DECIMAL(38, 6) = 0;
    DECLARE @_m167 DECIMAL(38, 6) = 0;
    SELECT @_m164 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m165 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m166 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m167 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0 AND (a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next) AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a, Roomtype b
    WHERE (((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0 AND (a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next) AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom)
							  FROM #Stay a WITH (NOLOCK)
							  WHERE a.status IN (1,2,6)
							  AND a.MainGuest = 1
							  AND a.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND (a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)
							  AND (a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next)), 0),
		CurrentMonth= @_m164,
		CurrentYear =  @_m165,
		LastDay		= ISNULL((SELECT COUNT(a.ID) FROM #Stay a WITH (NOLOCK)
							  WHERE a.status IN (1,2,6)
							  AND a.MainGuest = 1
							  AND a.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND (a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)
							  AND (a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)), 0),
		LastMonth	= @_m166,
		LastYear	= (@CntRoomType * @Hist_CntID_LBD + @_m167)
WHERE	Code = 43

DECLARE @_m168 DECIMAL(38, 6) = 0;
    DECLARE @_m169 DECIMAL(38, 6) = 0;
    SELECT @_m168 = ISNULL(SUM(CASE WHEN (((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m169 = ISNULL(SUM(CASE WHEN (((a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)) AND ((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)) AND ((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m170 DECIMAL(38, 6) = 0;
    DECLARE @_m171 DECIMAL(38, 6) = 0;
    DECLARE @_m172 DECIMAL(38, 6) = 0;
    DECLARE @_m173 DECIMAL(38, 6) = 0;
    SELECT @_m170 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m171 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m172 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m173 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0 AND (a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next) AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @BDm1_Start AND a.OriginalDepartureDate < @BDm1_Next)) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0) AND ((a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next)) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0 AND (a.OriginalDepartureDate >= @LBD_Start AND a.OriginalDepartureDate < @LBD_Next) AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m168,
		CurrentMonth= @_m170,
		CurrentYear =  @_m171,
		LastDay		= @_m169,
		LastMonth	= @_m172,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBD + @_m173)
WHERE	Code = 44

DECLARE @_m174 DECIMAL(38, 6) = 0;
    DECLARE @_m175 DECIMAL(38, 6) = 0;
    DECLARE @_m176 DECIMAL(38, 6) = 0;
    DECLARE @_m177 DECIMAL(38, 6) = 0;
    DECLARE @_m178 DECIMAL(38, 6) = 0;
    DECLARE @_m179 DECIMAL(38, 6) = 0;
DECLARE @_m180 DECIMAL(38, 6) = 0;
    DECLARE @_m181 DECIMAL(38, 6) = 0;
    DECLARE @_m182 DECIMAL(38, 6) = 0;
    DECLARE @_m183 DECIMAL(38, 6) = 0;
    DECLARE @_m184 DECIMAL(38, 6) = 0;
    DECLARE @_m185 DECIMAL(38, 6) = 0;
    SELECT
        @_m174 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m175 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m176 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m177 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m178 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m179 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m180 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m181 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m182 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m183 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m184 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0),
        @_m185 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), ReservationType b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.ReservationTypeID = b.ID) AND (a.RoomTypeID=c.ID) AND (c.IsPseudo<>1) AND (a.MainGuest=1) AND (a.Status NOT IN (3,4,7)) AND (b.Deduct=1) AND (c.IsPseudo <> 1) AND ((((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay =	@_m174,
		CurrentMonth =  @_m175,
		CurrentYear =  @_m176,
		LastDay =		@_m177,
		LastMonth =		@_m178,
		LastYear =		@_m179
WHERE Code = 45

    UPDATE @Rpt SET
		CurrentDay =	@_m180,
		CurrentMonth =  @_m181,
		CurrentYear =  @_m182,
		LastDay =		@_m183,
		LastMonth =		@_m184,
		LastYear =		@_m185
WHERE Code = 46

DECLARE @_m186 DECIMAL(38, 6) = 0;
    DECLARE @_m187 DECIMAL(38, 6) = 0;
    DECLARE @_m188 DECIMAL(38, 6) = 0;
    DECLARE @_m189 DECIMAL(38, 6) = 0;
    DECLARE @_m190 DECIMAL(38, 6) = 0;
    DECLARE @_m191 DECIMAL(38, 6) = 0;
    SELECT @_m186 = ISNULL(SUM(CASE WHEN ((a.Status IN (2)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m187 = ISNULL(SUM(CASE WHEN ((a.Status IN (2)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m188 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m189 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m190 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m191 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (a.MainGuest = 1) AND (c.IsPseudo <> 1) AND (DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0) AND (((a.Status IN (2)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (2)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay = 	@_m186,
		CurrentMonth =	@_m187,
		CurrentYear =  	@_m188,
		LastDay =  		@_m189,
		LastMonth =  	@_m190,
		LastYear =		@_m191
WHERE Code = 47

DECLARE @_m192 DECIMAL(38, 6) = 0;
    DECLARE @_m193 DECIMAL(38, 6) = 0;
    DECLARE @_m194 DECIMAL(38, 6) = 0;
    DECLARE @_m195 DECIMAL(38, 6) = 0;
    DECLARE @_m196 DECIMAL(38, 6) = 0;
    DECLARE @_m197 DECIMAL(38, 6) = 0;
    SELECT @_m192 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m193 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m194 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m195 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m196 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m197 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (a.MainGuest = 1) AND (c.IsPseudo <> 1) AND (DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0) AND (((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay = 	@_m192,
		CurrentMonth =	@_m193,
		CurrentYear =  	@_m194,
		LastDay =  		@_m195,
		LastMonth =  	@_m196,
		LastYear =		@_m197
WHERE Code = 48

DECLARE @_m198 DECIMAL(38, 6) = 0;
    DECLARE @_m199 DECIMAL(38, 6) = 0;
    DECLARE @_m200 DECIMAL(38, 6) = 0;
    DECLARE @_m201 DECIMAL(38, 6) = 0;
    DECLARE @_m202 DECIMAL(38, 6) = 0;
    DECLARE @_m203 DECIMAL(38, 6) = 0;
    SELECT @_m198 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BD_Start AND a.DepartureDate < @BD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m199 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m200 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m201 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m202 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m203 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c WITH (NOLOCK), Market e WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (a.MarketID=e.ID) AND (c.IsPseudo<>1) AND (a.MainGuest=1) AND (a.Status NOT IN (3,4,7)) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID =0) AND ((((a.DepartureDate >= @BD_Start AND a.DepartureDate < @BD_Next))) OR (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay =	@_m198,
		CurrentMonth =	@_m199,
		CurrentYear =	@_m200,
		LastDay =		@_m201,
		LastMonth =		@_m202,
		LastYear =		@_m203
WHERE Code = 49

DECLARE @_m204 DECIMAL(38, 6) = 0;
    DECLARE @_m205 DECIMAL(38, 6) = 0;
    DECLARE @_m206 DECIMAL(38, 6) = 0;
    DECLARE @_m207 DECIMAL(38, 6) = 0;
    DECLARE @_m208 DECIMAL(38, 6) = 0;
    DECLARE @_m209 DECIMAL(38, 6) = 0;
    SELECT @_m204 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0), @_m205 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0), @_m206 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0), @_m207 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0), @_m208 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0), @_m209 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c WITH (NOLOCK), Market e WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (a.MarketID=e.ID) AND (c.IsPseudo<>1) AND (a.MainGuest=1) AND (a.Status NOT IN (3,4,7)) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID =0) AND ((((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m204,
		CurrentMonth =	@_m205,
		CurrentYear =	@_m206,
		LastDay =		@_m207,
		LastMonth =		@_m208,
		LastYear =		@_m209
WHERE Code = 50

DECLARE @_m210 DECIMAL(38, 6) = 0;
    DECLARE @_m211 DECIMAL(38, 6) = 0;
    DECLARE @_m212 DECIMAL(38, 6) = 0;
    DECLARE @_m213 DECIMAL(38, 6) = 0;
    DECLARE @_m214 DECIMAL(38, 6) = 0;
    DECLARE @_m215 DECIMAL(38, 6) = 0;
DECLARE @_m216 DECIMAL(38, 6) = 0;
    DECLARE @_m217 DECIMAL(38, 6) = 0;
    DECLARE @_m218 DECIMAL(38, 6) = 0;
    DECLARE @_m219 DECIMAL(38, 6) = 0;
    DECLARE @_m220 DECIMAL(38, 6) = 0;
    DECLARE @_m221 DECIMAL(38, 6) = 0;
    SELECT
        @_m210 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m211 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m212 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m213 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m214 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m215 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m216 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m217 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m218 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m219 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m220 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m221 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c WITH (NOLOCK), Market e WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (a.MarketID=e.ID) AND (c.IsPseudo<>1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (a.MainGuest=1) AND (a.Status NOT IN (3,4,7)) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND (a.ProfileAgentID = 0) AND (a.ProfileCompanyID =0) AND ((((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m210,
		CurrentMonth =	@_m211,
		CurrentYear =	@_m212,
		LastDay =		@_m213,
		LastMonth =		@_m214,
		LastYear =		@_m215
WHERE Code = 51

    UPDATE @Rpt set
		CurrentDay =	@_m216,
		CurrentMonth =	@_m217,
		CurrentYear =	@_m218,
		LastDay =		@_m219,
		LastMonth =		@_m220,
		LastYear =		@_m221
WHERE Code = 52

DECLARE @_r222_49_CurrentDay DECIMAL(18, 2) = 0, @_r222_49_CurrentMonth DECIMAL(18, 2) = 0, @_r222_49_CurrentYear DECIMAL(18, 2) = 0, @_r222_49_LastDay DECIMAL(18, 2) = 0, @_r222_49_LastMonth DECIMAL(18, 2) = 0, @_r222_49_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r222_49_CurrentDay = ISNULL(CurrentDay, 0), @_r222_49_CurrentMonth = ISNULL(CurrentMonth, 0), @_r222_49_CurrentYear = ISNULL(CurrentYear, 0), @_r222_49_LastDay = ISNULL(LastDay, 0), @_r222_49_LastMonth = ISNULL(LastMonth, 0), @_r222_49_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 49;
    DECLARE @_r222_51_CurrentDay DECIMAL(18, 2) = 0, @_r222_51_CurrentMonth DECIMAL(18, 2) = 0, @_r222_51_CurrentYear DECIMAL(18, 2) = 0, @_r222_51_LastDay DECIMAL(18, 2) = 0, @_r222_51_LastMonth DECIMAL(18, 2) = 0, @_r222_51_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r222_51_CurrentDay = ISNULL(CurrentDay, 0), @_r222_51_CurrentMonth = ISNULL(CurrentMonth, 0), @_r222_51_CurrentYear = ISNULL(CurrentYear, 0), @_r222_51_LastDay = ISNULL(LastDay, 0), @_r222_51_LastMonth = ISNULL(LastMonth, 0), @_r222_51_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 51;
    UPDATE @Rpt set
	    CurrentDay	= CASE
						WHEN @_r222_49_CurrentDay = 0 THEN 0 ELSE
							 (@_r222_51_CurrentDay
							/ @_r222_49_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r222_49_CurrentMonth = 0 THEN 0 ELSE
							 (@_r222_51_CurrentMonth
							/ @_r222_49_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r222_49_CurrentYear = 0 THEN 0 ELSE
							 (@_r222_51_CurrentYear
							/ @_r222_49_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r222_49_LastDay = 0 THEN 0 ELSE
							 (@_r222_51_LastDay
							/ @_r222_49_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r222_49_LastMonth = 0 THEN 0 ELSE
							 (@_r222_51_LastMonth
							/ @_r222_49_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r222_49_LastYear = 0 THEN 0 ELSE
							 (@_r222_51_LastYear
							/ @_r222_49_LastYear)*100
						END
WHERE Code = 53

DECLARE @_m223 DECIMAL(38, 6) = 0;
    DECLARE @_m224 DECIMAL(38, 6) = 0;
    DECLARE @_m225 DECIMAL(38, 6) = 0;
    DECLARE @_m226 DECIMAL(38, 6) = 0;
    DECLARE @_m227 DECIMAL(38, 6) = 0;
    DECLARE @_m228 DECIMAL(38, 6) = 0;
DECLARE @_m229 DECIMAL(38, 6) = 0;
    DECLARE @_m230 DECIMAL(38, 6) = 0;
    DECLARE @_m231 DECIMAL(38, 6) = 0;
    DECLARE @_m232 DECIMAL(38, 6) = 0;
    DECLARE @_m233 DECIMAL(38, 6) = 0;
    DECLARE @_m234 DECIMAL(38, 6) = 0;
    SELECT
        @_m223 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m224 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m225 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m226 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m227 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m228 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m229 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m230 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m231 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m232 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m233 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m234 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c WITH (NOLOCK), Market e WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (a.MarketID=e.ID) AND (c.IsPseudo<>1) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (a.MainGuest=1) AND (a.Status NOT IN (3,4,7)) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND ((((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR (((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m223,
		CurrentMonth =	@_m224,
		CurrentYear =	@_m225,
		LastDay =		@_m226,
		LastMonth =		@_m227,
		LastYear =		@_m228
WHERE Code = 54

    UPDATE @Rpt set
		CurrentDay =	@_m229,
		CurrentMonth =	@_m230,
		CurrentYear =	@_m231,
		LastDay =		@_m232,
		LastMonth =		@_m233,
		LastYear =		@_m234
WHERE Code = 55

DECLARE @_r235_45_CurrentDay DECIMAL(18, 2) = 0, @_r235_45_CurrentMonth DECIMAL(18, 2) = 0, @_r235_45_CurrentYear DECIMAL(18, 2) = 0, @_r235_45_LastDay DECIMAL(18, 2) = 0, @_r235_45_LastMonth DECIMAL(18, 2) = 0, @_r235_45_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r235_45_CurrentDay = ISNULL(CurrentDay, 0), @_r235_45_CurrentMonth = ISNULL(CurrentMonth, 0), @_r235_45_CurrentYear = ISNULL(CurrentYear, 0), @_r235_45_LastDay = ISNULL(LastDay, 0), @_r235_45_LastMonth = ISNULL(LastMonth, 0), @_r235_45_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 45;
    DECLARE @_r235_54_CurrentDay DECIMAL(18, 2) = 0, @_r235_54_CurrentMonth DECIMAL(18, 2) = 0, @_r235_54_CurrentYear DECIMAL(18, 2) = 0, @_r235_54_LastDay DECIMAL(18, 2) = 0, @_r235_54_LastMonth DECIMAL(18, 2) = 0, @_r235_54_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r235_54_CurrentDay = ISNULL(CurrentDay, 0), @_r235_54_CurrentMonth = ISNULL(CurrentMonth, 0), @_r235_54_CurrentYear = ISNULL(CurrentYear, 0), @_r235_54_LastDay = ISNULL(LastDay, 0), @_r235_54_LastMonth = ISNULL(LastMonth, 0), @_r235_54_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 54;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r235_45_CurrentDay = 0 THEN 0 ELSE
							 (@_r235_54_CurrentDay
							/ @_r235_45_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r235_45_CurrentMonth = 0 THEN 0 ELSE
							 (@_r235_54_CurrentMonth
							/ @_r235_45_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r235_45_CurrentYear = 0 THEN 0 ELSE
							 (@_r235_54_CurrentYear
							/ @_r235_45_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r235_45_LastDay = 0 THEN 0 ELSE
							 (@_r235_54_LastDay
							/ @_r235_45_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r235_45_LastMonth = 0 THEN 0 ELSE
							 (@_r235_54_LastMonth
							/ @_r235_45_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r235_45_LastYear = 0 THEN 0 ELSE
							 (@_r235_54_LastYear
							/ @_r235_45_LastYear)*100
						END
WHERE Code = 56

DECLARE @_m236 DECIMAL(38, 6) = 0;
    DECLARE @_m237 DECIMAL(38, 6) = 0;
    DECLARE @_m238 DECIMAL(38, 6) = 0;
    DECLARE @_m239 DECIMAL(38, 6) = 0;
    DECLARE @_m240 DECIMAL(38, 6) = 0;
    DECLARE @_m241 DECIMAL(38, 6) = 0;
DECLARE @_m242 DECIMAL(38, 6) = 0;
    DECLARE @_m243 DECIMAL(38, 6) = 0;
    DECLARE @_m244 DECIMAL(38, 6) = 0;
    DECLARE @_m245 DECIMAL(38, 6) = 0;
    DECLARE @_m246 DECIMAL(38, 6) = 0;
    DECLARE @_m247 DECIMAL(38, 6) = 0;
    SELECT
        @_m236 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m237 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m238 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m239 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBDm1_Start AND a.ArrivalDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m240 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m241 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0),
        @_m242 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m243 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m244 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m245 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBDm1_Start AND a.ArrivalDate < @LBDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m246 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m247 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID = c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (a.MainGuest=1) AND (a.Status =7) AND (c.IsPseudo<>1) AND ((((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= @LBDm1_Start AND a.ArrivalDate < @LBDm1_Next))) OR (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBDm1_Next))) OR (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m236,
		CurrentMonth =  @_m237,
		CurrentYear =   @_m238,
		LastDay =		@_m239,
		LastMonth =		@_m240,
		LastYear =		@_m241
WHERE Code = 57

    UPDATE @Rpt set
		CurrentDay =	@_m242,
		CurrentMonth =  @_m243,
		CurrentYear =   @_m244,
		LastDay =		@_m245,
		LastMonth =		@_m246,
		LastYear =		@_m247
WHERE Code = 58

DECLARE @_m248 DECIMAL(38, 6) = 0;
    DECLARE @_m249 DECIMAL(38, 6) = 0;
    DECLARE @_m250 DECIMAL(38, 6) = 0;
    DECLARE @_m251 DECIMAL(38, 6) = 0;
    DECLARE @_m252 DECIMAL(38, 6) = 0;
    DECLARE @_m253 DECIMAL(38, 6) = 0;
    SELECT @_m248 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @CBD_Start AND d.CancellationDate < @CBD_Next)) AND ((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.ID END), 0), @_m249 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @CBD_MStart AND d.CancellationDate < @CBD_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.ID END), 0), @_m250 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @CBD_YStart AND d.CancellationDate < @CBD_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.ID END), 0), @_m251 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @LBD_Start AND d.CancellationDate < @LBD_Next)) AND ((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.ID END), 0), @_m252 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @LBD_MStart AND d.CancellationDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.ID END), 0), @_m253 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @LBD_YStart AND d.CancellationDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.ID END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d WITH (NOLOCK)
    WHERE (a.RoomTypeID = c.ID) AND (a.ReservationTypeID = b.ID) AND (a.ID =d.ReservationID) AND (a.Status = 3) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND ((((d.CancellationDate >= @CBD_Start AND d.CancellationDate < @CBD_Next)) AND ((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((d.CancellationDate >= @CBD_MStart AND d.CancellationDate < @CBD_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((d.CancellationDate >= @CBD_YStart AND d.CancellationDate < @CBD_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((d.CancellationDate >= @LBD_Start AND d.CancellationDate < @LBD_Next)) AND ((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) OR (((d.CancellationDate >= @LBD_MStart AND d.CancellationDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) OR (((d.CancellationDate >= @LBD_YStart AND d.CancellationDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m248,
		CurrentMonth =  @_m249,
		CurrentYear =   @_m250,
		LastDay =		@_m251,
		LastMonth =		@_m252,
		LastYear =		@_m253
WHERE Code = 59

DECLARE @_m254 DECIMAL(38, 6) = 0;
    DECLARE @_m255 DECIMAL(38, 6) = 0;
    DECLARE @_m256 DECIMAL(38, 6) = 0;
    DECLARE @_m257 DECIMAL(38, 6) = 0;
    DECLARE @_m258 DECIMAL(38, 6) = 0;
    DECLARE @_m259 DECIMAL(38, 6) = 0;
    SELECT @_m254 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @BDm1_Start AND d.CancellationDate < @BDm1_Next)) AND ((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) THEN a.ID END), 0), @_m255 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @BDm1_MStart AND d.CancellationDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.ID END), 0), @_m256 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @BDm1_YStart AND d.CancellationDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN a.ID END), 0), @_m257 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @LBD_Start AND d.CancellationDate < @LBD_Next)) AND ((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) THEN a.ID END), 0), @_m258 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @LBD_MStart AND d.CancellationDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.ID END), 0), @_m259 = ISNULL(COUNT(DISTINCT CASE WHEN (((d.CancellationDate >= @LBD_YStart AND d.CancellationDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next))) THEN a.ID END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d WITH (NOLOCK)
    WHERE (a.RoomTypeID = c.ID) AND (a.ReservationTypeID = b.ID) AND (a.ID =d.ReservationID) AND (a.Status = 3) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND ((((d.CancellationDate >= @BDm1_Start AND d.CancellationDate < @BDm1_Next)) AND ((a.ArrivalDate >= @BDm1_Start AND a.ArrivalDate < @BDm1_Next))) OR (((d.CancellationDate >= @BDm1_MStart AND d.CancellationDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((d.CancellationDate >= @BDm1_YStart AND d.CancellationDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((d.CancellationDate >= @LBD_Start AND d.CancellationDate < @LBD_Next)) AND ((a.ArrivalDate >= @LBD_Start AND a.ArrivalDate < @LBD_Next))) OR (((d.CancellationDate >= @LBD_MStart AND d.CancellationDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) OR (((d.CancellationDate >= @LBD_YStart AND d.CancellationDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m254,
		CurrentMonth =  @_m255,
		CurrentYear =   @_m256,
		LastDay =		@_m257,
		LastMonth =		@_m258,
		LastYear =		@_m259
WHERE Code = 60

DECLARE @_m260 DECIMAL(38, 6) = 0;
    DECLARE @_m261 DECIMAL(38, 6) = 0;
    DECLARE @_m262 DECIMAL(38, 6) = 0;
    DECLARE @_m263 DECIMAL(38, 6) = 0;
    DECLARE @_m264 DECIMAL(38, 6) = 0;
    DECLARE @_m265 DECIMAL(38, 6) = 0;
    SELECT @_m260 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @BDm1_Start AND a.ReservationDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m261 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @BDm1_MStart AND a.ReservationDate < @BDm1_MNext)) AND ((a.ReservationDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m262 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @BDm1_YStart AND a.ReservationDate < @BDm1_YNext)) AND ((a.ReservationDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m263 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @LBD_Start AND a.ReservationDate < @LBD_Next)) AND ((a.ReservationDate >= @LBD_Start AND a.ReservationDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m264 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @LBD_MStart AND a.ReservationDate < @LBD_MNext)) AND ((a.ReservationDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m265 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @LBD_YStart AND a.ReservationDate < @LBD_YNext)) AND ((a.ReservationDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID = c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (c.IsPseudo<>1) AND ((((a.ReservationDate >= @BDm1_Start AND a.ReservationDate < @BDm1_Next))) OR (((a.ReservationDate >= @BDm1_MStart AND a.ReservationDate < @BDm1_MNext)) AND ((a.ReservationDate < @BDm1_Next))) OR (((a.ReservationDate >= @BDm1_YStart AND a.ReservationDate < @BDm1_YNext)) AND ((a.ReservationDate < @BDm1_Next))) OR (((a.ReservationDate >= @LBD_Start AND a.ReservationDate < @LBD_Next)) AND ((a.ReservationDate >= @LBD_Start AND a.ReservationDate < @LBD_Next))) OR (((a.ReservationDate >= @LBD_MStart AND a.ReservationDate < @LBD_MNext)) AND ((a.ReservationDate < @LBD_Next))) OR (((a.ReservationDate >= @LBD_YStart AND a.ReservationDate < @LBD_YNext)) AND ((a.ReservationDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m260,
		CurrentMonth =  @_m261,
		CurrentYear =   @_m262,
		LastDay =		@_m263,
		LastMonth =		@_m264,
		LastYear =		@_m265
WHERE Code = 61

DECLARE @_m266 DECIMAL(38, 6) = 0;
    DECLARE @_m267 DECIMAL(38, 6) = 0;
    DECLARE @_m268 DECIMAL(38, 6) = 0;
    DECLARE @_m269 DECIMAL(38, 6) = 0;
    DECLARE @_m270 DECIMAL(38, 6) = 0;
    DECLARE @_m271 DECIMAL(38, 6) = 0;
    SELECT @_m266 = ISNULL(SUM(CASE WHEN (((a.UpdateDate >= @BDm1_Start AND a.UpdateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m267 = ISNULL(SUM(CASE WHEN (((a.UpdateDate >= @BDm1_MStart AND a.UpdateDate < @BDm1_MNext)) AND ((a.UpdateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m268 = ISNULL(SUM(CASE WHEN (((a.UpdateDate >= @BDm1_YStart AND a.UpdateDate < @BDm1_YNext)) AND ((a.UpdateDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m269 = ISNULL(SUM(CASE WHEN (((a.UpdateDate >= @LBD_Start AND a.UpdateDate < @LBD_Next)) AND ((a.UpdateDate >= @LBD_Start AND a.UpdateDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m270 = ISNULL(SUM(CASE WHEN (((a.UpdateDate >= @LBD_MStart AND a.UpdateDate < @LBD_MNext)) AND ((a.UpdateDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m271 = ISNULL(SUM(CASE WHEN (((a.UpdateDate >= @LBD_YStart AND a.UpdateDate < @LBD_YNext)) AND ((a.UpdateDate < @LBD_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID = c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (a.Status = 3) AND (c.IsPseudo<>1) AND ((((a.UpdateDate >= @BDm1_Start AND a.UpdateDate < @BDm1_Next))) OR (((a.UpdateDate >= @BDm1_MStart AND a.UpdateDate < @BDm1_MNext)) AND ((a.UpdateDate < @BDm1_Next))) OR (((a.UpdateDate >= @BDm1_YStart AND a.UpdateDate < @BDm1_YNext)) AND ((a.UpdateDate < @BDm1_Next))) OR (((a.UpdateDate >= @LBD_Start AND a.UpdateDate < @LBD_Next)) AND ((a.UpdateDate >= @LBD_Start AND a.UpdateDate < @LBD_Next))) OR (((a.UpdateDate >= @LBD_MStart AND a.UpdateDate < @LBD_MNext)) AND ((a.UpdateDate < @LBD_Next))) OR (((a.UpdateDate >= @LBD_YStart AND a.UpdateDate < @LBD_YNext)) AND ((a.UpdateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m266,
		CurrentMonth =  @_m267,
		CurrentYear =   @_m268,
		LastDay =		@_m269,
		LastMonth =		@_m270,
		LastYear =		@_m271
WHERE Code = 62

DECLARE @_m272 DECIMAL(38, 6) = 0;
    DECLARE @_m273 DECIMAL(38, 6) = 0;
    DECLARE @_m274 DECIMAL(38, 6) = 0;
    DECLARE @_m275 DECIMAL(38, 6) = 0;
    DECLARE @_m276 DECIMAL(38, 6) = 0;
    DECLARE @_m277 DECIMAL(38, 6) = 0;
    SELECT @_m272 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @BDm1_Start AND a.ReservationDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m273 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @BDm1_MStart AND a.ReservationDate < @BDm1_MNext)) AND ((a.ReservationDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m274 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @BDm1_YStart AND a.ReservationDate < @BDm1_YNext)) AND ((a.ReservationDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m275 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @LBD_Start AND a.ReservationDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m276 = ISNULL(SUM(CASE WHEN ((a.Status =7) AND ((a.ReservationDate >= @LBD_MStart AND a.ReservationDate < @LBD_MNext)) AND ((a.ReservationDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m277 = ISNULL(SUM(CASE WHEN (((a.ReservationDate >= @LBD_YStart AND a.ReservationDate < @LBD_YNext)) AND ((a.ReservationDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID = c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (a.MainGuest=1) AND (c.IsPseudo<>1) AND ((((a.ReservationDate >= @BDm1_Start AND a.ReservationDate < @BDm1_Next))) OR (((a.ReservationDate >= @BDm1_MStart AND a.ReservationDate < @BDm1_MNext)) AND ((a.ReservationDate < @BDm1_Next))) OR (((a.ReservationDate >= @BDm1_YStart AND a.ReservationDate < @BDm1_YNext)) AND ((a.ReservationDate < @BDm1_Next))) OR (((a.ReservationDate >= @LBD_Start AND a.ReservationDate < @LBD_Next))) OR ((a.Status =7) AND ((a.ReservationDate >= @LBD_MStart AND a.ReservationDate < @LBD_MNext)) AND ((a.ReservationDate < @LBD_Next))) OR (((a.ReservationDate >= @LBD_YStart AND a.ReservationDate < @LBD_YNext)) AND ((a.ReservationDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay =	@_m272,
		CurrentMonth =  @_m273,
		CurrentYear =   @_m274,
		LastDay =		@_m275,
		LastMonth =		@_m276,
		LastYear =		@_m277
WHERE Code = 63

UPDATE @Rpt set
		CurrentDay = 0,
		CurrentMonth = 0,
		CurrentYear = 0,
		LastDay =  0,
		LastMonth =  0,
		LastYear =  0
WHERE Code = 64

DECLARE @_m278 DECIMAL(38, 6) = 0;
    DECLARE @_m279 DECIMAL(38, 6) = 0;
    DECLARE @_m280 DECIMAL(38, 6) = 0;
    DECLARE @_m281 DECIMAL(38, 6) = 0;
    DECLARE @_m282 DECIMAL(38, 6) = 0;
    DECLARE @_m283 DECIMAL(38, 6) = 0;
    SELECT @_m278 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @BDm1_Start AND b.ChangeDate < @BDm1_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m279 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @BDm1_MStart AND b.ChangeDate < @BDm1_MNext)) AND ((b.ChangeDate < @BDm1_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m280 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @BDm1_YStart AND b.ChangeDate < @BDm1_YNext)) AND ((b.ChangeDate < @BDm1_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m281 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @LBD_Start AND b.ChangeDate < @LBD_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m282 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @LBD_MStart AND b.ChangeDate < @LBD_MNext)) AND ((b.ChangeDate < @LBD_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m283 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @LBD_YStart AND b.ChangeDate < @LBD_YNext)) AND ((b.ChangeDate < @LBD_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM dbo.Room a WITH (NOLOCK), dbo.RoomStatusHistory b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.RoomNo = b.RoomNo) AND (a.RoomTypeID = c.ID) AND (c.IsPseudo <> 1) AND ((b.NewValue = '4')) AND ((((b.ChangeDate >= @BDm1_Start AND b.ChangeDate < @BDm1_Next))) OR (((b.ChangeDate >= @BDm1_MStart AND b.ChangeDate < @BDm1_MNext)) AND ((b.ChangeDate < @BDm1_Next))) OR (((b.ChangeDate >= @BDm1_YStart AND b.ChangeDate < @BDm1_YNext)) AND ((b.ChangeDate < @BDm1_Next))) OR (((b.ChangeDate >= @LBD_Start AND b.ChangeDate < @LBD_Next))) OR (((b.ChangeDate >= @LBD_MStart AND b.ChangeDate < @LBD_MNext)) AND ((b.ChangeDate < @LBD_Next))) OR (((b.ChangeDate >= @LBD_YStart AND b.ChangeDate < @LBD_YNext)) AND ((b.ChangeDate < @LBD_Next))));
    UPDATE @Rpt SET
		CurrentDay =	@_m278,
		CurrentMonth =  @_m279,
		CurrentYear =   @_m280,
		LastDay =		@_m281,
		LastMonth =		@_m282,
		LastYear =		@_m283
WHERE Code = 65

DECLARE @_m284 DECIMAL(38, 6) = 0;
    DECLARE @_m285 DECIMAL(38, 6) = 0;
    DECLARE @_m286 DECIMAL(38, 6) = 0;
    DECLARE @_m287 DECIMAL(38, 6) = 0;
    DECLARE @_m288 DECIMAL(38, 6) = 0;
    DECLARE @_m289 DECIMAL(38, 6) = 0;
    SELECT @_m284 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @BDm1_Start AND b.ChangeDate < @BDm1_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m285 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @BDm1_MStart AND b.ChangeDate < @BDm1_MNext)) AND ((b.ChangeDate < @BDm1_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m286 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @BDm1_YStart AND b.ChangeDate < @BDm1_YNext)) AND ((b.ChangeDate < @BDm1_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m287 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @LBD_Start AND b.ChangeDate < @LBD_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m288 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @LBD_MStart AND b.ChangeDate < @LBD_MNext)) AND ((b.ChangeDate < @LBD_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m289 = ISNULL(SUM(CASE WHEN (((b.ChangeDate >= @LBD_YStart AND b.ChangeDate < @LBD_YNext)) AND ((b.ChangeDate < @LBD_Next))) AND (b.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM dbo.Room a WITH (NOLOCK), dbo.RoomStatusHistory b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.RoomNo = b.RoomNo) AND (a.RoomTypeID = c.ID) AND (c.IsPseudo <> 1) AND ((b.NewValue = '2')) AND ((((b.ChangeDate >= @BDm1_Start AND b.ChangeDate < @BDm1_Next))) OR (((b.ChangeDate >= @BDm1_MStart AND b.ChangeDate < @BDm1_MNext)) AND ((b.ChangeDate < @BDm1_Next))) OR (((b.ChangeDate >= @BDm1_YStart AND b.ChangeDate < @BDm1_YNext)) AND ((b.ChangeDate < @BDm1_Next))) OR (((b.ChangeDate >= @LBD_Start AND b.ChangeDate < @LBD_Next))) OR (((b.ChangeDate >= @LBD_MStart AND b.ChangeDate < @LBD_MNext)) AND ((b.ChangeDate < @LBD_Next))) OR (((b.ChangeDate >= @LBD_YStart AND b.ChangeDate < @LBD_YNext)) AND ((b.ChangeDate < @LBD_Next))));
    UPDATE @Rpt SET
		CurrentDay =	@_m284,
		CurrentMonth =  @_m285,
		CurrentYear =   @_m286,
		LastDay =		@_m287,
		LastMonth =		@_m288,
		LastYear =		@_m289
WHERE Code = 66

DECLARE @_m290 DECIMAL(38, 6) = 0;
    DECLARE @_m291 DECIMAL(38, 6) = 0;
    SELECT @_m290 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m291 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK), dbo.Room d WITH (NOLOCK)
    WHERE (a.RoomID = d.ID) AND (a.MainGuest = 1) AND (a.ReservationNo > 0) AND (a.status IN (1,2,6)) AND (a.IsPseudo =0) AND ((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) = 1) AND (d.OccupancyMax > 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m292 DECIMAL(38, 6) = 0;
    DECLARE @_m293 DECIMAL(38, 6) = 0;
    DECLARE @_m294 DECIMAL(38, 6) = 0;
    DECLARE @_m295 DECIMAL(38, 6) = 0;
    SELECT @_m292 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportMonth = 1)) AND (((a.DepartureDate < @BDm1_Next) OR (a.ArrivalDate < @BDm1_Next) AND (a.DepartureDate >= @BDm1_Start)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m293 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInReportYear = 1)) AND (((a.DepartureDate < @BDm1_Next) OR (a.ArrivalDate < @BDm1_Next) AND (a.DepartureDate >= @BDm1_Start)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m294 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonMonth = 1)) AND (((a.DepartureDate < @LBD_Next) OR (a.ArrivalDate < @LBD_Next) AND (a.DepartureDate >= @LBD_Start)))) THEN a.NoOfRoom ELSE 0 END), 0), @_m295 = ISNULL(SUM(CASE WHEN (((a.HasBoundaryInComparisonYear = 1)) AND (((a.DepartureDate < @LBD_Next) OR (a.ArrivalDate < @LBD_Next) AND (a.DepartureDate >= @LBD_Start)))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Room c WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.RoomID = c.ID) AND (a.MainGuest = 1) AND (a.ReservationNo > 0) AND (a.status IN (1,2,6)) AND (a.IsPseudo =0) AND ((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) = 1) AND (c.OccupancyMax > 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.HasBoundaryInReportMonth = 1)) AND (((a.DepartureDate < @BDm1_Next) OR (a.ArrivalDate < @BDm1_Next) AND (a.DepartureDate >= @BDm1_Start)))) OR (((a.HasBoundaryInReportYear = 1)) AND (((a.DepartureDate < @BDm1_Next) OR (a.ArrivalDate < @BDm1_Next) AND (a.DepartureDate >= @BDm1_Start)))) OR (((a.HasBoundaryInComparisonMonth = 1)) AND (((a.DepartureDate < @LBD_Next) OR (a.ArrivalDate < @LBD_Next) AND (a.DepartureDate >= @LBD_Start)))) OR (((a.HasBoundaryInComparisonYear = 1)) AND (((a.DepartureDate < @LBD_Next) OR (a.ArrivalDate < @LBD_Next) AND (a.DepartureDate >= @LBD_Start))))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt
SET     CurrentDay	= @_m290,
		CurrentMonth= @_m292,
		CurrentYear =  @_m293,
		LastDay		= @_m291,
		LastMonth	= @_m294,
		LastYear	= @_m295
WHERE Code = 67

DECLARE @_m296 DECIMAL(38, 6) = 0;
    DECLARE @_m297 DECIMAL(38, 6) = 0;
    DECLARE @_m298 DECIMAL(38, 6) = 0;
    DECLARE @_m299 DECIMAL(38, 6) = 0;
    DECLARE @_m300 DECIMAL(38, 6) = 0;
    DECLARE @_m301 DECIMAL(38, 6) = 0;
    SELECT @_m296 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,6))) THEN b.Quantity ELSE 0 END), 0), @_m297 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN b.Quantity ELSE 0 END), 0), @_m298 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN b.Quantity ELSE 0 END), 0), @_m299 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN b.Quantity ELSE 0 END), 0), @_m300 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN b.Quantity ELSE 0 END), 0), @_m301 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN b.Quantity ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationItemInventory as b WITH (NOLOCK), ReservationType as c WITH (NOLOCK), RoomType r WITH (NOLOCK)
    WHERE (a.ID = b.ReservationID) AND (a.ReservationTypeID= c.ID) AND (a.RoomTypeID=r.ID) AND (c.Deduct=1) AND (a.MainGuest=1) AND (r.IsPseudo<>1) AND (b.Code = 'CRIB') AND (((a.Status IN (1,6))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m296,
			CurrentMonth =	@_m297,
			CurrentYear =	@_m298,
			LastDay =		@_m299,
			LastMonth =		@_m300,
			LastYear =		@_m301
WHERE Code = 68

DECLARE @_m302 DECIMAL(38, 6) = 0;
    DECLARE @_m303 DECIMAL(38, 6) = 0;
    DECLARE @_m304 DECIMAL(38, 6) = 0;
    DECLARE @_m305 DECIMAL(38, 6) = 0;
    DECLARE @_m306 DECIMAL(38, 6) = 0;
    DECLARE @_m307 DECIMAL(38, 6) = 0;
    SELECT @_m302 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,6))) THEN b.Quantity ELSE 0 END), 0), @_m303 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN b.Quantity ELSE 0 END), 0), @_m304 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN b.Quantity ELSE 0 END), 0), @_m305 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) THEN b.Quantity ELSE 0 END), 0), @_m306 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) THEN b.Quantity ELSE 0 END), 0), @_m307 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next))) THEN b.Quantity ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationItemInventory as b WITH (NOLOCK), ReservationType as c WITH (NOLOCK), RoomType r WITH (NOLOCK)
    WHERE (a.ID = b.ReservationID) AND (a.ReservationTypeID= c.ID) AND (a.RoomTypeID=r.ID) AND (c.Deduct=1) AND (a.MainGuest=1) AND (r.IsPseudo<>1) AND (b.Code = 'EB') AND (((a.Status IN (1,6))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate >= @LBD_Start AND a.DepartureDate < @LBD_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_MStart AND a.DepartureDate < @LBD_MNext)) AND ((a.DepartureDate < @LBD_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBD_YStart AND a.DepartureDate < @LBD_YNext)) AND ((a.DepartureDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m302,
			CurrentMonth =	@_m303,
			CurrentYear =	@_m304,
			LastDay =		@_m305,
			LastMonth =		@_m306,
			LastYear =		@_m307
WHERE Code = 69

DECLARE @_r308_2_CurrentDay DECIMAL(18, 2) = 0, @_r308_2_CurrentMonth DECIMAL(18, 2) = 0, @_r308_2_CurrentYear DECIMAL(18, 2) = 0, @_r308_2_LastDay DECIMAL(18, 2) = 0, @_r308_2_LastMonth DECIMAL(18, 2) = 0, @_r308_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r308_2_CurrentDay = ISNULL(CurrentDay, 0), @_r308_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r308_2_CurrentYear = ISNULL(CurrentYear, 0), @_r308_2_LastDay = ISNULL(LastDay, 0), @_r308_2_LastMonth = ISNULL(LastMonth, 0), @_r308_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    DECLARE @_r308_16_CurrentDay DECIMAL(18, 2) = 0, @_r308_16_CurrentMonth DECIMAL(18, 2) = 0, @_r308_16_CurrentYear DECIMAL(18, 2) = 0, @_r308_16_LastDay DECIMAL(18, 2) = 0, @_r308_16_LastMonth DECIMAL(18, 2) = 0, @_r308_16_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r308_16_CurrentDay = ISNULL(CurrentDay, 0), @_r308_16_CurrentMonth = ISNULL(CurrentMonth, 0), @_r308_16_CurrentYear = ISNULL(CurrentYear, 0), @_r308_16_LastDay = ISNULL(LastDay, 0), @_r308_16_LastMonth = ISNULL(LastMonth, 0), @_r308_16_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 16;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r308_16_CurrentDay = 0 THEN 0 ELSE
							 ((@_r308_2_CurrentDay-@CurrentDayOOO)
							/ @_r308_16_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r308_16_CurrentMonth = 0 THEN 0 ELSE
							 ((@_r308_2_CurrentMonth -@CurrentMonthOOO)
							/ @_r308_16_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r308_16_CurrentYear = 0 THEN 0 ELSE
							 ((@_r308_2_CurrentYear-@CurrentYearOOO)
							/ @_r308_16_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r308_16_LastDay = 0 THEN 0 ELSE
							 ((@_r308_2_LastDay -@LastDayOOO)
							/ @_r308_16_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r308_16_LastMonth = 0 THEN 0 ELSE
							 ((@_r308_2_LastMonth-@LastMonthOOO)
							/ @_r308_16_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r308_16_LastYear = 0 THEN 0 ELSE
							 ((@_r308_2_LastYear -@LastYearOOO)
							/ @_r308_16_LastYear)*100
						END
WHERE Code = 70

DECLARE @_m309 DECIMAL(38, 6) = 0;
    DECLARE @_m310 DECIMAL(38, 6) = 0;
    DECLARE @_m311 DECIMAL(38, 6) = 0;
    SELECT @_m309 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m310 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m311 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0)
    FROM #FolioDaily AS c WITH (NOLOCK) LEFT OUTER JOIN dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
    WHERE (d.Type <>1) AND (c.TransactionGroupID = 1) AND (((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1))) AND (c.Amount<>0) AND ((((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m312 DECIMAL(38, 6) = 0;
    DECLARE @_m313 DECIMAL(38, 6) = 0;
    DECLARE @_m314 DECIMAL(38, 6) = 0;
    SELECT @_m312 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m313 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m314 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID = 1) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
		CurrentDay =	@_m309,
		CurrentMonth =	@_m310,
			CurrentYear =	@_m311,
			LastDay =		@_m312,
			LastMonth =		@_m313,
			LastYear =		@_m314
WHERE Code = 79

DECLARE @_m315 DECIMAL(38, 6) = 0;
    DECLARE @_m316 DECIMAL(38, 6) = 0;
    DECLARE @_m317 DECIMAL(38, 6) = 0;
    SELECT @_m315 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m316 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m317 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0)
    FROM #FolioDaily AS c WITH (NOLOCK) LEFT OUTER JOIN dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
    WHERE (d.Type <>1) AND (c.TransactionGroupID = 2) AND (((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1))) AND (c.Amount<>0) AND ((((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m318 DECIMAL(38, 6) = 0;
    DECLARE @_m319 DECIMAL(38, 6) = 0;
    DECLARE @_m320 DECIMAL(38, 6) = 0;
    SELECT @_m318 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m319 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m320 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID = 2) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m315,
			CurrentMonth =	@_m316,
			CurrentYear =	@_m317,
			LastDay =		@_m318,
			LastMonth =		@_m319,
			LastYear =		@_m320
WHERE Code = 80

DECLARE @_m321 DECIMAL(38, 6) = 0;
    DECLARE @_m322 DECIMAL(38, 6) = 0;
    DECLARE @_m323 DECIMAL(38, 6) = 0;
    SELECT @_m321 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m322 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m323 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0)
    FROM #FolioDaily AS c WITH (NOLOCK) LEFT OUTER JOIN dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
    WHERE (d.Type <>1) AND (c.TransactionGroupID = 4) AND (((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1))) AND (c.Amount<>0) AND ((((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m324 DECIMAL(38, 6) = 0;
    DECLARE @_m325 DECIMAL(38, 6) = 0;
    DECLARE @_m326 DECIMAL(38, 6) = 0;
    SELECT @_m324 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m325 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m326 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID =4) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m321,
			CurrentMonth =	@_m322,
			CurrentYear =	@_m323,
			LastDay =		@_m324,
			LastMonth =		@_m325,
			LastYear =		@_m326
WHERE Code = 81

DECLARE @_m327 DECIMAL(38, 6) = 0;
    DECLARE @_m328 DECIMAL(38, 6) = 0;
    DECLARE @_m329 DECIMAL(38, 6) = 0;
    SELECT @_m327 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m328 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0), @_m329 = ISNULL(SUM(CASE WHEN (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next))) THEN c.Amount ELSE 0 END), 0)
    FROM #FolioDaily AS c WITH (NOLOCK) LEFT OUTER JOIN dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
    WHERE (d.Type <>1) AND (c.TransactionGroupID <> 8) AND (((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1))) AND (c.Amount<>0) AND ((((c.TransactionDate >= @BDm1_Start AND c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_MStart AND c.TransactionDate < @BDm1_MNext)) AND ((c.TransactionDate < @BDm1_Next))) OR (((c.TransactionDate >= @BDm1_YStart AND c.TransactionDate < @BDm1_YNext)) AND ((c.TransactionDate < @BDm1_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
CurrentDay	= @_m327,
 CurrentMonth = @_m328 ,
CurrentYear  = @_m329
WHERE Code = 82

DECLARE @_m330 DECIMAL(38, 6) = 0;
    DECLARE @_m331 DECIMAL(38, 6) = 0;
    DECLARE @_m332 DECIMAL(38, 6) = 0;
    DECLARE @_m333 DECIMAL(38, 6) = 0;
    DECLARE @_m334 DECIMAL(38, 6) = 0;
    DECLARE @_m335 DECIMAL(38, 6) = 0;
    SELECT @_m330 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m331 = ISNULL(SUM(b.Amt_BDMonth), 0), @_m332 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m333 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m334 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m335 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID = c.ID) AND ((a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (c.Type = 0) AND (c.ID IN (1,2,6)) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m330,
			CurrentMonth =	@_m331,
			CurrentYear =	@_m332,
			LastDay =		@_m333,
			LastMonth =		@_m334,
			LastYear =		@_m335
WHERE Code = 83

DECLARE @_m336 DECIMAL(38, 6) = 0;
    DECLARE @_m337 DECIMAL(38, 6) = 0;
    DECLARE @_m338 DECIMAL(38, 6) = 0;
    DECLARE @_m339 DECIMAL(38, 6) = 0;
    DECLARE @_m340 DECIMAL(38, 6) = 0;
    DECLARE @_m341 DECIMAL(38, 6) = 0;
    SELECT @_m336 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m337 = ISNULL(SUM(b.Amt_BDm1Month), 0), @_m338 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m339 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m340 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m341 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND ((a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)) AND (b.TransactionGroupID = 1) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m336,
			CurrentMonth =	@_m337,
			CurrentYear =	@_m338,
			LastDay =		@_m339,
			LastMonth =		@_m340,
			LastYear =		@_m341
WHERE Code = 84

DECLARE @_r342_2_CurrentDay DECIMAL(18, 2) = 0, @_r342_2_CurrentMonth DECIMAL(18, 2) = 0, @_r342_2_CurrentYear DECIMAL(18, 2) = 0, @_r342_2_LastDay DECIMAL(18, 2) = 0, @_r342_2_LastMonth DECIMAL(18, 2) = 0, @_r342_2_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r342_2_CurrentDay = ISNULL(CurrentDay, 0), @_r342_2_CurrentMonth = ISNULL(CurrentMonth, 0), @_r342_2_CurrentYear = ISNULL(CurrentYear, 0), @_r342_2_LastDay = ISNULL(LastDay, 0), @_r342_2_LastMonth = ISNULL(LastMonth, 0), @_r342_2_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 2;
    DECLARE @_r342_79_CurrentDay DECIMAL(18, 2) = 0, @_r342_79_CurrentMonth DECIMAL(18, 2) = 0, @_r342_79_CurrentYear DECIMAL(18, 2) = 0, @_r342_79_LastDay DECIMAL(18, 2) = 0, @_r342_79_LastMonth DECIMAL(18, 2) = 0, @_r342_79_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r342_79_CurrentDay = ISNULL(CurrentDay, 0), @_r342_79_CurrentMonth = ISNULL(CurrentMonth, 0), @_r342_79_CurrentYear = ISNULL(CurrentYear, 0), @_r342_79_LastDay = ISNULL(LastDay, 0), @_r342_79_LastMonth = ISNULL(LastMonth, 0), @_r342_79_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 79;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r342_2_CurrentDay- @CurrentDayOOO = 0 THEN 0 ELSE
							 (@_r342_79_CurrentDay
							/ (@_r342_2_CurrentDay- @CurrentDayOOO))
						END,
		CurrentMonth= CASE
						WHEN @_r342_2_CurrentMonth - @CurrentMonthOOO= 0 THEN 0 ELSE
							 (@_r342_79_CurrentMonth
							/ (@_r342_2_CurrentMonth - @CurrentMonthOOO))
						END,
		CurrentYear = CASE
						WHEN @_r342_2_CurrentYear-@CurrentYearOOO = 0 THEN 0 ELSE
							 (@_r342_79_CurrentYear
							/ (@_r342_2_CurrentYear-@CurrentYearOOO))
						END,
		LastDay		=CASE
						WHEN @_r342_2_LastDay -@LastDayOOO= 0 THEN 0 ELSE
							 (@_r342_79_LastDay
							/ (@_r342_2_LastDay-@LastDayOOO))
						END,
		LastMonth	= CASE
						WHEN @_r342_2_LastMonth -@LastMonthOOO= 0 THEN 0 ELSE
							 (@_r342_79_LastMonth
							/ (@_r342_2_LastMonth-@LastMonthOOO))
						END,
		LastYear	= CASE
						WHEN @_r342_2_LastYear -@LastYearOOO= 0 THEN 0 ELSE
							 (@_r342_79_LastYear
							/ (@_r342_2_LastYear-@LastYearOOO))
						END
WHERE Code = 71

DECLARE @_r343_10_CurrentDay DECIMAL(18, 2) = 0, @_r343_10_CurrentMonth DECIMAL(18, 2) = 0, @_r343_10_CurrentYear DECIMAL(18, 2) = 0, @_r343_10_LastDay DECIMAL(18, 2) = 0, @_r343_10_LastMonth DECIMAL(18, 2) = 0, @_r343_10_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r343_10_CurrentDay = ISNULL(CurrentDay, 0), @_r343_10_CurrentMonth = ISNULL(CurrentMonth, 0), @_r343_10_CurrentYear = ISNULL(CurrentYear, 0), @_r343_10_LastDay = ISNULL(LastDay, 0), @_r343_10_LastMonth = ISNULL(LastMonth, 0), @_r343_10_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 10;
    DECLARE @_r343_79_CurrentDay DECIMAL(18, 2) = 0, @_r343_79_CurrentMonth DECIMAL(18, 2) = 0, @_r343_79_CurrentYear DECIMAL(18, 2) = 0, @_r343_79_LastDay DECIMAL(18, 2) = 0, @_r343_79_LastMonth DECIMAL(18, 2) = 0, @_r343_79_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r343_79_CurrentDay = ISNULL(CurrentDay, 0), @_r343_79_CurrentMonth = ISNULL(CurrentMonth, 0), @_r343_79_CurrentYear = ISNULL(CurrentYear, 0), @_r343_79_LastDay = ISNULL(LastDay, 0), @_r343_79_LastMonth = ISNULL(LastMonth, 0), @_r343_79_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 79;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r343_10_CurrentDay -@CurrentDayOOO= 0 THEN 0 ELSE
							 (@_r343_79_CurrentDay
							/ (@_r343_10_CurrentDay-@CurrentDayOOO))
						END,
		CurrentMonth= CASE
						WHEN @_r343_10_CurrentMonth -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (@_r343_79_CurrentMonth
							/ (@_r343_10_CurrentMonth-@CurrentMonthOOO))
						END,
		CurrentYear = CASE
						WHEN @_r343_10_CurrentYear -@CurrentYearOOO= 0 THEN 0 ELSE
							 (@_r343_79_CurrentYear
							/ (@_r343_10_CurrentYear-@CurrentYearOOO))
						END,
		LastDay		=CASE
						WHEN @_r343_10_LastDay -@LastDayOOO= 0 THEN 0 ELSE
							 (@_r343_79_LastDay
							/ (@_r343_10_LastDay-@LastDayOOO))
						END,
		LastMonth	= CASE
						WHEN @_r343_10_LastMonth -@LastMonthOOO= 0 THEN 0 ELSE
							 (@_r343_79_LastMonth
							/ (@_r343_10_LastMonth-@LastMonthOOO))
						END,
		LastYear	= CASE
						WHEN @_r343_10_LastYear -@LastYearOOO= 0 THEN 0 ELSE
							 (@_r343_79_LastYear
							/ (@_r343_10_LastYear-@LastYearOOO))
						END
WHERE Code = 72

DECLARE @_r344_9_CurrentDay DECIMAL(18, 2) = 0, @_r344_9_CurrentMonth DECIMAL(18, 2) = 0, @_r344_9_CurrentYear DECIMAL(18, 2) = 0, @_r344_9_LastDay DECIMAL(18, 2) = 0, @_r344_9_LastMonth DECIMAL(18, 2) = 0, @_r344_9_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r344_9_CurrentDay = ISNULL(CurrentDay, 0), @_r344_9_CurrentMonth = ISNULL(CurrentMonth, 0), @_r344_9_CurrentYear = ISNULL(CurrentYear, 0), @_r344_9_LastDay = ISNULL(LastDay, 0), @_r344_9_LastMonth = ISNULL(LastMonth, 0), @_r344_9_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 9;
    DECLARE @_r344_79_CurrentDay DECIMAL(18, 2) = 0, @_r344_79_CurrentMonth DECIMAL(18, 2) = 0, @_r344_79_CurrentYear DECIMAL(18, 2) = 0, @_r344_79_LastDay DECIMAL(18, 2) = 0, @_r344_79_LastMonth DECIMAL(18, 2) = 0, @_r344_79_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r344_79_CurrentDay = ISNULL(CurrentDay, 0), @_r344_79_CurrentMonth = ISNULL(CurrentMonth, 0), @_r344_79_CurrentYear = ISNULL(CurrentYear, 0), @_r344_79_LastDay = ISNULL(LastDay, 0), @_r344_79_LastMonth = ISNULL(LastMonth, 0), @_r344_79_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 79;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r344_9_CurrentDay -@CurrentDayOOO= 0 THEN 0 ELSE
							 (@_r344_79_CurrentDay
							/ (@_r344_9_CurrentDay-@CurrentDayOOO))
						END,
		CurrentMonth= CASE
						WHEN @_r344_9_CurrentMonth -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (@_r344_79_CurrentMonth
							/ (@_r344_9_CurrentMonth-@CurrentMonthOOO))
						END,
		CurrentYear = CASE
						WHEN @_r344_9_CurrentYear -@CurrentYearOOO= 0 THEN 0 ELSE
							 (@_r344_79_CurrentYear
							/ (@_r344_9_CurrentYear-@CurrentYearOOO))
						END,
		LastDay		=CASE
						WHEN @_r344_9_LastDay -@LastDayOOO= 0 THEN 0 ELSE
							 (@_r344_79_LastDay
							/ (@_r344_9_LastDay-@LastDayOOO))
						END,
		LastMonth	= CASE
						WHEN @_r344_9_LastMonth -@LastMonthOOO= 0 THEN 0 ELSE
							 (@_r344_79_LastMonth
							/ (@_r344_9_LastMonth-@LastMonthOOO))
						END,
		LastYear	= CASE
						WHEN @_r344_9_LastYear-@LastYearOOO = 0 THEN 0 ELSE
							 (@_r344_79_LastYear
							/ (@_r344_9_LastYear-@LastYearOOO))
						END
WHERE Code = 73

DECLARE @_r345_8_CurrentDay DECIMAL(18, 2) = 0, @_r345_8_CurrentMonth DECIMAL(18, 2) = 0, @_r345_8_CurrentYear DECIMAL(18, 2) = 0, @_r345_8_LastDay DECIMAL(18, 2) = 0, @_r345_8_LastMonth DECIMAL(18, 2) = 0, @_r345_8_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r345_8_CurrentDay = ISNULL(CurrentDay, 0), @_r345_8_CurrentMonth = ISNULL(CurrentMonth, 0), @_r345_8_CurrentYear = ISNULL(CurrentYear, 0), @_r345_8_LastDay = ISNULL(LastDay, 0), @_r345_8_LastMonth = ISNULL(LastMonth, 0), @_r345_8_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 8;
    DECLARE @_r345_79_CurrentDay DECIMAL(18, 2) = 0, @_r345_79_CurrentMonth DECIMAL(18, 2) = 0, @_r345_79_CurrentYear DECIMAL(18, 2) = 0, @_r345_79_LastDay DECIMAL(18, 2) = 0, @_r345_79_LastMonth DECIMAL(18, 2) = 0, @_r345_79_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r345_79_CurrentDay = ISNULL(CurrentDay, 0), @_r345_79_CurrentMonth = ISNULL(CurrentMonth, 0), @_r345_79_CurrentYear = ISNULL(CurrentYear, 0), @_r345_79_LastDay = ISNULL(LastDay, 0), @_r345_79_LastMonth = ISNULL(LastMonth, 0), @_r345_79_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 79;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r345_8_CurrentDay -@CurrentDayOOO= 0 THEN 0 ELSE
							 (@_r345_79_CurrentDay
							/ (@_r345_8_CurrentDay-@CurrentDayOOO))
						END,
		CurrentMonth= CASE
						WHEN @_r345_8_CurrentMonth -@CurrentMonthOOO = 0 THEN 0 ELSE
							 (@_r345_79_CurrentMonth
							/ (@_r345_8_CurrentMonth-@CurrentMonthOOO))
						END,
		CurrentYear = CASE
						WHEN @_r345_8_CurrentYear -@CurrentYearOOO= 0 THEN 0 ELSE
							 (@_r345_79_CurrentYear
							/ (@_r345_8_CurrentYear-@CurrentYearOOO))
						END,
		LastDay		=CASE
						WHEN @_r345_8_LastDay -@LastDayOOO= 0 THEN 0 ELSE
							 (@_r345_79_LastDay
							/(@_r345_8_LastDay-@LastDayOOO))
						END,
		LastMonth	= CASE
						WHEN @_r345_8_LastMonth -@LastMonthOOO= 0 THEN 0 ELSE
							 (@_r345_79_LastMonth
							/ (@_r345_8_LastMonth-@LastMonthOOO))
						END,
		LastYear	= CASE
						WHEN @_r345_8_LastYear -@LastYearOOO= 0 THEN 0 ELSE
							 (@_r345_79_LastYear
							/ (@_r345_8_LastYear-@LastYearOOO))
						END
WHERE Code = 74

DECLARE @_r346_16_CurrentDay DECIMAL(18, 2) = 0, @_r346_16_CurrentMonth DECIMAL(18, 2) = 0, @_r346_16_CurrentYear DECIMAL(18, 2) = 0, @_r346_16_LastDay DECIMAL(18, 2) = 0, @_r346_16_LastMonth DECIMAL(18, 2) = 0, @_r346_16_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r346_16_CurrentDay = ISNULL(CurrentDay, 0), @_r346_16_CurrentMonth = ISNULL(CurrentMonth, 0), @_r346_16_CurrentYear = ISNULL(CurrentYear, 0), @_r346_16_LastDay = ISNULL(LastDay, 0), @_r346_16_LastMonth = ISNULL(LastMonth, 0), @_r346_16_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 16;
    DECLARE @_r346_79_CurrentDay DECIMAL(18, 2) = 0, @_r346_79_CurrentMonth DECIMAL(18, 2) = 0, @_r346_79_CurrentYear DECIMAL(18, 2) = 0, @_r346_79_LastDay DECIMAL(18, 2) = 0, @_r346_79_LastMonth DECIMAL(18, 2) = 0, @_r346_79_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r346_79_CurrentDay = ISNULL(CurrentDay, 0), @_r346_79_CurrentMonth = ISNULL(CurrentMonth, 0), @_r346_79_CurrentYear = ISNULL(CurrentYear, 0), @_r346_79_LastDay = ISNULL(LastDay, 0), @_r346_79_LastMonth = ISNULL(LastMonth, 0), @_r346_79_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 79;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r346_16_CurrentDay = 0 THEN 0 ELSE
							 (@_r346_79_CurrentDay
							/ @_r346_16_CurrentDay)
						END,
		CurrentMonth= CASE
						WHEN @_r346_16_CurrentMonth = 0 THEN 0 ELSE
							 (@_r346_79_CurrentMonth
							/ @_r346_16_CurrentMonth)
						END,
		CurrentYear = CASE
						WHEN @_r346_16_CurrentYear = 0 THEN 0 ELSE
							 (@_r346_79_CurrentYear
							/ @_r346_16_CurrentYear)
						END,
		LastDay		=CASE
						WHEN @_r346_16_LastDay = 0 THEN 0 ELSE
							 (@_r346_79_LastDay
							/ @_r346_16_LastDay)
						END,
		LastMonth	= CASE
						WHEN @_r346_16_LastMonth = 0 THEN 0 ELSE
							 (@_r346_79_LastMonth
							/ @_r346_16_LastMonth)
						END,
		LastYear	= CASE
						WHEN @_r346_16_LastYear = 0 THEN 0 ELSE
							 (@_r346_79_LastYear
							/ @_r346_16_LastYear)
						END
WHERE Code = 75

DECLARE @_r347_18_CurrentDay DECIMAL(18, 2) = 0, @_r347_18_CurrentMonth DECIMAL(18, 2) = 0, @_r347_18_CurrentYear DECIMAL(18, 2) = 0, @_r347_18_LastDay DECIMAL(18, 2) = 0, @_r347_18_LastMonth DECIMAL(18, 2) = 0, @_r347_18_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r347_18_CurrentDay = ISNULL(CurrentDay, 0), @_r347_18_CurrentMonth = ISNULL(CurrentMonth, 0), @_r347_18_CurrentYear = ISNULL(CurrentYear, 0), @_r347_18_LastDay = ISNULL(LastDay, 0), @_r347_18_LastMonth = ISNULL(LastMonth, 0), @_r347_18_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 18;
    DECLARE @_r347_22_CurrentDay DECIMAL(18, 2) = 0, @_r347_22_CurrentMonth DECIMAL(18, 2) = 0, @_r347_22_CurrentYear DECIMAL(18, 2) = 0, @_r347_22_LastDay DECIMAL(18, 2) = 0, @_r347_22_LastMonth DECIMAL(18, 2) = 0, @_r347_22_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r347_22_CurrentDay = ISNULL(CurrentDay, 0), @_r347_22_CurrentMonth = ISNULL(CurrentMonth, 0), @_r347_22_CurrentYear = ISNULL(CurrentYear, 0), @_r347_22_LastDay = ISNULL(LastDay, 0), @_r347_22_LastMonth = ISNULL(LastMonth, 0), @_r347_22_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 22;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r347_18_CurrentDay = 0 THEN 0 ELSE
							 (@_r347_22_CurrentDay
							/ @_r347_18_CurrentDay)
						END,
		CurrentMonth= CASE
						WHEN @_r347_18_CurrentMonth = 0 THEN 0 ELSE
							 (@_r347_22_CurrentMonth
							/ @_r347_18_CurrentMonth)
						END,
		CurrentYear = CASE
						WHEN @_r347_18_CurrentYear = 0 THEN 0 ELSE
							 (@_r347_22_CurrentYear
							/ @_r347_18_CurrentYear)
						END,
		LastDay		=CASE
						WHEN @_r347_18_LastDay = 0 THEN 0 ELSE
							 (@_r347_22_LastDay
							/ @_r347_18_LastDay)
						END,
		LastMonth	= CASE
						WHEN @_r347_18_LastMonth = 0 THEN 0 ELSE
							 (@_r347_22_LastMonth
							/ @_r347_18_LastMonth)
						END,
		LastYear	= CASE
						WHEN @_r347_18_LastYear = 0 THEN 0 ELSE
							 (@_r347_22_LastYear
							/ @_r347_18_LastYear)
						END
WHERE Code = 76

DECLARE @_r348_22_CurrentDay DECIMAL(18, 2) = 0, @_r348_22_CurrentMonth DECIMAL(18, 2) = 0, @_r348_22_CurrentYear DECIMAL(18, 2) = 0, @_r348_22_LastDay DECIMAL(18, 2) = 0, @_r348_22_LastMonth DECIMAL(18, 2) = 0, @_r348_22_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r348_22_CurrentDay = ISNULL(CurrentDay, 0), @_r348_22_CurrentMonth = ISNULL(CurrentMonth, 0), @_r348_22_CurrentYear = ISNULL(CurrentYear, 0), @_r348_22_LastDay = ISNULL(LastDay, 0), @_r348_22_LastMonth = ISNULL(LastMonth, 0), @_r348_22_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 22;
    DECLARE @_r348_83_CurrentDay DECIMAL(18, 2) = 0, @_r348_83_CurrentMonth DECIMAL(18, 2) = 0, @_r348_83_CurrentYear DECIMAL(18, 2) = 0, @_r348_83_LastDay DECIMAL(18, 2) = 0, @_r348_83_LastMonth DECIMAL(18, 2) = 0, @_r348_83_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r348_83_CurrentDay = ISNULL(CurrentDay, 0), @_r348_83_CurrentMonth = ISNULL(CurrentMonth, 0), @_r348_83_CurrentYear = ISNULL(CurrentYear, 0), @_r348_83_LastDay = ISNULL(LastDay, 0), @_r348_83_LastMonth = ISNULL(LastMonth, 0), @_r348_83_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 83;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r348_22_CurrentDay = 0 THEN 0 ELSE
							 (@_r348_83_CurrentDay
							/ @_r348_22_CurrentDay)
						END,
		CurrentMonth= CASE
						WHEN @_r348_22_CurrentMonth = 0 THEN 0 ELSE
							 (@_r348_83_CurrentMonth
							/ @_r348_22_CurrentMonth)
						END,
		CurrentYear = CASE
						WHEN @_r348_22_CurrentYear = 0 THEN 0 ELSE
							 (@_r348_83_CurrentYear
							/ @_r348_22_CurrentYear)
						END,
		LastDay		=CASE
						WHEN @_r348_22_LastDay = 0 THEN 0 ELSE
							 (@_r348_83_LastDay
							/ @_r348_22_LastDay)
						END,
		LastMonth	= CASE
						WHEN @_r348_22_LastMonth = 0 THEN 0 ELSE
							 (@_r348_83_LastMonth
							/ @_r348_22_LastMonth)
						END,
		LastYear	= CASE
						WHEN @_r348_22_LastYear = 0 THEN 0 ELSE
							 (@_r348_83_LastYear
							/ @_r348_22_LastYear)
						END
WHERE Code = 77

DECLARE @_r349_22_CurrentDay DECIMAL(18, 2) = 0, @_r349_22_CurrentMonth DECIMAL(18, 2) = 0, @_r349_22_CurrentYear DECIMAL(18, 2) = 0, @_r349_22_LastDay DECIMAL(18, 2) = 0, @_r349_22_LastMonth DECIMAL(18, 2) = 0, @_r349_22_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r349_22_CurrentDay = ISNULL(CurrentDay, 0), @_r349_22_CurrentMonth = ISNULL(CurrentMonth, 0), @_r349_22_CurrentYear = ISNULL(CurrentYear, 0), @_r349_22_LastDay = ISNULL(LastDay, 0), @_r349_22_LastMonth = ISNULL(LastMonth, 0), @_r349_22_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 22;
    DECLARE @_r349_84_CurrentDay DECIMAL(18, 2) = 0, @_r349_84_CurrentMonth DECIMAL(18, 2) = 0, @_r349_84_CurrentYear DECIMAL(18, 2) = 0, @_r349_84_LastDay DECIMAL(18, 2) = 0, @_r349_84_LastMonth DECIMAL(18, 2) = 0, @_r349_84_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r349_84_CurrentDay = ISNULL(CurrentDay, 0), @_r349_84_CurrentMonth = ISNULL(CurrentMonth, 0), @_r349_84_CurrentYear = ISNULL(CurrentYear, 0), @_r349_84_LastDay = ISNULL(LastDay, 0), @_r349_84_LastMonth = ISNULL(LastMonth, 0), @_r349_84_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 84;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r349_22_CurrentDay = 0 THEN 0 ELSE
							 (@_r349_84_CurrentDay
							/ @_r349_22_CurrentDay)
						END,
		CurrentMonth= CASE
						WHEN @_r349_22_CurrentMonth = 0 THEN 0 ELSE
							 (@_r349_84_CurrentMonth
							/ @_r349_22_CurrentMonth)
						END,
		CurrentYear = CASE
						WHEN @_r349_22_CurrentYear = 0 THEN 0 ELSE
							 (@_r349_84_CurrentYear
							/ @_r349_22_CurrentYear)
						END,
		LastDay		=CASE
						WHEN @_r349_22_LastDay = 0 THEN 0 ELSE
							 (@_r349_84_LastDay
							/ @_r349_22_LastDay)
						END,
		LastMonth	= CASE
						WHEN @_r349_22_LastMonth = 0 THEN 0 ELSE
							 (@_r349_84_LastMonth
							/ @_r349_22_LastMonth)
						END,
		LastYear	= CASE
						WHEN @_r349_22_LastYear = 0 THEN 0 ELSE
							 (@_r349_84_LastYear
							/ @_r349_22_LastYear)
						END
WHERE Code = 78

DECLARE @_m350 DECIMAL(38, 6) = 0;
    DECLARE @_m351 DECIMAL(38, 6) = 0;
    DECLARE @_m352 DECIMAL(38, 6) = 0;
    DECLARE @_m353 DECIMAL(38, 6) = 0;
    DECLARE @_m354 DECIMAL(38, 6) = 0;
    DECLARE @_m355 DECIMAL(38, 6) = 0;
    SELECT @_m350 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m351 = ISNULL(SUM(b.Amt_BDm1Month), 0), @_m352 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m353 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m354 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m355 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID = c.ID) AND (a.BusinessBlockID =0) AND (a.ProfileAgentID =0) AND (a.ProfileCompanyID =0) AND (c.Type = 0) AND (c.ID IN (1,2,6)) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m350,
			CurrentMonth =	@_m351,
			CurrentYear =	@_m352,
			LastDay =		@_m353,
			LastMonth =		@_m354,
			LastYear =		@_m355
WHERE Code = 85

DECLARE @_m356 DECIMAL(38, 6) = 0;
    DECLARE @_m357 DECIMAL(38, 6) = 0;
    DECLARE @_m358 DECIMAL(38, 6) = 0;
    DECLARE @_m359 DECIMAL(38, 6) = 0;
    DECLARE @_m360 DECIMAL(38, 6) = 0;
    DECLARE @_m361 DECIMAL(38, 6) = 0;
    SELECT @_m356 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m357 = ISNULL(SUM(b.Amt_BDm1Month), 0), @_m358 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m359 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m360 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m361 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (a.BusinessBlockID =0) AND (a.ProfileAgentID =0) AND (a.ProfileCompanyID =0) AND (b.TransactionGroupID = 1) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m356,
			CurrentMonth =	@_m357,
			CurrentYear =	@_m358,
			LastDay =		@_m359,
			LastMonth =		@_m360,
			LastYear =		@_m361
WHERE Code = 86

DECLARE @_m362 DECIMAL(38, 6) = 0;
    DECLARE @_m363 DECIMAL(38, 6) = 0;
    DECLARE @_m364 DECIMAL(38, 6) = 0;
    DECLARE @_m365 DECIMAL(38, 6) = 0;
    DECLARE @_m366 DECIMAL(38, 6) = 0;
    DECLARE @_m367 DECIMAL(38, 6) = 0;
    SELECT @_m362 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m363 = ISNULL(SUM(b.Amt_BDm1Month), 0), @_m364 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m365 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m366 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m367 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID = c.ID) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (c.Type = 0) AND (c.ID IN (1,2,6)) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m362,
			CurrentMonth =	@_m363,
			CurrentYear =	@_m364,
			LastDay =		@_m365,
			LastMonth =		@_m366,
			LastYear =		@_m367
WHERE Code = 87

DECLARE @_m368 DECIMAL(38, 6) = 0;
    DECLARE @_m369 DECIMAL(38, 6) = 0;
    DECLARE @_m370 DECIMAL(38, 6) = 0;
    DECLARE @_m371 DECIMAL(38, 6) = 0;
    DECLARE @_m372 DECIMAL(38, 6) = 0;
    DECLARE @_m373 DECIMAL(38, 6) = 0;
    SELECT @_m368 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m369 = ISNULL(SUM(b.Amt_BDm1Month), 0), @_m370 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m371 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m372 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m373 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (a.MemberType <> '') AND (a.MemberNo <> '') AND (b.TransactionGroupID = 1) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m368,
			CurrentMonth =	@_m369,
			CurrentYear =	@_m370,
			LastDay =		@_m371,
			LastMonth =		@_m372,
			LastYear =		@_m373
WHERE Code = 88

DECLARE @_r374_16_CurrentDay DECIMAL(18, 2) = 0, @_r374_16_CurrentMonth DECIMAL(18, 2) = 0, @_r374_16_CurrentYear DECIMAL(18, 2) = 0, @_r374_16_LastDay DECIMAL(18, 2) = 0, @_r374_16_LastMonth DECIMAL(18, 2) = 0, @_r374_16_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r374_16_CurrentDay = ISNULL(CurrentDay, 0), @_r374_16_CurrentMonth = ISNULL(CurrentMonth, 0), @_r374_16_CurrentYear = ISNULL(CurrentYear, 0), @_r374_16_LastDay = ISNULL(LastDay, 0), @_r374_16_LastMonth = ISNULL(LastMonth, 0), @_r374_16_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 16;
    DECLARE @_r374_82_CurrentDay DECIMAL(18, 2) = 0, @_r374_82_CurrentMonth DECIMAL(18, 2) = 0, @_r374_82_CurrentYear DECIMAL(18, 2) = 0, @_r374_82_LastDay DECIMAL(18, 2) = 0, @_r374_82_LastMonth DECIMAL(18, 2) = 0, @_r374_82_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r374_82_CurrentDay = ISNULL(CurrentDay, 0), @_r374_82_CurrentMonth = ISNULL(CurrentMonth, 0), @_r374_82_CurrentYear = ISNULL(CurrentYear, 0), @_r374_82_LastDay = ISNULL(LastDay, 0), @_r374_82_LastMonth = ISNULL(LastMonth, 0), @_r374_82_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 82;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r374_16_CurrentDay = 0 THEN 0 ELSE
							 (@_r374_82_CurrentDay
							/ @_r374_16_CurrentDay)
						END,
		CurrentMonth= CASE
						WHEN @_r374_16_CurrentMonth = 0 THEN 0 ELSE
							 (@_r374_82_CurrentMonth
							/ @_r374_16_CurrentMonth)
						END,
		CurrentYear = CASE
						WHEN @_r374_16_CurrentYear = 0 THEN 0 ELSE
							 (@_r374_82_CurrentYear
							/ @_r374_16_CurrentYear)
						END,
		LastDay		=CASE
						WHEN @_r374_16_LastDay = 0 THEN 0 ELSE
							 (@_r374_82_LastDay
							/ @_r374_16_LastDay)
						END,
		LastMonth	= CASE
						WHEN @_r374_16_LastMonth = 0 THEN 0 ELSE
							 (@_r374_82_LastMonth
							/ @_r374_16_LastMonth)
						END,
		LastYear	= CASE
						WHEN @_r374_16_LastYear = 0 THEN 0 ELSE
							 (@_r374_82_LastYear
							/ @_r374_16_LastYear)
						END
WHERE Code = 89

DECLARE @_m375 DECIMAL(38, 6) = 0;
    DECLARE @_m376 DECIMAL(38, 6) = 0;
    DECLARE @_m377 DECIMAL(38, 6) = 0;
    DECLARE @_m378 DECIMAL(38, 6) = 0;
    DECLARE @_m379 DECIMAL(38, 6) = 0;
    DECLARE @_m380 DECIMAL(38, 6) = 0;
    SELECT @_m375 = ISNULL(SUM(b.Amt_BDm1Day), 0), @_m376 = ISNULL(SUM(b.Amt_BDm1Month), 0), @_m377 = ISNULL(SUM(b.Amt_BDm1Year), 0), @_m378 = ISNULL(SUM(b.Amt_LBDDay), 0), @_m379 = ISNULL(SUM(b.Amt_LBDMonth), 0), @_m380 = ISNULL(SUM(b.Amt_LBDYear), 0)
    FROM #Res a WITH (NOLOCK), #RevByRes b WITH (NOLOCK)
    WHERE (a.ID = b.OriginReservationID) AND (b.TransactionGroupID = 3) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt set
			CurrentDay =	@_m375,
			CurrentMonth =	@_m376,
			CurrentYear =	@_m377,
			LastDay =		@_m378,
			LastMonth =		@_m379,
			LastYear =		@_m380
WHERE Code = 90

DECLARE @_m381 DECIMAL(38, 6) = 0;
    DECLARE @_m382 DECIMAL(38, 6) = 0;
    DECLARE @_m383 DECIMAL(38, 6) = 0;
    DECLARE @_m384 DECIMAL(38, 6) = 0;
    DECLARE @_m385 DECIMAL(38, 6) = 0;
    DECLARE @_m386 DECIMAL(38, 6) = 0;
DECLARE @_m387 DECIMAL(38, 6) = 0;
    DECLARE @_m388 DECIMAL(38, 6) = 0;
    DECLARE @_m389 DECIMAL(38, 6) = 0;
    DECLARE @_m390 DECIMAL(38, 6) = 0;
    DECLARE @_m391 DECIMAL(38, 6) = 0;
    DECLARE @_m392 DECIMAL(38, 6) = 0;
    SELECT
        @_m381 = ISNULL(SUM(CASE WHEN ((a.status IN (0,5)) AND ((a.ArrivalDate >= @TMR_Start AND a.ArrivalDate < @TMR_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m382 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMR_MStart AND a.ArrivalDate < @TMR_MNext)) AND ((a.ArrivalDate < @TMR_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m383 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMR_YStart AND a.ArrivalDate < @TMR_YNext)) AND ((a.ArrivalDate < @TMR_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m384 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_Start AND a.ArrivalDate < @TMRLY_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m385 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_MStart AND a.ArrivalDate < @TMRLY_MNext)) AND ((a.ArrivalDate < @TMRLY_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m386 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_YStart AND a.ArrivalDate < @TMRLY_YNext)) AND ((a.ArrivalDate < @TMRLY_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m387 = ISNULL(SUM(CASE WHEN ((a.status IN (0,5)) AND ((a.ArrivalDate >= @TMR_Start AND a.ArrivalDate < @TMR_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m388 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMR_MStart AND a.ArrivalDate < @TMR_MNext)) AND ((a.ArrivalDate < @TMR_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m389 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMR_YStart AND a.ArrivalDate < @TMR_YNext)) AND ((a.ArrivalDate < @TMR_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m390 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_Start AND a.ArrivalDate < @TMRLY_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m391 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_MStart AND a.ArrivalDate < @TMRLY_MNext)) AND ((a.ArrivalDate < @TMRLY_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m392 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_YStart AND a.ArrivalDate < @TMRLY_YNext)) AND ((a.ArrivalDate < @TMRLY_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (((a.status IN (0,5)) AND ((a.ArrivalDate >= @TMR_Start AND a.ArrivalDate < @TMR_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMR_MStart AND a.ArrivalDate < @TMR_MNext)) AND ((a.ArrivalDate < @TMR_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMR_YStart AND a.ArrivalDate < @TMR_YNext)) AND ((a.ArrivalDate < @TMR_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_Start AND a.ArrivalDate < @TMRLY_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_MStart AND a.ArrivalDate < @TMRLY_MNext)) AND ((a.ArrivalDate < @TMRLY_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @TMRLY_YStart AND a.ArrivalDate < @TMRLY_YNext)) AND ((a.ArrivalDate < @TMRLY_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt SET
		CurrentDay	= @_m381,
		CurrentMonth= @_m382,
		CurrentYear =  @_m383,
		LastDay		= @_m384,
		LastMonth	= @_m385,
		LastYear	= @_m386
WHERE	Code = 95

    UPDATE  @Rpt SET
		CurrentDay	= @_m387,
		CurrentMonth= @_m388,
		CurrentYear =  @_m389,
		LastDay		= @_m390,
		LastMonth	= @_m391,
		LastYear	= @_m392
WHERE	Code = 96

DECLARE @_m393 DECIMAL(38, 6) = 0;
    DECLARE @_m394 DECIMAL(38, 6) = 0;
    DECLARE @_m395 DECIMAL(38, 6) = 0;
    DECLARE @_m396 DECIMAL(38, 6) = 0;
    DECLARE @_m397 DECIMAL(38, 6) = 0;
    DECLARE @_m398 DECIMAL(38, 6) = 0;
DECLARE @_m399 DECIMAL(38, 6) = 0;
    DECLARE @_m400 DECIMAL(38, 6) = 0;
    DECLARE @_m401 DECIMAL(38, 6) = 0;
    DECLARE @_m402 DECIMAL(38, 6) = 0;
    DECLARE @_m403 DECIMAL(38, 6) = 0;
    DECLARE @_m404 DECIMAL(38, 6) = 0;
    SELECT
        @_m393 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMR_Start AND a.DepartureDate < @TMR_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m394 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMR_MStart AND a.DepartureDate < @TMR_MNext)) AND ((a.DepartureDate < @TMR_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m395 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMR_YStart AND a.DepartureDate < @TMR_YNext)) AND ((a.DepartureDate < @TMR_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m396 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMRLY_Start AND a.DepartureDate < @TMRLY_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m397 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMRLY_MStart AND a.DepartureDate < @TMRLY_MNext)) AND ((a.DepartureDate < @TMRLY_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m398 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMRLY_YStart AND a.DepartureDate < @TMRLY_YNext)) AND ((a.DepartureDate < @TMRLY_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m399 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMR_Start AND a.DepartureDate < @TMR_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m400 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMR_MStart AND a.DepartureDate < @TMR_MNext)) AND ((a.DepartureDate < @TMR_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m401 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMR_YStart AND a.DepartureDate < @TMR_YNext)) AND ((a.DepartureDate < @TMR_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m402 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMRLY_Start AND a.DepartureDate < @TMRLY_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m403 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMRLY_MStart AND a.DepartureDate < @TMRLY_MNext)) AND ((a.DepartureDate < @TMRLY_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m404 = ISNULL(SUM(CASE WHEN (((a.DepartureDate >= @TMRLY_YStart AND a.DepartureDate < @TMRLY_YNext)) AND ((a.DepartureDate < @TMRLY_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.status NOT IN (3,4,7)) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND ((((a.DepartureDate >= @TMR_Start AND a.DepartureDate < @TMR_Next))) OR (((a.DepartureDate >= @TMR_MStart AND a.DepartureDate < @TMR_MNext)) AND ((a.DepartureDate < @TMR_Next))) OR (((a.DepartureDate >= @TMR_YStart AND a.DepartureDate < @TMR_YNext)) AND ((a.DepartureDate < @TMR_Next))) OR (((a.DepartureDate >= @TMRLY_Start AND a.DepartureDate < @TMRLY_Next))) OR (((a.DepartureDate >= @TMRLY_MStart AND a.DepartureDate < @TMRLY_MNext)) AND ((a.DepartureDate < @TMRLY_Next))) OR (((a.DepartureDate >= @TMRLY_YStart AND a.DepartureDate < @TMRLY_YNext)) AND ((a.DepartureDate < @TMRLY_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt SET
		CurrentDay	= @_m393,
		CurrentMonth= @_m394,
		CurrentYear =  @_m395,
		LastDay		= @_m396,
		LastMonth	= @_m397,
		LastYear	= @_m398
WHERE	Code = 97

    UPDATE  @Rpt SET
		CurrentDay	= @_m399,
		CurrentMonth= @_m400,
		CurrentYear =  @_m401,
		LastDay		= @_m402,
		LastMonth	= @_m403,
		LastYear	= @_m404
WHERE	Code = 98

DECLARE @_r405_1_CurrentDay DECIMAL(18, 2) = 0, @_r405_1_CurrentMonth DECIMAL(18, 2) = 0, @_r405_1_CurrentYear DECIMAL(18, 2) = 0, @_r405_1_LastDay DECIMAL(18, 2) = 0, @_r405_1_LastMonth DECIMAL(18, 2) = 0, @_r405_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r405_1_CurrentDay = ISNULL(CurrentDay, 0), @_r405_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r405_1_CurrentYear = ISNULL(CurrentYear, 0), @_r405_1_LastDay = ISNULL(LastDay, 0), @_r405_1_LastMonth = ISNULL(LastMonth, 0), @_r405_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    DECLARE @_r405_95_CurrentDay DECIMAL(18, 2) = 0, @_r405_95_CurrentMonth DECIMAL(18, 2) = 0, @_r405_95_CurrentYear DECIMAL(18, 2) = 0, @_r405_95_LastDay DECIMAL(18, 2) = 0, @_r405_95_LastMonth DECIMAL(18, 2) = 0, @_r405_95_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r405_95_CurrentDay = ISNULL(CurrentDay, 0), @_r405_95_CurrentMonth = ISNULL(CurrentMonth, 0), @_r405_95_CurrentYear = ISNULL(CurrentYear, 0), @_r405_95_LastDay = ISNULL(LastDay, 0), @_r405_95_LastMonth = ISNULL(LastMonth, 0), @_r405_95_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 95;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r405_1_CurrentDay = 0 THEN 0 ELSE
							 (@_r405_95_CurrentDay
							/ @_r405_1_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r405_1_CurrentMonth = 0 THEN 0 ELSE
							 (@_r405_95_CurrentMonth
							/ @_r405_1_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r405_1_CurrentYear = 0 THEN 0 ELSE
							 (@_r405_95_CurrentYear
							/ @_r405_1_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r405_1_LastDay = 0 THEN 0 ELSE
							 (@_r405_95_LastDay
							/ @_r405_1_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r405_1_LastMonth = 0 THEN 0 ELSE
							 (@_r405_95_LastMonth
							/ @_r405_1_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r405_1_LastYear = 0 THEN 0 ELSE
							 (@_r405_95_LastYear
							/ @_r405_1_LastYear) *100
						END
WHERE Code = 99

DECLARE @_m406 DECIMAL(38, 6) = 0;
    DECLARE @_m407 DECIMAL(38, 6) = 0;
    SELECT @_m406 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m407 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m408 DECIMAL(38, 6) = 0;
    DECLARE @_m409 DECIMAL(38, 6) = 0;
    DECLARE @_m410 DECIMAL(38, 6) = 0;
    DECLARE @_m411 DECIMAL(38, 6) = 0;
    SELECT @_m408 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m409 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m410 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m411 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND ((a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.MainGuest = 1 AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m406 *100,
		CurrentMonth= @_m408 *100,
		CurrentYear =  @_m409 *100,
		LastDay		= @_m407 *100,
		LastMonth	= @_m410 *100,
		LastYear	= (@CntRoomType * @Hist_CntID_LBD + @_m411) *100
WHERE	Code = 100

DECLARE @_r412_1_CurrentDay DECIMAL(18, 2) = 0, @_r412_1_CurrentMonth DECIMAL(18, 2) = 0, @_r412_1_CurrentYear DECIMAL(18, 2) = 0, @_r412_1_LastDay DECIMAL(18, 2) = 0, @_r412_1_LastMonth DECIMAL(18, 2) = 0, @_r412_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r412_1_CurrentDay = ISNULL(CurrentDay, 0), @_r412_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r412_1_CurrentYear = ISNULL(CurrentYear, 0), @_r412_1_LastDay = ISNULL(LastDay, 0), @_r412_1_LastMonth = ISNULL(LastMonth, 0), @_r412_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    UPDATE  @Rpt SET
		CurrentDay	= (ISNULL((SELECT COUNT(a.id)
							  FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND a.IsPseudo <> 1
							  AND (a.ArrivalDate >= @TMR_Start)
							  AND (a.ArrivalDate < @TMR6_Next)), 0)
							  /@_r412_1_CurrentDay)*100,
		CurrentMonth= 0,
		CurrentYear =  0,
		LastDay		= 0,
		LastMonth	= 0,
		LastYear	= 0
WHERE	Code = 101

UPDATE @Rpt SET CurrentMonth =CurrentDay,CurrentYear =CurrentDay WHERE code =101

DECLARE @_r413_1_CurrentDay DECIMAL(18, 2) = 0, @_r413_1_CurrentMonth DECIMAL(18, 2) = 0, @_r413_1_CurrentYear DECIMAL(18, 2) = 0, @_r413_1_LastDay DECIMAL(18, 2) = 0, @_r413_1_LastMonth DECIMAL(18, 2) = 0, @_r413_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r413_1_CurrentDay = ISNULL(CurrentDay, 0), @_r413_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r413_1_CurrentYear = ISNULL(CurrentYear, 0), @_r413_1_LastDay = ISNULL(LastDay, 0), @_r413_1_LastMonth = ISNULL(LastMonth, 0), @_r413_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    UPDATE  @Rpt SET
		CurrentDay	= (ISNULL((SELECT COUNT(a.id)
							  FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND a.IsPseudo <> 1
							  AND (a.ArrivalDate >= @TMR_Start)
							  AND (a.ArrivalDate < @TMR30_Next)), 0)
							  /@_r413_1_CurrentDay)*100,
		CurrentMonth= 0,
		CurrentYear =  0,
		LastDay		= 0,
		LastMonth	= 0,
		LastYear	= 0
WHERE	Code = 102

UPDATE @Rpt SET CurrentMonth =CurrentDay,CurrentYear =CurrentDay WHERE code =102

DECLARE @_r414_1_CurrentDay DECIMAL(18, 2) = 0, @_r414_1_CurrentMonth DECIMAL(18, 2) = 0, @_r414_1_CurrentYear DECIMAL(18, 2) = 0, @_r414_1_LastDay DECIMAL(18, 2) = 0, @_r414_1_LastMonth DECIMAL(18, 2) = 0, @_r414_1_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r414_1_CurrentDay = ISNULL(CurrentDay, 0), @_r414_1_CurrentMonth = ISNULL(CurrentMonth, 0), @_r414_1_CurrentYear = ISNULL(CurrentYear, 0), @_r414_1_LastDay = ISNULL(LastDay, 0), @_r414_1_LastMonth = ISNULL(LastMonth, 0), @_r414_1_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 1;
    UPDATE  @Rpt SET
		CurrentDay	= (ISNULL((SELECT COUNT(a.id)
							  FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND a.IsPseudo <> 1
							  AND (a.ArrivalDate >= @TMR_Start)
							  AND (a.ArrivalDate < @TMR365_Next)), 0)
							  /@_r414_1_CurrentDay)*100,
		CurrentMonth= 0,
		CurrentYear =  0,
		LastDay		= 0,
		LastMonth	= 0,
		LastYear	= 0
WHERE	Code = 103

UPDATE @Rpt SET CurrentMonth =CurrentDay,CurrentYear =CurrentDay WHERE code =103

DECLARE @_r415_4_CurrentDay DECIMAL(18, 2) = 0, @_r415_4_CurrentMonth DECIMAL(18, 2) = 0, @_r415_4_CurrentYear DECIMAL(18, 2) = 0, @_r415_4_LastDay DECIMAL(18, 2) = 0, @_r415_4_LastMonth DECIMAL(18, 2) = 0, @_r415_4_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r415_4_CurrentDay = ISNULL(CurrentDay, 0), @_r415_4_CurrentMonth = ISNULL(CurrentMonth, 0), @_r415_4_CurrentYear = ISNULL(CurrentYear, 0), @_r415_4_LastDay = ISNULL(LastDay, 0), @_r415_4_LastMonth = ISNULL(LastMonth, 0), @_r415_4_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 4;
    DECLARE @_r415_82_CurrentDay DECIMAL(18, 2) = 0, @_r415_82_CurrentMonth DECIMAL(18, 2) = 0, @_r415_82_CurrentYear DECIMAL(18, 2) = 0, @_r415_82_LastDay DECIMAL(18, 2) = 0, @_r415_82_LastMonth DECIMAL(18, 2) = 0, @_r415_82_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r415_82_CurrentDay = ISNULL(CurrentDay, 0), @_r415_82_CurrentMonth = ISNULL(CurrentMonth, 0), @_r415_82_CurrentYear = ISNULL(CurrentYear, 0), @_r415_82_LastDay = ISNULL(LastDay, 0), @_r415_82_LastMonth = ISNULL(LastMonth, 0), @_r415_82_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 82;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r415_4_CurrentDay -@CurrentDayOOO= 0 THEN 0 ELSE
							 (@_r415_82_CurrentDay
							/ (@_r415_4_CurrentDay-@CurrentDayOOO))
						END,
		CurrentMonth= CASE
						WHEN @_r415_4_CurrentMonth -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (@_r415_82_CurrentMonth
							/ (@_r415_4_CurrentMonth-@CurrentMonthOOO))
						END,
		CurrentYear = CASE
						WHEN @_r415_4_CurrentYear-@CurrentYearOOO = 0 THEN 0 ELSE
							 (@_r415_82_CurrentYear
							/ (@_r415_4_CurrentYear-@CurrentYearOOO))
						END,
		LastDay		=CASE
						WHEN @_r415_4_LastDay -@LastDayOOO= 0 THEN 0 ELSE
							 (@_r415_82_LastDay
							/ (@_r415_4_LastDay-@LastDayOOO))
						END,
		LastMonth	= CASE
						WHEN @_r415_4_LastMonth -@LastMonthOOO= 0 THEN 0 ELSE
							 (@_r415_82_LastMonth
							/ (@_r415_4_LastMonth-@LastMonthOOO))
						END,
		LastYear	= CASE
						WHEN @_r415_4_LastYear-@LastYearOOO = 0 THEN 0 ELSE
							 (@_r415_82_LastYear
							/ (@_r415_4_LastYear-@LastYearOOO))
						END
WHERE Code = 104

DECLARE @_r416_5_CurrentDay DECIMAL(18, 2) = 0, @_r416_5_CurrentMonth DECIMAL(18, 2) = 0, @_r416_5_CurrentYear DECIMAL(18, 2) = 0, @_r416_5_LastDay DECIMAL(18, 2) = 0, @_r416_5_LastMonth DECIMAL(18, 2) = 0, @_r416_5_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r416_5_CurrentDay = ISNULL(CurrentDay, 0), @_r416_5_CurrentMonth = ISNULL(CurrentMonth, 0), @_r416_5_CurrentYear = ISNULL(CurrentYear, 0), @_r416_5_LastDay = ISNULL(LastDay, 0), @_r416_5_LastMonth = ISNULL(LastMonth, 0), @_r416_5_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 5;
    DECLARE @_r416_82_CurrentDay DECIMAL(18, 2) = 0, @_r416_82_CurrentMonth DECIMAL(18, 2) = 0, @_r416_82_CurrentYear DECIMAL(18, 2) = 0, @_r416_82_LastDay DECIMAL(18, 2) = 0, @_r416_82_LastMonth DECIMAL(18, 2) = 0, @_r416_82_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r416_82_CurrentDay = ISNULL(CurrentDay, 0), @_r416_82_CurrentMonth = ISNULL(CurrentMonth, 0), @_r416_82_CurrentYear = ISNULL(CurrentYear, 0), @_r416_82_LastDay = ISNULL(LastDay, 0), @_r416_82_LastMonth = ISNULL(LastMonth, 0), @_r416_82_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 82;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r416_5_CurrentDay -@CurrentDayOOO= 0 THEN 0 ELSE
							 (@_r416_82_CurrentDay
							/ (@_r416_5_CurrentDay-@CurrentDayOOO))
						END,
		CurrentMonth= CASE
						WHEN @_r416_5_CurrentMonth -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (@_r416_82_CurrentMonth
							/ (@_r416_5_CurrentMonth-@CurrentMonthOOO))
						END,
		CurrentYear = CASE
						WHEN @_r416_5_CurrentYear -@CurrentYearOOO= 0 THEN 0 ELSE
							 (@_r416_82_CurrentYear
							/ (@_r416_5_CurrentYear-@CurrentYearOOO))
						END,
		LastDay		=CASE
						WHEN @_r416_5_LastDay -@LastDayOOO= 0 THEN 0 ELSE
							 (@_r416_82_LastDay
							/ (@_r416_5_LastDay-@LastDayOOO))
						END,
		LastMonth	= CASE
						WHEN @_r416_5_LastMonth -@LastMonthOOO= 0 THEN 0 ELSE
							 (@_r416_82_LastMonth
							/ (@_r416_5_LastMonth-@LastMonthOOO))
						END,
		LastYear	= CASE
						WHEN @_r416_5_LastYear -@LastYearOOO= 0 THEN 0 ELSE
							 (@_r416_82_LastYear
							/ (@_r416_5_LastYear-@LastYearOOO))
						END
WHERE Code = 105

DECLARE @_m417 DECIMAL(38, 6) = 0;
    DECLARE @_m418 DECIMAL(38, 6) = 0;
    DECLARE @_m419 DECIMAL(38, 6) = 0;
    DECLARE @_m420 DECIMAL(38, 6) = 0;
    DECLARE @_m421 DECIMAL(38, 6) = 0;
    DECLARE @_m422 DECIMAL(38, 6) = 0;
DECLARE @_m423 DECIMAL(38, 6) = 0;
    DECLARE @_m424 DECIMAL(38, 6) = 0;
    DECLARE @_m425 DECIMAL(38, 6) = 0;
    DECLARE @_m426 DECIMAL(38, 6) = 0;
    DECLARE @_m427 DECIMAL(38, 6) = 0;
    DECLARE @_m428 DECIMAL(38, 6) = 0;
    SELECT
        @_m417 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= DATEADD(DAY, 1, @BDm1_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @BDm1_Start)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m418 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m419 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m420 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= DATEADD(DAY, 1, @LBD_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @LBD_Start)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m421 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m422 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0),
        @_m423 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= DATEADD(DAY, 1, @BDm1_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @BDm1_Start)))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m424 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m425 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m426 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= DATEADD(DAY, 1, @LBD_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @LBD_Start)))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m427 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0),
        @_m428 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next))) THEN (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.MainGuest = 1) AND (a.IsPseudo <> 1) AND (a.ReservationNo > 0) AND ((a.NoShowStatus = 1)) AND (DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0) AND ((((a.ArrivalDate >= DATEADD(DAY, 1, @BDm1_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @BDm1_Start)))) OR (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= DATEADD(DAY, 1, @LBD_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @LBD_Start)))) OR (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) OR (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt SET
		CurrentDay	= @_m417,
		CurrentMonth= @_m418,
		CurrentYear =  @_m419,
		LastDay		= @_m420,
		LastMonth	= @_m421,
		LastYear	= @_m422
WHERE	Code = 106

    UPDATE  @Rpt SET
		CurrentDay	= @_m423,
		CurrentMonth= @_m424,
		CurrentYear =  @_m425,
		LastDay		= @_m426,
		LastMonth	= @_m427,
		LastYear	= @_m428
WHERE	Code = 107

DECLARE @_m429 DECIMAL(38, 6) = 0;
    DECLARE @_m430 DECIMAL(38, 6) = 0;
    DECLARE @_m431 DECIMAL(38, 6) = 0;
    DECLARE @_m432 DECIMAL(38, 6) = 0;
    DECLARE @_m433 DECIMAL(38, 6) = 0;
    DECLARE @_m434 DECIMAL(38, 6) = 0;
    SELECT @_m429 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= DATEADD(DAY, 1, @BDm1_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @BDm1_Start)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m430 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m431 = ISNULL(SUM(CASE WHEN ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m432 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= DATEADD(DAY, 1, @LBD_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @LBD_Start)))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m433 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m434 = ISNULL(SUM(CASE WHEN (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next))) AND (a.id) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (a.RoomTypeID = b.ID) AND (a.IsPseudo <> 1) AND (a.ReservationNo > 0) AND ((a.NoShowStatus = 1)) AND (DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0) AND ((((a.ArrivalDate >= DATEADD(DAY, 1, @BDm1_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @BDm1_Start)))) OR (((a.ArrivalDate >= @BDm1_MStart AND a.ArrivalDate < @BDm1_MNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR ((a.status NOT IN (3,4,7)) AND ((a.ArrivalDate >= @BDm1_YStart AND a.ArrivalDate < @BDm1_YNext)) AND ((a.ArrivalDate < @BDm1_Next))) OR (((a.ArrivalDate >= DATEADD(DAY, 1, @LBD_Start) AND a.ArrivalDate < DATEADD(DAY, 2, @LBD_Start)))) OR (((a.ArrivalDate >= @LBD_MStart AND a.ArrivalDate < @LBD_MNext)) AND ((a.ArrivalDate < @LBD_Next))) OR (((a.ArrivalDate >= @LBD_YStart AND a.ArrivalDate < @LBD_YNext)) AND ((a.ArrivalDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt SET
		CurrentDay	= @_m429,
		CurrentMonth= @_m430,
		CurrentYear =  @_m431,
		LastDay		= @_m432,
		LastMonth	= @_m433,
		LastYear	= @_m434
WHERE	Code = 108

DECLARE @_m435 DECIMAL(38, 6) = 0;
    DECLARE @_m436 DECIMAL(38, 6) = 0;
DECLARE @_m441 DECIMAL(38, 6) = 0;
    DECLARE @_m442 DECIMAL(38, 6) = 0;
    SELECT
        @_m435 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfChild1 ELSE 0 END), 0),
        @_m436 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfChild1 ELSE 0 END), 0),
        @_m441 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfChild2 ELSE 0 END), 0),
        @_m442 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m437 DECIMAL(38, 6) = 0;
    DECLARE @_m438 DECIMAL(38, 6) = 0;
    DECLARE @_m439 DECIMAL(38, 6) = 0;
    DECLARE @_m440 DECIMAL(38, 6) = 0;
    SELECT @_m437 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfChild1 ELSE 0 END), 0), @_m438 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfChild1 ELSE 0 END), 0), @_m439 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (b.Name <> 'H8') AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfChild1 ELSE 0 END), 0), @_m440 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) THEN a.NoOfChild1 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (b.Name <> 'H8') AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m435,
		CurrentMonth= @_m437,
		CurrentYear =  @_m438,
		LastDay		= @_m436,
		LastMonth	= @_m439,
		LastYear	= (@CntRoomType * @Hist_Child1_LBD + @_m440)
WHERE Code = 109

    DECLARE @_m443 DECIMAL(38, 6) = 0;
    DECLARE @_m444 DECIMAL(38, 6) = 0;
    DECLARE @_m445 DECIMAL(38, 6) = 0;
    DECLARE @_m446 DECIMAL(38, 6) = 0;
    SELECT @_m443 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfChild2 ELSE 0 END), 0), @_m444 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfChild2 ELSE 0 END), 0), @_m445 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfChild2 ELSE 0 END), 0), @_m446 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) THEN a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0) AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m441,
		CurrentMonth= @_m443,
		CurrentYear =  @_m444,
		LastDay		= @_m442,
		LastMonth	= @_m445,
		LastYear	= (@CntRoomType * @Hist_Child2_LBD + @_m446)
WHERE Code = 110

DECLARE @_m447 DECIMAL(38, 6) = 0;
    DECLARE @_m448 DECIMAL(38, 6) = 0;
    DECLARE @_m449 DECIMAL(38, 6) = 0;
    DECLARE @_m450 DECIMAL(38, 6) = 0;
    DECLARE @_m451 DECIMAL(38, 6) = 0;
    DECLARE @_m452 DECIMAL(38, 6) = 0;
    SELECT @_m447 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m448 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m449 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m450 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_Start AND a.DepartureDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m451 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBDm1_MStart AND a.DepartureDate < @LBDm1_MNext)) AND ((a.DepartureDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0), @_m452 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_YStart AND a.DepartureDate < @LBDm1_YNext)) AND ((a.DepartureDate < @LBDm1_Next))) THEN a.NoOfRoom ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (a.MainGuest = 1) AND (c.IsPseudo <> 1) AND (datepart(hour,CheckOutDate) > 12) AND (((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_Start AND a.DepartureDate < @LBDm1_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBDm1_MStart AND a.DepartureDate < @LBDm1_MNext)) AND ((a.DepartureDate < @LBDm1_Next))) OR ((a.RoomID>0) AND ((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_YStart AND a.DepartureDate < @LBDm1_YNext)) AND ((a.DepartureDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay = 	@_m447,
		CurrentMonth =	@_m448,
		CurrentYear =  	@_m449,
		LastDay =  		@_m450,
		LastMonth =  	@_m451,
		LastYear =		@_m452
WHERE Code = 113

DECLARE @_m453 DECIMAL(38, 6) = 0;
    DECLARE @_m454 DECIMAL(38, 6) = 0;
    DECLARE @_m455 DECIMAL(38, 6) = 0;
    DECLARE @_m456 DECIMAL(38, 6) = 0;
    DECLARE @_m457 DECIMAL(38, 6) = 0;
    DECLARE @_m458 DECIMAL(38, 6) = 0;
    SELECT @_m453 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m454 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m455 = ISNULL(SUM(CASE WHEN ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m456 = ISNULL(SUM(CASE WHEN (((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_Start AND a.DepartureDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m457 = ISNULL(SUM(CASE WHEN ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBDm1_MStart AND a.DepartureDate < @LBDm1_MNext)) AND ((a.DepartureDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0), @_m458 = ISNULL(SUM(CASE WHEN (((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_YStart AND a.DepartureDate < @LBDm1_YNext)) AND ((a.DepartureDate < @LBDm1_Next))) AND (a.ID) IS NOT NULL THEN 1 ELSE 0 END), 0)
    FROM #Res as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
    WHERE (a.RoomTypeID=c.ID) AND (a.ReservationTypeID = b.ID) AND (b.Deduct=1) AND (c.IsPseudo <> 1) AND (datepart(hour,CheckOutDate) > 12) AND (((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_Start AND a.DepartureDate < @BDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext)) AND ((a.DepartureDate < @BDm1_Next))) OR ((a.RoomID>0) AND (a.Status IN (1,2,6)) AND ((a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext)) AND ((a.DepartureDate < @BDm1_Next))) OR (((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_Start AND a.DepartureDate < @LBDm1_Next))) OR ((a.Status IN (1,2,6)) AND ((a.DepartureDate >= @LBDm1_MStart AND a.DepartureDate < @LBDm1_MNext)) AND ((a.DepartureDate < @LBDm1_Next))) OR (((a.Status =1 or a.Status = 2 or a.Status = 6)) AND ((a.DepartureDate >= @LBDm1_YStart AND a.DepartureDate < @LBDm1_YNext)) AND ((a.DepartureDate < @LBDm1_Next)))) OPTION (KEEPFIXED PLAN);
    UPDATE @Rpt SET
		CurrentDay = 	@_m453,
		CurrentMonth =	@_m454,
		CurrentYear =  	@_m455,
		LastDay =  		@_m456,
		LastMonth =  	@_m457,
		LastYear =		@_m458
WHERE Code = 114

DECLARE @_r459_45_CurrentDay DECIMAL(18, 2) = 0, @_r459_45_CurrentMonth DECIMAL(18, 2) = 0, @_r459_45_CurrentYear DECIMAL(18, 2) = 0, @_r459_45_LastDay DECIMAL(18, 2) = 0, @_r459_45_LastMonth DECIMAL(18, 2) = 0, @_r459_45_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r459_45_CurrentDay = ISNULL(CurrentDay, 0), @_r459_45_CurrentMonth = ISNULL(CurrentMonth, 0), @_r459_45_CurrentYear = ISNULL(CurrentYear, 0), @_r459_45_LastDay = ISNULL(LastDay, 0), @_r459_45_LastMonth = ISNULL(LastMonth, 0), @_r459_45_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 45;
    DECLARE @_r459_113_CurrentDay DECIMAL(18, 2) = 0, @_r459_113_CurrentMonth DECIMAL(18, 2) = 0, @_r459_113_CurrentYear DECIMAL(18, 2) = 0, @_r459_113_LastDay DECIMAL(18, 2) = 0, @_r459_113_LastMonth DECIMAL(18, 2) = 0, @_r459_113_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r459_113_CurrentDay = ISNULL(CurrentDay, 0), @_r459_113_CurrentMonth = ISNULL(CurrentMonth, 0), @_r459_113_CurrentYear = ISNULL(CurrentYear, 0), @_r459_113_LastDay = ISNULL(LastDay, 0), @_r459_113_LastMonth = ISNULL(LastMonth, 0), @_r459_113_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 113;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r459_45_CurrentDay = 0 THEN 0 ELSE
							 (@_r459_113_CurrentDay
							/ @_r459_45_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r459_45_CurrentMonth = 0 THEN 0 ELSE
							 (@_r459_113_CurrentMonth
							/ @_r459_45_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r459_45_CurrentYear = 0 THEN 0 ELSE
							 (@_r459_113_CurrentYear
							/ @_r459_45_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r459_45_LastDay = 0 THEN 0 ELSE
							 (@_r459_113_LastDay
							/ @_r459_45_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r459_45_LastMonth = 0 THEN 0 ELSE
							 (@_r459_113_LastMonth
							/ @_r459_45_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r459_45_LastYear = 0 THEN 0 ELSE
							 (@_r459_113_LastYear
							/ @_r459_45_LastYear) *100
						END
WHERE Code = 115

DECLARE @_r460_46_CurrentDay DECIMAL(18, 2) = 0, @_r460_46_CurrentMonth DECIMAL(18, 2) = 0, @_r460_46_CurrentYear DECIMAL(18, 2) = 0, @_r460_46_LastDay DECIMAL(18, 2) = 0, @_r460_46_LastMonth DECIMAL(18, 2) = 0, @_r460_46_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r460_46_CurrentDay = ISNULL(CurrentDay, 0), @_r460_46_CurrentMonth = ISNULL(CurrentMonth, 0), @_r460_46_CurrentYear = ISNULL(CurrentYear, 0), @_r460_46_LastDay = ISNULL(LastDay, 0), @_r460_46_LastMonth = ISNULL(LastMonth, 0), @_r460_46_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 46;
    DECLARE @_r460_114_CurrentDay DECIMAL(18, 2) = 0, @_r460_114_CurrentMonth DECIMAL(18, 2) = 0, @_r460_114_CurrentYear DECIMAL(18, 2) = 0, @_r460_114_LastDay DECIMAL(18, 2) = 0, @_r460_114_LastMonth DECIMAL(18, 2) = 0, @_r460_114_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r460_114_CurrentDay = ISNULL(CurrentDay, 0), @_r460_114_CurrentMonth = ISNULL(CurrentMonth, 0), @_r460_114_CurrentYear = ISNULL(CurrentYear, 0), @_r460_114_LastDay = ISNULL(LastDay, 0), @_r460_114_LastMonth = ISNULL(LastMonth, 0), @_r460_114_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 114;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r460_46_CurrentDay = 0 THEN 0 ELSE
							 (@_r460_114_CurrentDay
							/ @_r460_46_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r460_46_CurrentMonth = 0 THEN 0 ELSE
							 (@_r460_114_CurrentMonth
							/ @_r460_46_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r460_46_CurrentYear = 0 THEN 0 ELSE
							 (@_r460_114_CurrentYear
							/ @_r460_46_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r460_46_LastDay = 0 THEN 0 ELSE
							 (@_r460_114_LastDay
							/ @_r460_46_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r460_46_LastMonth = 0 THEN 0 ELSE
							 (@_r460_114_LastMonth
							/ @_r460_46_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r460_46_LastYear = 0 THEN 0 ELSE
							 (@_r460_114_LastYear
							/ @_r460_46_LastYear) *100
						END
WHERE Code = 116

DECLARE @_m461 DECIMAL(38, 6) = 0;
    DECLARE @_m462 DECIMAL(38, 6) = 0;
    SELECT @_m461 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m462 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((((a.RateDate >= @BDm1_Start AND a.RateDate < @BDm1_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m463 DECIMAL(38, 6) = 0;
    DECLARE @_m464 DECIMAL(38, 6) = 0;
    DECLARE @_m465 DECIMAL(38, 6) = 0;
    DECLARE @_m466 DECIMAL(38, 6) = 0;
    SELECT @_m463 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m464 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m465 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m466 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.Country = 'VNM' AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((a.HasBoundaryInReportMonth = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((a.HasBoundaryInReportYear = 1)) AND (((a.ArrivalDate < @BDm1_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country = 'VNM') AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.Country = 'VNM' AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m461,
		CurrentMonth= @_m463,
		CurrentYear =  @_m464,
		LastDay		= @_m462,
		LastMonth	= @_m465,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBD + @_m466)
WHERE	Code = 117

DECLARE @_m467 DECIMAL(38, 6) = 0;
    DECLARE @_m468 DECIMAL(38, 6) = 0;
    SELECT @_m467 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @BD_Start AND a.RateDate < @BD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m468 = ISNULL(SUM(CASE WHEN (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Stay a WITH (NOLOCK)
    WHERE (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND ((((a.RateDate >= @BD_Start AND a.RateDate < @BD_Next))) OR (((a.RateDate >= @LBD_Start AND a.RateDate < @LBD_Next)))) OPTION (KEEPFIXED PLAN);
    DECLARE @_m469 DECIMAL(38, 6) = 0;
    DECLARE @_m470 DECIMAL(38, 6) = 0;
    DECLARE @_m471 DECIMAL(38, 6) = 0;
    DECLARE @_m472 DECIMAL(38, 6) = 0;
    SELECT @_m469 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND (((a.ArrivalDate >= @BD_MStart AND a.ArrivalDate < @BD_MNext) OR (a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m470 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND (((a.ArrivalDate >= @BD_YStart AND a.ArrivalDate < @BD_YNext) OR (a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BDm1_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m471 = ISNULL(SUM(CASE WHEN ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0), @_m472 = ISNULL(SUM(CASE WHEN (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.Country <> 'VNM' AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next)))) THEN a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2 ELSE 0 END), 0)
    FROM #Res a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
    WHERE (((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND (((a.ArrivalDate >= @BD_MStart AND a.ArrivalDate < @BD_MNext) OR (a.DepartureDate >= @BDm1_MStart AND a.DepartureDate < @BDm1_MNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND (((a.ArrivalDate >= @BD_YStart AND a.ArrivalDate < @BD_YNext) OR (a.DepartureDate >= @BDm1_YStart AND a.DepartureDate < @BDm1_YNext))) AND (((a.ArrivalDate < @BD_Next) OR (a.DepartureDate < @BDm1_Next)))) OR ((a.RoomTypeID = b.ID) AND (a.status IN (1,2,6)) AND (a.IsPseudo <> 1) AND (a.Country <> 'VNM') AND ((a.HasBoundaryInComparisonMonth = 1)) AND (((a.ArrivalDate < @LBD_Next) OR (a.DepartureDate < @LBD_Next)))) OR (((a.DepartureDate IS NULL OR a.DepartureDate >= @LBD_Next)) AND ((a.RoomTypeID = b.ID AND a.status IN (1,2,6) AND a.IsPseudo <> 1 AND a.Country <> 'VNM' AND (a.HasBoundaryInComparisonYear = 1) AND (a.ArrivalDate < @LBD_Next))))) OPTION (KEEPFIXED PLAN);
    UPDATE  @Rpt
SET     CurrentDay	= @_m467,
		CurrentMonth= @_m469,
		CurrentYear =  @_m470,
		LastDay		= @_m468,
		LastMonth	= @_m471,
		LastYear	= (@CntRoomType * @Hist_Persons4_LBD + @_m472)
WHERE	Code = 118

DECLARE @_r473_16_CurrentDay DECIMAL(18, 2) = 0, @_r473_16_CurrentMonth DECIMAL(18, 2) = 0, @_r473_16_CurrentYear DECIMAL(18, 2) = 0, @_r473_16_LastDay DECIMAL(18, 2) = 0, @_r473_16_LastMonth DECIMAL(18, 2) = 0, @_r473_16_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r473_16_CurrentDay = ISNULL(CurrentDay, 0), @_r473_16_CurrentMonth = ISNULL(CurrentMonth, 0), @_r473_16_CurrentYear = ISNULL(CurrentYear, 0), @_r473_16_LastDay = ISNULL(LastDay, 0), @_r473_16_LastMonth = ISNULL(LastMonth, 0), @_r473_16_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 16;
    DECLARE @_r473_117_CurrentDay DECIMAL(18, 2) = 0, @_r473_117_CurrentMonth DECIMAL(18, 2) = 0, @_r473_117_CurrentYear DECIMAL(18, 2) = 0, @_r473_117_LastDay DECIMAL(18, 2) = 0, @_r473_117_LastMonth DECIMAL(18, 2) = 0, @_r473_117_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r473_117_CurrentDay = ISNULL(CurrentDay, 0), @_r473_117_CurrentMonth = ISNULL(CurrentMonth, 0), @_r473_117_CurrentYear = ISNULL(CurrentYear, 0), @_r473_117_LastDay = ISNULL(LastDay, 0), @_r473_117_LastMonth = ISNULL(LastMonth, 0), @_r473_117_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 117;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r473_16_CurrentDay = 0 THEN 0 ELSE
							 (@_r473_117_CurrentDay
							/ @_r473_16_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r473_16_CurrentMonth = 0 THEN 0 ELSE
							 (@_r473_117_CurrentMonth
							/ @_r473_16_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r473_16_CurrentYear = 0 THEN 0 ELSE
							 (@_r473_117_CurrentYear
							/ @_r473_16_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r473_16_LastDay = 0 THEN 0 ELSE
							 (@_r473_117_LastDay
							/ @_r473_16_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r473_16_LastMonth = 0 THEN 0 ELSE
							 (@_r473_117_LastMonth
							/ @_r473_16_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r473_16_LastYear = 0 THEN 0 ELSE
							 (@_r473_117_LastYear
							/ @_r473_16_LastYear) *100
						END
WHERE Code = 119

DECLARE @_r474_16_CurrentDay DECIMAL(18, 2) = 0, @_r474_16_CurrentMonth DECIMAL(18, 2) = 0, @_r474_16_CurrentYear DECIMAL(18, 2) = 0, @_r474_16_LastDay DECIMAL(18, 2) = 0, @_r474_16_LastMonth DECIMAL(18, 2) = 0, @_r474_16_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r474_16_CurrentDay = ISNULL(CurrentDay, 0), @_r474_16_CurrentMonth = ISNULL(CurrentMonth, 0), @_r474_16_CurrentYear = ISNULL(CurrentYear, 0), @_r474_16_LastDay = ISNULL(LastDay, 0), @_r474_16_LastMonth = ISNULL(LastMonth, 0), @_r474_16_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 16;
    DECLARE @_r474_118_CurrentDay DECIMAL(18, 2) = 0, @_r474_118_CurrentMonth DECIMAL(18, 2) = 0, @_r474_118_CurrentYear DECIMAL(18, 2) = 0, @_r474_118_LastDay DECIMAL(18, 2) = 0, @_r474_118_LastMonth DECIMAL(18, 2) = 0, @_r474_118_LastYear DECIMAL(18, 2) = 0;
    SELECT @_r474_118_CurrentDay = ISNULL(CurrentDay, 0), @_r474_118_CurrentMonth = ISNULL(CurrentMonth, 0), @_r474_118_CurrentYear = ISNULL(CurrentYear, 0), @_r474_118_LastDay = ISNULL(LastDay, 0), @_r474_118_LastMonth = ISNULL(LastMonth, 0), @_r474_118_LastYear = ISNULL(LastYear, 0) FROM @Rpt WHERE Code = 118;
    UPDATE @Rpt set
		CurrentDay	= CASE
						WHEN @_r474_16_CurrentDay = 0 THEN 0 ELSE
							 (@_r474_118_CurrentDay
							/ @_r474_16_CurrentDay)*100
						END,
		CurrentMonth= CASE
						WHEN @_r474_16_CurrentMonth = 0 THEN 0 ELSE
							 (@_r474_118_CurrentMonth
							/ @_r474_16_CurrentMonth)*100
						END,
		CurrentYear = CASE
						WHEN @_r474_16_CurrentYear = 0 THEN 0 ELSE
							 (@_r474_118_CurrentYear
							/ @_r474_16_CurrentYear)*100
						END,
		LastDay		=CASE
						WHEN @_r474_16_LastDay = 0 THEN 0 ELSE
							 (@_r474_118_LastDay
							/ @_r474_16_LastDay)*100
						END,
		LastMonth	= CASE
						WHEN @_r474_16_LastMonth = 0 THEN 0 ELSE
							 (@_r474_118_LastMonth
							/ @_r474_16_LastMonth)*100
						END,
		LastYear	= CASE
						WHEN @_r474_16_LastYear = 0 THEN 0 ELSE
							 (@_r474_118_LastYear
							/ @_r474_16_LastYear) *100
						END
WHERE Code = 120


    SELECT
        ID,
        Code,
        ItemName,
        CONVERT(VARCHAR, CurrentDay)   AS CurrentDay,
        CONVERT(VARCHAR, CurrentMonth) AS CurrentMonth,
        CONVERT(VARCHAR, CurrentYear)  AS CurrentYear,
        CONVERT(VARCHAR, LastDay)      AS LastDay,
        CONVERT(VARCHAR, LastMonth)    AS LastMonth,
        CONVERT(VARCHAR, LastYear)     AS LastYear,
        Sequence,
        GroupBy
    FROM @Rpt
    WHERE Code NOT IN (64, 111, 112)
    ORDER BY Sequence, Code;

    UPDATE @Rpt
    SET CurrentDay = 0, CurrentMonth = 0, CurrentYear = 0,
        LastDay = 0, LastMonth = 0, LastYear = 0
    WHERE CurrentDay IS NULL AND CurrentMonth IS NULL AND CurrentYear IS NULL
      AND LastDay IS NULL AND LastMonth IS NULL AND LastYear IS NULL;

    UPDATE tgt
    SET tgt.CurrentDay   = src.CurrentDay,
        tgt.CurrentMonth = src.CurrentMonth,
        tgt.CurrentYear  = src.CurrentYear,
        tgt.LastDay      = src.LastDay,
        tgt.LastMonth    = src.LastMonth,
        tgt.LastYear     = src.LastYear
    FROM dbo.RptManagerReport tgt
    INNER JOIN @Rpt src ON tgt.ID = src.ID
    WHERE EXISTS (
        SELECT tgt.CurrentDay, tgt.CurrentMonth, tgt.CurrentYear, tgt.LastDay, tgt.LastMonth, tgt.LastYear
        EXCEPT
        SELECT src.CurrentDay, src.CurrentMonth, src.CurrentYear, src.LastDay, src.LastMonth, src.LastYear
    );
END

