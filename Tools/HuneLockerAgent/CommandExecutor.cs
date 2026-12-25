using System.Collections.Concurrent;
using System.Text.Json;
using System.Text.Json.Nodes;
namespace HuneLockerAgent;
public sealed class CommandExecutor(IHuneDevice device,CommandJournal journal){
 static readonly SemaphoreSlim gate=new(1,1);
 readonly ConcurrentDictionary<Guid,byte> cancelled=new();
 static readonly BlockingCollection<Action> calls=CreateCalls();
 static BlockingCollection<Action> CreateCalls(){var queue=new BlockingCollection<Action>();var thread=new Thread(()=>{foreach(var call in queue.GetConsumingEnumerable())call();}){IsBackground=true};thread.SetApartmentState(ApartmentState.STA);thread.Start();return queue;}
 Task<T> Native<T>(Func<T> action){var source=new TaskCompletionSource<T>(TaskCreationOptions.RunContinuationsAsynchronously);calls.Add(()=>{try{source.SetResult(action());}catch(Exception error){source.SetException(error);}});return source.Task;}
 static int deviceBusy;
 public bool Busy=>Volatile.Read(ref deviceBusy)!=0;
 public void Cancel(Guid operation)=>cancelled.TryAdd(operation,0);
 public async Task<JsonObject> ExecuteAsync(JsonElement command,CommandJournal.Entry entry,Func<object,Task>? progress=null){
  if(!await gate.WaitAsync(0))return Result(entry,"FailedNoChange",null,"Encoder is busy.");
  Interlocked.Exchange(ref deviceBusy,1);
  try{
   if(entry.Command=="ReadCard"||entry.Command=="WaitForCard"){
    var previous=command.TryGetProperty("previousSerial",out var serial)?serial.GetString():null;
    var deadline=DateTime.UtcNow.AddSeconds(entry.Command=="WaitForCard"?60:1);
    if(command.TryGetProperty("expiresAt",out var expiry))deadline=expiry.GetDateTime().ToUniversalTime();
    CardReadResult? last=null;
    do{
     if(cancelled.ContainsKey(entry.OperationId))return Result(entry,"FailedNoChange",null,"Card operation cancelled.");
     last=await Native(device.ReadCard);
     if(last.Ok&&!string.Equals(last.CardSn,previous,StringComparison.OrdinalIgnoreCase)){
      if(progress!=null)await progress(new{type="progress",operationId=entry.OperationId,state="Detected"});
      var result=Result(entry,"Read",last.SdkCode,last.Message);result["cardSn"]=last.CardSn;result["cardNo"]=last.CardNo;
      if(last.Memory!=null){result["packedRoom"]=last.Memory.PackedRoom;result["door"]=last.Memory.Door;result["expiresAt"]=last.Memory.ExpiresAt?.ToString("O");}
      return result;
     }
     if(entry.Command=="ReadCard")break;
     await Task.Delay(250);
    }while(DateTime.UtcNow<deadline);
    return Result(entry,"FailedNoChange",last?.SdkCode,entry.Command=="WaitForCard"?"No new card was placed within 60 seconds.":last?.Message??"Cannot read card.");
   }
   if(entry.Command!="IssueCard")return Result(entry,"FailedNoChange",null,"Unsupported command.");
   if(cancelled.ContainsKey(entry.OperationId)||command.GetProperty("expiresAt").GetDateTime().ToUniversalTime()<=DateTime.UtcNow)return Result(entry,"FailedNoChange",null,"Command expired or cancelled before writing.");
   var request=new KeyCardRequest(command.GetProperty("cardNo").GetInt32(),command.GetProperty("roomPass").GetString()!,command.GetProperty("rooms").EnumerateArray().Select(x=>x.GetString()!).ToArray(),command.GetProperty("inAt").GetDateTime(),command.GetProperty("outAt").GetDateTime(),false,command.GetProperty("openBolt").GetBoolean(),command.GetProperty("terminateOld").GetBoolean());
   if(request.Rooms.Count!=1||!System.Text.RegularExpressions.Regex.IsMatch(request.Rooms[0],"^[0-9]{11}$")||request.OutAt<=request.InAt||request.OutAt<=DateTime.Now||request.CardNo<=0)return Result(entry,"FailedNoChange",null,"Invalid PMS key command.");
   var before=await Native(device.ReadCard);var expected=command.GetProperty("expectedCardSn").GetString();var old=command.GetProperty("oldCardNo").GetInt32();
   if(!before.Ok||before.CardSn!=expected||before.CardNo!=old)return Result(entry,"FailedNoChange",before.SdkCode,"Card changed or cannot be read. No card was written.");
   if(cancelled.ContainsKey(entry.OperationId)||command.GetProperty("expiresAt").GetDateTime().ToUniversalTime()<=DateTime.UtcNow)return Result(entry,"FailedNoChange",null,"Command expired before writing.");
   entry.Stage=CommandJournal.Writing;journal.Save(entry);
   if(progress!=null)await progress(new{type="progress",operationId=entry.OperationId,state="Writing"});
   var sdk=await Native(()=>device.KeyCard(request));
   var after=await Native(device.ReadCard);
   for(int i=0;i<2&&!device.Verify(after,request);i++){await Task.Delay(200);after=await Native(device.ReadCard);if(after.Ok&&after.CardSn!=expected)break;}
   bool verified=sdk==0&&after.CardSn==expected&&device.Verify(after,request);
   var issued=Result(entry,verified?"Verified":"Unknown",sdk,verified?"Card written and verified successfully.":"Write verification is incomplete. Keep the card; do not retry automatically.");issued["cardSn"]=after.CardSn;issued["cardNo"]=after.CardNo;
   if(verified){issued["readbackVerified"]=true;issued["keyExpiresAt"]=(after.Memory?.ExpiresAt??request.OutAt).ToString("O");}
   return issued;
  }catch(Exception error){AgentLog.Error("Command failed: "+entry.OperationId+" / "+error.GetType().Name);return Result(entry,entry.Stage==CommandJournal.Writing?"Unknown":"FailedNoChange",null,"Device operation failed. Inspect the card before retrying.");}
  finally{Interlocked.Exchange(ref deviceBusy,0);gate.Release();cancelled.TryRemove(entry.OperationId,out _);}
 }
 static JsonObject Result(CommandJournal.Entry entry,string outcome,int? sdk,string message)=>new(){["type"]="result",["operationId"]=entry.OperationId,["propertyId"]=entry.PropertyId,["outcome"]=outcome,["sdkCode"]=sdk,["message"]=message};
}
