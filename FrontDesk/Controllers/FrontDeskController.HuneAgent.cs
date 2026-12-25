using BaseBusiness.Auth;
using FrontDesk.Hune;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using System.Text.Json;
namespace FrontDesk.Controllers;
public partial class FrontDeskController{
 public sealed record HuneAgentRead(string Station,Guid OperationId,string PreviousSerial="",bool Wait=false);
 public sealed record HuneAgentIssue(string Station,Guid OperationId,string Serial,int OldCardNo);
 public sealed record HuneAgentCancel(Guid OperationId);
 HuneAgentBroker AgentBroker=>HttpContext.RequestServices.GetRequiredService<HuneAgentBroker>();
 HuneAgentOperations AgentOperations=>HttpContext.RequestServices.GetRequiredService<HuneAgentOperations>();
 [HttpGet,RequireFunction("fo_HuneKeyRoom_web")]
 public IActionResult GetHuneAgentStations()=>Json(AgentBroker.Stations());
 [HttpGet,RequireFunction("fo_HuneKeyRoom_web")]
 public IActionResult GetHuneAgentProgress(Guid operationId)=>Json(new{progress=AgentBroker.Progress(operationId,HttpContext.Session.GetInt32("UserID")!.Value),operation=AgentOperations.Status(operationId,HttpContext.Session.GetInt32("UserID")!.Value)});
 [HttpPost,ValidateAntiForgeryToken,RequireFunction("fo_HuneKeyRoom_web")]
 public async Task<IActionResult> ReadHuneAgentCard([FromBody] HuneAgentRead request){
  if(request.OperationId==Guid.Empty||string.IsNullOrWhiteSpace(request.Station))return BadRequest(new{message="Select a connected Hune station."});
  try{
   var result=await AgentBroker.ExecuteAsync(request.Station,request.OperationId,HttpContext.Session.GetInt32("UserID")!.Value,new{type="command",protocolVersion=1,operationId=request.OperationId,propertyId=0,command=request.Wait?"WaitForCard":"ReadCard",previousSerial=request.PreviousSerial,expiresAt=DateTime.UtcNow.AddSeconds(request.Wait?60:10)});
   var response=JsonSerializer.SerializeToNode(result)!.AsObject();
   if(result.TryGetProperty("outcome",out var outcome)&&outcome.GetString()=="Read"&&result.TryGetProperty("cardSn",out var serial)){
    try{response["cardId"]=Miscellaneous.Services.Implements.MiscellaneousService.HuneMealCardId(serial.GetString()??"");}
    catch(Miscellaneous.Services.Implements.HuneMealCardException){response["cardId"]=null;}
   }
   return Json(response);
  }
  catch{return BadRequest(new{message="Cannot complete the card read. Check HuneLockerAgent and the encoder connection."});}
 }
 [HttpPost,ValidateAntiForgeryToken,RequireFunction("fo_HuneKeyRoom_web")]
 public async Task<IActionResult> IssueHuneAgentKey([FromBody] HuneAgentIssue request){
  var raw=HttpContext.Session.GetString("HuneJob:"+request.OperationId);if(raw==null)return BadRequest(new{message="Prepare the reservation key again before issuing."});
  var job=JsonSerializer.Deserialize<HuneBatchJob>(raw)!;
  if(!AgentBroker.IsReady(request.Station))return BadRequest(new{message="HuneLockerAgent is not connected or ready at this station."});
  try{
   int owner=HttpContext.Session.GetInt32("UserID")!.Value;
   var command=AgentOperations.Start(request.Station,job,request.Serial,request.OldCardNo,owner);
   return Json(await AgentBroker.ExecuteAsync(request.Station,job.OperationId,owner,command));
  }catch(Microsoft.Data.SqlClient.SqlException error) when(error.Number==51000){return BadRequest(new{message=error.Message});}
  catch(Miscellaneous.Services.Implements.HuneMealCardException error){return BadRequest(new{message=error.Message+" No room key was written."});}
  catch{return BadRequest(new{message="The key operation could not be confirmed. Inspect the card and check operation status; do not write again automatically."});}
 }
 [HttpPost,ValidateAntiForgeryToken,RequireFunction("fo_HuneKeyRoom_web")]
 public async Task<IActionResult> CancelHuneAgentOperation([FromBody] HuneAgentCancel request){await AgentBroker.CancelAsync(request.OperationId,HttpContext.Session.GetInt32("UserID")!.Value);return Json(new{ok=true});}
}
