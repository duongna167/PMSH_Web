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
  var options=new Options { RoomAddresses = new() { ["C300"]="01010130001" } };
  var device=new Device(options);
  void Assert(bool condition,string name){if(!condition)throw new Exception(name);Console.WriteLine("PASS "+name);}
  bool Ready(string room)=>JsonSerializer.SerializeToElement(device.ResolveRoom(room)).GetProperty("ready").GetBoolean();
  Assert(!Ready(""),"unassigned room blocked");
  Assert(!Ready("UNKNOWN"),"unmapped alphanumeric room blocked");
  Assert(!Ready("102"),"short PMS room number rejected before native call");
  Assert(Ready("01010110201"),"11-digit native room address accepted");
  Assert(Ready("c300"),"configured room mapping ignores case");
  var request=new CardRequest(0,true,"DEMO-09MF",8,"9999","000000",DateTime.Now,DateTime.Now.AddDays(1),"C300");
  var result=JsonSerializer.SerializeToElement(device.Write(request));
  Assert(result.GetProperty("ok").GetBoolean(),"simulated write/readback");
  Assert(result.GetProperty("card").GetProperty("Address").GetString()=="01010130001","booking mapping replaces user supplied address");
  try{device.Write(request with { BookingRoom=null });throw new Exception("missing-room check failed");}
  catch(InvalidOperationException){Console.WriteLine("PASS write without booking room rejected");}
  try{device.Write(request with {ExpectedSn="OTHER"});throw new Exception("serial check failed");}
  catch(InvalidOperationException){Console.WriteLine("PASS changed card rejected");}
 }
}
