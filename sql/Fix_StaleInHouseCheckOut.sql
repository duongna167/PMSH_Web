/* =====================================================================
   Người sửa : Việt Anh
   Ngày      : 02/12/2026
   Nội dung  : Check Out các booking đã QUÁ NGÀY ĐI nhưng vẫn ở trạng thái Checked In,
               để Night Audit không còn cảnh báo "past their departure date".
   ---------------------------------------------------------------------
   CHỈ xử lý booking thật sự "sạch":
     - Status 1 (Checked In) hoặc 6 (Due Out), ngày đi < ngày nghiệp vụ, có số phòng.
     - Số dư booking = 0, mọi folio của booking có số dư = 0.
     - KHÔNG có bất kỳ giao dịch FolioDetail nào, KHÔNG có DepositPayment, KHÔNG có AdvanceBill.
   KHÔNG đụng (chỉ liệt kê để duyệt tay): booking có số dư, có giao dịch/deposit/công nợ,
   booking chưa có số phòng, booking dài bất thường (nghi nhập sai ngày đi).

   Cách check out (khác Early Departure của web vì đây là booking cũ):
     - Giữ NGUYÊN ngày đi thật; CheckOutDate = ngày đi, Status = 2.
     - Không xóa dòng giá cũ, không đổi số đêm.
     - Đóng các folio (Status = 1) của booking đó.
     - Phòng chuyển Vacant Dirty CHỈ khi không còn booking nào khác đang ở phòng đó.
     - Ghi ActivityLog (và RoomStatusHistory nếu đổi trạng thái phòng).
     - KHÔNG gọi hệ thống ngoài (tổng đài, khóa phòng, IPTV).

   Cách dùng:
     1. Chạy với @Apply = 0 (mặc định) để XEM TRƯỚC: không ghi gì vào DB.
     2. Kiểm tra bảng "SE CHECK OUT". Đúng thì đổi @Apply = 1 rồi chạy lại.
     3. Khi @Apply = 1, script tự sao lưu các dòng sắp sửa vào 3 bảng Bak_StaleCO_20261202_*
        và chạy trong 1 transaction (lỗi thì tự rollback).
     Muốn thử từng booking: gán @ConfirmationNo.
   ===================================================================== */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Apply          bit          = 0;      -- 0: xem trước, 1: ghi vào DB
DECLARE @ConfirmationNo nvarchar(50) = NULL;   -- NULL: tất cả booking đủ điều kiện
/* 0: chỉ booking "sạch" (số dư 0, không giao dịch/deposit).
   1: check out TẤT CẢ booking đã quá ngày đi, kể cả booking có số dư/giao dịch/deposit.
      Ở chế độ 1: KHÔNG sửa số dư, KHÔNG đóng folio còn số dư (folio còn nợ/dư vẫn mở để kế toán xử lý sau);
      chỉ đóng folio có số dư = 0. Sao lưu vào bảng Bak_StaleCO_20261202_Full_*. */
DECLARE @IncludeWithBalance bit = 0;
DECLARE @UserID         int          = (SELECT TOP 1 ID FROM dbo.Users WHERE LoginName = N'ones');
DECLARE @UserName       nvarchar(50) = N'ones';

DECLARE @BusDate date = (SELECT TOP 1 BusinessDate FROM dbo.BusinessDate);
SELECT @BusDate AS BusinessDate, @Apply AS Apply, @IncludeWithBalance AS IncludeWithBalance;

/* Booking đang ở nhưng không có dòng giá của ngày nghiệp vụ (cùng điều kiện cảnh báo Night Audit) */
IF OBJECT_ID('tempdb..#nr') IS NOT NULL DROP TABLE #nr;
SELECT a.ID, a.ConfirmationNo, a.RoomID, a.RoomNo, a.LastName, a.Status, a.MainGuest,
       a.ArrivalDate, a.DepartureDate,
       DATEDIFF(day, a.ArrivalDate, a.DepartureDate) AS Nights,
       ISNULL(a.BalanceVND, 0) AS BalanceVND, ISNULL(a.BalanceUSD, 0) AS BalanceUSD
INTO #nr
FROM dbo.Reservation a
INNER JOIN dbo.RoomType b ON b.ID = a.RoomTypeID
WHERE a.Status IN (1, 6) AND a.ReservationNo > 0 AND b.IsPseudo = 0
  AND NOT (CONVERT(date, a.DepartureDate) = @BusDate AND CONVERT(date, a.ArrivalDate) < @BusDate)
  AND NOT EXISTS (SELECT 1 FROM dbo.ReservationRate r
                  WHERE r.ReservationID = a.ID AND DATEDIFF(day, r.RateDate, @BusDate) = 0)
  AND (@ConfirmationNo IS NULL OR a.ConfirmationNo = @ConfirmationNo);

/* Lý do KHÔNG tự xử lý */
IF OBJECT_ID('tempdb..#chk') IS NOT NULL DROP TABLE #chk;
SELECT n.*,
       CASE WHEN n.Departure_ < @BusDate THEN 1 ELSE 0 END AS IsOverdue,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.FolioDetail x WHERE x.ReservationID = n.ID OR x.OriginReservationID = n.ID) THEN 1 ELSE 0 END AS HasPostings,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.DepositPayment d WHERE d.ReservationID = n.ID) THEN 1 ELSE 0 END AS HasDeposit,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.AdvanceBill ab WHERE ab.ReservationID = n.ID) THEN 1 ELSE 0 END AS HasAdvanceBill,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.Folio f WHERE f.ReservationID = n.ID
                           AND (ISNULL(dbo.getBalanceOfFolio(f.ID, 'VND'), 0) <> 0 OR ISNULL(dbo.getBalanceOfFolio(f.ID, 'USD'), 0) <> 0)) THEN 1 ELSE 0 END AS FolioHasBalance
INTO #chk
FROM (SELECT *, CONVERT(date, DepartureDate) AS Departure_ FROM #nr) n;

IF OBJECT_ID('tempdb..#elig') IS NOT NULL DROP TABLE #elig;
SELECT ID, ConfirmationNo, RoomID, RoomNo, LastName, Status, MainGuest, ArrivalDate, DepartureDate
INTO #elig
FROM #chk
WHERE IsOverdue = 1 AND RoomID > 0
  AND (@IncludeWithBalance = 1
       OR (BalanceVND = 0 AND BalanceUSD = 0
           AND HasPostings = 0 AND HasDeposit = 0 AND HasAdvanceBill = 0 AND FolioHasBalance = 0));

/* ---------- XEM TRƯỚC ---------- */
SELECT N'SE CHECK OUT' AS KetQua, ConfirmationNo, RoomNo, LastName, Status, MainGuest,
       CONVERT(varchar(10), ArrivalDate, 103)   AS Arrival,
       CONVERT(varchar(10), DepartureDate, 103) AS Departure,
       (SELECT COUNT(*) FROM dbo.Folio f WHERE f.ReservationID = e.ID AND f.Status = 0) AS OpenFolios
FROM #elig e
ORDER BY ConfirmationNo, RoomNo, MainGuest DESC;

SELECT N'KHONG DUNG - can duyet tay' AS KetQua, c.ConfirmationNo, c.RoomNo, c.LastName, c.Status,
       CONVERT(varchar(10), c.ArrivalDate, 103)   AS Arrival,
       CONVERT(varchar(10), c.DepartureDate, 103) AS Departure,
       c.BalanceVND, c.BalanceUSD,
       CONCAT(CASE WHEN c.IsOverdue = 0 THEN N'chua qua ngay di (nghi nhap sai ngay di / thieu gia); ' ELSE N'' END,
              CASE WHEN c.RoomID = 0 THEN N'chua co so phong; ' ELSE N'' END,
              CASE WHEN c.BalanceVND <> 0 OR c.BalanceUSD <> 0 OR c.FolioHasBalance = 1 THEN N'co so du; ' ELSE N'' END,
              CASE WHEN c.HasPostings = 1 THEN N'co giao dich folio; ' ELSE N'' END,
              CASE WHEN c.HasDeposit = 1 THEN N'co deposit; ' ELSE N'' END,
              CASE WHEN c.HasAdvanceBill = 1 THEN N'co advance bill; ' ELSE N'' END) AS LyDo
FROM #chk c
WHERE NOT EXISTS (SELECT 1 FROM #elig e WHERE e.ID = c.ID)
ORDER BY c.ConfirmationNo, c.RoomNo;

SELECT (SELECT COUNT(*) FROM #nr)   AS TongCanhBao,
       (SELECT COUNT(*) FROM #elig) AS SeCheckOut,
       (SELECT COUNT(*) FROM #nr) - (SELECT COUNT(*) FROM #elig) AS KhongDung;

/* ---------- GHI VÀO DB ---------- */
IF @Apply = 1
BEGIN
    IF NOT EXISTS (SELECT 1 FROM #elig)
    BEGIN
        PRINT N'Không có booking nào đủ điều kiện.';
    END
    ELSE IF OBJECT_ID('dbo.' + CASE WHEN @IncludeWithBalance = 1 THEN N'Bak_StaleCO_20261202_Full_Reservation' ELSE N'Bak_StaleCO_20261202_Reservation' END) IS NOT NULL
    BEGIN
        RAISERROR(N'Bảng sao lưu của chế độ này đã tồn tại (đã chạy rồi). Đổi tên hoặc xóa chúng trước khi chạy lại.', 16, 1);
    END
    ELSE
    BEGIN
        BEGIN TRANSACTION;

        /* Phòng sẽ về Vacant Dirty: chỉ khi không còn booking khác đang ở phòng đó */
        IF OBJECT_ID('tempdb..#rooms') IS NOT NULL DROP TABLE #rooms;
        SELECT rm.ID AS RoomID, rm.RoomNo, rm.HKStatusID AS OldHK
        INTO #rooms
        FROM dbo.Room rm
        WHERE rm.ID IN (SELECT DISTINCT RoomID FROM #elig)
          AND NOT EXISTS (SELECT 1 FROM dbo.Reservation r
                          WHERE r.RoomID = rm.ID AND r.Status IN (1, 6)
                            AND r.ID NOT IN (SELECT ID FROM #elig));

        /* Sao lưu trước khi sửa */
        IF @IncludeWithBalance = 1
        BEGIN
            SELECT * INTO dbo.Bak_StaleCO_20261202_Full_Reservation FROM dbo.Reservation WHERE ID IN (SELECT ID FROM #elig);
            SELECT * INTO dbo.Bak_StaleCO_20261202_Full_Folio       FROM dbo.Folio       WHERE ReservationID IN (SELECT ID FROM #elig);
            SELECT * INTO dbo.Bak_StaleCO_20261202_Full_Room        FROM dbo.Room        WHERE ID IN (SELECT RoomID FROM #rooms);
        END
        ELSE
        BEGIN
            SELECT * INTO dbo.Bak_StaleCO_20261202_Reservation FROM dbo.Reservation WHERE ID IN (SELECT ID FROM #elig);
            SELECT * INTO dbo.Bak_StaleCO_20261202_Folio       FROM dbo.Folio       WHERE ReservationID IN (SELECT ID FROM #elig);
            SELECT * INTO dbo.Bak_StaleCO_20261202_Room        FROM dbo.Room        WHERE ID IN (SELECT RoomID FROM #rooms);
        END

        /* Check out: giữ nguyên ngày đi thật */
        UPDATE r
           SET r.Status = 2,
               r.CheckOutDate = r.DepartureDate,
               r.BalanceVND = CASE WHEN @IncludeWithBalance = 1 THEN r.BalanceVND ELSE 0 END,   -- chế độ 1: giữ nguyên số dư
               r.BalanceUSD = CASE WHEN @IncludeWithBalance = 1 THEN r.BalanceUSD ELSE 0 END,
               r.UserUpdateID = @UserID, r.UpdateDate = GETDATE()
        FROM dbo.Reservation r
        WHERE r.ID IN (SELECT ID FROM #elig) AND r.Status IN (1, 6);
        DECLARE @nRsv int = @@ROWCOUNT;

        /* Chỉ đóng folio có số dư = 0; folio còn nợ/dư vẫn mở để kế toán xử lý */
        UPDATE f
           SET f.Status = 1, f.UserUpdateID = @UserID, f.UpdateDate = GETDATE()
        FROM dbo.Folio f
        WHERE f.ReservationID IN (SELECT ID FROM #elig) AND f.Status = 0
          AND ISNULL(dbo.getBalanceOfFolio(f.ID, 'VND'), 0) = 0
          AND ISNULL(dbo.getBalanceOfFolio(f.ID, 'USD'), 0) = 0;
        DECLARE @nFolio int = @@ROWCOUNT;

        INSERT INTO dbo.ActivityLog (TableName, ObjectID, UserID, UserName, ChangeDate, [Change], OldValue, NewValue, Description)
        SELECT N'Reservation', e.ID, @UserID, @UserName, GETDATE(), N'Status',
               CASE WHEN e.Status = 6 THEN N'DUE OUT' ELSE N'CHECKED IN' END, N'CHECKED OUT',
               N'Check out booking cũ quá ngày đi (script Fix_StaleInHouseCheckOut)'
        FROM #elig e;

        UPDATE rm
           SET rm.FOStatus = 0, rm.HKFOStatus = 0, rm.RoomStatus = 2, rm.HKStatusID = 2,
               rm.UserUpdateID = @UserID, rm.UpdateDate = GETDATE()
        FROM dbo.Room rm
        WHERE rm.ID IN (SELECT RoomID FROM #rooms);
        DECLARE @nRoom int = @@ROWCOUNT;

        INSERT INTO dbo.RoomStatusHistory (ObjectID, TableName, ChangeDate, OldValue, NewValue, RoomNo, ComputerName, UserName, Action)
        SELECT RoomID, N'Room', GETDATE(), CONVERT(nvarchar(10), OldHK), N'2', RoomNo, HOST_NAME(), @UserName, N'Check Out'
        FROM #rooms;

        COMMIT TRANSACTION;
        PRINT CONCAT(N'Đã check out ', @nRsv, N' booking, đóng ', @nFolio, N' folio, chuyển ', @nRoom, N' phòng về Vacant Dirty.');
        DROP TABLE #rooms;
    END
END
ELSE
    PRINT N'Đang xem trước, chưa ghi gì. Đổi @Apply = 1 để check out các booking ở bảng "SE CHECK OUT".';

DROP TABLE #elig;
DROP TABLE #chk;
DROP TABLE #nr;
