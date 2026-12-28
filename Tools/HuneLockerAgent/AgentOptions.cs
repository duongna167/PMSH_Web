namespace HuneLockerAgent;

public sealed class AgentOptions
{
    public bool AutoStart { get; set; } = true;
    public bool RestartAfterExit { get; set; } = false;
    public List<AgentServerOptions> Servers { get; set; } = [];
    public string ServerId { get; set; } = "";
    public List<string> PreviousServerUrls { get; set; } = [];
    public string ServerUrl { get; set; } = string.Empty;
    public string StationId { get; set; } = "default";
    // Nên trùng StationId của agent đầu đọc SR10 trên cùng máy để màn web nhận đúng quầy.
    public bool UseMachineNameAsStationId { get; set; } = true;
    public string AgentToken { get; set; } = "";
    public bool AllowInvalidServerCertificate { get; set; }
    // true: không gọi DLL, giả lập một thẻ để thử toàn bộ luồng khi chưa có đầu ghi.
    public bool Simulation { get; set; }
    public string SimulatedCardSn { get; set; } = "3735928559";
    public HuneOptions Hune { get; set; } = new();
}

// Tham số SDK HUNE. Giá trị thật lấy từ config.ini của máy quầy đang chạy WinForms; không đưa lên web/log.
public sealed class HuneOptions
{
    public string DllPath { get; set; } = "hunerf.dll";
    // Đường dẫn config.ini cũ (Com, nBlock, Encrypt, CardPass, SystemCode, HotelCode, COMHUNE...). Có thì ghi đè các giá trị dưới.
    public string LegacyConfigIni { get; set; } = "";
    public int Com { get; set; } = 5;
    public int NBlock { get; set; } = 4;
    public int Encrypt { get; set; } = 1;
    public string CardPass { get; set; } = "";
    public string SystemCode { get; set; } = "";
    public string HotelCode { get; set; } = "";
    public int ValidTimes { get; set; } = 255;
    public int TimeMode { get; set; }
    public int V8 { get; set; } = 255;
    public int V16 { get; set; } = 255;
    public int V24 { get; set; } = 255;
    // Định dạng ngày/giờ truyền vào KeyCard. App cũ: ngày "yy-MM-dd", giờ là text của DateTimePicker (Windows tiếng Việt: HH:mm:ss).
    public string DateFormat { get; set; } = "yy-MM-dd";
    public string TimeFormat { get; set; } = "HH:mm:ss";
}

public sealed class AgentServerOptions {
 public string ServerId {get;set;}="";
 public List<string> PreviousServerUrls {get;set;}=[];
 public string ServerUrl {get;set;}="";
 public string AgentToken {get;set;}="";
 public static string Identity(string url){var uri=new Uri(url);if(uri.Scheme!="http"&&uri.Scheme!="https"||!string.IsNullOrEmpty(uri.UserInfo)||!string.IsNullOrEmpty(uri.Query)||!string.IsNullOrEmpty(uri.Fragment))throw new ArgumentException("Use an HTTP(S) server URL without credentials, query or fragment.");return uri.GetLeftPart(UriPartial.Authority).ToLowerInvariant();}
}
