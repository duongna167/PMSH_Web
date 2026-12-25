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

var configPath = Path.Combine(AppContext.BaseDirectory, "hune.local.json");
var options = File.Exists(configPath)
    ? JsonSerializer.Deserialize<Options>(File.ReadAllText(configPath), new JsonSerializerOptions { PropertyNameCaseInsensitive = true }) ?? new()
    : new Options();
if (!Uri.TryCreate(options.ListenUrl, UriKind.Absolute, out var localEndpoint) || !localEndpoint.IsLoopback
    || localEndpoint.Scheme is not ("http" or "https") || localEndpoint.AbsolutePath != "/"
    || localEndpoint.UserInfo.Length > 0 || localEndpoint.Query.Length > 0 || localEndpoint.Fragment.Length > 0)
    throw new InvalidOperationException("Configure ListenUrl as a loopback HTTP(S) origin in hune.local.json.");
var localOrigin = localEndpoint.GetLeftPart(UriPartial.Authority);
var builder = WebApplication.CreateBuilder(new WebApplicationOptions { Args = args, ContentRootPath = AppContext.BaseDirectory });
builder.WebHost.UseUrls(localOrigin);
builder.Logging.ClearProviders();
var app = builder.Build();
var session = Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
var device = new Device(options);
if(args.Contains("--test-card-number-allocation")){
 using var connection=CardNumberAllocator.Open(options.HDataConnectionString);using var transaction=connection.BeginTransaction(System.Data.IsolationLevel.Serializable);
 var firstOperation=Guid.NewGuid();
 var first=CardNumberAllocator.Reserve(connection,transaction,firstOperation,"TEST-NOT-A-PHYSICAL-CARD","TEST");
 var second=CardNumberAllocator.Reserve(connection,transaction,Guid.NewGuid(),"TEST-NOT-A-PHYSICAL-CARD","TEST");
 bool terminateTest=args.Contains("--test-terminate-old"),openBoltTest=args.Contains("--test-open-bolt");string? previousPass=null;
 if(terminateTest||openBoltTest){using var get=connection.CreateCommand();get.Transaction=transaction;get.CommandText="SELECT RPass FROM dbo.H_Room WHERE RoomAddr=N'01010100700'";previousPass=Convert.ToString(get.ExecuteScalar());}
 var testPass=terminateTest?Device.NewRoomPass(previousPass):"000000";
 CardNumberAllocator.RegisterVerified(connection,transaction,firstOperation,new CardRequest(5,false,null,first,"01010100700",testPass,DateTime.Now,DateTime.Now.AddDays(1),"107",GuestName:"TEST ROLLBACK",TerminateOld:terminateTest,PreviousRoomPass:previousPass,OpenBolt:openBoltTest),0);
 if(terminateTest){using var check=connection.CreateCommand();check.Transaction=transaction;check.CommandText="SELECT COUNT(*) FROM dbo.H_Room WHERE RoomAddr=N'01010100700' AND RPass=@next AND Roldpass=@old";check.Parameters.AddWithValue("@next",testPass);check.Parameters.AddWithValue("@old",previousPass!);if(Convert.ToInt32(check.ExecuteScalar())!=1)throw new Exception("Room credential update failed");
 using var history=connection.CreateCommand();history.Transaction=transaction;history.CommandText="SELECT TerminateOldCard FROM dbo.H_IssueCard WHERE CardNo=@card";history.Parameters.AddWithValue("@card",first.ToString());if(Convert.ToInt32(history.ExecuteScalar())!=1)throw new Exception("Terminate old flag was not stored");}
 using(var checkBolt=connection.CreateCommand()){checkBolt.Transaction=transaction;checkBolt.CommandText="SELECT OpenBolt FROM dbo.H_IssueCard WHERE CardNo=@card";checkBolt.Parameters.AddWithValue("@card",first.ToString());if(Convert.ToInt32(checkBolt.ExecuteScalar())!=(openBoltTest?1:0))throw new Exception("Open bolt history flag mismatch");}
 if(openBoltTest&&!terminateTest){using var unchanged=connection.CreateCommand();unchanged.Transaction=transaction;unchanged.CommandText="SELECT RPass FROM dbo.H_Room WHERE RoomAddr=N'01010100700'";if(Convert.ToString(unchanged.ExecuteScalar())!=previousPass)throw new Exception("Open bolt unexpectedly changed the room credential");}
 bool replayBlocked=false;try{CardNumberAllocator.Reserve(connection,transaction,firstOperation,"TEST-NOT-A-PHYSICAL-CARD","TEST");}catch(SqlException error)when(error.Number==50000){replayBlocked=true;}
 transaction.Rollback();if(second<=first||!replayBlocked)throw new Exception("CardNo allocation or replay guard failed");
 if(terminateTest||openBoltTest){using var check=connection.CreateCommand();check.CommandText="SELECT RPass FROM dbo.H_Room WHERE RoomAddr=N'01010100700'";if(Convert.ToString(check.ExecuteScalar())!=previousPass)throw new Exception("Test rollback failed to restore room credential");}
 Console.WriteLine("PASS unique numbers, replay guard and registration; transaction rolled back; no card written.");if(terminateTest)Console.WriteLine("PASS terminate-old credential rotation and Hune history flag; rollback restored original credential.");Console.WriteLine("PASS OpenBolt="+openBoltTest+" registration; no physical card written.");return;
}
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
    if (!string.Equals(ctx.Request.Host.Value, localEndpoint.Authority, StringComparison.OrdinalIgnoreCase)) { ctx.Response.StatusCode = 403; return; }
    ctx.Response.Headers.CacheControl = "no-store";
    ctx.Response.Headers["X-Content-Type-Options"] = "nosniff";
    ctx.Response.Headers["Content-Security-Policy"] = "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; frame-ancestors 'self' " + frameOrigins;
    if (ctx.Request.Path.StartsWithSegments("/api") &&
        (ctx.Request.Headers["X-Hune-Session"] != session ||
         (ctx.Request.Headers.Origin.Count > 0 && ctx.Request.Headers.Origin != localOrigin)))
    { ctx.Response.StatusCode = 403; return; }
    await next();
});
app.MapGet("/", () => Results.Content(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "index.html")).Replace("__SESSION__", session).Replace("__PMS_ORIGINS__", JsonSerializer.Serialize(options.AllowedPmsOrigins)), "text/html; charset=utf-8"));
app.MapGet("/api/status", () => {
    var ports = new List<string>();
    try { using var key = Registry.LocalMachine.OpenSubKey(@"HARDWARE\DEVICEMAP\SERIALCOMM");
        if (key != null) foreach (var name in key.GetValueNames()) if (key.GetValue(name) is string port) ports.Add(port);
    } catch { }
    return Results.Json(new { ports = ports.Distinct().Order().ToArray(), configuredCom = options.Com,
        x86 = !Environment.Is64BitProcess, dllPresent = File.Exists(Path.Combine(AppContext.BaseDirectory,"HUNERF.dll")),
        configured = !string.IsNullOrWhiteSpace(options.CardPass) && !string.IsNullOrWhiteSpace(options.SystemCode) && !string.IsNullOrWhiteSpace(options.HotelCode) });
});
app.MapPost("/api/room-mappings", async (Dictionary<string,string> mappings) => await Execute(() => device.SetRoomMappings(mappings)));
app.MapGet("/api/room", (string room) => Results.Json(device.ResolveRoom(room)));
app.MapPost("/api/read", async (CardRequest r) => await Execute(() => device.Read(r)));
app.MapPost("/api/write", async (CardRequest r) => await Execute(() => device.WriteOnce(r)));
app.MapPost("/api/present", async (CardRequest r) => await Execute(() => device.Present(r)));
app.MapPost("/api/cancel", (CancelRequest r) => {device.Cancel(r.OperationId);return Results.Json(new {ok=true});});
async Task<IResult> Execute(Func<object> action) {
    if (!device.TryStart()) return Results.Json(new { ok = false, message = "The encoder is busy. Wait for the current operation to finish." }, statusCode:409);
    try { return Results.Json(await device.Invoke(action)); }
    catch (Exception e) { return Results.Json(new { ok=false, message=e is DllNotFoundException or BadImageFormatException
        ? "Cannot load the 32-bit HUNERF.dll or its dependencies." : e.Message }); }
    finally { device.Finish(); }
}
Console.WriteLine("HUNE Card Demo: " + localOrigin);
Console.WriteLine("No automatic writes. Open the demo and read the card first.");
await app.RunAsync();

sealed class Options {
 public string ListenUrl {get;set;} = "http://127.0.0.1:17779";
 public string[] AllowedPmsOrigins {get;set;} = [];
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
sealed record CardRequest(int Com, bool Simulation, string? ExpectedSn, int CardNo, string? Address, string? RoomPass, DateTime InAt, DateTime OutAt, string? BookingRoom = null, DateTime? DeadlineUtc = null, Guid? OperationId = null, string? GuestName = null, bool TerminateOld = false, string? PreviousRoomPass = null, bool OpenBolt = false);
sealed record CancelRequest(Guid OperationId);
sealed record CardData(int SnCode, int DataCode, string Serial, int CardNo, string Address, string TimeData, HuneMemory? Memory = null, int? BlockReadCode = null, bool? RoomPassMatches = null);
sealed class Device {
 readonly ConcurrentDictionary<Guid,object> outcomes=new();
 readonly ConcurrentDictionary<Guid,bool> cancelled=new();
 public void Cancel(Guid id)=>cancelled.TryAdd(id,true);
 void CheckDeadline(CardRequest r){if(r.OperationId is Guid id&&cancelled.ContainsKey(id))throw new InvalidOperationException("Key operation cancelled; no card was written.");if(r.DeadlineUtc is DateTime deadline&&DateTime.UtcNow>=deadline.ToUniversalTime())throw new InvalidOperationException("The card placement window expired; no card was written.");}
 public object WriteOnce(CardRequest r){if(r.OperationId is Guid id){if(outcomes.TryGetValue(id,out var old))return old;var result=Write(r);outcomes[id]=result;return result;}return Write(r);}
 public object Present(CardRequest r){Validate(r);CheckDeadline(r);var sn=new StringBuilder(128);int code=Native.ReadCardSN(r.Com,sn);return new{ok=code==0&&sn.Length>0,serial=code==0?sn.ToString().Trim():"",sdkCode=code};}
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
 public object SetRoomMappings(Dictionary<string,string> mappings){
  if(mappings.Count>20000 || mappings.Any(x=>string.IsNullOrWhiteSpace(x.Key)||x.Key.Length>50||!IsSingleRoomAddress(x.Value)))throw new InvalidOperationException("Invalid PMS room mappings.");
  o.RoomAddresses=new Dictionary<string,string>(mappings,StringComparer.OrdinalIgnoreCase);
  return new {ok=true};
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
 internal string RoomLabel(HuneMemory memory) {
  var matches=o.RoomAddresses.Where(pair=>IsSingleRoomAddress(pair.Value)).Where(pair=>{
   var expected=HuneCardLayout.Expected(1,pair.Value,new DateTime(2000,1,1));
   return expected.PackedRoom==memory.PackedRoom&&expected.Door==memory.Door;
  }).ToArray();
  var addresses=matches.Select(pair=>pair.Value).Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
  if(addresses.Length==1){
   var numbers=matches.Where(pair=>Regex.IsMatch(pair.Key,"^[0-9]{1,10}$")).Select(pair=>pair.Key).Distinct().ToArray();
   if(numbers.Length==1)return "Room "+numbers[0];
   var names=matches.Select(pair=>pair.Key).Where(name=>!Regex.IsMatch(name,"^[0-9]+$")).Distinct().ToArray();
   if(names.Length==1)return "Room "+names[0];
  }
  return $"Hune room code {memory.PackedRoom}, door {memory.Door} ("+(addresses.Length>1?"ambiguous mapping":"unmapped")+")";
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
  HuneMemory? memory=null;bool? roomPassMatches=null;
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
    if(payload.Count==48){memory=HuneCardLayout.Decode(payload.ToArray());if(int.TryParse(r.RoomPass,NumberStyles.HexNumber,CultureInfo.InvariantCulture,out var expectedPass))roomPassMatches=((payload[15]<<16)|(payload[16]<<8)|payload[17])==(expectedPass&0xFFFFFF);}
   } catch { blockCode=-1; }
  }
  var actualAddress=memory is { AddressMode:0 }?RoomLabel(memory):address.ToString().Trim();
  var actualTime=memory?.ExpiresAt?.ToString("dd/MM/yyyy HH:mm:ss")??time.ToString().Trim();
  return new(code,dataCode,sn.ToString().Trim(),cardNo,actualAddress,actualTime,memory,blockCode,roomPassMatches);
 }
 internal CardData InspectReadOnly(CardRequest r) { Validate(r); return ReadData(r); }
 public object Read(CardRequest r) {
  Validate(r); var data=ReadData(r);
  return new { ok=data.SnCode==0 && data.Serial.Length>0 && data.DataCode==0, serialRead=data.SnCode==0 && data.Serial.Length>0, simulation=r.Simulation, card=data,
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
 internal static string NewRoomPass(string? previous){string value;do{value=Convert.ToHexString(RandomNumberGenerator.GetBytes(3));}while(value=="000000"||value=="FFFFFF"||string.Equals(value,previous,StringComparison.OrdinalIgnoreCase));return value;}
 public object Write(CardRequest r) {
  Validate(r);CheckDeadline(r);
  if (string.IsNullOrWhiteSpace(r.BookingRoom)) throw new InvalidOperationException("Please select a reservation with an assigned room before writing.");
  var roomAddress=r.OperationId.HasValue ? (r.Address??"").Trim() : RoomAddress(r.BookingRoom);
  if(!IsSingleRoomAddress(roomAddress))throw new InvalidOperationException("A valid PMS room mapping is required before writing.");
  o.RoomAddresses[r.BookingRoom.Trim()]=roomAddress;
  if (roomAddress.Length==0) throw new InvalidOperationException("No Hune lock address is configured for room "+r.BookingRoom+".");
  if(!r.Simulation) RefreshRoomConfiguration(roomAddress);
  var configuredPass=o.RoomPasswords.FirstOrDefault(x=>string.Equals(x.Key,r.BookingRoom.Trim(),StringComparison.OrdinalIgnoreCase)).Value;
  var previousPass=string.IsNullOrWhiteSpace(configuredPass)?r.RoomPass:configuredPass;
  r=r with { Address=roomAddress, RoomPass=r.TerminateOld?NewRoomPass(previousPass):previousPass, PreviousRoomPass=r.TerminateOld?previousPass:null };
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
  if(r.Simulation) { simulated=new(0,0,before.Serial,r.CardNo,r.Address!,r.InAt.ToString("s")+"/"+r.OutAt.ToString("s"),HuneCardLayout.Expected(r.CardNo,r.Address!,r.OutAt,o.TimeMode),0,true); code=0; }
  else {
   CheckDeadline(r);
   var allocation=r.OperationId??Guid.NewGuid();
   r=r with {OperationId=allocation,CardNo=CardNumberAllocator.Reserve(o.HDataConnectionString,allocation,before.Serial,r.BookingRoom!)};
   CheckDeadline(r);CardNumberAllocator.StartWrite(o.HDataConnectionString,allocation);CheckDeadline(r);
   try { code=Native.KeyCard(r.Com,r.CardNo,o.NBlock,o.Encrypt,o.CardPass,o.SystemCode,o.HotelCode,
   r.RoomPass!,r.Address!,r.InAt.ToString(o.DateFormat,CultureInfo.InvariantCulture),r.InAt.ToString(o.TimeFormat,CultureInfo.InvariantCulture),
   r.OutAt.ToString(o.DateFormat,CultureInfo.InvariantCulture),r.OutAt.ToString(o.TimeFormat,CultureInfo.InvariantCulture),
   3,2,0,1,o.TimeMode,o.V8,o.V16,o.V24,0,r.OpenBolt?1:0,r.TerminateOld?1:0,o.ValidTimes); }
   catch(Exception error) {
    CardNumberAllocator.Finish(o.HDataConnectionString,r.OperationId!.Value,false,r,before.CardNo);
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
     message="The Hune DLL raised an exception while writing. The card state is unknown; read it before retrying. Diagnostic ID: "+trace+(r.TerminateOld?" Do not use this replacement at the door until its write and HData room update are confirmed.":"") };
   }
  }
  bool Matches(CardData data)=>code==0 && (!r.TerminateOld||data.RoomPassMatches==true) && (o.TimeMode!=2 || data.Memory?.StartsAt==HuneCardLayout.WindowTime(r.InAt)) && data.SnCode==0 && data.DataCode==0 && data.Serial==before.Serial && data.CardNo==r.CardNo && HuneCardLayout.Matches(data.Memory,r.CardNo,r.Address!,r.OutAt,o.TimeMode);
  CardData ReadBack(){try{return ReadData(r);}catch{return new(-1,-1,"",0,"","");}}
  var after=ReadBack();
  // Retry reads only. KeyCard is never called again for verification.
  for(int attempt=0;code==0&&!r.Simulation&&!Matches(after)&&attempt<2;attempt++){
   if(after.Serial.Length>0&&after.Serial!=before.Serial)break;
   Thread.Sleep(250);after=ReadBack();
  }
  bool verified=Matches(after);
  bool journalSaved=r.Simulation||CardNumberAllocator.Finish(o.HDataConnectionString,r.OperationId!.Value,verified,r,before.CardNo);
  var mismatch=new List<string>();
  if(!journalSaved){verified=false;mismatch.Add("card allocation journal save failed; keep this card for inspection");}
  if(r.TerminateOld&&after.RoomPassMatches!=true)mismatch.Add("replacement room credential");
  if(code!=0)mismatch.Add("write rejected ("+code+")");
  if(after.SnCode!=0)mismatch.Add("serial read ("+after.SnCode+")");
  if(after.DataCode!=0)mismatch.Add("Hune data read ("+after.DataCode+")");
  if(after.Serial!=before.Serial)mismatch.Add("card serial");
  if(after.CardNo!=r.CardNo)mismatch.Add("card number");
  if(!HuneCardLayout.Matches(after.Memory,r.CardNo,r.Address!,r.OutAt,o.TimeMode))mismatch.Add("room/door/expiry or data layout");
  if(o.TimeMode==2&&after.Memory?.StartsAt!=HuneCardLayout.WindowTime(r.InAt))mismatch.Add("check-in time");

  try { File.AppendAllText(Path.Combine(AppContext.BaseDirectory,"operations.log"),
   JsonSerializer.Serialize(new { at=DateTime.Now, simulation=r.Simulation, sdkCode=code, operationId=r.OperationId, terminateOld=r.TerminateOld, openBolt=r.OpenBolt, verified, verificationDetails=mismatch, readSnCode=after.SnCode, readDataCode=after.DataCode, blockReadCode=after.BlockReadCode, serialMatches=after.Serial==before.Serial, observedCardNo=after.CardNo, requestedCard=r.CardNo, requestedAddress=r.Address, r.InAt,r.OutAt })+Environment.NewLine); } catch { }
  return new { ok=verified, simulation=r.Simulation, sdkCode=code, terminateOld=r.TerminateOld, openBolt=r.OpenBolt, card=after,
   message=verified ? (r.Simulation?"Simulation completed successfully.":(r.TerminateOld?"Replacement card written and verified. Take it to the room lock to activate termination of previous guest cards. All roommates may need replacement cards.":"Card written successfully; serial, card number, room/door and expiry verified by readback."))
    : $"Card could not be confirmed: {string.Join(", ",mismatch)}. Keep the card on the encoder and use Verify. Do not write it again automatically."+(r.TerminateOld?" Do not use this replacement at the door until its write and HData room update are confirmed.":""),
   note=(after.Memory?.ExpiresAt <= DateTime.Now ? "Warning: this card has expired. " : "") + "Physical door unlocking has not been tested." };
 }
}
static class Native {
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int ReadBlock(int com,int encrypt,int block,string cardPass,StringBuilder output);
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int ReadCardSN(int com,StringBuilder cardSn);
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int ReadMessage(int com,int nBlock,int encrypt,ref int cardNumber,ref int cardType,ref int passLevel,StringBuilder cardPass,StringBuilder systemCode,StringBuilder address,StringBuilder sDateTime);
 [DllImport("HUNERF.dll",SetLastError=true)] public static extern int KeyCard(int com,int cardNo,int nBlock,int encrypt,string cardPass,string systemCode,string hotelCode,string pass,string address,string sDIn,string sTIn,string sDOut,string sTOut,int levelPass,int passMode,int addressMode,int addressQty,int timeMode,int v8,int v16,int v24,int alwaysOpen,int openBolt,int terminateOld,int validTimes);
}
