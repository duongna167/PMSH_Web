using Microsoft.Data.SqlClient;
using System.Collections.Concurrent;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.Win32;

if (args.Contains("--self-test")) { SelfChecks.Run(); return; }

var builder = WebApplication.CreateBuilder(new WebApplicationOptions { Args = args, ContentRootPath = AppContext.BaseDirectory });
builder.WebHost.UseUrls("http://127.0.0.1:17779");
builder.Logging.ClearProviders();
var app = builder.Build();
var session = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
var configPath = Path.Combine(AppContext.BaseDirectory, "hune.local.json");
var options = File.Exists(configPath)
    ? JsonSerializer.Deserialize<Options>(File.ReadAllText(configPath), new JsonSerializerOptions { PropertyNameCaseInsensitive = true }) ?? new()
    : new Options();
var device = new Device(options);
if(args.Contains("--check-hdata")){Console.WriteLine(JsonSerializer.Serialize(device.CheckHDataReadOnly("102")));return;}
if (args.Contains("--verify-log")) {
 var idx=Array.IndexOf(args,"--verify-log");
 if(idx+1>=args.Length)throw new ArgumentException("Pass the operation log path.");
 using var last=JsonDocument.Parse(File.ReadLines(args[idx+1]).Last(line=> {
  try{using var j=JsonDocument.Parse(line);return j.RootElement.TryGetProperty("simulation",out var sim)&&!sim.GetBoolean()&&j.RootElement.TryGetProperty("sdkCode",out var code)&&code.GetInt32()==0;}catch{return false;}
 }));
 var e=last.RootElement;
 var requestedCard=e.GetProperty("requestedCard").GetInt32();
 var requestedAddress=e.GetProperty("requestedAddress").GetString()!;
 var requestedOut=e.GetProperty("OutAt").GetDateTime();
 var read=device.InspectReadOnly(new CardRequest(options.Com,false,null,requestedCard,null,null,DateTime.Now,requestedOut,"102"));
 bool match=read.SnCode==0&&read.DataCode==0&&!string.IsNullOrWhiteSpace(read.Serial)&&HuneCardLayout.Matches(read.Memory,requestedCard,requestedAddress,requestedOut,options.TimeMode);
 Console.WriteLine(JsonSerializer.Serialize(new { matchesLastWrite=match,snCode=read.SnCode,dataCode=read.DataCode,serialPresent=!string.IsNullOrWhiteSpace(read.Serial),cardNo=read.CardNo,memory=read.Memory }));
 Environment.ExitCode=match?0:1;
 return;
}

var frameOrigins = string.Join(" ", options.AllowedPmsOrigins.Where(x => Uri.TryCreate(x, UriKind.Absolute, out var u) && (u.Scheme == "http" || u.Scheme == "https") && u.GetLeftPart(UriPartial.Authority) == x));
app.Use(async (ctx, next) =>
{
    if (ctx.Request.Host.Value != "127.0.0.1:17779") { ctx.Response.StatusCode = 403; return; }
    ctx.Response.Headers.CacheControl = "no-store";
    ctx.Response.Headers["X-Content-Type-Options"] = "nosniff";
    ctx.Response.Headers["Content-Security-Policy"] = "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; frame-ancestors 'self' " + frameOrigins;
    if (ctx.Request.Path.StartsWithSegments("/api") &&
        (ctx.Request.Headers["X-Hune-Session"] != session ||
         (ctx.Request.Headers.Origin.Count > 0 && ctx.Request.Headers.Origin != "http://127.0.0.1:17779")))
    { ctx.Response.StatusCode = 403; return; }
    await next();
});
app.MapGet("/", () => Results.Content(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "index.html")).Replace("__SESSION__", session), "text/html; charset=utf-8"));
app.MapGet("/api/status", () => {
    var ports = new List<string>();
    try { using var key = Registry.LocalMachine.OpenSubKey(@"HARDWARE\DEVICEMAP\SERIALCOMM");
        if (key != null) foreach (var name in key.GetValueNames()) if (key.GetValue(name) is string port) ports.Add(port);
    } catch { }
    return Results.Json(new { ports = ports.Distinct().Order().ToArray(), configuredCom = options.Com,
        x86 = !Environment.Is64BitProcess, dllPresent = File.Exists(Path.Combine(AppContext.BaseDirectory,"HUNERF.dll")),
        configured = !string.IsNullOrWhiteSpace(options.CardPass) && !string.IsNullOrWhiteSpace(options.SystemCode) && !string.IsNullOrWhiteSpace(options.HotelCode) });
});
app.MapGet("/api/room", (string room) => Results.Json(device.ResolveRoom(room)));
app.MapPost("/api/read", async (CardRequest r) => await Execute(() => device.Read(r)));
app.MapPost("/api/write", async (CardRequest r) => await Execute(() => device.Write(r)));
async Task<IResult> Execute(Func<object> action) {
    if (!device.TryStart()) return Results.Json(new { ok = false, message = "The encoder is busy. Wait for the current operation to finish." }, statusCode:409);
    try { return Results.Json(await device.Invoke(action)); }
    catch (Exception e) { return Results.Json(new { ok=false, message=e is DllNotFoundException or BadImageFormatException
        ? "Cannot load the 32-bit HUNERF.dll or its dependencies." : e.Message }); }
    finally { device.Finish(); }
}
Console.WriteLine("HUNE Card Demo: http://127.0.0.1:17779");
Console.WriteLine("No automatic writes. Open the demo and read the card first.");
await app.RunAsync();

sealed class Options {
 public string[] AllowedPmsOrigins {get;set;} = ["http://192.168.0.139:8024", "http://192.168.0.139:8022", "http://localhost:5012", "http://127.0.0.1:5012"];
 public Dictionary<string,string> RoomAddresses {get;set;} = new(StringComparer.OrdinalIgnoreCase);
 public string[] DemoRooms {get;set;} = [];
 public Dictionary<string,string> RoomPasswords {get;set;} = new(StringComparer.OrdinalIgnoreCase);
 public bool RequireConfiguredRoom {get;set;}
 public string HDataConnectionString {get;set;}="";
 public bool PreserveAgentSystemConfiguration {get;set;}
 public int Com {get;set;}=5; public int NBlock {get;set;}=4; public int Encrypt {get;set;}=1;
 public string CardPass {get;set;}=""; public string SystemCode {get;set;}=""; public string HotelCode {get;set;}="";
 public int ValidTimes {get;set;}=255; public int TimeMode {get;set;}
 public int V8 {get;set;}=255; public int V16 {get;set;}=255; public int V24 {get;set;}=255;
 public string DateFormat {get;set;}="yy-MM-dd"; public string TimeFormat {get;set;}="HH:mm:ss";
}
sealed record CardRequest(int Com, bool Simulation, string? ExpectedSn, int CardNo, string? Address, string? RoomPass, DateTime InAt, DateTime OutAt, string? BookingRoom = null);
sealed record CardData(int SnCode, int DataCode, string Serial, int CardNo, string Address, string TimeData, HuneMemory? Memory = null, int? BlockReadCode = null);
sealed class Device {
 readonly Options o; readonly BlockingCollection<Action> queue=new(); int busy;
 CardData simulated = new(0,0,"DEMO-09MF",1,"0101","");
 public Device(Options options) {
  o=options;
  var thread=new Thread(() => { foreach (var work in queue.GetConsumingEnumerable()) work(); }) { IsBackground=true };
  thread.SetApartmentState(ApartmentState.STA); thread.Start();
 }
 public bool TryStart()=>Interlocked.CompareExchange(ref busy,1,0)==0;
 public void Finish()=>Interlocked.Exchange(ref busy,0);
 public Task<object> Invoke(Func<object> action) {
  var tcs=new TaskCompletionSource<object>(TaskCreationOptions.RunContinuationsAsynchronously);
  queue.Add(()=>{try{tcs.SetResult(action());}catch(Exception e){tcs.SetException(e);}});
  return tcs.Task;
 }
 void Validate(CardRequest r) {
  if (!r.Simulation && (r.Com < 1 || r.Com > 256)) throw new InvalidOperationException("Please select a valid COM port.");
  if (!r.Simulation && Environment.Is64BitProcess) throw new InvalidOperationException("Please run the supplied win-x86 build.");
 }
 public object ResolveRoom(string room) {
  var address=RoomAddress(room);
  return new { room=room?.Trim()??"", address, ready=address.Length>0, demo=o.DemoRooms.Contains(room?.Trim()??"", StringComparer.OrdinalIgnoreCase),
   message=address.Length>0?"Room address resolved from the reservation / Hune configuration.":"No valid 11-digit Hune address is configured for this room. Do not pass a short PMS room number directly to the DLL." };
 }
 string RoomAddress(string? room) {
  room=(room??"").Trim();
  if(room.Length==0 || room.Length>32)return "";
  var mapped=o.RoomAddresses.FirstOrDefault(x=>string.Equals(x.Key,room,StringComparison.OrdinalIgnoreCase)).Value;
  if(o.RequireConfiguredRoom && string.IsNullOrWhiteSpace(mapped))return "";
  var address=string.IsNullOrWhiteSpace(mapped)?room:mapped.Trim();
  return IsSingleRoomAddress(address)?address:"";
 }
 internal static bool IsSingleRoomAddress(string address) {
  if(!Regex.IsMatch(address,"^[0-9]{11}$"))return false;
  int a=int.Parse(address.AsSpan(2,2)), b=int.Parse(address.AsSpan(4,2)), c=int.Parse(address.AsSpan(6,3));
  long packed=(((long)a-1)*32+b-1)*100+c;
  return a>0 && b>0 && packed>=0 && packed<=ushort.MaxValue;
 }
 CardData ReadData(CardRequest r) {
  if(r.Simulation) return simulated;
  var sn=new StringBuilder(128);
  int code=Native.ReadCardSN(r.Com,sn);
  if(code!=0) return new(code,-1,"",0,"","");
  int cardNo=0,type=0,level=0;
  var pass=new StringBuilder(o.CardPass,256); var sys=new StringBuilder(o.SystemCode,256);
  var address=new StringBuilder(1024); var time=new StringBuilder(256);
  int dataCode=Native.ReadMessage(r.Com,o.NBlock,o.Encrypt,ref cardNo,ref type,ref level,pass,sys,address,time);
  HuneMemory? memory=null;
  int? blockCode=null;
  if(dataCode==0) {
   try {
    var payload=new List<byte>();
    for(int i=0;i<3;i++){
     var hex=new StringBuilder(512);
     blockCode=Native.ReadBlock(r.Com,o.Encrypt,o.NBlock+i,o.CardPass,hex);
     if(blockCode!=0||hex.Length!=32)break;
     payload.AddRange(Convert.FromHexString(hex.ToString()));
    }
    if(payload.Count==48)memory=HuneCardLayout.Decode(payload.ToArray());
   } catch { blockCode=-1; }
  }
  var actualAddress=memory is { AddressMode:0 }?$"Room {memory.PackedRoom}, door {memory.Door}":address.ToString().Trim();
  var actualTime=memory?.ExpiresAt?.ToString("dd/MM/yyyy HH:mm:ss")??time.ToString().Trim();
  return new(code,dataCode,sn.ToString().Trim(),cardNo,actualAddress,actualTime,memory,blockCode);
 }
 internal CardData InspectReadOnly(CardRequest r) { Validate(r); return ReadData(r); }
 public object Read(CardRequest r) {
  Validate(r); var data=ReadData(r);
  return new { ok=data.SnCode==0 && data.Serial.Length>0, simulation=r.Simulation, card=data,
    message=data.SnCode!=0 ? $"Cannot read the card (code {data.SnCode}). Check the card, COM port and driver."
    : data.DataCode!=0 ? $"Card serial read successfully; Hune data could not be read (code {data.DataCode})." : "Card read successfully." };
 }
 internal object CheckHDataReadOnly(string room) {
  var address=RoomAddress(room);if(address.Length==0)throw new InvalidOperationException("Room mapping missing.");
  RefreshRoomConfiguration(address);
  return new {room,address,refreshed=true,roomPasswordConfigured=!string.IsNullOrWhiteSpace(o.RoomPasswords[room])};
 }
 void RefreshRoomConfiguration(string address) {
  if(string.IsNullOrWhiteSpace(o.HDataConnectionString))return;
  try {
   using var connection=new SqlConnection(o.HDataConnectionString);connection.Open();
   using var command=connection.CreateCommand();command.CommandTimeout=8;
   command.CommandText="SELECT TOP(1) r.RPass,m.CardPass,m.SystemCode,m.HotelCode,m.nBlock,m.Encrypted FROM dbo.H_Room r CROSS JOIN dbo.H_MSC m WHERE r.RoomAddr=@address ORDER BY m.id";
   command.Parameters.Add("@address",System.Data.SqlDbType.NVarChar,32).Value=address;
   using var row=command.ExecuteReader();if(!row.Read())throw new Exception();
   var password=Convert.ToString(row[0])?.Trim();if(string.IsNullOrWhiteSpace(password))throw new Exception();
   if(!o.PreserveAgentSystemConfiguration) { o.CardPass=Convert.ToString(row[1])!.Trim();o.SystemCode=Convert.ToString(row[2])!.Trim();o.HotelCode=Convert.ToString(row[3])!.Trim();o.NBlock=Convert.ToInt32(row[4]);o.Encrypt=Convert.ToInt32(row[5]); }
   foreach(var key in o.RoomAddresses.Where(x=>x.Value==address).Select(x=>x.Key).ToArray())o.RoomPasswords[key]=password;
  }catch { throw new InvalidOperationException("Cannot refresh current room configuration from HData. Card was not written. Check the HData connection."); }
 }
 public object Write(CardRequest r) {
  Validate(r);
  if (string.IsNullOrWhiteSpace(r.BookingRoom)) throw new InvalidOperationException("Please select a reservation with an assigned room before writing.");
  var roomAddress=RoomAddress(r.BookingRoom);
  if (roomAddress.Length==0) throw new InvalidOperationException("No Hune lock address is configured for room "+r.BookingRoom+".");
  if(!r.Simulation) RefreshRoomConfiguration(roomAddress);
  var configuredPass=o.RoomPasswords.FirstOrDefault(x=>string.Equals(x.Key,r.BookingRoom.Trim(),StringComparison.OrdinalIgnoreCase)).Value;
  r=r with { Address=roomAddress, RoomPass=string.IsNullOrWhiteSpace(configuredPass)?r.RoomPass:configuredPass };
  if (string.IsNullOrWhiteSpace(r.ExpectedSn)) throw new InvalidOperationException("Read the card before writing.");
  if (r.CardNo<1 || !IsSingleRoomAddress(r.Address??"") || !Regex.IsMatch(r.RoomPass??"", "^[0-9A-Fa-f]{1,32}$"))
   throw new InvalidOperationException("Enter a valid card number, configured Hune address and RoomPass.");
  if (r.OutAt<=r.InAt || r.InAt.Year<2000 || r.OutAt.Year>2099)
   throw new InvalidOperationException("Check-out must be after check-in, within the years 2000-2099.");
  if(!r.Simulation && (string.IsNullOrWhiteSpace(o.CardPass)||string.IsNullOrWhiteSpace(o.SystemCode)||string.IsNullOrWhiteSpace(o.HotelCode)))
   throw new InvalidOperationException("Hune settings are missing from hune.local.json.");
  var before=ReadData(r);
  if(before.SnCode!=0 || before.Serial!=r.ExpectedSn)
   throw new InvalidOperationException("The card has changed or cannot be read. Read the card again.");
  int code;
  if(r.Simulation) { simulated=new(0,0,before.Serial,r.CardNo,r.Address!,r.InAt.ToString("s")+"/"+r.OutAt.ToString("s"),HuneCardLayout.Expected(r.CardNo,r.Address!,r.OutAt,o.TimeMode),0); code=0; }
  else {
   try { code=Native.KeyCard(r.Com,r.CardNo,o.NBlock,o.Encrypt,o.CardPass,o.SystemCode,o.HotelCode,
   r.RoomPass!,r.Address!,r.InAt.ToString(o.DateFormat,CultureInfo.InvariantCulture),r.InAt.ToString(o.TimeFormat,CultureInfo.InvariantCulture),
   r.OutAt.ToString(o.DateFormat,CultureInfo.InvariantCulture),r.OutAt.ToString(o.TimeFormat,CultureInfo.InvariantCulture),
   3,2,0,1,o.TimeMode,o.V8,o.V16,o.V24,0,0,0,o.ValidTimes); }
   catch(Exception error) {
    var trace=Guid.NewGuid().ToString("N");
    CardData? observed=null;
    try { observed=ReadData(r); } catch { }
    try { File.AppendAllText(Path.Combine(AppContext.BaseDirectory,"operations.log"),
     JsonSerializer.Serialize(new { at=DateTime.Now,trace,stage="KeyCard",outcome="Unknown",
       errorType=error.GetType().FullName,hresult=error.HResult.ToString("X8"),
       addressLength=r.Address!.Length, roomPassLength=r.RoomPass!.Length,
       inDate=r.InAt.ToString(o.DateFormat,CultureInfo.InvariantCulture),
       outDate=r.OutAt.ToString(o.DateFormat,CultureInfo.InvariantCulture) })+Environment.NewLine); } catch { }
    return new { ok=false, simulation=false, outcome="Unknown", traceId=trace, card=observed,
     message="The Hune DLL raised an exception while writing. The card state is unknown; read it before retrying. Diagnostic ID: "+trace };
   }
  }
  var after=ReadData(r);
  bool verified=code==0 && (o.TimeMode!=2 || after.Memory?.StartsAt==HuneCardLayout.WindowTime(r.InAt)) && after.SnCode==0 && after.DataCode==0 && after.Serial==before.Serial && after.CardNo==r.CardNo && HuneCardLayout.Matches(after.Memory,r.CardNo,r.Address!,r.OutAt,o.TimeMode);
  try { File.AppendAllText(Path.Combine(AppContext.BaseDirectory,"operations.log"),
   JsonSerializer.Serialize(new { at=DateTime.Now, simulation=r.Simulation, sdkCode=code, verified, requestedCard=r.CardNo, requestedAddress=r.Address, r.InAt,r.OutAt })+Environment.NewLine); } catch { }
  return new { ok=verified, simulation=r.Simulation, sdkCode=code, card=after,
   message=verified ? (r.Simulation?"Simulation completed successfully.":"Card written successfully; serial, card number, room/door and expiry verified by readback.")
    : $"Write verification is incomplete (write code {code}, read code {after.DataCode}). Keep the card for inspection; do not automatically retry.",
   note=(after.Memory?.ExpiresAt <= DateTime.Now ? "Warning: this card has expired. " : "") + "Physical door unlocking has not been tested." };
 }
}
static class Native {
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int ReadBlock(int com,int encrypt,int block,string cardPass,StringBuilder output);
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int ReadCardSN(int com,StringBuilder cardSn);
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int ReadMessage(int com,int nBlock,int encrypt,ref int cardNumber,ref int cardType,ref int passLevel,StringBuilder cardPass,StringBuilder systemCode,StringBuilder address,StringBuilder sDateTime);
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int KeyCard(int com,int cardNo,int nBlock,int encrypt,string cardPass,string systemCode,string hotelCode,string pass,string address,string sDIn,string sTIn,string sDOut,string sTOut,int levelPass,int passMode,int addressMode,int addressQty,int timeMode,int v8,int v16,int v24,int alwaysOpen,int openBolt,int terminateOld,int validTimes);
}
