using System.Text.Json;
namespace HuneLockerAgent;
internal static class HuneAgentSelfChecks{
 public static async Task Run(){
  var directory=Path.Combine(Path.GetTempPath(),"pmsh-hune-tests-"+Guid.NewGuid().ToString("N"));Directory.CreateDirectory(directory);
  var journal=new CommandJournal(Path.Combine(directory,"journal.json"));var fake=new Fake();var executor=new CommandExecutor(fake,journal);
  void Assert(bool condition,string message){if(!condition)throw new Exception(message);Console.WriteLine("PASS "+message);}
  object Command(Guid id,int old=0,string serial="1234",DateTime? expires=null)=>new{type="command",operationId=id,protocolVersion=1,command="IssueCard",expectedCardSn=serial,oldCardNo=old,cardNo=100,roomPass="123456",rooms=new[]{"01010101300"},inAt=DateTime.Now,outAt=DateTime.Now.AddDays(1),openBolt=false,terminateOld=false,expiresAt=expires??DateTime.UtcNow.AddMinutes(1)};
  async Task<string?> Issue(object command,Guid id){var e=new CommandJournal.Entry{OperationId=id,Command="IssueCard"};journal.Save(e);fake.BeforeWrite=()=>Assert(journal.Get(id)?.Stage==CommandJournal.Writing,"journal saved before SDK write");return (await executor.ExecuteAsync(JsonSerializer.SerializeToElement(command),e))["outcome"]?.GetValue<string>();}
  var id=Guid.NewGuid();Assert(await Issue(Command(id),id)=="Verified"&&fake.Writes==1,"successful issue verifies readback");
  id=Guid.NewGuid();Assert(await Issue(Command(id,100,"OTHER"),id)=="FailedNoChange"&&fake.Writes==1,"changed serial blocks write");
  id=Guid.NewGuid();Assert(await Issue(Command(id,999),id)=="FailedNoChange"&&fake.Writes==1,"changed card number blocks write");
  id=Guid.NewGuid();Assert(await Issue(Command(id,100,expires:DateTime.UtcNow.AddSeconds(-1)),id)=="FailedNoChange"&&fake.Writes==1,"expired command blocks write");
  id=Guid.NewGuid();executor.Cancel(id);Assert(await Issue(Command(id,100),id)=="FailedNoChange"&&fake.Writes==1,"cancelled command blocks write");
  fake.FailVerification=true;id=Guid.NewGuid();Assert(await Issue(Command(id,100),id)=="Unknown"&&fake.Writes==2,"unverified write stays unknown; no automatic second write");
  var replay=new CommandJournal(Path.Combine(directory,"journal.json"));Assert(replay.Get(id)?.Stage==CommandJournal.Writing,"writing journal survives restart");
  var readId=Guid.NewGuid();var entry=new CommandJournal.Entry{OperationId=readId,Command="WaitForCard"};executor.Cancel(readId);var read=await executor.ExecuteAsync(JsonSerializer.SerializeToElement(new{previousSerial="1234",expiresAt=DateTime.UtcNow.AddSeconds(60)}),entry);Assert(read["outcome"]?.GetValue<string>()=="FailedNoChange","waiting for card can be cancelled without writing");
  Assert(AgentServerOptions.Identity("http://localhost:5012/")==AgentServerOptions.Identity("http://LOCALHOST:5012"),"server identity ignores casing and trailing slash");
  Assert(AgentServerOptions.Identity("http://localhost:5012")!=AgentServerOptions.Identity("http://localhost:8022"),"different server ports remain separate identities");
  var journal2=new CommandJournal(Path.Combine(directory,"server2-journal.json"));var fake2=new Fake();var executor2=new CommandExecutor(fake2,journal2);
  var shared=Guid.NewGuid();var waitingEntry=new CommandJournal.Entry{OperationId=shared,Command="WaitForCard"};
  var waiting=executor.ExecuteAsync(JsonSerializer.SerializeToElement(new{previousSerial="1234",expiresAt=DateTime.UtcNow.AddSeconds(60)}),waitingEntry);
  var secondEntry=new CommandJournal.Entry{OperationId=shared,Command="IssueCard"};journal2.Save(secondEntry);
  var blocked=await executor2.ExecuteAsync(JsonSerializer.SerializeToElement(Command(shared)),secondEntry);
  Assert(blocked["outcome"]?.GetValue<string>()=="FailedNoChange"&&fake2.Writes==0,"second server cannot use encoder while first server is waiting");
  executor.Cancel(shared);await waiting;
  var independent=await executor2.ExecuteAsync(JsonSerializer.SerializeToElement(Command(shared)),secondEntry);
  Assert(independent["outcome"]?.GetValue<string>()=="Verified"&&fake2.Writes==1,"same operation ID on another server uses independent cancellation and journal");
  Console.WriteLine("No physical card or database was accessed. Test journal: "+directory);
 }
 private sealed class Fake:IHuneDevice{
  public bool Ready=>true;public string Message=>"test";public int Writes;public bool FailVerification;public Action? BeforeWrite;int number;
  public CardReadResult ReadCard()=>new(0,"1234","1234",number,"test");
  public int KeyCard(KeyCardRequest request){BeforeWrite?.Invoke();Writes++;number=request.CardNo;return 0;}
  public bool Verify(CardReadResult card,KeyCardRequest request)=>!FailVerification&&card.CardNo==request.CardNo;
 }
}
