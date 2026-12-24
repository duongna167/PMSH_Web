using System.Text.Json;
static class SelfChecks {
 public static void Run() {

  var payload=new byte[48];
  payload[2]=0;payload[3]=12;payload[7]=1;payload[9]=53;payload[10]=144;payload[18]=102;payload[20]=1;
  var decoded=HuneCardLayout.Decode(payload);
  Assert(decoded.CardNo==1,"card number decoded in SDK byte order");
  Assert(HuneCardLayout.Matches(decoded,1,"01010110201",new DateTime(2026,12,16),0),"room/door/expiry payload verification");
  Assert(!HuneCardLayout.Matches(decoded,1,"01010110301",new DateTime(2026,12,16),0),"wrong room rejected");
  Assert(!HuneCardLayout.Matches(decoded,2,"01010110201",new DateTime(2026,12,16),0),"wrong card number rejected");
  Assert(!HuneCardLayout.Matches(decoded,1,"01010110201",new DateTime(2026,12,17),0),"wrong expiry rejected");
  var window=new byte[48];window[3]=76;window[7]=1;window[9]=53;window[10]=146;window[11]=88;window[12]=53;window[13]=147;window[14]=8;window[18]=2;
  var windowCard=HuneCardLayout.Decode(window);
  Assert(windowCard.StartsAt==new DateTime(2026,12,18,11,0,0),"mode 2 arrival decoded");
  Assert(HuneCardLayout.Matches(windowCard,1,"01010100200",new DateTime(2026,12,19,1,7,0),2),"mode 2 expiry and eight-minute precision");
  Assert(!HuneCardLayout.Matches(windowCard,1,"01010100200",new DateTime(2026,12,19,1,8,0),2),"mode 2 wrong expiry rejected");
  var options=new Options { RoomAddresses = new() { ["C300"]="01010130001" } };
  var device=new Device(options);
  void Assert(bool condition,string name){if(!condition)throw new Exception(name);Console.WriteLine("PASS "+name);}
  bool Ready(string room)=>JsonSerializer.SerializeToElement(device.ResolveRoom(room)).GetProperty("ready").GetBoolean();
  Assert(!Ready(""),"unassigned room blocked");
  Assert(!Ready("UNKNOWN"),"unmapped alphanumeric room blocked");
  Assert(!Ready("102"),"short PMS room number rejected before native call");
  Assert(Ready("01010110201"),"11-digit native room address accepted");
  Assert(Ready("c300"),"configured room mapping ignores case");
  var labels=new Device(new Options {RoomAddresses=new(){["114"]="01010101300",["A -114"]="01010101300",["115"]="01010101400",["A -115"]="01010101400"}});
  Assert(labels.RoomLabel(new HuneMemory(1,0,0,3,13,0,null))=="Room 114","internal room code 13 displays PMS room 114");
  Assert(labels.RoomLabel(new HuneMemory(1,0,0,3,14,0,null))=="Room 115","internal room code 14 displays PMS room 115");
  Assert(labels.RoomLabel(new HuneMemory(1,0,0,3,99,0,null)).Contains("unmapped"),"unmapped internal code is not presented as a PMS room");
  var request=new CardRequest(0,true,"DEMO-09MF",8,"9999","000000",DateTime.Now,DateTime.Now.AddDays(1),"C300");
  var result=JsonSerializer.SerializeToElement(device.Write(request));
  Assert(result.GetProperty("ok").GetBoolean(),"simulated write/readback");
  Assert(result.GetProperty("card").GetProperty("Address").GetString()=="01010130001","booking mapping replaces user supplied address");
  Assert(!request.TerminateOld,"terminate old defaults to off");
  var replacement=JsonSerializer.SerializeToElement(device.Write(request with {TerminateOld=true,CardNo=9}));
  Assert(replacement.GetProperty("ok").GetBoolean()&&replacement.GetProperty("terminateOld").GetBoolean(),"explicit terminate old simulation verifies replacement");
  var serverResult=JsonSerializer.SerializeToElement(device.Write(request with {OperationId=Guid.NewGuid(),Address="01010100700",CardNo=10}));
  Assert(serverResult.GetProperty("ok").GetBoolean()&&serverResult.GetProperty("card").GetProperty("Address").GetString()=="01010100700","PMS command mapping overrides stale local mapping");
  try{device.Write(request with {OperationId=Guid.NewGuid(),Address=""});throw new Exception("missing PMS mapping accepted");}catch(InvalidOperationException){Console.WriteLine("PASS missing PMS mapping fails closed without local fallback");}
  device.SetRoomMappings(new Dictionary<string,string>{{"114","01010101300"}});
  Assert(!Ready("C300")&&Ready("114"),"PMS mapping snapshot replaces local mappings");
  var fresh=Device.NewRoomPass("ABCDEF");Assert(fresh.Length==6&&fresh!="ABCDEF"&&fresh!="000000"&&fresh!="FFFFFF","replacement uses a fresh non-default room credential");
  try{device.Write(request with { BookingRoom=null });throw new Exception("missing-room check failed");}
  catch(InvalidOperationException){Console.WriteLine("PASS write without booking room rejected");}
  try{device.Write(request with {DeadlineUtc=DateTime.UtcNow.AddSeconds(-1)});throw new Exception("expired placement window accepted");}
  catch(InvalidOperationException){Console.WriteLine("PASS expired placement window blocks writing");}
  var cancelled=Guid.NewGuid();device.Cancel(cancelled);
  try{device.Write(request with {OperationId=cancelled});throw new Exception("cancelled write accepted");}
  catch(InvalidOperationException){Console.WriteLine("PASS cancelled job blocks writing");}
  try{device.Write(request with {ExpectedSn="OTHER"});throw new Exception("serial check failed");}
  catch(InvalidOperationException){Console.WriteLine("PASS changed card rejected");}
 }
}
