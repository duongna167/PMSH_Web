/* =====================================================================
   Người sửa : Việt Anh
   Ngày      : 01/12/2026
   Nội dung  : Mở khóa hệ thống khi bị kẹt ở trạng thái "đang chạy Night Audit".
   ---------------------------------------------------------------------
   Khi nào dùng:
     Mọi người đều thấy cảnh báo "Night Audit is running..." nhưng thực ra
     không còn ai đang chạy (ví dụ web bị tắt hoặc khởi động lại giữa chừng).

   LƯU Ý: chỉ chạy khi chắc chắn KHÔNG còn ai đang chạy Night Audit
          (kể cả bản WinForms dùng chung database).

   Cách dùng: chọn đúng database rồi chạy cả file.
   Vài giây sau màn hình của mọi người tự mở lại.
   ===================================================================== */

-- Xem trạng thái trước khi mở: 1 = đang chạy (đang khóa), 0 = bình thường
SELECT KeyName, KeyValue FROM dbo.ConfigSystem WHERE KeyName = 'RunNightAudit';

UPDATE dbo.ConfigSystem SET KeyValue = '0' WHERE KeyName = 'RunNightAudit';

-- Kiểm tra lại: phải ra 0
SELECT KeyName, KeyValue FROM dbo.ConfigSystem WHERE KeyName = 'RunNightAudit';
