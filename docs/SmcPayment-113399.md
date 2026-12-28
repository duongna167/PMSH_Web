# Thanh toán thẻ PMS, folio 66 / confirmation 48

Đối chiếu từ kết quả SQL người dùng cung cấp ngày 26/12/2026:

- Server: `Hung-TK\SQLEXPRESS`; PMS: `oneSPMS_new`.
- SMC: `oneSSMC_NewModel_WEB`; Booking: `oneSWebBooking_NewModel_WEB`.
- Dòng 190: mã 3213, 113.399 VND, mã điều chỉnh 3211 hợp lệ.
- Dòng 198: mã 3225, 567.000 VND, thiếu mã điều chỉnh và mapping ưu đãi.
- Mã 3225 hoạt động trong nhóm F&B, mô tả “Điều chỉnh giảm lễ tiệc Banquet- Uống”.
- FolioDetail chỉ có hai nhóm phí và các dòng thuế/phí phục vụ; không có receipt 9099.
- PostingHistory chỉ có hai POST_GEN, không có PAY.
- Không có trigger trên Folio/FolioDetail/PostingHistory; SmcBenefitApplication không có kết quả.
- Ví tài khoản 18 chỉ có giao dịch nạp 50 / entry 63, +5.000.000 VND, không có debit.

## Kết luận

Lần thanh toán hiện tại bị chặn khi tạo điều chỉnh ưu đãi cho mã 3225, trước khi trừ ví.
Chưa có chứng từ/sổ ví chứng minh lần thanh toán 113.399 đã commit. Không được tạo lại
receipt cũ hoặc giảm số dư chỉ dựa vào việc trước đó màn hình từng hiển thị một dòng âm.

Đã tìm thấy lỗi lấy số hóa đơn trong PostPaymentCore: sau khi ghi các dòng ưu đãi trong
transaction, FolioDetailBO.GetTopInvoiceNo/GetTopTransactioNo mở kết nối khác để đọc
FolioDetail. P01 xác nhận READ_COMMITTED_SNAPSHOT=OFF. Kết nối thứ hai có thể chờ khóa
của transaction thứ nhất rồi timeout, khiến cả PMS và SMC rollback.
Thủ tục hiển thị cũ dùng NOLOCK cho phép thấy dòng âm chưa commit rồi biến mất khi rollback.
Đã tái hiện cả hai cơ chế trên chính SQL Server bằng bảng tạm, không sửa dữ liệu nghiệp vụ.
Không có bằng chứng posting 567.000 xóa một receipt đã commit. Không có log lịch sử đầy đủ
để khẳng định từng bước của lần thao tác cũ. Lỗi @@IDENTITY là rủi ro riêng đã sửa,
không phải nguyên nhân ở DB không có trigger này.

PostPaymentCore hiện dùng ID receipt làm InvoiceNo và TransactionNo trong cùng transaction,
không gọi hai hàm lấy MAX qua kết nối khác. Đã thêm log các bước và mã tra cứu khi thất bại.

## Áp dụng

1. Chạy `Database/Fix_SmcPayment_3225.sql` trong DB PMS. Script thêm mapping ưu đãi
   SMC 3225 -> 3225: giảm giá được ghi âm vào chính mã điều chỉnh giảm Banquet-Uống.
   Không sửa danh mục AdjustmentCode toàn hệ thống, không sửa phí, receipt hay số dư.
   Script có kiểm tra đúng DB, nhóm F&B, trạng thái và không ghi đè mapping khác.
2. Chạy `Database/Fix_Billing_CommittedReads.sql` trong DB PMS để thay NOLOCK bằng
   READCOMMITTEDLOCK trong thủ tục hiển thị. Ba chế độ hiển thị giữ nguyên điều kiện.
3. Deploy bản WebApp có các thay đổi C#. Đây là bước riêng với chạy SQL:
   kiểm tra mapping khi đọc thẻ, báo rõ mã phí/mã điều chỉnh sai, phân bổ ưu đãi không âm,
   dùng đúng nhóm của mã điều chỉnh, SCOPE_IDENTITY, và rollback posting nếu receipt cũ bị đổi/mất.
4. Chạy lại script Diagnose: R09 phải OK cho cả 3213 và 3225. Đóng/mở lại Payment,
   quét thẻ để lấy báo giá mới rồi thanh toán.
5. Xác nhận có receipt 9099, PAY history, benefit application và debit ví tương ứng,
   folio balance bằng 0. Nếu ưu đãi vẫn là 50%, tổng phí 680.399 được giảm 340.200,
   ví trừ 340.199 và còn 4.659.801; cần lấy báo giá thực tế vì quyền ưu đãi có thể thay đổi.
6. Posting thêm một khoản phí: receipt vừa thanh toán phải còn nguyên, số dư chỉ tăng
   theo khoản phí mới. Không bấm hoàn tiền/ghi lại khoản 113.399 từ dữ liệu cũ chưa có chứng từ.

## Kiểm thử

`dotnet run --project tests/SmcPaymentSmoke/SmcPaymentSmoke.csproj -p:NuGetAudit=false`

Kiểm tra mã điều chỉnh thiếu/không tồn tại/inactive/nhóm PAY, phân bổ ưu đãi và bảo toàn
receipt khi thêm phí hoặc phát hiện receipt bị xóa/ẩn/ghi đè. Có test SQL tùy chọn với
`--database` và biến `SMC_PAYMENT_TEST_CONNECTION` trỏ DB test: tạo bảng/trigger probe
trong transaction và rollback để kiểm tra SCOPE_IDENTITY trước trigger chèn identity khác.

## Kết quả kiểm thử thực tế

Ngày 26/12/2026, người dùng xác nhận đã chạy hai migration SQL. Đã build WebApp và mở
bản mới tại http://127.0.0.1:15024/, đăng nhập tài khoản được người dùng cung cấp,
mở reservation 48 / phòng 102 / folio 66 và bấm Post thẻ 22739004 trên giao diện:

- Báo giá nghỉ dưỡng STAY: tổng 680.399, ưu đãi 340.200, thanh toán 340.199 VND.
- UI báo `Payment was posted successfully`, folio balance 0.
- Receipt PMS ID 258, mã 9099, số tiền -340.199, InvoiceNo=TransactionNo=258.
- RequestID bb8b6ebc-e59c-4178-b478-f513f62425c2; SMC Folio 58.
- SmcBenefitApplication State=1, NetAmount=340.199, DiscountAmount=340.200.
- Wallet transaction 56, TransactionType=3, entry -340.199; ví còn 4.659.801 VND.
- Đóng/mở Billing: receipt vẫn còn, số dư vẫn 0.
- Kiểm thử integration thêm phí 567.000 qua ProcessTransactions trên folio này,
  chạy guard thực tế, xác nhận receipt giữ nguyên và số dư tạm là 567.000;
  sau đó rollback toàn bộ phí thử, xác nhận số dư trở lại 0. Không lưu phí thử.
- Web build, smoke tests, kiểm thử khóa/dirty read bằng bảng tạm và kiểm thử receipt đều qua.

Bản 192.168.0.139:8024 là bản triển khai riêng; chưa chép DLL mới sang máy đó.
Không tự tạo receipt 113.399 của lần cũ. Khoản thanh toán thực tế trên đã thanh toán
cả hai khoản phí, theo mức ưu đãi hiện tại.

## Rà cấu hình còn thiếu

Đợt rà dưới đây là trước sửa. Theo yêu cầu tiếp theo của người dùng, đã sửa toàn bộ
131 mã thiếu cùng 2245/3445 và kiểm thử lại 133 mã. Chi tiết tại
[PmsPaymentMappingRepair.md](PmsPaymentMappingRepair.md).

C01 xác nhận mã 3225 đã OK sau migration. Mã 1018 (Tiền phòng hội nghị, nhóm EVT)
còn thiếu mã điều chỉnh và có một phí dương trên folio mở khác. Nhiều dòng C01 còn lại
là mã điều chỉnh cuối chuỗi hoặc mã chưa có phí dương trên folio mở; không nên gán tất cả
sang mã phòng chỉ vì ưu đãi được tính theo STAY. STAY chọn chính sách giảm giá,
còn AdjustmentCode chọn mã hạch toán doanh thu/thuế. Dữ liệu còn có các mapping khác
nhóm doanh thu (ví dụ 2245 và 3445 -> 1002), cần rà nghiệp vụ riêng trước khi đổi.
