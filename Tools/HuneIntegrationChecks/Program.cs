using System.Net.WebSockets;
using System.Text.Json;
using FrontDesk.Hune;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
var token="change-me-locker-agent-token";var config=new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string,string?>{{"PmsHune:AgentToken",token},{"PmsHune:AllowSimulation","true"}}).Build();
var sink=new TestSink();var broker=new HuneAgentBroker(config,sink);
var builder=WebApplication.CreateBuilder(args);builder.Logging.ClearProviders();builder.WebHost.UseUrls("http://127.0.0.1:0");var app=builder.Build();app.UseWebSockets();app.Map("/locker-device/ws",broker.HandleAsync);await app.StartAsync();
var address=app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!.Addresses.Single().Replace("http://","ws://")+"/locker-device/ws?station=checks";
void Assert(bool value,string message){if(!value)throw new Exception(message);Console.WriteLine("PASS "+message);}
using(var denied=new ClientWebSocket()){denied.Options.SetRequestHeader("X-Locker-Agent-Token","wrong");bool rejected=false;try{await denied.ConnectAsync(new Uri(address),CancellationToken.None);}catch(WebSocketException){rejected=true;}Assert(rejected,"incorrect token rejected");}
using var agent=new ClientWebSocket();agent.Options.SetRequestHeader("X-Locker-Agent-Token",token);await agent.ConnectAsync(new Uri(address),CancellationToken.None);
async Task Send(object value)=>await agent.SendAsync(JsonSerializer.SerializeToUtf8Bytes(value),WebSocketMessageType.Text,true,CancellationToken.None);
async Task<JsonElement> Receive(){var bytes=new byte[8192];var read=await agent.ReceiveAsync(bytes,CancellationToken.None);return JsonSerializer.Deserialize<JsonElement>(bytes.AsSpan(0,read.Count));}
await Send(new{type="hello",protocolVersion=1,agentVersion="2.0.0",ready=true,simulation=true,busy=false});for(int i=0;i<50&&!broker.IsReady("checks");i++)await Task.Delay(20);Assert(broker.IsReady("checks"),"authenticated station connects");
using(var duplicate=new ClientWebSocket()){duplicate.Options.SetRequestHeader("X-Locker-Agent-Token",token);bool rejected=false;try{await duplicate.ConnectAsync(new Uri(address),CancellationToken.None);}catch(WebSocketException){rejected=true;}Assert(rejected,"duplicate station rejected");}
var id=Guid.NewGuid();var operation=broker.ExecuteAsync("checks",id,7,new{type="command",protocolVersion=1,operationId=id,command="ReadCard"});var command=await Receive();Assert(command.GetProperty("operationId").GetGuid()==id,"PMS command routed to selected station");
await Send(new{type="progress",operationId=id,state="Detected"});await Task.Delay(50);Assert(broker.Progress(id,7)=="Detected"&&broker.Progress(id,8)==null,"progress is scoped to operation owner");
bool busy=false;try{await broker.ExecuteAsync("checks",Guid.NewGuid(),8,new{});}catch(InvalidOperationException){busy=true;}Assert(busy,"concurrent station command rejected");
await Send(new{type="result",operationId=id,outcome="Read",cardSn="1234",cardNo=100});var result=await operation;var ack=await Receive();Assert(result.GetProperty("cardSn").GetString()=="1234"&&ack.GetProperty("type").GetString()=="ack"&&sink.Completed==1,"result is processed before ACK");
var next=Guid.NewGuid();var disconnected=broker.ExecuteAsync("checks",next,7,new{type="command",operationId=next});await Receive();agent.Abort();bool stopped=false;try{await disconnected.WaitAsync(TimeSpan.FromSeconds(3));}catch{stopped=true;}Assert(stopped,"disconnect fails pending operation without automatic resend");
await app.StopAsync();Console.WriteLine("No physical card, production agent or database accessed.");
sealed class TestSink:IHuneAgentResultSink{public int Completed;public JsonElement Complete(string station,Guid id,JsonElement result){Completed++;return result.Clone();}}
