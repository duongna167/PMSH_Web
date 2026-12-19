using System.Collections.Concurrent;
using System.Net.WebSockets;
using System.Security.Claims;
using System.Text;
using System.Text.Json;
using CardReaderAgent;
using Billing.Services.Implements;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;

static void Check(bool condition, string message) { if (!condition) throw new Exception(message); }
static async Task Until(Func<bool> test, string label)
{
    var end = DateTime.UtcNow.AddSeconds(6);
    while (!test()) { if (DateTime.UtcNow > end) throw new Exception("Timeout: " + label); await Task.Delay(30); }
}
static async Task<(WebApplication App, string Url)> Host(int kind)
{
    var builder = WebApplication.CreateBuilder(); builder.Logging.ClearProviders(); builder.WebHost.UseUrls("http://127.0.0.1:0");
    var app = builder.Build(); app.UseWebSockets();
    var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string,string?> { ["PmsCardReader:AgentToken"]="test", ["CardReader:AgentToken"]="test" }).Build();
    if (kind == 1)
    {
        var broker = new WebApp.Services.CardReaderSocketBroker(config, new WebApp.Services.StationDiscoveryRegistry());
        app.Use(async (context, next) => { context.User = new ClaimsPrincipal(new ClaimsIdentity(new[] { new Claim(ClaimTypes.Name,"smoke") },"test")); await next(); });
        app.Map("/card-reader/ws", broker.HandleAsync);
    }
    else if (kind == 2)
    {
        app.Map("/card-reader/ws", async (HttpContext context) =>
        {
            using var socket = await context.WebSockets.AcceptWebSocketAsync();
            await WebUI.Common.SmcCardReaderBroker.Agent("test-station", socket);
        });
        app.Map("/listen", async (HttpContext context) =>
        {
            using var socket = await context.WebSockets.AcceptWebSocketAsync();
            await WebUI.Common.SmcCardReaderBroker.Browser("test-station", socket);
        });
    }
    else
    {
        var broker = new PmsCardReaderBroker(config);
        app.Map("/card-reader/ws", broker.HandleAsync);
        app.Map("/listen", (HttpContext context) => broker.SubscribeAsync(context,"test-station"));
    }
    await app.StartAsync();
    return (app, app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!.Addresses.Single());
}

var hosts = new List<(WebApplication App,string Url)>();
DeploymentChecks.VerifySource();
await BrowserLaunchChecks.RunAsync();
await LoginStationChecks.RunAsync();
if (args.Contains("--verify-builds")) DeploymentChecks.VerifyBuilds();
var testTime=DateTimeOffset.UtcNow;
var tiedOwnership=new ReaderOwnership(()=>testTime);
var tieFocus=testTime.ToUnixTimeMilliseconds(); var tieA=Guid.NewGuid().ToString("N"); var tieB=Guid.NewGuid().ToString("N");
tiedOwnership.Claim("PMS",tieA,tieFocus); tiedOwnership.Claim("POS",tieB,tieFocus);
Check(tiedOwnership.Current()?.Target=="PMS","same-millisecond heartbeat must not steal current owner");
tiedOwnership.Release("PMS",tieA); tiedOwnership.Claim("POS",tieB,tieFocus);
Check(tiedOwnership.Current()?.Target=="POS","equal-timestamp claim must work after release");
using var shutdown = new CancellationTokenSource();
var clients = new List<Browser>(); Task? serviceTask = null;
try
{
    hosts.Add(await Host(0)); hosts.Add(await Host(1)); hosts.Add(await Host(2));
    var options = new AgentOptions { StationId="test-station", OpenBrowserOnStart=false,
        Targets = hosts.Select((h,i)=>new ReaderTarget { Name=new[]{"PMS","SMC","POS"}[i],ServerUrl=h.Url,AgentToken="test" }).ToList() };
    options.Targets.Add(new ReaderTarget { Name="OFFLINE",ServerUrl="http://127.0.0.1:1",AgentToken="test" });
    var service = new SharedReaderService(options); serviceTask = service.RunConnectionsAsync(shutdown.Token);
    clients.Add(await Browser.Open(hosts[0].Url+"/listen"));
    clients.Add(await Browser.Open(hosts[0].Url+"/listen"));
    clients.Add(await Browser.Open(hosts[1].Url+"/card-reader/ws?role=browser&station=test-station"));
    clients.Add(await Browser.Open(hosts[2].Url+"/listen"));
    await Until(()=>AgentLog.ConnectedTargets.Count>=3,"all healthy targets connect while fourth is offline");
    await service.PublishAsync(new {type="status",connected=true,message="test reader ready"},shutdown.Token);
    await Until(()=>clients.All(c=>c.Ready),"status fanout");
    await Task.Delay(100);
    Check(clients.All(c=>c.LastConnected),"an old connection snapshot overwrote the latest ready status");
    async Task Scan() => await service.PublishAsync(new {type="card",cardNumber="14643684"},shutdown.Token);
    var focus=DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
    await Scan(); await Task.Delay(100); Check(clients.Sum(c=>c.Cards.Count)==0,"no owner must drop scan");
    await clients[0].Claim(focus,fragment:true); await Until(()=>service.ActiveOwner?.Target=="PMS","PMS lease"); await Scan();
    await Until(()=>clients[0].Cards.Count==1,"PMS gets first scan");
    Check(clients.Skip(1).All(c=>c.Cards.Count==0),"scan leaked to inactive clients");
    await clients[2].Claim(focus+10); await Until(()=>service.ActiveOwner?.Target=="SMC","SMC lease"); await Scan(); await Until(()=>clients[2].Cards.Count==1,"SMC focus handoff");
    await clients[0].Claim(focus); await Task.Delay(150); await Scan(); await Until(()=>clients[2].Cards.Count==2,"old heartbeat cannot steal newer focus");
    Check(clients[0].Cards.Count==1,"stale focus stole reader");
    var firstClient=service.ActiveOwner?.Client;
    await clients[1].Claim(focus+20); await Until(()=>service.ActiveOwner?.Target=="PMS" && service.ActiveOwner?.Client!=firstClient,"second PMS tab lease"); await Scan(); await Until(()=>clients[1].Cards.Count==1,"second tab on same web");
    Check(clients[0].Cards.Count==1,"same-server tab isolation failed");
    await clients[3].Claim(focus+30); await Until(()=>service.ActiveOwner?.Target=="POS","POS lease"); await Scan(); await Until(()=>clients[3].Cards.Count==1,"POS target");
    await clients[3].Release(); await Until(()=>service.ActiveOwner==null,"release"); var count=clients.Sum(c=>c.Cards.Count); await Scan(); await Task.Delay(100);
    Check(clients.Sum(c=>c.Cards.Count)==count,"released reader still delivered scan");
    await clients[0].Claim(focus+40); await Until(()=>service.ActiveOwner?.Target=="PMS","lease before expiry"); await Task.Delay(4400); await Scan(); await Task.Delay(100);
    Check(clients.Sum(c=>c.Cards.Count)==count,"expired lease still delivered scan");
    await clients[2].Claim(DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()); await Until(()=>service.ActiveOwner?.Target=="SMC","lease before disconnect"); await clients[2].Close(); await Until(()=>service.ActiveOwner==null,"disconnect release"); await Scan();
    Check(clients.Sum(c=>c.Cards.Count)==count,"closed browser still owns reader");
    Check(clients.SelectMany(c=>c.Cards).Select(c=>c.GetProperty("scanId").GetString()).Distinct().Count()==count,"scan ids must be unique");
    Console.WriteLine("PASS: real WebSocket brokers, fragmented controls, server-bound browser identity, PMS/SMC/POS routing, same-web tabs, stale focus, release, expiry, disconnect, offline target, unique scans.");
}
finally
{
    shutdown.Cancel(); foreach(var client in clients) await client.DisposeAsync();
    if(serviceTask!=null) try { await serviceTask; } catch(OperationCanceledException) { }
    foreach(var host in hosts) { await host.App.StopAsync(); await host.App.DisposeAsync(); }
}

sealed class Browser : IAsyncDisposable
{
    public ClientWebSocket Socket {get;} = new();
    public ConcurrentQueue<JsonElement> Cards {get;}=new(); public bool Ready; public bool LastConnected;
    private Task? receiving;
    public static async Task<Browser> Open(string uri)
    {
        var client=new Browser(); client.Socket.Options.SetRequestHeader("Origin", new Uri(uri).GetLeftPart(UriPartial.Authority));
        await client.Socket.ConnectAsync(new Uri(uri.Replace("http://","ws://")),CancellationToken.None);
        client.receiving=client.Receive(); return client;
    }
    private async Task Receive()
    {
        var buffer=new byte[8192]; using var frame=new MemoryStream();
        try { while(Socket.State==WebSocketState.Open) {
            var result=await Socket.ReceiveAsync(buffer,CancellationToken.None); if(result.MessageType!=WebSocketMessageType.Text) break;
            frame.Write(buffer,0,result.Count); if(!result.EndOfMessage) continue;
            using var doc=JsonDocument.Parse(frame.ToArray()); frame.SetLength(0); var root=doc.RootElement;
            if(root.GetProperty("type").GetString()=="card") Cards.Enqueue(root.Clone());
            if(root.TryGetProperty("connected",out var value)) { LastConnected=value.ValueKind==JsonValueKind.True; if(LastConnected) Ready=true; }
        }} catch(Exception ex) when(ex is WebSocketException or ObjectDisposedException or OperationCanceledException) { }
    }
    public async Task Claim(long focus,bool fragment=false)
    {
        var bytes=Encoding.UTF8.GetBytes(JsonSerializer.Serialize(new {type="reader-claim",focusedAt=focus,clientId=Guid.NewGuid().ToString("N")}));
        if(fragment) { await Socket.SendAsync(bytes.AsMemory(0,8),WebSocketMessageType.Text,false,CancellationToken.None); await Socket.SendAsync(bytes.AsMemory(8),WebSocketMessageType.Text,true,CancellationToken.None); }
        else await Socket.SendAsync(bytes,WebSocketMessageType.Text,true,CancellationToken.None);
    }
    public Task Release()=>Socket.SendAsync(Encoding.UTF8.GetBytes("{\"type\":\"reader-release\"}"),WebSocketMessageType.Text,true,CancellationToken.None);
    public Task Close() { Socket.Abort(); return Task.CompletedTask; }
    public async ValueTask DisposeAsync() { Socket.Abort(); if(receiving!=null) await receiving; Socket.Dispose(); }
}

namespace CardReaderAgent
{
    internal static class AgentLog
    {
        public static ConcurrentDictionary<string,bool> ConnectedTargets=new();
        public static void Info(string message) { if(message.StartsWith("Đã kết nối ")) ConnectedTargets.TryAdd(message,true); if(message.StartsWith("Reader owner:")) Console.WriteLine(message); }
        public static void Error(string message) { }
    }
}
