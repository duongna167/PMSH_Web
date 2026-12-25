using System.Data;
using System.Globalization;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Nodes;
using BaseBusiness.util;
using FrontDesk.Controllers;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
namespace FrontDesk.Hune;
public sealed class HuneAgentOperations(IConfiguration configuration,IDataProtectionProvider protection):IHuneAgentResultSink{
 readonly IDataProtector protector=protection.CreateProtector("PMSH.HuneAgent.Operation.v1");
 readonly object completeGate=new();
 static readonly JsonSerializerOptions json=new(JsonSerializerDefaults.Web);
 internal sealed record Payload(FrontDeskController.HuneBatchJob Job,HuneIssueData Issue,string Serial,int OldCardNo,int Owner);
 string HData=>configuration.GetConnectionString("HData")??throw new InvalidOperationException("Server HData connection is not configured.");
 static SqlConnection Pms(){var c=new SqlConnection(DBUtils.GetDBConnectionString());c.Open();return c;}
 public object Start(string station,FrontDeskController.HuneBatchJob job,string serial,int oldCardNo,int owner){
  if(serial.Length==0||serial.Length>32||!serial.All(char.IsAsciiDigit)||oldCardNo<0)throw new InvalidOperationException("Invalid physical card result.");
  using(var pms=Pms())using(var check=pms.CreateCommand()){
   check.CommandText="SELECT COUNT(*) FROM dbo.Reservation r JOIN dbo.HuneRoomMapping m ON m.RoomNo=r.RoomNo AND m.IsActive=1 WHERE r.ID=@id AND r.RoomID>0 AND r.RoomNo=@room AND r.Status IN(0,1,5,6) AND m.LockAddress=@address";
   check.Parameters.AddWithValue("@id",job.ReservationId);check.Parameters.AddWithValue("@room",job.Room);check.Parameters.AddWithValue("@address",job.LockAddress);
   if(Convert.ToInt32(check.ExecuteScalar())!=1)throw new InvalidOperationException("Reservation or room mapping changed. Search and prepare again.");
  }
  using(var eligibility=Pms())job=job with{AddMealCard=Miscellaneous.Services.Implements.MiscellaneousService.HasHuneMealPackage(eligibility,null,job.ReservationId)};
  if(job.AddMealCard){using var c=Pms();using var t=c.BeginTransaction();Miscellaneous.Services.Implements.MiscellaneousService.ValidateHuneMealCard(c,t,job.ReservationId,Miscellaneous.Services.Implements.MiscellaneousService.HuneMealCardId(serial));t.Rollback();}
  var arrival=DateTime.Parse(job.InAt,CultureInfo.InvariantCulture);var departure=DateTime.Parse(job.OutAt,CultureInfo.InvariantCulture);
  if(departure<=arrival||departure<=DateTime.Now)throw new InvalidOperationException("Reservation stay is invalid or expired.");
  string previous;
  using(var vendor=HuneVendorAllocation.Open(HData))using(var get=vendor.CreateCommand()){
   get.CommandText="SELECT RPass FROM dbo.H_Room WHERE RoomAddr=@address";get.Parameters.AddWithValue("@address",job.LockAddress);previous=Convert.ToString(get.ExecuteScalar())?.Trim()??"";
   if(!System.Text.RegularExpressions.Regex.IsMatch(previous,"^[0-9a-fA-F]{1,32}$"))throw new InvalidOperationException("HData room configuration is missing or invalid.");
  }
  string next=previous;if(job.TerminateOld)do{next=Convert.ToHexString(RandomNumberGenerator.GetBytes(3));}while(next==previous||next=="000000"||next=="FFFFFF");
  var issue=new HuneIssueData(0,job.LockAddress,next,arrival,departure,job.Room,job.Guest,job.TerminateOld,job.TerminateOld?previous:null,job.OpenBolt);
  var payload=new Payload(job,issue,serial,oldCardNo,owner);
  using(var c=Pms())using(var insert=c.CreateCommand()){
   insert.CommandText="INSERT dbo.HuneAgentOperation(OperationID,Station,OwnerID,ProtectedPayload,State) VALUES(@id,@station,@owner,@payload,'Preparing')";
   insert.Parameters.AddWithValue("@id",job.OperationId);insert.Parameters.AddWithValue("@station",station);insert.Parameters.AddWithValue("@owner",owner);insert.Parameters.AddWithValue("@payload",protector.Protect(JsonSerializer.Serialize(payload,json)));insert.ExecuteNonQuery();
  }
  // The durable PMS operation is created before allocating; the same operation can never issue twice.
  try{
  using(var c=Pms())using(var tx=c.BeginTransaction()){
   SmcHuneCardIntegration.Prepare(c,tx,SmcHuneCardIntegration.Database(configuration),job,serial,owner);
   tx.Commit();
  }
  int number=HuneVendorAllocation.Reserve(HData,job.OperationId,serial,job.Room);
  issue=issue with{CardNo=number};payload=payload with{Issue=issue};
  using(var c=Pms())using(var update=c.CreateCommand()){
   update.CommandText="UPDATE dbo.HuneAgentOperation SET ProtectedPayload=@payload,State='Prepared',UpdatedAt=SYSDATETIME() WHERE OperationID=@id";update.Parameters.AddWithValue("@payload",protector.Protect(JsonSerializer.Serialize(payload,json)));update.Parameters.AddWithValue("@id",job.OperationId);update.ExecuteNonQuery();
  }
  HuneVendorAllocation.StartWrite(HData,job.OperationId);
  return new{type="command",protocolVersion=1,operationId=job.OperationId,propertyId=0,command="IssueCard",expectedCardSn=serial,oldCardNo,cardNo=number,roomPass=next,rooms=new[]{job.LockAddress},inAt=arrival,outAt=departure,alwaysOpen=false,openBolt=job.OpenBolt,terminateOld=job.TerminateOld,expiresAt=DateTime.UtcNow.AddSeconds(45)};
  }catch{
   // Start has not returned a native command yet; no encoder could have written this operation.
   using var c=Pms();using var cancel=c.CreateCommand();
   cancel.CommandText="EXEC "+SmcHuneCardIntegration.Database(configuration)+".dbo.spSmcCancelCardReplacement @id; UPDATE dbo.HuneAgentOperation SET State='FailedNoChange',UpdatedAt=SYSDATETIME() WHERE OperationID=@id";
   cancel.Parameters.AddWithValue("@id",job.OperationId);cancel.ExecuteNonQuery();throw;
  }
 }
 public JsonElement Complete(string station,Guid id,JsonElement agentResult){
  lock(completeGate){
   string? encrypted=null,stored=null;string state="";
   using(var c=Pms())using(var get=c.CreateCommand()){
    get.CommandText="SELECT ProtectedPayload,State,ResultJson FROM dbo.HuneAgentOperation WHERE OperationID=@id AND Station=@station";get.Parameters.AddWithValue("@id",id);get.Parameters.AddWithValue("@station",station);
    using var row=get.ExecuteReader();if(row.Read()){encrypted=row.GetString(0);state=row.GetString(1);stored=row.IsDBNull(2)?null:row.GetString(2);}
   }
   if(encrypted==null)return agentResult.Clone(); // Read-only command; no reservation or vendor writes.
   if(state=="Completed"&&stored!=null)return JsonSerializer.Deserialize<JsonElement>(stored);
   var payload=JsonSerializer.Deserialize<Payload>(protector.Unprotect(encrypted),json)!;
   var outcome=agentResult.GetProperty("outcome").GetString();
   DateTime physicalExpiry=default;
   bool verified=outcome=="Verified"&&agentResult.TryGetProperty("readbackVerified",out var proof)&&proof.ValueKind==JsonValueKind.True
    &&agentResult.TryGetProperty("keyExpiresAt",out var keyExpiry)&&keyExpiry.TryGetDateTime(out physicalExpiry)
    &&physicalExpiry<=payload.Issue.OutAt&&physicalExpiry>payload.Issue.InAt
    &&agentResult.TryGetProperty("cardSn",out var sn)&&sn.GetString()==payload.Serial&&agentResult.TryGetProperty("cardNo",out var no)&&no.GetInt32()==payload.Issue.CardNo;
   // Keep a durable copy before reconciliation. If either database is unavailable, no ACK is sent.
   Store(id,"Reconciling",agentResult.GetRawText());
   if(!HuneVendorAllocation.Finish(HData,id,verified,payload.Issue,payload.OldCardNo))throw new InvalidOperationException("Vendor reconciliation pending. Keep card for inspection.");
   var result=JsonNode.Parse(agentResult.GetRawText())!.AsObject();
   if(verified){var saved=FrontDeskController.SaveHuneAgentKey(payload.Job,new(id,payload.Serial,payload.Issue.CardNo),payload.Owner,SmcHuneCardIntegration.Database(configuration),physicalExpiry);result["saved"]=JsonSerializer.SerializeToNode(saved,json);}
   else if(outcome=="FailedNoChange"){
    using var c=Pms();using var cancel=c.CreateCommand();cancel.CommandText="EXEC "+SmcHuneCardIntegration.Database(configuration)+".dbo.spSmcCancelCardReplacement @id";cancel.Parameters.AddWithValue("@id",id);cancel.ExecuteNonQuery();
   }
   else if(outcome=="Verified"){result["outcome"]="Unknown";result["message"]="Agent result did not match the allocated card. Keep card for inspection.";}
   var text=result.ToJsonString();Store(id,verified||outcome=="FailedNoChange"?"Completed":"ReconcileRequired",text);return JsonSerializer.Deserialize<JsonElement>(text);
  }
 }
 static void Store(Guid id,string state,string result){using var c=Pms();using var save=c.CreateCommand();save.CommandText="UPDATE dbo.HuneAgentOperation SET State=@state,ResultJson=@result,UpdatedAt=SYSDATETIME() WHERE OperationID=@id";save.Parameters.AddWithValue("@id",id);save.Parameters.AddWithValue("@state",state);save.Parameters.AddWithValue("@result",result);save.ExecuteNonQuery();}
 public object? Status(Guid id,int owner){using var c=Pms();using var get=c.CreateCommand();get.CommandText="SELECT State,ResultJson FROM dbo.HuneAgentOperation WHERE OperationID=@id AND OwnerID=@owner";get.Parameters.AddWithValue("@id",id);get.Parameters.AddWithValue("@owner",owner);using var row=get.ExecuteReader();if(!row.Read())return null;return new{state=row.GetString(0),result=row.IsDBNull(1)?(JsonElement?)null:JsonSerializer.Deserialize<JsonElement>(row.GetString(1))};}
}
