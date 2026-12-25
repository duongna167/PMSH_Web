using System.Collections.Concurrent;
using OneS.Devices;
using System.Net.WebSockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;
namespace FrontDesk.Hune;
public sealed class HuneAgentBroker(IConfiguration configuration,IHuneAgentResultSink operations,StationDiscoveryRegistry? discovery=null){
 readonly StationDiscoveryRegistry registry=discovery??new StationDiscoveryRegistry();
 internal sealed class Connection(WebSocket socket){public WebSocket Socket=socket;public SemaphoreSlim Send=new(1,1);public SemaphoreSlim Commands=new(1,1);public bool Ready;public bool Simulation;public DateTime Seen=DateTime.UtcNow;}
 internal sealed class Pending(string station,int owner){public string Station=station;public int Owner=owner;public string Progress="Waiting";public TaskCompletionSource<JsonElement> Result=new(TaskCreationOptions.RunContinuationsAsynchronously);}
 readonly ConcurrentDictionary<string,Connection> stations=new(StringComparer.OrdinalIgnoreCase);
 readonly ConcurrentDictionary<Guid,Pending> pending=new();
 public object[] Stations()=>stations.Where(x=>x.Value.Ready&&DateTime.UtcNow-x.Value.Seen<TimeSpan.FromSeconds(35)).Select(x=>(object)new{station=x.Key,simulation=x.Value.Simulation,busy=x.Value.Commands.CurrentCount==0}).ToArray();
 public bool IsReady(string station)=>stations.TryGetValue(station,out var c)&&c.Ready&&DateTime.UtcNow-c.Seen<TimeSpan.FromSeconds(35)&&(!c.Simulation||configuration.GetValue<bool>("PmsHune:AllowSimulation"));
 public string? Progress(Guid id,int owner)=>pending.TryGetValue(id,out var p)&&p.Owner==owner?p.Progress:null;
 public async Task HandleAsync(HttpContext context){
  var expected=configuration["PmsHune:AgentToken"]??"";var supplied=context.Request.Headers["X-Locker-Agent-Token"].ToString();
  if(expected.Length<16||!CryptographicOperations.FixedTimeEquals(SHA256.HashData(Encoding.UTF8.GetBytes(expected)),SHA256.HashData(Encoding.UTF8.GetBytes(supplied)))){context.Response.StatusCode=401;return;}
  var station=context.Request.Query["station"].ToString().Trim().ToLowerInvariant();
  if(!System.Text.RegularExpressions.Regex.IsMatch(station,"^[a-z0-9][a-z0-9._-]{0,63}$")||!context.WebSockets.IsWebSocketRequest){context.Response.StatusCode=400;return;}
  if(stations.ContainsKey(station)){context.Response.StatusCode=409;return;}
  using var socket=await context.WebSockets.AcceptWebSocketAsync();var connection=new Connection(socket);
  if(!stations.TryAdd(station,connection)){await socket.CloseAsync(WebSocketCloseStatus.PolicyViolation,"Duplicate station",CancellationToken.None);return;}
  using var registration=registry.Register(station,context.Connection.RemoteIpAddress,()=>socket.State==WebSocketState.Open);
  try{
   var buffer=new byte[8192];using var message=new MemoryStream();
   while(socket.State==WebSocketState.Open&&!context.RequestAborted.IsCancellationRequested){
    var received=await socket.ReceiveAsync(buffer,context.RequestAborted);if(received.MessageType==WebSocketMessageType.Close)break;if(received.MessageType!=WebSocketMessageType.Text)throw new InvalidOperationException("Text messages required.");
    message.Write(buffer,0,received.Count);if(message.Length>65536)throw new InvalidOperationException("Agent message too large.");if(!received.EndOfMessage)continue;
    using var doc=JsonDocument.Parse(message.ToArray());message.SetLength(0);var root=doc.RootElement;connection.Seen=DateTime.UtcNow;
    var type=root.GetProperty("type").GetString();
    if(type is "hello" or "heartbeat"){connection.Ready=root.GetProperty("ready").GetBoolean()&&root.GetProperty("protocolVersion").GetInt32()==1&&root.TryGetProperty("agentVersion",out var agentVersion)&&Version.TryParse(agentVersion.GetString(),out var parsedVersion)&&parsedVersion>=new Version(2,0,0);connection.Simulation=root.GetProperty("simulation").GetBoolean();continue;}
    if(!root.TryGetProperty("operationId",out var operation)||!Guid.TryParse(operation.GetString(),out var id))continue;
    if(type=="progress"){if(pending.TryGetValue(id,out var p)&&p.Station==station)p.Progress=root.GetProperty("state").GetString()??"Waiting";continue;}
    if(type!="result")continue;
    // Persist and reconcile issue results before ACK; an agent replays unacknowledged results after reconnect.
    var result=operations.Complete(station,id,root);
    if(pending.TryGetValue(id,out var waiter)&&waiter.Station==station)waiter.Result.TrySetResult(result.Clone());
    await Send(connection,new{type="ack",operationId=id},context.RequestAborted);
   }
  }catch(OperationCanceledException){}catch{ /* No command is automatically retried after connection failure. */ }
  finally{stations.TryRemove(station,out _);foreach(var p in pending.Where(x=>x.Value.Station==station))p.Value.Result.TrySetException(new InvalidOperationException("Agent disconnected. Inspect the card before retrying."));}
 }
 static async Task Send(Connection connection,object value,CancellationToken cancellation){var bytes=JsonSerializer.SerializeToUtf8Bytes(value,new JsonSerializerOptions(JsonSerializerDefaults.Web));await connection.Send.WaitAsync(cancellation);try{await connection.Socket.SendAsync(bytes,WebSocketMessageType.Text,true,cancellation);}finally{connection.Send.Release();}}
 public async Task<JsonElement> ExecuteAsync(string station,Guid id,int owner,object command){
  if(!IsReady(station)||!stations.TryGetValue(station,out var connection))throw new InvalidOperationException("HuneLockerAgent is not connected or ready at this station.");
  if(!await connection.Commands.WaitAsync(0))throw new InvalidOperationException("This station is busy.");
  var operation=new Pending(station,owner);if(!pending.TryAdd(id,operation)){connection.Commands.Release();throw new InvalidOperationException("Operation already submitted. Inspect its result; do not write again.");}
  try{await Send(connection,command,CancellationToken.None);return await operation.Result.Task.WaitAsync(TimeSpan.FromSeconds(100));}
  finally{pending.TryRemove(id,out _);connection.Commands.Release();}
 }
 public async Task CancelAsync(Guid id,int owner){if(pending.TryGetValue(id,out var p)&&p.Owner==owner&&stations.TryGetValue(p.Station,out var connection))await Send(connection,new{type="cancel",operationId=id},CancellationToken.None);}
}
