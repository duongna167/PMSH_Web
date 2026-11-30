/* =====================================================================================
   Người sửa : Việt Anh
   Ngày sửa  : 30/11/2026
   Sửa gì    : Màn House Status tải chậm vì gọi lần lượt 35 stored procedure, mỗi cái
               quét lại bảng Reservation / ReservationRate.
               Procedure mới đọc dữ liệu một lần vào bảng tạm rồi tính tất cả các ô,
               trả về 35 result set đúng thứ tự và đúng tên cột như các procedure cũ.
               Giữ nguyên cách tính của bản cũ (kể cả các điểm bất thường, xem ghi chú
               "Giữ như bản cũ"). Không sửa, không xoá procedure cũ.
   Tham số   : @BusinessDate, @RoomTypeID (0 = tất cả), @ZoneID (dạng '7' hoặc '1,7')
   ===================================================================================== */
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF OBJECT_ID('dbo.spRmgHouseStatus_v2', 'P') IS NOT NULL
    DROP PROCEDURE dbo.spRmgHouseStatus_v2
GO
CREATE PROCEDURE dbo.spRmgHouseStatus_v2
    @BusinessDate datetime,
    @RoomTypeID   int,
    @ZoneID       nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @D datetime, @Dm1 datetime, @D1 datetime, @MasterCur nvarchar(3);
    SET @D   = DATEADD(day, DATEDIFF(day, 0, @BusinessDate), 0);
    SET @Dm1 = DATEADD(day, -1, @D);
    SET @D1  = DATEADD(day, 1, @D);
    SET @MasterCur = dbo.getMasterCurrency();

    /* Danh sách zone được chọn */
    CREATE TABLE #Zone (ID int NOT NULL);
    INSERT INTO #Zone (ID)
    SELECT DISTINCT CAST(x.n.value('.', 'nvarchar(20)') AS int)
    FROM (SELECT CAST('<i>' + REPLACE(@ZoneID, ',', '</i><i>') + '</i>' AS xml) AS doc) t
    CROSS APPLY t.doc.nodes('/i') x(n);

    /* Loại phòng thật (không phải phòng ảo) thuộc zone, lọc theo zone của RoomType */
    CREATE TABLE #RT (ID int NOT NULL PRIMARY KEY);
    INSERT INTO #RT (ID)
    SELECT ID FROM dbo.RoomType WHERE IsPseudo <> 1 AND ZoneID IN (SELECT ID FROM #Zone);

    /* Giá phòng của ngày hôm trước (DayOff = -1) và ngày đang xem (DayOff = 0) */
    SELECT r.ReservationID, r.RateDate, r.RoomTypeID, r.NoOfAdult, r.NoOfChild, r.NoOfChild1, r.NoOfChild2,
           r.CurrencyID, r.RoomRevenueBeforeTax, DATEDIFF(day, @D, r.RateDate) AS DayOff
    INTO #Rate
    FROM dbo.ReservationRate r WITH (NOLOCK)
    WHERE r.RateDate >= @Dm1 AND r.RateDate < @D1;
    CREATE CLUSTERED INDEX IX_Rate ON #Rate (ReservationID);

    /* Đặt phòng liên quan: mọi ô đều yêu cầu khách chính và loại đặt phòng có trừ phòng */
    SELECT a.ID, a.Status, a.NoOfRoom, a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2, a.VIPID,
           a.MarketID, a.RoomTypeID, a.RoomID, a.ReservationNo, a.NoShowStatus, a.IsWalkIn,
           a.ProfileIndividualID, a.ProfileGroupID, a.ProfileCompanyID, a.ProfileAgentID, a.ProfileSourceID,
           a.DepartureDate, a.OriginalDepartureDate,
           DATEDIFF(day, @D, a.ArrivalDate)   AS ArrOff,
           DATEDIFF(day, @D, a.DepartureDate) AS DepOff,
           DATEDIFF(day, @D, a.CheckOutDate)  AS OutOff
    INTO #Rsv
    FROM dbo.Reservation a WITH (NOLOCK)
    WHERE a.MainGuest = 1
      AND a.ReservationTypeID IN (SELECT ID FROM dbo.ReservationType WHERE Deduct = 1)
      AND (   a.DepartureDate >= @D
           OR (a.ArrivalDate  >= @D AND a.ArrivalDate  < @D1)
           OR (a.CheckOutDate >= @D AND a.CheckOutDate < @D1)
           OR a.ID IN (SELECT ReservationID FROM #Rate));
    CREATE CLUSTERED INDEX IX_Rsv ON #Rsv (ID);

    /* ---------- Room Summary ---------- */

    -- 1. TotalPhysicalRoom (lọc theo zone của Room)
    SELECT COUNT(a.ID) AS TotalPhysicalRoom
    FROM dbo.Room a WITH (NOLOCK)
    JOIN dbo.RoomType b ON a.RoomTypeID = b.ID
    WHERE b.IsPseudo <> 1 AND a.ZoneID IN (SELECT ID FROM #Zone)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 2. OutOfOrder
    SELECT COUNT(DISTINCT a.RoomID) AS OutOfOrder
    FROM dbo.BusinessBlock a WITH (NOLOCK)
    JOIN dbo.Room b ON a.RoomID = b.ID
    WHERE a.RoomID > 0 AND DATEDIFF(day, a.FromDateOOO, @D) >= 0 AND DATEDIFF(day, a.ToDateOOO, @D) < 0
      AND a.OOOStatus = 1 AND b.ZoneID IN (SELECT ID FROM #Zone)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR b.RoomTypeID = @RoomTypeID);

    -- 3. OutOfService (tính cả ngày kết thúc)
    SELECT COUNT(DISTINCT a.RoomID) AS OutOfService
    FROM dbo.BusinessBlock a WITH (NOLOCK)
    JOIN dbo.Room b WITH (NOLOCK) ON a.RoomID = b.ID
    WHERE a.RoomID > 0 AND DATEDIFF(day, a.FromDateOOO, @D) >= 0 AND DATEDIFF(day, a.ToDateOOO, @D) <= 0
      AND a.OOOStatus = 2 AND b.ZoneID IN (SELECT ID FROM #Zone)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR b.RoomTypeID = @RoomTypeID);

    /* ---------- Activity ---------- */

    -- 4. StayOver
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(d.NoOfAdult * a.NoOfRoom) + SUM(d.NoOfChild * a.NoOfRoom) + SUM(d.NoOfChild1 * a.NoOfRoom) + SUM(d.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate d ON d.ReservationID = a.ID AND d.DayOff = 0
    WHERE a.DepOff > 0 AND a.Status NOT IN (3, 4, 7)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR d.RoomTypeID = @RoomTypeID);

    -- 5. DepartureExpected (giá của đêm hôm trước)
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(r.NoOfAdult * a.NoOfRoom) + SUM(r.NoOfChild * a.NoOfRoom) + SUM(r.NoOfChild1 * a.NoOfRoom) + SUM(r.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = -1
    WHERE a.Status IN (1, 6) AND a.DepOff = 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 6. DepartureActual
    --    Giữ như bản cũ: lọc loại phòng theo bảng giá và khi đó không yêu cầu RoomID > 0
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(c.NoOfAdult * a.NoOfRoom) + SUM(c.NoOfChild * a.NoOfRoom) + SUM(c.NoOfChild1 * a.NoOfRoom) + SUM(c.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate c ON c.ReservationID = a.ID AND c.DayOff IN (-1, 0)
    WHERE a.DepOff = 0 AND a.Status = 2
      AND ((@RoomTypeID > 0 AND c.RoomTypeID = @RoomTypeID) OR (ISNULL(@RoomTypeID, 0) <= 0 AND a.RoomID > 0));

    -- 7. ArrivalExpected
    --    Giữ như bản cũ: khi lọc loại phòng, NoOfChild2 không nhân NoOfRoom
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(r.NoOfAdult * a.NoOfRoom) + SUM(r.NoOfChild * a.NoOfRoom) + SUM(r.NoOfChild1 * a.NoOfRoom)
                  + SUM(CASE WHEN @RoomTypeID > 0 THEN r.NoOfChild2 ELSE r.NoOfChild2 * a.NoOfRoom END), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = 0
    WHERE a.ArrOff = 0 AND a.Status IN (0, 5)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 8. ArrivalActual
    --    Giữ như bản cũ: khi lọc loại phòng, nhân thêm theo số đêm thuộc loại phòng đó
    IF @RoomTypeID > 0
        SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
               ISNULL(SUM(r.NoOfAdult * a.NoOfRoom) + SUM(r.NoOfChild * a.NoOfRoom) + SUM(r.NoOfChild1 * a.NoOfRoom) + SUM(r.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = 0
        JOIN dbo.ReservationRate c ON c.ReservationID = a.ID AND c.RoomTypeID = @RoomTypeID
        WHERE a.ArrOff = 0 AND a.Status IN (1, 2, 6) AND a.RoomID > 0 AND a.ReservationNo > 0;
    ELSE
        SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
               ISNULL(SUM(r.NoOfAdult * a.NoOfRoom) + SUM(r.NoOfChild * a.NoOfRoom) + SUM(r.NoOfChild1 * a.NoOfRoom) + SUM(r.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = 0
        WHERE a.ArrOff = 0 AND a.Status IN (1, 2, 6) AND a.RoomID > 0 AND a.ReservationNo > 0;

    -- 9. ExtendedStay
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(r.NoOfAdult * a.NoOfRoom) + SUM(r.NoOfChild * a.NoOfRoom) + SUM(r.NoOfChild1 * a.NoOfRoom) + SUM(r.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = 0
    WHERE a.ArrOff <= 0 AND a.DepOff > 0 AND DATEDIFF(day, a.OriginalDepartureDate, a.DepartureDate) > 0
      AND a.Status IN (1, 2, 6) AND a.NoShowStatus = 1
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 10. EarlyDeparture
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(r.NoOfAdult * a.NoOfRoom) + SUM(r.NoOfChild * a.NoOfRoom) + SUM(r.NoOfChild1 * a.NoOfRoom) + SUM(r.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = 0
    WHERE a.ArrOff <= 0 AND a.DepOff > 0 AND DATEDIFF(day, a.DepartureDate, a.OriginalDepartureDate) < 0
      AND a.Status = 2 AND a.RoomID > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 11. DayUseRoom. Giữ như bản cũ: không lọc loại phòng, số người không nhân NoOfRoom
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(a.NoOfAdult) + SUM(a.NoOfChild) + SUM(a.NoOfChild1) + SUM(a.NoOfChild2), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.ArrOff = 0 AND a.DepOff = 0 AND a.Status <> 3 AND a.Status <> 4;

    /* ---------- House Keeping Room Status ---------- */

    -- 12, 13, 14. Inspected (HKStatusID 4), Clean (1), Dirty (2)
    SELECT t.ID AS TypeID, a.ID AS RoomID, a.FOStatus, a.HKStatusID
    INTO #Hk
    FROM dbo.Room a WITH (NOLOCK)
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.HKStatusID IN (1, 2, 4) AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    SELECT ISNULL(SUM(CASE WHEN FOStatus = 0 THEN 1 ELSE 0 END), 0) AS Vacant,
           ISNULL(SUM(CASE WHEN FOStatus = 1 THEN 1 ELSE 0 END), 0) AS OCC
    FROM #Hk WHERE HKStatusID = 4;

    SELECT ISNULL(SUM(CASE WHEN FOStatus = 0 THEN 1 ELSE 0 END), 0) AS Vacant,
           ISNULL(SUM(CASE WHEN FOStatus = 1 THEN 1 ELSE 0 END), 0) AS OCC
    FROM #Hk WHERE HKStatusID = 1;

    SELECT ISNULL(SUM(CASE WHEN FOStatus = 0 THEN 1 ELSE 0 END), 0) AS Vacant,
           ISNULL(SUM(CASE WHEN FOStatus = 1 THEN 1 ELSE 0 END), 0) AS OCC
    FROM #Hk WHERE HKStatusID = 2;

    -- 15. HK OutOfOrder. Giữ như bản cũ: Vacant và OCC cùng một số, lọc theo zone của Room
    SELECT COUNT(DISTINCT a.ID) AS Vacant, COUNT(DISTINCT a.ID) AS OCC
    FROM dbo.Room a WITH (NOLOCK)
    WHERE a.HKStatusID = 5 AND a.ZoneID IN (SELECT ID FROM #Zone)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 16. HK OutOfService
    SELECT ISNULL(SUM(CASE WHEN a.FOStatus = 0 THEN 1 ELSE 0 END), 0) AS Vacant,
           ISNULL(SUM(CASE WHEN a.FOStatus = 1 THEN 1 ELSE 0 END), 0) AS OCC
    FROM dbo.Room a WITH (NOLOCK)
    WHERE a.HKStatusID = 6 AND a.ZoneID IN (SELECT ID FROM #Zone)
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    /* ---------- End of Day Projection ---------- */

    -- Các đặt phòng có giá trong ngày đang xem, dùng chung cho Group / Individual / Comp-HU
    SELECT a.ID, a.NoOfRoom, r.NoOfAdult, r.NoOfChild, r.NoOfChild1, r.NoOfChild2, m.GroupType
    INTO #Mk
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate r ON r.ReservationID = a.ID AND r.DayOff = 0
    JOIN dbo.Market m WITH (NOLOCK) ON m.ID = a.MarketID
    WHERE a.Status NOT IN (3, 4, 7) AND a.ReservationNo > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 17. GroupAndBlock
    SELECT ISNULL(SUM(NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(NoOfAdult * NoOfRoom) + SUM(NoOfChild * NoOfRoom) + SUM(NoOfChild1 * NoOfRoom) + SUM(NoOfChild2 * NoOfRoom), 0) AS TotalPersons
    FROM #Mk WHERE GroupType = 1;

    -- 18. Individual
    SELECT ISNULL(SUM(NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(NoOfAdult * NoOfRoom) + SUM(NoOfChild * NoOfRoom) + SUM(NoOfChild1 * NoOfRoom) + SUM(NoOfChild2 * NoOfRoom), 0) AS TotalPersons
    FROM #Mk WHERE GroupType NOT IN (1, 2, 3);

    -- 19. Comp and HU
    SELECT ISNULL(SUM(NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(NoOfAdult * NoOfRoom) + SUM(NoOfChild * NoOfRoom) + SUM(NoOfChild1 * NoOfRoom) + SUM(NoOfChild2 * NoOfRoom), 0) AS TotalPersons
    FROM #Mk WHERE GroupType IN (2, 3);

    -- 20. MaxOccTonight (lọc zone theo loại phòng của bảng giá)
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(d.NoOfAdult * a.NoOfRoom) + SUM(d.NoOfChild * a.NoOfRoom) + SUM(d.NoOfChild1 * a.NoOfRoom) + SUM(d.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #Rate d ON d.ReservationID = a.ID AND d.DayOff = 0
    JOIN #RT t ON t.ID = d.RoomTypeID
    WHERE a.Status <> 3 AND a.Status <> 4 AND a.Status <> 7 AND a.ReservationNo > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 21. RoomRevenue
    SELECT ISNULL(SUM(dbo.calExchangeCurrency(b.RateDate, b.CurrencyID, @MasterCur, b.RoomRevenueBeforeTax)), 0) AS Amount
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate b ON b.ReservationID = a.ID AND b.DayOff = 0
    WHERE a.Status <> 3 AND a.Status <> 4 AND a.Status <> 7 AND a.ReservationNo > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    /* ---------- VIP ---------- */

    -- Khách đang ở qua đêm nay, dùng chung cho các ô VIP của End of Day Projection
    SELECT a.ID, a.Status, a.ReservationNo, a.MarketID,
           a.ProfileGroupID, a.ProfileCompanyID, a.ProfileAgentID, a.ProfileSourceID
    INTO #Vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.VIPID > 0 AND a.ArrOff <= 0 AND a.DepOff > 0 AND a.Status <> 3 AND a.Status <> 4
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 22. MaxOccTonight VIP
    SELECT COUNT(ID) AS vip FROM #Vip WHERE Status <> 7 AND ReservationNo > 0;

    -- 23. Individual VIP
    SELECT COUNT(a.ID) AS vip
    FROM #Vip a JOIN dbo.Market m WITH (NOLOCK) ON m.ID = a.MarketID
    WHERE a.Status <> 7 AND a.ReservationNo > 0 AND m.GroupType NOT IN (1, 2, 3);

    -- 24. GroupAndBlock VIP
    --     Giữ như bản cũ: không loại Status 7; khi không lọc loại phòng thì yêu cầu có hồ sơ đoàn/công ty/đại lý/nguồn
    SELECT COUNT(a.ID) AS vip
    FROM #Vip a JOIN dbo.Market m WITH (NOLOCK) ON m.ID = a.MarketID
    WHERE a.ReservationNo > 0 AND m.GroupType = 1
      AND (@RoomTypeID > 0 OR a.ProfileGroupID > 0 OR a.ProfileCompanyID > 0 OR a.ProfileAgentID > 0 OR a.ProfileSourceID > 0);

    -- 25. Comp and HU VIP
    SELECT COUNT(a.ID) AS vip
    FROM #Vip a JOIN dbo.Market m WITH (NOLOCK) ON m.ID = a.MarketID
    WHERE a.Status <> 7 AND a.ReservationNo > 0 AND m.GroupType IN (2, 3);

    -- 26. DepartureExpected VIP
    SELECT COUNT(a.ID) AS vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN dbo.[Profile] p ON p.ID = a.ProfileIndividualID
    WHERE a.Status IN (1, 6) AND a.DepOff = 0 AND a.VIPID > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 27. StayOver VIP. Giữ như bản cũ: khi lọc loại phòng thì đếm theo số đêm
    IF @RoomTypeID > 0
        SELECT COUNT(a.ID) AS vip
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        JOIN dbo.ReservationRate d WITH (NOLOCK) ON d.ReservationID = a.ID AND d.RoomTypeID = @RoomTypeID
        WHERE a.DepOff > 0 AND a.VIPID > 0 AND a.Status IN (1, 2, 6);
    ELSE
        SELECT COUNT(a.ID) AS vip
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        WHERE a.DepOff > 0 AND a.VIPID > 0 AND a.Status IN (1, 2, 6);

    -- 28. DepartureActual VIP (theo ngày check out)
    IF @RoomTypeID > 0
        SELECT COUNT(a.ID) AS vip
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        JOIN dbo.ReservationRate c WITH (NOLOCK) ON c.ReservationID = a.ID AND c.RoomTypeID = @RoomTypeID
        WHERE a.OutOff = 0 AND a.Status = 2 AND a.VIPID > 0 AND a.RoomID > 0;
    ELSE
        SELECT COUNT(a.ID) AS vip
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        WHERE a.OutOff = 0 AND a.Status = 2 AND a.VIPID > 0 AND a.RoomID > 0;

    -- 29. ArrivalExpected VIP
    SELECT COUNT(a.ID) AS vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.ArrOff = 0 AND a.Status IN (0, 5) AND a.VIPID > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 30. ArrivalActual VIP. Giữ như bản cũ: khi lọc loại phòng thì đếm theo số đêm
    IF @RoomTypeID > 0
        SELECT COUNT(a.ID) AS vip
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        JOIN dbo.ReservationRate c WITH (NOLOCK) ON c.ReservationID = a.ID AND c.RoomTypeID = @RoomTypeID
        WHERE a.ArrOff = 0 AND a.Status IN (1, 2, 6) AND a.VIPID > 0 AND a.RoomID > 0 AND a.ReservationNo > 0;
    ELSE
        SELECT COUNT(a.ID) AS vip
        FROM #Rsv a
        JOIN #RT t ON t.ID = a.RoomTypeID
        WHERE a.ArrOff = 0 AND a.Status IN (1, 2, 6) AND a.VIPID > 0 AND a.RoomID > 0 AND a.ReservationNo > 0;

    -- 31. ExtendedStay VIP
    SELECT COUNT(a.ID) AS vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.ArrOff <= 0 AND a.DepOff > 0 AND DATEDIFF(day, a.OriginalDepartureDate, a.DepartureDate) > 0
      AND a.Status IN (1, 2, 6) AND a.NoShowStatus = 1 AND a.VIPID > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 32. EarlyDeparture VIP
    SELECT COUNT(a.ID) AS vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.ArrOff <= 0 AND a.DepOff > 0 AND DATEDIFF(day, a.DepartureDate, a.OriginalDepartureDate) < 0
      AND a.Status = 2 AND a.RoomID > 0 AND a.VIPID > 0
      AND (ISNULL(@RoomTypeID, 0) <= 0 OR a.RoomTypeID = @RoomTypeID);

    -- 33. DayUseRoom VIP. Giữ như bản cũ: không lọc loại phòng
    SELECT COUNT(a.ID) AS vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.ArrOff = 0 AND a.DepOff = 0 AND a.VIPID > 0 AND a.Status <> 3 AND a.Status <> 4;

    -- 34. WalkIn VIP. Giữ như bản cũ: chỉ khách đến và đi trong ngày, không lọc loại phòng
    SELECT COUNT(a.ID) AS vip
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    WHERE a.ArrOff = 0 AND a.DepOff = 0 AND a.IsWalkIn = 1 AND a.VIPID > 0 AND a.Status IN (1, 6);

    -- 35. WalkInRoom. Giữ như bản cũ: ngày đến bằng ngày đi, có giá trong ngày đang xem, không lọc loại phòng
    SELECT ISNULL(SUM(a.NoOfRoom), 0) AS TotalRooms,
           ISNULL(SUM(d.NoOfAdult * a.NoOfRoom) + SUM(d.NoOfChild * a.NoOfRoom) + SUM(d.NoOfChild1 * a.NoOfRoom) + SUM(d.NoOfChild2 * a.NoOfRoom), 0) AS TotalPersons
    FROM #Rsv a
    JOIN #RT t ON t.ID = a.RoomTypeID
    JOIN #Rate d ON d.ReservationID = a.ID AND d.DayOff = 0
    WHERE a.ArrOff = a.DepOff AND a.IsWalkIn = 1 AND a.Status IN (1, 6);
END
GO
