# Rà cấu hình thanh toán thẻ PMS

**Đây là kết quả trước khi sửa. Toàn bộ mã thiếu và hai mapping ăn uống đã được xử lý;
xem [kết quả sửa và kiểm thử](PmsPaymentMappingRepair.md).**

Đã truy vấn chỉ đọc trên `Hung-TK\SQLEXPRESS`, DB PMS `oneSPMS_new`, SMC
`oneSSMC_NewModel_WEB`. Không thay đổi cấu hình, chứng từ hay số dư trong lần rà này.
Script chạy lại: [Audit_PmsSmcPaymentConfiguration.sql](../Database/Audit_PmsSmcPaymentConfiguration.sql).
Kết quả đầy đủ: `outputs/smc-payment-config-audit/audit.json` và các CSV cùng thư mục.

## Chính sách nghỉ dưỡng

Luồng `SmcPaymentService` gửi nhóm tính ưu đãi `STAY` cho mọi phí thanh toán qua PMS,
kể cả phí gốc thuộc F&B, EVT, MIS hay PKG. Các nhãn FOOD/OTHER ở bảng mapping khai báo
không thay đổi nhóm ưu đãi thực tế này. Không đổi nhóm doanh thu của khoản phí thành ROM.

Hai cấu hình khác nhau:

- `STAY`: chọn tỷ lệ ưu đãi nghỉ dưỡng theo hạng thẻ.
- `AdjustmentCode` / mapping điều chỉnh: chọn mã ghi khoản giảm doanh thu/thuế trong PMS.

Khi có ưu đãi lớn hơn 0, một dòng phí thiếu mã điều chỉnh hợp lệ có thể làm cả payment
bị từ chối. Khi không áp ưu đãi, việc thiếu mapping này không nhất thiết chặn thanh toán.

## Các cấu hình thanh toán chính

| Cấu hình | Kết quả |
|---|---|
| PMS payment 9099 | Hoạt động, GroupCode và nhóm thực tế đều PAY |
| SMC PMS_SERVICE -> 4100 | Dịch vụ khách sạn, đang hoạt động |
| SMC phương thức ZTAC | Đang hoạt động |
| SMC FolioPaymentType.Amount | decimal(18,2), đúng yêu cầu dịch vụ |
| STAY: Platinium / Gold | 50%, đang hoạt động |
| STAY: Titanium / Sliver / Bronze | 30%, đang hoạt động |
| Quy tắc STAY trùng hạng đang hoạt động | Không tìm thấy |
| Phí dương trên folio mở không có mã trong danh mục | Không tìm thấy |

## Các mã thiếu điều chỉnh

Trong 613 mã thuộc diện rà, có 17 mã hoạt động và được phép posting thủ công thiếu
mã điều chỉnh được resolve theo đúng thứ tự của code: mapping riêng -> AdjustmentCode
trong danh mục -> fallback nhóm. Cả 17 trường hợp là trống mã; chưa thấy đích không tồn
tại, đích inactive hay đích PAY/Other trong nhóm này.

**Đang ảnh hưởng công nợ: 1018 – Tiền phòng hội nghị.** Dòng 188, folio 64,
reservation 127, phí 1.000.000 VND và folio còn nợ 1.000.000 VND. Mã thuộc EVT,
không có mapping riêng hay AdjustmentCode. Thanh toán có ưu đãi sẽ gặp lỗi tương tự 3225.

Các mã phí thông thường thiếu mapping:

| Mã | Mô tả | Phí dương trên folio mở |
|---|---|---:|
| 1018 | Tiền phòng hội nghị | 1 |
| 1009 | Tiền Bungalow | 0 |
| 2958 | Phục vụ tại phòng Villas - Thuốc lá (manual) | 0 |
| 3270 | Chi phí sân khấu | 0 |
| 3316 | Âm thanh, ánh sáng | 0 |
| 4609 | Tennis_Uống | 0 |
| 5002 | Beverages Menu | 0 |
| 5003 | Wine list | 0 |
| 7821 | Phụ thu mang âm thanh ánh sáng | 0 |

Tám mã đã là mã điều chỉnh trong danh mục, nhưng cũng cho phép posting thủ công:

| Mã | Mô tả |
|---|---|
| 2437 | Beach House - điều chỉnh giảm Ăn |
| 2439 | Beach House - điều chỉnh giảm Thuốc lá |
| 2440 | Beach House - điều chỉnh giảm Khác |
| 2749 | Karaoke P - điều chỉnh giảm Ăn |
| 2750 | Karaoke P - điều chỉnh giảm Uống |
| 3303 | Điều chỉnh giảm thuê phòng H3 Sunrise Ball Room |
| 3307 | Điều chỉnh giảm gói hội họp |
| 5010 | Điều chỉnh giảm doanh thu ăn uống |

Tám mã trên hiện không có phí dương trên folio mở. Khi dùng đúng để ghi số âm, không
cần áp thêm ưu đãi lên riêng dòng âm. Nếu nhân viên posting số dương bằng các mã này,
luồng ưu đãi hiện tại vẫn đòi mapping điều chỉnh, giống tình huống mã 3225 đã gặp.

Ngoài ra có 114 mã không đánh dấu ManualPosting và thiếu mapping; 73 trong số đó được
mã khác tham chiếu làm mã điều chỉnh cuối chuỗi. Không nên kết luận cả 114 là lỗi đang
xảy ra hoặc tự tạo mapping cho tất cả. Danh sách có trong `A03_OTHER_INVALID.csv`.

## Mapping cần rà nghiệp vụ

| Mã phí | Đang trỏ tới | Nhận xét |
|---|---|---|
| 2245 – The Prime Bar & Grill, Ăn Trưa | 1002 – Tiền phòng khách lẻ VND | F&B -> ROM; mã đích là phí phòng thông thường, cần xác nhận/sửa cấu hình |
| 3445 – Poolside Bar, Ăn Trưa | 1002 – Tiền phòng khách lẻ VND | F&B -> ROM; cần xác nhận/sửa cấu hình |
| 7810 – Phụ phí dịch vụ | 7820 – Điều chỉnh giảm phí phục vụ 5% khác | EVT -> TAX; có thể có chủ đích hạch toán phụ phí, chưa kết luận sai |

Các mapping khác nhóm trên không bị điều kiện hiện tại của code từ chối, nhưng có thể
hạch toán sang nhóm doanh thu không phù hợp. Việc mặc định ưu đãi STAY không hợp thức
hóa việc dùng mã thu tiền phòng làm mã giảm cho khoản ăn uống.

## Ưu tiên xử lý

1. Khai báo mã điều chỉnh cho 1018 trước khi thanh toán folio 64 có ưu đãi.
2. Chốt mapping cho tám mã phí thông thường còn lại trước khi sử dụng lại.
3. Với tám mã điều chỉnh có thể post thủ công, chốt việc cho phép post dương và mapping
   tương ứng; không coi số âm đã giảm doanh thu là khoản phí mới cần giảm tiếp.
4. Rà 2245/3445 và xác nhận riêng 7810. Không tự đổi tất cả mã về mã doanh thu phòng.

Mã 3225 đã có mapping riêng 3225 -> 3225, được xác nhận trong lần kiểm thử thanh toán
thành công trước đó. Lần rà này không thực hiện thanh toán hoặc sửa mapping nào.
