# Đã sửa mapping ưu đãi thẻ PMS

Đã áp dụng ngày 26/12/2026 trên `Hung-TK\SQLEXPRESS`:
PMS `oneSPMS_new`, SMC `oneSSMC_NewModel_WEB`.

## Thay đổi đã commit

- Bổ sung mapping cho toàn bộ 131 mã thiếu trong lần rà trước: 90 mã điều chỉnh
  dùng chính mã đó, 3 mã phí dùng mã giảm có sẵn phù hợp, 38 mã phí có mã giảm PMS mới.
- Mã mới có dạng `CB<mã phí>`, không cho posting thủ công, không dùng làm payment.
  Nhóm, nhóm chi tiết, GroupType, loại giao dịch, VAT và ARNo lấy từ mã phí gốc.
  Không dùng một mã giảm doanh thu phòng chung cho phí ăn uống/sự kiện/dịch vụ khác.
- Sửa danh mục và mapping riêng: 2245 -> 2237 (PRIME-GRILL), 3445 -> 3437 (POOLSIDE-BAR).
- Đặt BenefitGroupCode=STAY cho tất cả mapping PMS đang hoạt động. Luồng C# vốn đã
  mặc định STAY; nhãn cấu hình nay cũng nhất quán. Không đổi tỷ lệ ưu đãi theo hạng thẻ.
- Không đổi hóa đơn cũ, không thu lại folio 66, không thay đổi số dư ví khi sửa cấu hình.

Một số mapping đáng chú ý:

| Mã phí | Mã giảm sau sửa | Nhóm chi tiết được giữ |
|---|---|---|
| 1009 | 1050 | ROM / RR |
| 1018 | CB1018 | EVT / MICE, VAT gốc 5 |
| 2958 | 2943 | F&B / ROOMSERVICE-V |
| 3270 | CB3270 | F&B / BANQUET |
| 3316 | CB3316 | EVT / MICE |
| 4609 | CB4609 | MIS / Recreation |
| 5002 | CB5002 | F&B / BEVERAGES |
| 5003 | CB5003 | F&B / WINE |
| 7821 | CB7821 | EVT / charge |
| 2245 | 2237 | F&B / PRIME-GRILL |
| 3445 | 3437 | F&B / POOLSIDE-BAR |

1018 và 3316 không dùng mã 3307: dù cùng MICE, VAT của 3307 là 9, khác VAT 5 của
hai mã phí này. Mã giảm riêng giữ đúng metadata nguồn. Các mã CB có AdjustmentCode
trỏ chính nó để không tạo thêm đầu mối thiếu cấu hình trong danh mục mới.

## Kết quả rà lại

Tổng 651 mã thuộc diện kiểm tra, gồm 613 mã ban đầu và 38 mã giảm mới:

- 0 mã thiếu/không hợp lệ trên folio đang có công nợ.
- 0 mã cho phép posting thủ công thiếu điều chỉnh.
- 0 mã không posting thủ công thiếu điều chỉnh.
- 0 mapping PMS đang hoạt động có BenefitGroupCode khác STAY.
- 9099, PMS_SERVICE=4100, ZTAC và schema số tiền SMC đều hợp lệ.

Mapping 7810 -> 7820 được giữ: phụ phí dịch vụ EVT ghi giảm vào mã phí phục vụ TAX
đã có từ trước. Đây là trường hợp hạch toán phụ phí khác nhóm, không phải hai lỗi
ăn uống trỏ sang tiền phòng mà người dùng yêu cầu sửa.

## Kiểm thử thanh toán

Đã chạy `SmcPaymentService` thực tế trên tất cả 133 mã được sửa trong một transaction
kiểm thử luôn rollback:

1. Tạo phí tạm 100 VND mỗi mã, tổng 13.300 VND.
2. Đọc ưu đãi: tất cả nhóm nguồn F&B/EVT/ROM/MIS/PKG/TAX được gửi là STAY.
3. Áp ưu đãi Platinium 50%: giảm 6.650, thanh toán 6.650 VND.
4. Ghi đủ 133 dòng điều chỉnh hợp lệ.
5. Gọi SMC debit, gắn benefit, tạo receipt PMS và PAY history, cập nhật balance về 0.
6. VerifyPayment cùng RequestID xác nhận đúng chứng từ cũ.
7. Rollback toàn bộ, kiểm tra không lưu folio/receipt/phí thử hoặc wallet entry mới.

Ví thẻ 22739004 vẫn còn 4.659.801 VND, chỉ có 1 debit thực tế của lần thanh toán trước.
Receipt 258 của folio 66 còn nguyên, folio vẫn có balance 0. Folio 64 vẫn còn nợ
1.000.000 vì lần kiểm thử này không thu tiền khách khác.

Đã kiểm tra lại UI bản sửa cổng 15024: Payment cho mã 1018 đọc được thẻ, hiển thị
ưu đãi 50% và số cần trả 500.000, không còn lỗi thiếu adjustment. Chỉ đọc báo giá,
không bấm thu thêm khoản 500.000.

## Script, bản sao và bằng chứng

- `Database/Repair_All_PmsSmcPaymentMappings.sql`: preview mặc định; @Apply=1 để áp dụng.
- `Database/Apply-PmsSmcPaymentMappingRepair.ps1`: lưu trước-state rồi chạy transaction.
- `outputs/smc-payment-mapping-repair/20261226-110353-applied/`: bản sao đầy đủ ba danh mục
  trước sửa và danh sách chính xác 133 mapping.
- `outputs/smc-payment-config-audit/audit.json`: kết quả rà sau sửa; các CSV rỗng đã được
  ghi lại header để không nhầm với kết quả cũ.
- `outputs/smc-payment-mapping-pipeline-test.log`: kết quả kiểm thử.

Thay đổi cấu hình đã có trên DB dùng chung. Code chống timeout ở website
192.168.0.139:8024 vẫn cần triển khai DLL đã sửa; kiểm thử nêu trên dùng code mới.
