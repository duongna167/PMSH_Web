namespace HuneLockerAgent;

// Mã lỗi theo tài liệu hãng "Error Code My Defined.pdf". Thông báo nhóm theo việc nhân viên cần làm;
// luôn kèm mã gốc để tra cứu. Mã không có trong bảng vẫn hiển thị nguyên số.
public static class HuneErrorCodes
{
    private const string CardWrong = "Thẻ không đúng hệ thống locker hoặc sai mật mã thẻ. Kiểm tra lại thẻ.";
    private const string NoCard = "Không thấy thẻ hợp lệ trên đầu ghi. Đặt lại thẻ ngay ngắn rồi thử lại.";
    private const string Link = "Mất kết nối với đầu ghi. Kiểm tra cáp, cổng COM và driver đầu ghi.";
    private const string Config = "Cấu hình đầu ghi không khớp hệ thống locker. Báo quản trị kiểm tra SystemCode/HotelCode.";

    private static readonly Dictionary<int, string> Messages = new()
    {
        [101] = "Địa chỉ tủ không hợp lệ.",
        [102] = "Độ dài mật mã thẻ không đúng. Báo quản trị kiểm tra cấu hình.",
        [103] = "Thẻ đã được format, chưa có dữ liệu locker hợp lệ.",
        [104] = CardWrong,
        [105] = "Ghi mật mã thẻ không thành công.",
        [106] = "Thẻ chưa được mã hóa cho hệ thống locker.",
        [107] = CardWrong,
        [108] = "Thẻ không hợp lệ hoặc có thể đã hỏng.",
        [109] = CardWrong,
        [110] = Config,
        [111] = Config,
        [112] = "Đổi mật mã thẻ không thành công.",
        [113] = NoCard,
        [121] = "Đầu ghi không hỗ trợ thao tác này.",
        [122] = "Không có dữ liệu trên thẻ.",
        [123] = "Dữ liệu ghi vượt giới hạn cho phép (thời gian, số tủ...).",
        [124] = "Số lượng tủ ghi lên thẻ không hợp lệ.",
        [125] = "Vùng dữ liệu trên thẻ chưa được format.",
        [126] = Config,
        [127] = Config,
        [128] = "Đầu ghi chưa được đăng ký với hệ thống. Báo quản trị/nhà cung cấp.",
        [129] = "Thư viện đầu ghi đã hết hạn sử dụng. Báo quản trị/nhà cung cấp.",
        [1] = Link,
        [4] = Link,
        [5] = "Dữ liệu gửi xuống đầu ghi không hợp lệ.",
        [162] = "Đọc thẻ không thành công.",
        [164] = CardWrong,
        [165] = "Ghi thẻ không thành công.",
        [166] = NoCard,
        [167] = "Không đọc được số serial của thẻ. Đặt lại thẻ rồi thử lại.",
        [168] = CardWrong,
        [212] = "Thẻ chưa được format cho hệ thống locker.",
        [220] = CardWrong,
        [222] = CardWrong,
        [223] = NoCard,
        [224] = "Ghi thẻ không thành công.",
        [225] = "Đọc thẻ không thành công.",
        [226] = NoCard,
        [230] = CardWrong,
        [236] = "Đầu ghi phản hồi quá thời gian. Thử lại.",
        [241] = "Tham số gửi xuống đầu ghi không hợp lệ.",
        [243] = "Ghi thẻ không thành công.",
        [244] = Link,
        [246] = Link,
        [248] = "Đọc thẻ không thành công.",
        [249] = Link,
        [250] = Link,
        [251] = Link,
        [252] = Link,
        [253] = Link,
        [254] = Link,
    };

    public static string Describe(int code) =>
        code == 0 ? "Thành công" : (Messages.TryGetValue(code, out var text) ? text : "Đầu ghi báo lỗi.") + $" (mã {code})";
}
