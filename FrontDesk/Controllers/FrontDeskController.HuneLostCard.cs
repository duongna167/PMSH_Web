using BaseBusiness.Auth;
using BaseBusiness.util;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Http;
using Microsoft.Data.SqlClient;
using System.Data;

namespace FrontDesk.Controllers;
public partial class FrontDeskController
{
 public sealed record HuneLostCardRequest(long IssueId);
 [HttpGet,RequireFunction("fo_HuneKeyRoom_web")]
 public IActionResult GetHuneLostCard(int reservationId){
  using var connection=new SqlConnection(DBUtils.GetDBConnectionString());connection.Open();using var command=connection.CreateCommand();
  command.CommandText=@"SELECT k.ID,k.ReservationID,k.RoomNo,k.Serial,k.CardNo,k.IssuedAt,k.OutAt,
 (SELECT COUNT(DISTINCT other.Serial) FROM dbo.HuneReservationKeyIssue other WHERE other.CardNo=k.CardNo AND other.Serial<>k.Serial AND other.OutAt>SYSDATETIME()) AS OtherCards
 FROM dbo.HuneReservationKeyIssue k JOIN dbo.Reservation r ON r.ID=k.ReservationID
 WHERE k.ReservationID=@id AND k.ID=(SELECT MAX(sameCard.ID) FROM dbo.HuneReservationKeyIssue sameCard WHERE sameCard.ReservationID=k.ReservationID AND sameCard.Serial=k.Serial AND sameCard.CardNo=k.CardNo)
 ORDER BY k.ID DESC";
  command.Parameters.Add("@id",SqlDbType.Int).Value=reservationId;using var reader=command.ExecuteReader();var cards=new List<object>();
  while(reader.Read())cards.Add(new{issueId=reader.GetInt64(0),reservationId=reader.GetInt32(1),room=reader.GetString(2),serial=reader.GetString(3),cardNo=reader.GetInt32(4),issuedAt=reader.GetDateTime(5),expiresAt=reader.GetDateTime(6),sharedCardNo=reader.GetInt32(7)>0});
  if(cards.Count==0)return BadRequest(new{message="No issued key is recorded for this guest. Identify the lost card in HUNELOCK before reporting it."});
  return Json(new{cards});
 }
 [HttpPost,ValidateAntiForgeryToken,RequireFunction("fo_HuneKeyRoom_web")]
 public IActionResult ReportHuneLostCard([FromBody] HuneLostCardRequest request){
  using var connection=new SqlConnection(DBUtils.GetDBConnectionString());connection.Open();using var transaction=connection.BeginTransaction(IsolationLevel.Serializable);
  using var command=connection.CreateCommand();command.Transaction=transaction;
  command.CommandText=@"DECLARE @serial nvarchar(32),@card int,@room nvarchar(50),@reservation int,@state nvarchar(40)=N'PendingLockUpdate';
 SELECT @serial=Serial,@card=CardNo,@room=RoomNo,@reservation=ReservationID FROM dbo.HuneReservationKeyIssue WITH(UPDLOCK,HOLDLOCK) WHERE ID=@issue;
 IF @card IS NULL THROW 50000,'Issued card was not found.',1;
 IF EXISTS(SELECT 1 FROM dbo.HuneReservationKeyIssue WHERE CardNo=@card AND Serial<>@serial AND OutAt>SYSDATETIME()) SET @state=N'NeedsReviewDuplicateCardNo';
 IF NOT EXISTS(SELECT 1 FROM dbo.HuneLostCardReport WITH(UPDLOCK,HOLDLOCK) WHERE IssueID=@issue)
 INSERT dbo.HuneLostCardReport(ID,IssueID,ReservationID,RoomNo,Serial,CardNo,State,ReportedAt,UserID)
 VALUES(NEWID(),@issue,@reservation,@room,@serial,@card,@state,SYSDATETIME(),@user);
 SELECT State,CardNo,Serial,RoomNo FROM dbo.HuneLostCardReport WHERE IssueID=@issue;";
  command.Parameters.Add("@issue",SqlDbType.BigInt).Value=request.IssueId;command.Parameters.Add("@user",SqlDbType.Int).Value=HttpContext.Session.GetInt32("UserID")??0;
  string state,serial,room;int card;using(var reader=command.ExecuteReader()){if(!reader.Read())throw new InvalidOperationException("Cannot save lost card report.");state=reader.GetString(0);card=reader.GetInt32(1);serial=reader.GetString(2);room=reader.GetString(3);}
  transaction.Commit();
  return Json(new{state,cardNo=card,serial,room,lockUpdated=false,message=state=="NeedsReviewDuplicateCardNo"
   ?"Lost report saved for review. This CardNo is shared by different physical cards. Do not blacklist this number until the other cards are identified and reissued. No lock was changed."
   :"Lost report saved. The lost card is NOT blocked yet. In HUNELOCK, create an Add-Blacklist Card for this CardNo, then take it to the room lock. Issue the replacement with Terminate old card OFF. Confirm the lock supports blacklist and test both the lost and roommate cards."});
 }
}
