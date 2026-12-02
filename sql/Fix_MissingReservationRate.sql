/* =====================================================================
   Người sửa : Việt Anh
   Ngày      : 30/11/2026
   Nội dung  : Bổ sung dòng giá còn thiếu trong ReservationRate (mỗi đêm một dòng).
               Do web trước đây chỉ tạo 1 dòng giá cho cả booking nên
               Night Audit không tính được tiền phòng các đêm còn lại.
   ---------------------------------------------------------------------
   Cách dùng:
     1. Chạy với @Apply = 0 để XEM TRƯỚC (không ghi gì vào DB).
     2. Kiểm tra giá, phòng, ngày. Đúng thì đổi @Apply = 1 rồi chạy lại.
   Script chỉ THÊM dòng còn thiếu, không sửa và không xóa dòng đang có.
   Giá lấy theo giá hiện tại trên booking; booking có giá khác nhau
   theo đêm cần kiểm tra lại sau khi chạy.
   ===================================================================== */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Apply             bit          = 0;     -- 0: xem trước, 1: ghi vào DB
DECLARE @ConfirmationNo    nvarchar(50) = NULL;  -- NULL: tất cả booking còn hiệu lực
DECLARE @IncludePastNights bit          = 0;     -- 1: thêm cả đêm đã qua (bắt buộc có @ConfirmationNo)
DECLARE @MaxNights         int          = 60;    -- booking dài hơn số này bị bỏ qua và liệt kê riêng

IF @IncludePastNights = 1 AND @ConfirmationNo IS NULL
BEGIN
    RAISERROR(N'Muốn thêm đêm đã qua thì phải chỉ định @ConfirmationNo.', 16, 1);
    RETURN;
END

DECLARE @BusDate date = (SELECT TOP 1 BusinessDate FROM dbo.BusinessDate);
DECLARE @TransCode nvarchar(50) = (SELECT TOP 1 KeyValue FROM dbo.ConfigSystem WHERE KeyName = 'RoomChargeVND');

/* Booking còn hiệu lực: chưa đến (0, 5) hoặc đang ở (1, 6), bỏ master và phòng ảo */
IF OBJECT_ID('tempdb..#rsv') IS NOT NULL DROP TABLE #rsv;
SELECT a.ID,
       CONVERT(date, a.ArrivalDate)   AS Arrival,
       CONVERT(date, a.DepartureDate) AS Departure,
       CASE WHEN DATEDIFF(day, a.ArrivalDate, a.DepartureDate) < 1 THEN 1
            ELSE DATEDIFF(day, a.ArrivalDate, a.DepartureDate) END AS Nights
INTO #rsv
FROM dbo.Reservation a
INNER JOIN dbo.RoomType b ON b.ID = a.RoomTypeID
WHERE a.Status IN (0, 1, 5, 6)
  AND a.ReservationNo > 0
  AND b.IsPseudo = 0
  AND (@ConfirmationNo IS NULL OR a.ConfirmationNo = @ConfirmationNo)
  AND (CONVERT(date, a.DepartureDate) > @BusDate OR @IncludePastNights = 1);

/* Các đêm chưa có dòng giá */
IF OBJECT_ID('tempdb..#missing') IS NOT NULL DROP TABLE #missing;
;WITH n AS (
    SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS i FROM sys.all_objects
)
SELECT r.ID AS ReservationID, CONVERT(datetime, DATEADD(day, n.i, r.Arrival)) AS RateDate
INTO #missing
FROM #rsv r
INNER JOIN n ON n.i < r.Nights
WHERE r.Nights <= @MaxNights
  AND (@IncludePastNights = 1 OR DATEADD(day, n.i, r.Arrival) >= @BusDate)
  AND NOT EXISTS (SELECT 1 FROM dbo.ReservationRate x
                  WHERE x.ReservationID = r.ID
                    AND DATEDIFF(day, x.RateDate, DATEADD(day, n.i, r.Arrival)) = 0);

/* Xem trước */
SELECT a.ConfirmationNo, a.RoomNo, a.LastName, a.Status,
       CONVERT(varchar(10), a.ArrivalDate, 103)   AS Arrival,
       CONVERT(varchar(10), a.DepartureDate, 103) AS Departure,
       CONVERT(varchar(10), m.RateDate, 103)      AS MissingNight,
       a.Rate, a.RateAfterTax
FROM #missing m
INNER JOIN dbo.Reservation a ON a.ID = m.ReservationID
ORDER BY a.ConfirmationNo, a.RoomNo, m.RateDate;

/* Booking quá dài, script không tự xử lý */
SELECT a.ConfirmationNo, a.RoomNo, a.LastName, r.Arrival, r.Departure, r.Nights AS SkippedNights
FROM #rsv r
INNER JOIN dbo.Reservation a ON a.ID = r.ID
WHERE r.Nights > @MaxNights;

IF @Apply = 1
BEGIN
    BEGIN TRANSACTION;

    INSERT INTO dbo.ReservationRate
        (ReservationID, RateCodeID, RateDate, Rate, FixedRate, CurrencyID, RoomID, RoomNo, RoomTypeID, RoomType,
         ChangeRateStatus, TransactionCode, RoomRevenueBeforeTax, RoomRevenueAfterTax, DiscountAmount, DiscountRate,
         RateAfterTax, IsTaxInclude, NoOfAdult, NoOfChild, NoOfChild1, NoOfChild2, MarketID, SourceID,
         UserInsertID, CreateDate, UserUpdateID, UpdateDate, AllotmentID, FixedRateByUser, RTCID,
         UpgradeBy, UpgradeWhy, DiscountReason, Breakfast, Lunch, Dinner, FixedMeal)
    SELECT a.ID, a.RateCodeID, m.RateDate, a.Rate, 0, ISNULL(t.CurrencyID, 'VND'), a.RoomID, a.RoomNo, a.RoomTypeID, a.RoomType,
           0, ISNULL(NULLIF(t.TransactionCode, ''), @TransCode), a.Rate, a.RateAfterTax, a.DiscountAmount, a.DiscountRate,
           a.RateAfterTax, 0, a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2, a.MarketID, a.SourceID,
           a.UserUpdateID, GETDATE(), a.UserUpdateID, GETDATE(), a.AllotmentID, '', a.RTCID,
           N'', N'', a.DiscountReason, 0, 0, 0, 0
    FROM #missing m
    INNER JOIN dbo.Reservation a ON a.ID = m.ReservationID
    OUTER APPLY (SELECT TOP 1 x.CurrencyID, x.TransactionCode
                 FROM dbo.ReservationRate x
                 WHERE x.ReservationID = a.ID
                 ORDER BY x.RateDate DESC) t;

    PRINT CONCAT(N'Đã thêm ', @@ROWCOUNT, N' dòng giá.');
    COMMIT TRANSACTION;
END
ELSE
    PRINT N'Đang xem trước, chưa ghi gì. Đổi @Apply = 1 để thêm các dòng ở trên.';

DROP TABLE #missing;
DROP TABLE #rsv;
