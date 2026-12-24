using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;

namespace HuneLockerAgent;

public sealed record CardReadResult(int SdkCode, string? CardSn, string? CardId, int CardNo, string Message, HuneMemory? Memory=null, string? RoomPass=null)
{
    public bool Ok => SdkCode == 0 && !string.IsNullOrWhiteSpace(CardSn);
}

public sealed record KeyCardRequest(int CardNo, string RoomPass, IReadOnlyList<string> Rooms, DateTime InAt, DateTime OutAt,
    bool AlwaysOpen, bool OpenBolt, bool TerminateOld);

public interface IHuneDevice
{
    bool Ready { get; }
    string Message { get; }
    CardReadResult ReadCard();
    bool Verify(CardReadResult card,KeyCardRequest request);
    int KeyCard(KeyCardRequest request);
}

public static class HuneCardCodec
{
    // Đổi số serial HUNE sang mã thẻ 8 số của đầu đọc thường (giữ nguyên Convert_Hune_To_8Digits của app cũ).
    public static string? ToEightDigits(string? uid)
    {
        if (!long.TryParse(uid, out var value)) return null;
        var hex = value.ToString("X").PadLeft(8, '0');
        if (hex.Length > 8) hex = hex[^8..];
        var seri = hex.Substring(6, 2) + hex.Substring(4, 2) + hex.Substring(2, 2) + hex.Substring(0, 2);
        seri = seri.Substring(2, 6);
        var facility = Convert.ToInt32(seri[..2], 16).ToString().PadLeft(3, '0');
        var number = Convert.ToInt32(seri.Substring(2, 4), 16).ToString().PadLeft(5, '0');
        return facility + number;
    }
}

// Gọi HUNERF.DLL thật. Mỗi lần chỉ một lời gọi native (khóa ở CommandExecutor).
public sealed class HuneDllDevice : IHuneDevice
{
    private readonly HuneOptions _options;
    private static string _dllPath = "hunerf.dll";

    static HuneDllDevice()
    {
        NativeLibrary.SetDllImportResolver(typeof(HuneDllDevice).Assembly, (name, assembly, path) =>
            string.Equals(name, "hunerf.dll", StringComparison.OrdinalIgnoreCase) && NativeLibrary.TryLoad(_dllPath, out var handle)
                ? handle : IntPtr.Zero);
    }

    public HuneDllDevice(HuneOptions options)
    {
        _options = options;
        _dllPath = Path.IsPathRooted(options.DllPath) ? options.DllPath : Path.Combine(AppContext.BaseDirectory, options.DllPath);
        if (!Environment.Is64BitProcess && File.Exists(_dllPath) && NativeLibrary.TryLoad(_dllPath, out _))
        {
            Ready = !string.IsNullOrWhiteSpace(options.CardPass) && !string.IsNullOrWhiteSpace(options.SystemCode) && !string.IsNullOrWhiteSpace(options.HotelCode) && options.Com>0 && options.Com<=256;
            Message = Ready ? $"Đầu ghi HUNE sẵn sàng (COM{options.Com})" : "Thiếu CardPass/SystemCode trong cấu hình agent";
        }
        else
        {
            Ready = false;
            Message = Environment.Is64BitProcess
                ? "Agent đang chạy 64-bit, không nạp được HUNERF.DLL 32-bit"
                : $"Không nạp được {Path.GetFileName(_dllPath)} (thiếu file hoặc thiếu vcl60.bpl/rtl60.bpl/CC3260MT.DLL)";
        }
    }

    public bool Ready { get; private set; }
    public string Message { get; private set; }

    public CardReadResult ReadCard()
    {
        var sn = new StringBuilder(64);
        int snCode = HuneNative.ReadCardSN(_options.Com, sn);
        if (snCode != 0) return new CardReadResult(snCode, null, null, 0, "Đọc số thẻ: " + HuneErrorCodes.Describe(snCode));

        int cardNo = 0, cardType = 0, level = 0;
        var pass = new StringBuilder(_options.CardPass, 64);
        var code = new StringBuilder(_options.SystemCode, 64);
        var address = new StringBuilder("1234567890", 512);
        var dateTime = new StringBuilder("1234567890", 64);
        int msgCode = HuneNative.ReadMessage(_options.Com, _options.NBlock, _options.Encrypt, ref cardNo, ref cardType, ref level, pass, code, address, dateTime);
        var serial = sn.ToString().Trim();
        // Giống demo hãng và app WinForms: ReadMessage khác 0 là đọc thất bại (sai mật mã, khác hệ, không có thẻ...),
        // không phải thẻ trắng. Giữ nguyên mã gốc; không trả CardNo để không ai dùng nhầm làm căn cứ cấp/đối soát.
        if (msgCode != 0)
            return new CardReadResult(msgCode, serial, HuneCardCodec.ToEightDigits(serial), 0, "Đọc dữ liệu locker: " + HuneErrorCodes.Describe(msgCode));
        return InspectPayload(serial,cardNo);
    }

    private CardReadResult InspectPayload(string serial,int cardNo){
        try{
            var bytes=new List<byte>();
            for(int i=0;i<3;i++){var output=new StringBuilder(512);int code=HuneNative.ReadBlock(_options.Com,_options.Encrypt,_options.NBlock+i,_options.CardPass,output);if(code!=0||output.Length!=32)return new(0,serial,HuneCardCodec.ToEightDigits(serial),cardNo,"Card data read; detailed verification unavailable.");bytes.AddRange(Convert.FromHexString(output.ToString()));}
            return new(0,serial,HuneCardCodec.ToEightDigits(serial),cardNo,"Card read successfully.",HuneCardLayout.Decode(bytes.ToArray()),Convert.ToHexString(bytes.Skip(15).Take(3).ToArray()));
        }catch{return new(0,serial,HuneCardCodec.ToEightDigits(serial),cardNo,"Card data read; detailed verification unavailable.");}
    }
    public bool Verify(CardReadResult card,KeyCardRequest request)=>card.Ok&&HuneCardLayout.Matches(card.Memory,request.CardNo,request.Rooms.Single(),request.OutAt,_options.TimeMode)&&(_options.TimeMode!=2||card.Memory?.StartsAt==HuneCardLayout.WindowTime(request.InAt))&&(!request.TerminateOld||string.Equals(card.RoomPass,request.RoomPass,StringComparison.OrdinalIgnoreCase));

    public int KeyCard(KeyCardRequest request)
    {
        int qty = request.Rooms.Count;
        // Quy tắc của app cũ: 1 tủ -> LevelPass 3/PassMode 2/AddressMode 0; nhiều tủ -> 13/1/2.
        int levelPass = qty == 1 ? 3 : 13, passMode = qty == 1 ? 2 : 1, addressMode = qty == 1 ? 0 : 2;
        string address = string.Concat(request.Rooms);
        return HuneNative.KeyCard(_options.Com, request.CardNo, _options.NBlock, _options.Encrypt, _options.CardPass, _options.SystemCode,
            _options.HotelCode, request.RoomPass, address,
            request.InAt.ToString(_options.DateFormat), request.InAt.ToString(_options.TimeFormat),
            request.OutAt.ToString(_options.DateFormat), request.OutAt.ToString(_options.TimeFormat),
            levelPass, passMode, addressMode, qty, _options.TimeMode, _options.V8, _options.V16, _options.V24,
            request.AlwaysOpen ? 1 : 0, request.OpenBolt ? 1 : 0, request.TerminateOld ? 1 : 0, _options.ValidTimes);
    }
}

// Giả lập một thẻ đặt sẵn trên đầu ghi. Trạng thái thẻ lưu ở file để thử khởi động lại agent.
public sealed class SimulatedHuneDevice(string cardSn) : IHuneDevice
{
    private readonly string _file = Path.Combine(AgentLog.DataDirectory, "simulated-card.json");
    private sealed record SimCard(string Sn, int CardNo, string[] Rooms, DateTime? OutAt);

    public bool Ready => true;
    public string Message => "Chế độ giả lập: không gọi đầu ghi thật";

    public CardReadResult ReadCard()
    {
        var card = Load();
        return new CardReadResult(0, card.Sn, HuneCardCodec.ToEightDigits(card.Sn), card.CardNo, "Đọc thẻ giả lập");
    }

    public int KeyCard(KeyCardRequest request)
    {
        Thread.Sleep(800);
        Save(Load() with { CardNo = request.CardNo, Rooms = request.Rooms.ToArray(), OutAt = request.OutAt });
        return 0;
    }

    public bool Verify(CardReadResult card,KeyCardRequest request){var state=Load();return card.Ok&&state.CardNo==request.CardNo&&state.Rooms.SequenceEqual(request.Rooms)&&state.OutAt==request.OutAt;}

    private SimCard Load()
    {
        try
        {
            if (File.Exists(_file)) return JsonSerializer.Deserialize<SimCard>(File.ReadAllText(_file)) ?? new SimCard(cardSn, 0, [], null);
        }
        catch { }
        return new SimCard(cardSn, 0, [], null);
    }

    private void Save(SimCard card)
    {
        Directory.CreateDirectory(AgentLog.DataDirectory);
        File.WriteAllText(_file, JsonSerializer.Serialize(card));
    }
}

public static class AgentInfo
{
    public static string Version => Assembly.GetExecutingAssembly().GetName().Version?.ToString(3) ?? "1.0.0";
}
