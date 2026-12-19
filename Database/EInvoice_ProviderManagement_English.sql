/* Provider Management: translate seeded display text to English.
   Run against the application's DefaultConnection database after EInvoice_Setup.sql.
   Matches the seed ID and exact original text; safe to run more than once.
   API identifiers, option values, defaults, templates and credentials are unchanged. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
-- Select the same server/database as the web application's DefaultConnection.
-- This repository currently uses oneSPMS_new; do not run this script against HData.
DECLARE @CurrentDatabase sysname = DB_NAME();
IF OBJECT_ID(N'dbo.EInvoiceProvider', N'U') IS NULL
    OR OBJECT_ID(N'dbo.EInvoiceProviderField', N'U') IS NULL
    OR OBJECT_ID(N'dbo.EInvoiceProviderFieldOption', N'U') IS NULL
    OR OBJECT_ID(N'dbo.EInvoiceProviderOperation', N'U') IS NULL
BEGIN
    RAISERROR(N'Database [%s] is missing the E-Invoice provider tables. Select the web application DefaultConnection database and run this script again.', 16, 1, @CurrentDatabase);
    RETURN;
END;

IF EXISTS (
    SELECT 1
    FROM (VALUES
        (N'dbo.EInvoiceProvider', N'ID'),
        (N'dbo.EInvoiceProvider', N'Name'),
        (N'dbo.EInvoiceProvider', N'Description'),
        (N'dbo.EInvoiceProviderField', N'ID'),
        (N'dbo.EInvoiceProviderField', N'DisplayName'),
        (N'dbo.EInvoiceProviderField', N'Description'),
        (N'dbo.EInvoiceProviderField', N'Placeholder'),
        (N'dbo.EInvoiceProviderField', N'GroupName'),
        (N'dbo.EInvoiceProviderFieldOption', N'ID'),
        (N'dbo.EInvoiceProviderFieldOption', N'OptionText'),
        (N'dbo.EInvoiceProviderOperation', N'ID'),
        (N'dbo.EInvoiceProviderOperation', N'OperationName'),
        (N'dbo.EInvoiceProviderOperation', N'Description')
    ) AS required(TableName, ColumnName)
    WHERE COL_LENGTH(required.TableName, required.ColumnName) IS NULL
)
BEGIN
    RAISERROR(N'Database [%s] has an incompatible E-Invoice provider schema. Verify that this is the web application database with the required E-Invoice tables and columns.', 16, 1, @CurrentDatabase);
    RETURN;
END;

-- An earlier failed script may have left a transaction open in this query tab.
-- Finish or roll back that transaction before rerunning; never commit it implicitly.
IF @@TRANCOUNT <> 0
BEGIN
    RAISERROR(N'This query session already has an open transaction. Finish or roll back the previous transaction, then run this script again.', 16, 1);
    RETURN;
END;

BEGIN TRY
BEGIN TRANSACTION;
CREATE TABLE #ProviderEnglish (
    TableName sysname NOT NULL,
    ColumnName sysname NOT NULL,
    ID int NOT NULL,
    OriginalText nvarchar(1000) NOT NULL,
    EnglishText nvarchar(1000) NOT NULL,
    PRIMARY KEY (TableName, ColumnName, ID)
);
INSERT #ProviderEnglish (TableName, ColumnName, ID, OriginalText, EnglishText) VALUES
(N'EInvoiceProvider', N'Description', 1, N'Nhà cung cấp hóa đơn điện tử Viettel SInvoice V2.50', N'Viettel SInvoice V2.50 e-invoice provider'),
(N'EInvoiceProvider', N'Description', 2, N'Nhà cung cấp hóa đơn điện tử Fast e-Invoice', N'Fast e-Invoice provider'),
(N'EInvoiceProvider', N'Description', 4, N'Nhà cung cấp hóa đơn điện tử VNPT theo TT78', N'VNPT e-invoice provider under Circular 78'),
(N'EInvoiceProviderField', N'Description', 1, N'Địa chỉ gốc API Viettel SInvoice do Viettel cung cấp', N'Viettel SInvoice API base URL provided by Viettel'),
(N'EInvoiceProviderField', N'Description', 2, N'Hình thức xác thực khi gọi Viettel SInvoice', N'Authentication method for Viettel SInvoice API requests'),
(N'EInvoiceProviderField', N'Description', 3, N'Tài khoản kết nối API Viettel', N'Viettel API username'),
(N'EInvoiceProviderField', N'Placeholder', 3, N'Nhập tài khoản API', N'Enter API username'),
(N'EInvoiceProviderField', N'GroupName', 3, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'Description', 4, N'Mật khẩu kết nối API Viettel', N'Viettel API password'),
(N'EInvoiceProviderField', N'Placeholder', 4, N'Nhập mật khẩu API', N'Enter API password'),
(N'EInvoiceProviderField', N'GroupName', 4, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'Description', 5, N'Mã số thuế doanh nghiệp hoặc chi nhánh phát hành hóa đơn', N'Tax code of the company or branch issuing invoices'),
(N'EInvoiceProviderField', N'Placeholder', 5, N'Ví dụ: 0312770607 hoặc 0312770607-001', N'Example: 0312770607 or 0312770607-001'),
(N'EInvoiceProviderField', N'Description', 6, N'Ký hiệu mẫu hóa đơn đã đăng ký trên Viettel', N'Invoice template code registered with Viettel'),
(N'EInvoiceProviderField', N'Placeholder', 6, N'Ví dụ: 1/001', N'Example: 1/001'),
(N'EInvoiceProviderField', N'Description', 7, N'Ký hiệu hóa đơn đã đăng ký trên Viettel', N'Invoice series registered with Viettel'),
(N'EInvoiceProviderField', N'Placeholder', 7, N'Ví dụ: C26MLD', N'Example: C26MLD'),
(N'EInvoiceProviderField', N'Description', 8, N'Loại chữ ký số sử dụng khi phát hành hóa đơn', N'Digital signature type used to issue invoices'),
(N'EInvoiceProviderField', N'Description', 9, N'Cho phép Viettel kiểm tra và tính toán dữ liệu hóa đơn', N'Allow Viettel to validate and calculate invoice data'),
(N'EInvoiceProviderField', N'GroupName', 10, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 11, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 12, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1012, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1013, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1014, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1015, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1016, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1017, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1019, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1020, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'GroupName', 1021, N'Thông tin kết nối', N'Connection Settings'),
(N'EInvoiceProviderField', N'Description', 2016, N'Thời gian chờ khi gọi API Viettel', N'Timeout for Viettel API requests'),
(N'EInvoiceProviderField', N'Description', 2017, N'Tài khoản đăng nhập Viettel SInvoice', N'Viettel SInvoice login username'),
(N'EInvoiceProviderField', N'Placeholder', 2017, N'Tài khoản Viettel SInvoice', N'Viettel SInvoice username'),
(N'EInvoiceProviderField', N'Description', 2018, N'Mật khẩu đăng nhập Viettel SInvoice', N'Viettel SInvoice login password'),
(N'EInvoiceProviderField', N'Placeholder', 2018, N'Mật khẩu Viettel SInvoice', N'Viettel SInvoice password'),
(N'EInvoiceProviderField', N'Description', 2019, N'Endpoint dùng để lấy access_token', N'Endpoint used to retrieve access_token'),
(N'EInvoiceProviderField', N'Description', 2020, N'Mã ứng dụng tích hợp do Viettel cấp', N'Integration application code provided by Viettel'),
(N'EInvoiceProviderField', N'Placeholder', 2020, N'Mã ứng dụng tích hợp', N'Integration application code'),
(N'EInvoiceProviderField', N'Description', 2021, N'Tài khoản người dùng trên hệ thống Viettel', N'Username on the Viettel system'),
(N'EInvoiceProviderField', N'Placeholder', 2021, N'Tài khoản Viettel', N'Viettel username'),
(N'EInvoiceProviderField', N'Description', 2022, N'API Key do Viettel cấp cho APP-KID và X-KID', N'API key provided by Viettel for APP-KID and X-KID'),
(N'EInvoiceProviderField', N'Description', 2023, N'Loại hóa đơn theo quy định Viettel SInvoice', N'Invoice type defined by Viettel SInvoice'),
(N'EInvoiceProviderField', N'Description', 2024, N'Địa chỉ gốc Web Service VNPT do VNPT cung cấp', N'VNPT web service base URL provided by VNPT'),
(N'EInvoiceProviderField', N'Placeholder', 2024, N'Nhập API Base URL VNPT', N'Enter VNPT API base URL'),
(N'EInvoiceProviderField', N'Description', 2025, N'Thời gian chờ khi gọi Web Service VNPT', N'Timeout for VNPT web service requests'),
(N'EInvoiceProviderField', N'Description', 2026, N'Tài khoản Web Service VNPT', N'VNPT web service username'),
(N'EInvoiceProviderField', N'Placeholder', 2026, N'Nhập tài khoản VNPT', N'Enter VNPT username'),
(N'EInvoiceProviderField', N'Description', 2027, N'Mật khẩu Web Service VNPT', N'VNPT web service password'),
(N'EInvoiceProviderField', N'Placeholder', 2027, N'Nhập mật khẩu VNPT', N'Enter VNPT password'),
(N'EInvoiceProviderField', N'Description', 2028, N'Mẫu số hóa đơn sử dụng khi gọi nghiệp vụ VNPT yêu cầu pattern', N'Invoice template code for VNPT operations that require a pattern'),
(N'EInvoiceProviderField', N'Placeholder', 2028, N'Nhập mẫu số hóa đơn', N'Enter invoice template code'),
(N'EInvoiceProviderField', N'DisplayName', 2029, N'Serial (Ký hi?u)', N'Serial (Invoice Series)'),
(N'EInvoiceProviderField', N'Description', 2029, N'Ký hiệu hóa đơn sử dụng khi gọi nghiệp vụ VNPT yêu cầu serial', N'Invoice series for VNPT operations that require a serial'),
(N'EInvoiceProviderField', N'Placeholder', 2029, N'Nhập ký hiệu hóa đơn', N'Enter invoice series'),
(N'EInvoiceProviderField', N'Description', 2030, N'Account dùng trong các Web Service VNPT', N'Account used by VNPT web services'),
(N'EInvoiceProviderField', N'Placeholder', 2030, N'Nhập Account VNPT', N'Enter VNPT account'),
(N'EInvoiceProviderField', N'Description', 2031, N'ACpass dùng trong các Web Service VNPT', N'ACpass used by VNPT web services'),
(N'EInvoiceProviderField', N'Placeholder', 2031, N'Nhập AC Password VNPT', N'Enter VNPT account password'),
(N'EInvoiceProviderFieldOption', N'OptionText', 7, N'Viettel kiểm tra và tính toán', N'Let Viettel validate and calculate'),
(N'EInvoiceProviderFieldOption', N'OptionText', 8, N'Giữ nguyên dữ liệu gửi lên', N'Keep submitted data unchanged'),
(N'EInvoiceProviderFieldOption', N'OptionText', 9, N'HSM - Kí só tự động', N'HSM - Automatic signing'),
(N'EInvoiceProviderFieldOption', N'OptionText', 10, N'USB Token - Kí số thủ công trên Portal', N'USB Token - Manual signing on the portal'),
(N'EInvoiceProviderFieldOption', N'OptionText', 2008, N'Hóa đơn giá trị gia tăng', N'Value-added tax invoice'),
(N'EInvoiceProviderFieldOption', N'OptionText', 2009, N'Hóa đơn bán hàng', N'Sales invoice'),
(N'EInvoiceProviderFieldOption', N'OptionText', 2010, N'Hóa đơn bán tài sản công', N'Public asset sales invoice'),
(N'EInvoiceProviderFieldOption', N'OptionText', 2011, N'Hóa đơn bán hàng dự trữ quốc gia', N'National reserve sales invoice'),
(N'EInvoiceProviderFieldOption', N'OptionText', 2012, N'Hóa đơn điện tử khác', N'Other electronic invoice'),
(N'EInvoiceProviderFieldOption', N'OptionText', 2013, N'Phiếu xuất kho kiêm vận chuyển nội bộ', N'Internal goods dispatch and transport note'),
(N'EInvoiceProviderOperation', N'OperationName', 1, N'Lập và phát hành hóa đơn Viettel', N'Create and Issue Viettel Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1, N'Lập và phát hành hóa đơn Viettel trong một request', N'Create and issue a Viettel invoice in a single request'),
(N'EInvoiceProviderOperation', N'OperationName', 2, N'Test hủy hóa đơn đã sửa', N'Test Cancellation of Modified Invoice'),
(N'EInvoiceProviderOperation', N'Description', 2, N'Dữ liệu đã được cập nhật', N'Data has been updated'),
(N'EInvoiceProviderOperation', N'OperationName', 1002, N'Cấp số và mã CQT', N'Assign Invoice Number and Tax Authority Code'),
(N'EInvoiceProviderOperation', N'Description', 1002, N'Cấp trước số hóa đơn, mẫu số, ký hiệu, mã cơ quan thuế và mã tra cứu cho hóa đơn máy tính tiền trước khi phát hành. FAST method 7100, action 0.', N'Assign the invoice number, template code, series, tax authority code and lookup code to a cash register invoice before issuance. FAST method 7100, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1003, N'Kiểm tra trạng thái cấp số', N'Check Number Assignment Status'),
(N'EInvoiceProviderOperation', N'Description', 1003, N'Kiểm tra hóa đơn đã được FAST cấp số, mẫu số, ký hiệu, mã CQT và mã tra cứu hay chưa. FAST method 7360, action 0.', N'Check whether FAST has assigned the invoice number, template code, series, tax authority code and lookup code. FAST method 7360, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1004, N'Xem trước hóa đơn', N'Preview Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1004, N'Xem trước bản thể PDF của hóa đơn gốc trước khi phát hành. FAST action 600, method 7310.', N'Preview the original invoice PDF before issuance. FAST action 600, method 7310.'),
(N'EInvoiceProviderOperation', N'OperationName', 1005, N'Phát hành hóa đơn', N'Issue Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1005, N'Phát hành hóa đơn gốc đã được FAST cấp trước số hóa đơn và mã cơ quan thuế. FAST action 0, method 7310.', N'Issue the original invoice after FAST assigns its invoice number and tax authority code. FAST action 0, method 7310.'),
(N'EInvoiceProviderOperation', N'OperationName', 1006, N'Kiểm tra trạng thái phát hành', N'Check Issuance Status'),
(N'EInvoiceProviderOperation', N'Description', 1006, N'Kiểm tra trạng thái phát hành hóa đơn trên hệ thống FAST e-Invoice. FAST method 7370, action 0.', N'Check invoice issuance status in FAST e-Invoice. FAST method 7370, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1007, N'Tải PDF hóa đơn', N'Download Invoice PDF'),
(N'EInvoiceProviderOperation', N'Description', 1007, N'Tải bản thể hiện PDF của hóa đơn đã phát hành và được cơ quan thuế chấp nhận. FAST method 7380, action 0.', N'Download the PDF of an issued invoice accepted by the tax authority. FAST method 7380, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1008, N'Phát hành hóa đơn điều chỉnh', N'Issue Adjustment Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1008, N'Phát hành hóa đơn điều chỉnh cho hóa đơn gốc. Hóa đơn điều chỉnh phải được cấp số trước. FAST method 7320, action 0.', N'Issue an adjustment invoice for the original invoice. Assign an invoice number first. FAST method 7320, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1009, N'Xem trước hóa đơn điều chỉnh', N'Preview Adjustment Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1009, N'Xem trước PDF hóa đơn điều chỉnh trước khi phát hành. FAST action 600, method 7320.', N'Preview the adjustment invoice PDF before issuance. FAST action 600, method 7320.'),
(N'EInvoiceProviderOperation', N'OperationName', 1010, N'Phát hành hóa đơn thay thế', N'Issue Replacement Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1010, N'Phát hành hóa đơn thay thế cho hóa đơn gốc. Hóa đơn thay thế phải được cấp số trước. FAST method 7350, action 0.', N'Issue a replacement for the original invoice. Assign an invoice number first. FAST method 7350, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1011, N'Xem trước hóa đơn thay thế', N'Preview Replacement Invoice'),
(N'EInvoiceProviderOperation', N'Description', 1011, N'Xem trước PDF hóa đơn thay thế trước khi phát hành. FAST action 600, method 7350.', N'Preview the replacement invoice PDF before issuance. FAST action 600, method 7350.'),
(N'EInvoiceProviderOperation', N'OperationName', 1012, N'Hủy nội bộ hóa đơn', N'Cancel Invoice Internally'),
(N'EInvoiceProviderOperation', N'Description', 1012, N'Hủy nội bộ dữ liệu hóa đơn trên FAST trong trường hợp hóa đơn gửi cơ quan thuế bị từ chối hoặc sai dữ liệu. FAST method 7330, action 0.', N'Cancel invoice data internally in FAST when the tax authority rejects the invoice or its data is incorrect. FAST method 7330, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1013, N'Đẩy dữ liệu hóa đơn thô', N'Upload Raw Invoice Data'),
(N'EInvoiceProviderOperation', N'Description', 1013, N'Đẩy dữ liệu hóa đơn thô lên portal FAST ở trạng thái chờ xác thực. FAST method 7311, action 0.', N'Upload raw invoice data to the FAST portal pending verification. FAST method 7311, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1014, N'Xem PDF hóa đơn nháp', N'View Draft Invoice PDF'),
(N'EInvoiceProviderOperation', N'Description', 1014, N'Xem PDF hóa đơn nháp được đẩy lên bằng API dữ liệu thô. FAST method 7381, action 0.', N'View the PDF of a draft invoice uploaded through the raw data API. FAST method 7381, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1015, N'Truy vấn trạng thái hóa đơn nháp', N'Query Draft Invoice Status'),
(N'EInvoiceProviderOperation', N'Description', 1015, N'Truy vấn thông tin phát hành của hóa đơn nháp được đẩy lên bằng API dữ liệu thô. FAST method 7371, action 0.', N'Query issuance details for a draft invoice uploaded through the raw data API. FAST method 7371, action 0.'),
(N'EInvoiceProviderOperation', N'OperationName', 1016, N'Đăng nhập lấy Access Token', N'Log In and Retrieve Access Token'),
(N'EInvoiceProviderOperation', N'Description', 1016, N'Đăng nhập Viettel SInvoice và lấy access_token', N'Log in to Viettel SInvoice and retrieve access_token'),
(N'EInvoiceProviderOperation', N'OperationName', 1017, N'Tra cứu hóa đơn theo transactionUuid', N'Look Up Invoice by transactionUuid'),
(N'EInvoiceProviderOperation', N'Description', 1017, N'Tra cứu và đối soát hóa đơn bằng transactionUuid', N'Look up and reconcile invoices using transactionUuid'),
(N'EInvoiceProviderOperation', N'OperationName', 1018, N'Lấy file hóa đơn', N'Retrieve Invoice File'),
(N'EInvoiceProviderOperation', N'Description', 1018, N'Lấy file PDF hoặc ZIP của hóa đơn đã phát hành', N'Retrieve the PDF or ZIP file of an issued invoice'),
(N'EInvoiceProviderOperation', N'OperationName', 1019, N'Gửi email hóa đơn cho khách hàng', N'Email Invoice to Customer'),
(N'EInvoiceProviderOperation', N'Description', 1019, N'Gửi hóa đơn đến email khách hàng', N'Send the invoice to the customer''s email address'),
(N'EInvoiceProviderOperation', N'OperationName', 1020, N'Hủy hóa đơn - API cũ', N'Cancel Invoice - Legacy API'),
(N'EInvoiceProviderOperation', N'Description', 1020, N'API hủy hóa đơn cũ, không dùng cho luồng nghiệp vụ mới', N'Legacy invoice cancellation API, unused in new workflows'),
(N'EInvoiceProviderOperation', N'OperationName', 1021, N'Lập và phát hành hóa đơn Viettel - POS', N'Create and Issue Viettel Invoice - POS'),
(N'EInvoiceProviderOperation', N'OperationName', 1022, N'Tạo mới hóa đơn - ImportInv', N'Create Invoice - ImportInv'),
(N'EInvoiceProviderOperation', N'Description', 1022, N'VNPT PublishService - Tạo mới hóa đơn từ XML', N'VNPT PublishService - Create an invoice from XML'),
(N'EInvoiceProviderOperation', N'OperationName', 1023, N'Tạo mới hóa đơn theo mẫu số, ký hiệu - ImportInvByPattern', N'Create Invoice by Template and Series - ImportInvByPattern'),
(N'EInvoiceProviderOperation', N'Description', 1023, N'VNPT PublishService - Tạo hóa đơn theo pattern/serial', N'VNPT PublishService - Create an invoice by pattern/serial'),
(N'EInvoiceProviderOperation', N'OperationName', 1024, N'Tạo và phát hành hóa đơn - ImportAndPublishInv', N'Create and Issue Invoice - ImportAndPublishInv'),
(N'EInvoiceProviderOperation', N'Description', 1024, N'VNPT PublishService - Tạo mới và phát hành hóa đơn', N'VNPT PublishService - Create and issue an invoice'),
(N'EInvoiceProviderOperation', N'OperationName', 1025, N'Phát hành hóa đơn theo số truyền vào - ImportAndPublishAssignedNo', N'Issue Invoice with Assigned Number - ImportAndPublishAssignedNo'),
(N'EInvoiceProviderOperation', N'Description', 1025, N'VNPT PublishService - Phát hành hóa đơn với số hóa đơn truyền vào', N'VNPT PublishService - Issue an invoice with the supplied invoice number'),
(N'EInvoiceProviderOperation', N'OperationName', 1026, N'Phát hành hóa đơn theo Fkey - PublishInvFkey', N'Issue Invoice by Fkey - PublishInvFkey'),
(N'EInvoiceProviderOperation', N'Description', 1026, N'VNPT PublishService - Phát hành hóa đơn theo danh sách fkey', N'VNPT PublishService - Issue invoices using a list of fkeys'),
(N'EInvoiceProviderOperation', N'OperationName', 1027, N'Lấy dữ liệu hóa đơn theo Fkey - GetInvDataByFkey', N'Retrieve Invoice Data by Fkey - GetInvDataByFkey'),
(N'EInvoiceProviderOperation', N'Description', 1027, N'VNPT PublishService - Lấy XMLData/trạng thái hóa đơn theo fkey', N'VNPT PublishService - Retrieve XMLData/invoice status by fkey'),
(N'EInvoiceProviderOperation', N'OperationName', 1028, N'Điều chỉnh hóa đơn theo số - AdjustActionAssignedNo', N'Adjust Invoice by Number - AdjustActionAssignedNo'),
(N'EInvoiceProviderOperation', N'Description', 1028, N'VNPT BusinessService - Điều chỉnh hóa đơn cho phép truyền số hóa đơn', N'VNPT BusinessService - Adjust an invoice using the supplied invoice number'),
(N'EInvoiceProviderOperation', N'OperationName', 1029, N'Điều chỉnh không phát sinh hóa đơn mới - AdjustInvoiceNoPublish', N'Adjust without Creating a New Invoice - AdjustInvoiceNoPublish'),
(N'EInvoiceProviderOperation', N'Description', 1029, N'VNPT BusinessService - Điều chỉnh không phát sinh hóa đơn mới', N'VNPT BusinessService - Adjust without creating a new invoice'),
(N'EInvoiceProviderOperation', N'OperationName', 1030, N'Điều chỉnh hóa đơn - AdjustInvoiceAction', N'Adjust Invoice - AdjustInvoiceAction'),
(N'EInvoiceProviderOperation', N'Description', 1030, N'VNPT BusinessService - Điều chỉnh theo fkey, pattern, serial', N'VNPT BusinessService - Adjust an invoice by fkey, pattern and serial'),
(N'EInvoiceProviderOperation', N'OperationName', 1031, N'Điều chỉnh hóa đơn cũ - AdjustWithoutInv', N'Adjust Legacy Invoice - AdjustWithoutInv'),
(N'EInvoiceProviderOperation', N'Description', 1031, N'VNPT BusinessService - Điều chỉnh hóa đơn gốc không tồn tại trên hệ thống', N'VNPT BusinessService - Adjust an original invoice that does not exist in the system'),
(N'EInvoiceProviderOperation', N'OperationName', 1032, N'Thay thế hóa đơn theo số - ReplaceActionAssignedNo', N'Replace Invoice by Number - ReplaceActionAssignedNo'),
(N'EInvoiceProviderOperation', N'Description', 1032, N'VNPT BusinessService - Thay thế hóa đơn cho phép truyền số hóa đơn', N'VNPT BusinessService - Replace an invoice using the supplied invoice number'),
(N'EInvoiceProviderOperation', N'OperationName', 1033, N'Thay thế không phát sinh hóa đơn mới - ReplaceInvoiceNoPublish', N'Replace without Creating a New Invoice - ReplaceInvoiceNoPublish'),
(N'EInvoiceProviderOperation', N'Description', 1033, N'VNPT BusinessService - Thay thế không phát sinh hóa đơn mới', N'VNPT BusinessService - Replace without creating a new invoice'),
(N'EInvoiceProviderOperation', N'OperationName', 1034, N'Thay thế giữ số khác mẫu số - ReplaceAssignedNoNewPattern', N'Replace with Same Number and New Template - ReplaceAssignedNoNewPattern'),
(N'EInvoiceProviderOperation', N'Description', 1034, N'VNPT BusinessService - Thay thế giữ số khác mẫu số', N'VNPT BusinessService - Replace an invoice while keeping its number and changing its template'),
(N'EInvoiceProviderOperation', N'OperationName', 1035, N'Thay thế hóa đơn - ReplaceInvoiceAction', N'Replace Invoice - ReplaceInvoiceAction'),
(N'EInvoiceProviderOperation', N'Description', 1035, N'VNPT BusinessService - Thay thế theo fkey, pattern, serial', N'VNPT BusinessService - Replace an invoice by fkey, pattern and serial'),
(N'EInvoiceProviderOperation', N'OperationName', 1036, N'Thay thế hóa đơn cũ - ReplaceWithoutInv', N'Replace Legacy Invoice - ReplaceWithoutInv'),
(N'EInvoiceProviderOperation', N'Description', 1036, N'VNPT BusinessService - Thay thế hóa đơn gốc không tồn tại trên hệ thống', N'VNPT BusinessService - Replace an original invoice that does not exist in the system'),
(N'EInvoiceProviderOperation', N'OperationName', 1037, N'Xem hóa đơn theo Token - getInvView', N'View Invoice by Token - getInvView'),
(N'EInvoiceProviderOperation', N'Description', 1037, N'VNPT PortalService - Trả về HTML hóa đơn theo token', N'VNPT PortalService - Return invoice HTML by token'),
(N'EInvoiceProviderOperation', N'OperationName', 1038, N'Xem hóa đơn không kiểm tra thanh toán - getInvViewNoPay', N'View Invoice without Payment Check - getInvViewNoPay'),
(N'EInvoiceProviderOperation', N'Description', 1038, N'VNPT PortalService - Xem hóa đơn theo token không kiểm tra trạng thái thanh toán', N'VNPT PortalService - View an invoice by token without checking payment status'),
(N'EInvoiceProviderOperation', N'OperationName', 1039, N'Xem hóa đơn theo Fkey - getInvViewFkey', N'View Invoice by Fkey - getInvViewFkey'),
(N'EInvoiceProviderOperation', N'Description', 1039, N'VNPT PortalService - Trả về HTML hóa đơn theo fkey', N'VNPT PortalService - Return invoice HTML by fkey'),
(N'EInvoiceProviderOperation', N'OperationName', 1040, N'Xem hóa đơn mới theo Fkey - getNewInvViewFkey', N'View New Invoice by Fkey - getNewInvViewFkey'),
(N'EInvoiceProviderOperation', N'Description', 1040, N'VNPT PortalService - Xem hóa đơn mới tạo theo fkey', N'VNPT PortalService - View a newly created invoice by fkey'),
(N'EInvoiceProviderOperation', N'OperationName', 1041, N'Xem hóa đơn theo Fkey không kiểm tra thanh toán - getInvViewFkeyNoPay', N'View Invoice by Fkey without Payment Check - getInvViewFkeyNoPay'),
(N'EInvoiceProviderOperation', N'Description', 1041, N'VNPT PortalService - Xem hóa đơn theo fkey không kiểm tra trạng thái thanh toán', N'VNPT PortalService - View an invoice by fkey without checking payment status');

-- Compile updates only after schema validation, in a scope caught by TRY/CATCH.
EXEC sys.sp_executesql N'UPDATE target
SET [Name] = translation.EnglishText
FROM dbo.[EInvoiceProvider] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProvider'' AND translation.ColumnName = N''Name''
    AND target.[Name] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[Name]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [Description] = translation.EnglishText
FROM dbo.[EInvoiceProvider] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProvider'' AND translation.ColumnName = N''Description''
    AND target.[Description] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[Description]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [DisplayName] = translation.EnglishText
FROM dbo.[EInvoiceProviderField] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderField'' AND translation.ColumnName = N''DisplayName''
    AND target.[DisplayName] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[DisplayName]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [Description] = translation.EnglishText
FROM dbo.[EInvoiceProviderField] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderField'' AND translation.ColumnName = N''Description''
    AND target.[Description] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[Description]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [Placeholder] = translation.EnglishText
FROM dbo.[EInvoiceProviderField] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderField'' AND translation.ColumnName = N''Placeholder''
    AND target.[Placeholder] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[Placeholder]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [GroupName] = translation.EnglishText
FROM dbo.[EInvoiceProviderField] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderField'' AND translation.ColumnName = N''GroupName''
    AND target.[GroupName] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[GroupName]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [OptionText] = translation.EnglishText
FROM dbo.[EInvoiceProviderFieldOption] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderFieldOption'' AND translation.ColumnName = N''OptionText''
    AND target.[OptionText] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[OptionText]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [OperationName] = translation.EnglishText
FROM dbo.[EInvoiceProviderOperation] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderOperation'' AND translation.ColumnName = N''OperationName''
    AND target.[OperationName] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[OperationName]) = DATALENGTH(translation.OriginalText);

UPDATE target
SET [Description] = translation.EnglishText
FROM dbo.[EInvoiceProviderOperation] AS target
JOIN #ProviderEnglish AS translation ON translation.ID = target.ID
    AND translation.TableName = N''EInvoiceProviderOperation'' AND translation.ColumnName = N''Description''
    AND target.[Description] COLLATE Latin1_General_100_BIN2 = translation.OriginalText COLLATE Latin1_General_100_BIN2
    AND DATALENGTH(target.[Description]) = DATALENGTH(translation.OriginalText);';

DROP TABLE #ProviderEnglish;
COMMIT TRANSACTION;
PRINT N'Provider Management display text has been updated to English.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
