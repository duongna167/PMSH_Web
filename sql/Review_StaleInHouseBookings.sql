/* =====================================================================
   Người sửa : Việt Anh
   Ngày      : 02/12/2026
   Nội dung  : Liệt kê booking đang ở (Checked In / Due Out) nhưng KHÔNG có dòng giá
               của ngày nghiệp vụ, chia theo nguyên nhân, để duyệt trước khi chạy Night Audit.
               Script CHỈ ĐỌC (SELECT), không ghi gì vào DB.
   ---------------------------------------------------------------------
   Kết quả có 3 bảng:
     1. OVERDUE      : đã quá ngày đi nhưng vẫn Checked In  -> cần Check Out hoặc Cancel.
                       KHÔNG bổ sung giá (sẽ tính tiền phòng cho khách đã đi từ lâu).
     2. LONG STAY    : ngày đi cách ngày đến quá 60 đêm (thường nhập sai năm)
                       -> sửa lại ngày đi, sau đó chạy Fix_MissingReservationRate.sql
                          với @ConfirmationNo của booking đó.
     3. NEED RATE    : booking hợp lệ còn thiếu giá -> chạy Fix_MissingReservationRate.sql.
   ===================================================================== */
SET NOCOUNT ON;

DECLARE @BusDate date = (SELECT TOP 1 BusinessDate FROM dbo.BusinessDate);
SELECT @BusDate AS BusinessDate;

IF OBJECT_ID('tempdb..#nr') IS NOT NULL DROP TABLE #nr;
SELECT a.ID, a.ConfirmationNo, a.RoomNo, a.LastName, a.Status,
       CONVERT(date, a.ArrivalDate)   AS Arrival,
       CONVERT(date, a.DepartureDate) AS Departure,
       DATEDIFF(day, a.ArrivalDate, a.DepartureDate) AS Nights,
       a.Rate, a.RateAfterTax, a.MainGuest,
       (SELECT COUNT(*) FROM dbo.ReservationRate r WHERE r.ReservationID = a.ID) AS RateRows,
       (SELECT CONVERT(varchar(10), MAX(r.RateDate), 103) FROM dbo.ReservationRate r WHERE r.ReservationID = a.ID) AS LastRateDate
INTO #nr
FROM dbo.Reservation a
INNER JOIN dbo.RoomType b ON b.ID = a.RoomTypeID
WHERE a.Status IN (1, 6) AND a.ReservationNo > 0 AND b.IsPseudo = 0
  AND NOT (CONVERT(date, a.DepartureDate) = @BusDate AND CONVERT(date, a.ArrivalDate) < @BusDate)
  AND NOT EXISTS (SELECT 1 FROM dbo.ReservationRate r
                  WHERE r.ReservationID = a.ID AND DATEDIFF(day, r.RateDate, @BusDate) = 0);

/* 1. Quá ngày đi nhưng vẫn Checked In */
SELECT N'1. OVERDUE - cần Check Out / Cancel' AS Nhom,
       ConfirmationNo, RoomNo, LastName, Status,
       CONVERT(varchar(10), Arrival, 103)   AS Arrival,
       CONVERT(varchar(10), Departure, 103) AS Departure,
       DATEDIFF(day, Departure, @BusDate)   AS QuaNgayDi,
       RateRows, LastRateDate, Rate
FROM #nr
WHERE Departure < @BusDate
ORDER BY Departure, ConfirmationNo, RoomNo;

/* 2. Ngày đi quá xa (nghi nhập sai năm) */
SELECT N'2. LONG STAY - kiểm tra ngày đi' AS Nhom,
       ConfirmationNo, RoomNo, LastName, Status,
       CONVERT(varchar(10), Arrival, 103)   AS Arrival,
       CONVERT(varchar(10), Departure, 103) AS Departure,
       Nights, RateRows, LastRateDate, Rate
FROM #nr
WHERE Departure >= @BusDate AND Nights > 60
ORDER BY ConfirmationNo, RoomNo;

/* 3. Booking hợp lệ còn thiếu giá */
SELECT N'3. NEED RATE - chạy Fix_MissingReservationRate.sql' AS Nhom,
       ConfirmationNo, RoomNo, LastName, Status,
       CONVERT(varchar(10), Arrival, 103)   AS Arrival,
       CONVERT(varchar(10), Departure, 103) AS Departure,
       Nights, RateRows, LastRateDate, Rate
FROM #nr
WHERE Departure >= @BusDate AND Nights <= 60
ORDER BY ConfirmationNo, RoomNo;

/* Tổng hợp */
SELECT SUM(CASE WHEN Departure < @BusDate THEN 1 ELSE 0 END)                  AS Overdue,
       SUM(CASE WHEN Departure >= @BusDate AND Nights > 60 THEN 1 ELSE 0 END) AS LongStay,
       SUM(CASE WHEN Departure >= @BusDate AND Nights <= 60 THEN 1 ELSE 0 END) AS NeedRate,
       COUNT(*)                                                               AS Total
FROM #nr;

DROP TABLE #nr;
