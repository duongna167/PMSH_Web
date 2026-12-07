/* =====================================================================
   Người Tạo : Việt Anh
   Ngày Tạo  : 04/12/2026
   Nội dung  : "Delete Database PMS.sql" - xóa dữ liệu phát sinh, giữ phần khai báo
               Danh sách đầu mục xóa:
               1. Hồ sơ khách, công ty, đại lý, thẻ thành viên
               2. Booking: đặt phòng, đoàn, danh sách chờ, chuyển phòng, allotment
               3. Hóa đơn: folio, hóa đơn VAT, hóa đơn điện tử, kết chuyển kế toán, dữ liệu POS
               4. Tiền: đặt cọc, phí hủy, công nợ, thanh toán, ca thu ngân, đổi tiền
               5. Buồng phòng: khóa phòng OOO/OOS, lịch sử trạng thái, phiếu việc, đồ thất lạc
               6. Tiện ích: điện thoại, báo thức, tin nhắn, suất ăn, thẻ khóa
               7. Kho, nhà hàng: phiếu kho, tồn kho, giao dịch nhà hàng
               8. Nhật ký: thao tác, đăng nhập, Night Audit, đồng bộ kênh bán
               9. Báo cáo đã tính, bảng tạm, bảng sao lưu
               Sau khi xóa: trả trạng thái phòng về phòng trống

   CÁCH DÙNG
     Bước 1: BACKUP database.
     Bước 2: Chạy nguyên file (@Execute = 0): chỉ liệt kê bảng và số dòng, KHÔNG xóa gì.
     Bước 3: Kiểm tra danh sách, gõ đúng tên database vào @ConfirmDb, đổi @Execute = 1 rồi chạy lại.
             Lúc này phải ngắt hết người dùng đang sử dụng phần mềm.

   !!! DỮ LIỆU ĐÃ XÓA KHÔNG LẤY LẠI ĐƯỢC NẾU KHÔNG CÓ BACKUP !!!
   ===================================================================== */
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Execute   bit     = 0;      -- 0 = chỉ xem trước, 1 = xóa thật
DECLARE @ConfirmDb sysname = N'';    -- gõ đúng tên database cần xóa

DECLARE @T TABLE (Seq int IDENTITY(1,1) PRIMARY KEY, Grp nvarchar(60), Name sysname);

/* ---------- 1. Hồ sơ khách / công ty (như script cũ: xóa toàn bộ Profile) ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'1. Ho so', N'Profile'), (N'1. Ho so', N'ProfileLamp'), (N'1. Ho so', N'ProfileMemberCard'),
 (N'1. Ho so', N'RateCodeNegotiated'),
 (N'1. Ho so', N'ContactEmailHistory'), (N'1. Ho so', N'SurveyEmails');

/* ---------- 2. Đặt phòng ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'2. Dat phong', N'Reservation'), (N'2. Dat phong', N'ReservationAccompany'), (N'2. Dat phong', N'ReservationAlerts'),
 (N'2. Dat phong', N'ReservationAmountByCurrency'), (N'2. Dat phong', N'ReservationCancellation'),
 (N'2. Dat phong', N'ReservationComment'), (N'2. Dat phong', N'ReservationCommission'),
 (N'2. Dat phong', N'ReservationConfirmationForm'), (N'2. Dat phong', N'ReservationCreditCard'),
 (N'2. Dat phong', N'ReservationFixedCharge'), (N'2. Dat phong', N'ReservationGroup'),
 (N'2. Dat phong', N'ReservationGroupAmountByCurrency'), (N'2. Dat phong', N'ReservationItemInventory'),
 (N'2. Dat phong', N'ReservationMemberCard'), (N'2. Dat phong', N'ReservationOptions'),
 (N'2. Dat phong', N'ReservationPackage'), (N'2. Dat phong', N'ReservationPromotion'),
 (N'2. Dat phong', N'ReservationRate'), (N'2. Dat phong', N'ReservationSpecial'),
 (N'2. Dat phong', N'ReservationTraces'), (N'2. Dat phong', N'ReservationUserActivityLogTemp'),
 (N'2. Dat phong', N'WaitList'), (N'2. Dat phong', N'RoomMove'),
 (N'2. Dat phong', N'Routing'), (N'2. Dat phong', N'RoutingPM'),
 (N'2. Dat phong', N'Allotment'), (N'2. Dat phong', N'AllotmentDetail'), (N'2. Dat phong', N'AllotmentTransfer'),
 (N'2. Dat phong', N'BlockTrace');

/* ---------- 3. Hóa đơn, hóa đơn điện tử, kết chuyển kế toán ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'3. Hoa don', N'Folio'), (N'3. Hoa don', N'FolioDetail'),
 (N'3. Hoa don', N'FolioVAT'), (N'3. Hoa don', N'FolioVATDetail'),
 (N'3. Hoa don', N'POS_VAT_Detail'), (N'3. Hoa don', N'PrintVAT'), (N'3. Hoa don', N'PrintVATModifyLog'),
 (N'3. Hoa don', N'EInvoiceProviderExecutionLog'),
 (N'3. Hoa don', N'tblUploadHDDTLog'), (N'3. Hoa don', N'tblUploadInvoiceLog'),
 (N'3. Hoa don', N'tblAdjustInvoiceLog'), (N'3. Hoa don', N'tblInvoiceChangeLog'),
 (N'3. Hoa don', N'tblPulishInvoiceLog'), (N'3. Hoa don', N'tblChungTu'),
 (N'3. Hoa don', N'AccountingOutPut'), (N'3. Hoa don', N'TranferToAcc'), (N'3. Hoa don', N'TranferToAcc1'),
 (N'3. Hoa don', N'AdvanceBill'), (N'3. Hoa don', N'PostingHistory'), (N'3. Hoa don', N'History'),
 (N'3. Hoa don', N'DetailArticleFromPOS'), (N'3. Hoa don', N'Inv_FolioNotMapCode'),
 (N'3. Hoa don', N'Inv_POSNotMapCode'), (N'3. Hoa don', N'Inv_MapCodeArticle_Folio');

/* ---------- 4. Tiền: đặt cọc, công nợ, thanh toán, ca thu ngân ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'4. Tien', N'DepositRsq'), (N'4. Tien', N'DepositPayment'), (N'4. Tien', N'DepositTransfer'),
 (N'4. Tien', N'CancellationRsq'), (N'4. Tien', N'CancellationCharge'),
 -- Tài khoản công nợ gắn với Profile nên phải xóa cùng Profile (giữ lại ARAccountType, ARAgingLevels)
 (N'4. Tien', N'ARAccountReceivable'), (N'4. Tien', N'ARAccountReceivableTrans'),
 (N'4. Tien', N'ARAccountReceivableOldBalances'), (N'4. Tien', N'ARPayment'), (N'4. Tien', N'ARTrace'),
 (N'4. Tien', N'AccountReceivable'), (N'4. Tien', N'AccountReceivableTrans'), (N'4. Tien', N'AccOldBalance'),
 (N'4. Tien', N'Shift'), (N'4. Tien', N'Shifts'), (N'4. Tien', N'CashierShift'),
 (N'4. Tien', N'ExchangeCurrency'), (N'4. Tien', N'ExchangeHistory'),
 (N'4. Tien', N'TransationsOwner'), (N'4. Tien', N'TransactionsOwnerDetail');

/* ---------- 5. Buồng phòng ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'5. Buong phong', N'BusinessBlock'), (N'5. Buong phong', N'BusinessBlockDetail'),   -- khóa phòng OOO / OOS
 (N'5. Buong phong', N'RoomOOO'), (N'5. Buong phong', N'RoomStatusHistory'),
 (N'5. Buong phong', N'hkpTaskSheetFacility'), (N'5. Buong phong', N'hkpTaskSheetDetail'), (N'5. Buong phong', N'hkpTaskSheet'),
 (N'5. Buong phong', N'TaskSheetDetail'), (N'5. Buong phong', N'TaskSheet'),
 (N'5. Buong phong', N'hkpAttendantDetail'), (N'5. Buong phong', N'hkpAttendantPoint'),
 (N'5. Buong phong', N'lafLostAndFound');

/* ---------- 6. Tiện ích: điện thoại, thẻ khóa, suất ăn, báo thức, tin nhắn ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'6. Tien ich', N'DialInformation'), (N'6. Tien ich', N'TelephoneSwitch'),
 (N'6. Tien ich', N'WakeUpCall'), (N'6. Tien ich', N'WakeUpCallLog'),
 (N'6. Tien ich', N'Message'), (N'6. Tien ich', N'FOInternalMessage'), (N'6. Tien ich', N'FOInternalMessageReceived'),
 (N'6. Tien ich', N'MealDailyUsing'), (N'6. Tien ich', N'MealChangeHistory'),
 (N'6. Tien ich', N'AccessControl'), (N'6. Tien ich', N'Interface_SmartCard'), (N'6. Tien ich', N'VincardCutKey'),
 (N'6. Tien ich', N'RequestForKitchen');

/* ---------- 7. Kho, nhà hàng (phát sinh) ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'7. Kho - Nha hang', N'Inv_VoucherDetail'), (N'7. Kho - Nha hang', N'Inv_Voucher'),
 (N'7. Kho - Nha hang', N'Inv_Inventory'), (N'7. Kho - Nha hang', N'InvCloseDate'), (N'7. Kho - Nha hang', N'OpeningBalance'),
 (N'7. Kho - Nha hang', N'RestaurantDraftBill'), (N'7. Kho - Nha hang', N'RestaurantShift'),
 (N'7. Kho - Nha hang', N'RestaurantTrans'), (N'7. Kho - Nha hang', N'RestaurantTransDetail'),
 (N'7. Kho - Nha hang', N'RestaurantTransPost'), (N'7. Kho - Nha hang', N'RestaurantTransReceipt');

/* ---------- 8. Nhật ký, Night Audit, đồng bộ kênh ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'8. Nhat ky', N'ActivityLog'), (N'8. Nhat ky', N'EventsLog'), (N'8. Nhat ky', N'EventsLogError'),
 (N'8. Nhat ky', N'LogInOut'), (N'8. Nhat ky', N'UserDetail'),
 (N'8. Nhat ky', N'NightAuditHistory'), (N'8. Nhat ky', N'NightAuditLog'),
 (N'8. Nhat ky', N'OccupancyLog'), (N'8. Nhat ky', N'CaracasLog'),
 (N'8. Nhat ky', N'Interface'), (N'8. Nhat ky', N'LogSiteMinder'),
 (N'8. Nhat ky', N'BuildReservationsDetail'), (N'8. Nhat ky', N'BuildReservations');

/* ---------- 9. Số liệu báo cáo đã tính, bảng tạm và bảng sao lưu có dữ liệu khách ---------- */
INSERT INTO @T (Grp, Name) VALUES
 (N'9. Bao cao - Sao luu', N'RptDailyRevenue'), (N'9. Bao cao - Sao luu', N'RptTrialBalance'),
 (N'9. Bao cao - Sao luu', N'tmpGuestLedgerDetail'), (N'9. Bao cao - Sao luu', N'tmpGuestTrialBalance'),
 (N'9. Bao cao - Sao luu', N'tmpJournal'), (N'9. Bao cao - Sao luu', N'tmpReservationSummary'),
 (N'9. Bao cao - Sao luu', N'tmpRevenueRoom'), (N'9. Bao cao - Sao luu', N'tmpRmgHouseAssignment'),
 (N'9. Bao cao - Sao luu', N'rmgtmpRoomPlan');

-- Bảng sao lưu tạo khi sửa dữ liệu trước đây (Bak_..., ..._NameBackup_...)
INSERT INTO @T (Grp, Name)
SELECT N'9. Bao cao - Sao luu', name FROM sys.tables
WHERE name LIKE N'Bak[_]StaleCO[_]%' OR name LIKE N'Reservation[_]NameBackup[_]%';

/* ================= XEM TRƯỚC ================= */
SELECT t.Seq, t.Grp AS [Nhom], t.Name AS [Bang],
       CASE WHEN OBJECT_ID(N'dbo.' + QUOTENAME(t.Name), N'U') IS NULL THEN NULL
            ELSE (SELECT SUM(p.rows) FROM sys.partitions p
                  WHERE p.object_id = OBJECT_ID(N'dbo.' + QUOTENAME(t.Name)) AND p.index_id IN (0, 1))
       END AS [SoDong]       -- NULL = database này không có bảng đó, sẽ bỏ qua
FROM @T t
ORDER BY t.Seq;

IF @Execute = 0
BEGIN
    PRINT N'Chế độ XEM TRƯỚC: chưa xóa gì. Đổi @Execute = 1 và nhập @ConfirmDb = ' + DB_NAME() + N' để xóa thật.';
    RETURN;
END

IF @ConfirmDb <> DB_NAME()
BEGIN
    RAISERROR(N'@ConfirmDb không khớp database đang kết nối. Dừng, chưa xóa gì.', 16, 1);
    RETURN;
END

/* ================= XÓA ================= */
DECLARE @i int = 1, @max int, @name sysname, @full nvarchar(300), @obj int, @sql nvarchar(max);
SELECT @max = MAX(Seq) FROM @T;

BEGIN TRY
    BEGIN TRANSACTION;

    WHILE @i <= @max
    BEGIN
        SELECT @name = Name FROM @T WHERE Seq = @i;
        SET @full = N'dbo.' + QUOTENAME(@name);
        SET @obj = OBJECT_ID(@full, N'U');

        IF @obj IS NOT NULL
        BEGIN
            IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE referenced_object_id = @obj)
            BEGIN
                -- Bảng được khóa ngoại tham chiếu thì không TRUNCATE được: DELETE rồi đặt lại số tự tăng
                SET @sql = N'DELETE FROM ' + @full + N';';
                IF EXISTS (SELECT 1 FROM sys.identity_columns WHERE object_id = @obj AND last_value IS NOT NULL)
                    SET @sql = @sql + N' DBCC CHECKIDENT (''' + @full + N''', RESEED, 0) WITH NO_INFOMSGS;';
            END
            ELSE
                SET @sql = N'TRUNCATE TABLE ' + @full + N';';

            EXEC sys.sp_executesql @sql;
            PRINT N'Đã xóa ' + @name;
        END

        SET @i += 1;
    END

    /* Trả phòng về trạng thái trống, sạch (VCN) */
    UPDATE dbo.Room
    SET FOStatus = 0,
        HKFOStatus = 0,
        HKStatusID = 1,
        RoomStatus = 2,
        CurrResvStatus = 6,
        FOPerson = 0,
        HKPersons = 0,
        TurndownStatus = 0,
        GuestServiceStatus = 0,
        HasExtraBed = 0,
        MainGuestNationality = N'',
        Surcharge = 0;

    COMMIT TRANSACTION;
    PRINT N'HOÀN TẤT: đã xóa dữ liệu phát sinh. Kiểm tra lại ngày làm việc (bảng BusinessDate) trước khi sử dụng.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    DECLARE @err nvarchar(2000) = N'Lỗi tại bảng ' + ISNULL(@name, N'?') + N': ' + ERROR_MESSAGE() + N' - đã hoàn lại, chưa mất dữ liệu.';
    RAISERROR(@err, 16, 1);
END CATCH;
