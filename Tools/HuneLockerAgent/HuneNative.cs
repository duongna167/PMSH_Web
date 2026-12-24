using System.Runtime.InteropServices;
using System.Text;

namespace HuneLockerAgent;

// Chữ ký hàm giữ nguyên như app WinForms LodgeLocker đang chạy thật (CharSet mặc định ANSI, StdCall).
// Kích thước buffer, ý nghĩa mã lỗi và định dạng giờ phải xác nhận lại khi thử với đầu ghi thật (POC).
internal static class HuneNative
{
    private const string Dll = "hunerf.dll";

    [DllImport(Dll, SetLastError = true)]
    public static extern int ReadBlock(int com,int encrypt,int block,string cardPass,StringBuilder output);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr LoadLibrary(string fileName);

    [DllImport(Dll, SetLastError = true)]
    public static extern int ReadMessage(int com, int nBlock, int encrypt, ref int cardNumber, ref int cardType, ref int passLevel,
        StringBuilder cardPass, StringBuilder systemCode, StringBuilder address, StringBuilder sDateTime);

    [DllImport(Dll, SetLastError = true)]
    public static extern int KeyCard(int com, int cardNo, int nBlock, int encrypt, string cardPass, string systemCode, string hotelCode,
        string pass, string address, string sDIn, string sTIn, string sDOut, string sTOut, int levelPass, int passMode, int addressMode,
        int addressQty, int timeMode, int v8, int v16, int v24, int alwaysOpen, int openBolt, int terminateOld, int validTimes);

    [DllImport(Dll, SetLastError = true)]
    public static extern int ReadCardSN(int com, StringBuilder cardSn);
}
