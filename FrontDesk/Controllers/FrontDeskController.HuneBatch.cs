using BaseBusiness.Auth;
using BaseBusiness.util;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Http;
using Microsoft.Data.SqlClient;
using System.Data;
using System.Globalization;
using System.Text.Json;
using FrontDesk.Hune;
using Microsoft.Extensions.DependencyInjection;

namespace FrontDesk.Controllers;
public partial class FrontDeskController
{
    [HttpGet,RequireFunction("fo_HuneKeyRoom_web")]
    public IActionResult GetHuneRoomMappings(){
        using var connection=new SqlConnection(DBUtils.GetDBConnectionString());connection.Open();
        using var command=connection.CreateCommand();command.CommandText="SELECT RoomNo,LockAddress FROM dbo.HuneRoomMapping WHERE IsActive=1";
        using var reader=command.ExecuteReader();var mappings=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        while(reader.Read())mappings[reader.GetString(0)]=reader.GetString(1);
        return Json(mappings);
    }
    public sealed record HuneBatchSelection(int[] ReservationIds,bool TerminateOld=false,bool OpenBolt=false,bool ReplaceExistingCard=false);
    public sealed record HuneBatchJob(Guid OperationId,int ReservationId,string Room,string Guest,string InAt,string OutAt,bool TerminateOld=false,bool OpenBolt=false,string LockAddress="",string ReplaceCardCode="",bool AddMealCard=false,string UserName="");
    public sealed record HuneBatchResult(Guid OperationId,string Serial,int CardNo);
    private static DateTime HuneStayTime(DateTime date,string time) =>
        TimeSpan.TryParse(time,CultureInfo.InvariantCulture,out var clock) && clock>=TimeSpan.Zero && clock<TimeSpan.FromDays(1) ? date.Date.Add(clock) : date;

    [HttpPost,ValidateAntiForgeryToken,RequireFunction("fo_HuneKeyRoom_web")]
    public IActionResult PrepareHuneKeyBatch([FromBody] HuneBatchSelection selection)
    {
        if(selection==null)return BadRequest(new{message="Select guests before preparing keys."});
        var ids=selection.ReservationIds?.Distinct().ToArray() ?? [];
        if(ids.Length==0 || ids.Length>200)return BadRequest(new{message="Select between 1 and 200 guests."});
        using var connection=new SqlConnection(DBUtils.GetDBConnectionString());connection.Open();
        var jobs=new List<HuneBatchJob>();
        foreach(var id in ids){
            using var command=connection.CreateCommand();command.CommandText="SELECT r.RoomNo,r.LastName,r.ArrivalDate,r.DepartureDate,r.ETA,r.ETD,r.Status,r.RoomID,m.LockAddress FROM dbo.Reservation r LEFT JOIN dbo.HuneRoomMapping m ON m.RoomNo=r.RoomNo AND m.IsActive=1 WHERE r.ID=@id";
            command.Parameters.Add("@id",SqlDbType.Int).Value=id;
            using var row=command.ExecuteReader();
            if(!row.Read())return BadRequest(new{message=$"Reservation {id} was not found."});
            var room=Convert.ToString(row[0])?.Trim()??"";
            if(room.Length==0 || Convert.ToInt32(row[7])<=0)return BadRequest(new{message=$"Assign a room to reservation {id} before cutting keys."});
            if(!new[]{0,1,5,6}.Contains(Convert.ToInt32(row[6])))return BadRequest(new{message=$"Room {room}: reservation status does not allow issuing a key."});
            var lockAddress=Convert.ToString(row[8])?.Trim()??"";
            if(!System.Text.RegularExpressions.Regex.IsMatch(lockAddress,"^[0-9]{11}$"))return BadRequest(new{message=$"Room {room}: configure its Hune mapping in the PMS database before cutting keys."});
            var arrival=HuneStayTime(Convert.ToDateTime(row[2]),Convert.ToString(row[4])??"");
            var departure=HuneStayTime(Convert.ToDateTime(row[3]),Convert.ToString(row[5])??"");
            if(departure<=arrival || departure<=DateTime.Now)return BadRequest(new{message=$"Room {room}: the reservation stay has expired or its dates are invalid. Correct the reservation before issuing keys."});
            var guest=Convert.ToString(row[1])??"";
            row.Close();
            string oldCard="";
            if(selection.ReplaceExistingCard){
                using var previous=connection.CreateCommand();
                previous.CommandText="SELECT TOP(1) Serial FROM dbo.HuneReservationKeyIssue WHERE ReservationID=@id ORDER BY ID DESC";
                previous.Parameters.AddWithValue("@id",id);
                var previousSerial=Convert.ToString(previous.ExecuteScalar());
                if(string.IsNullOrWhiteSpace(previousSerial))return BadRequest(new{message=$"Reservation {id} has no previous key to replace."});
                oldCard=SmcHuneCardIntegration.CardCode(connection,null,SmcHuneCardIntegration.Database(HttpContext.RequestServices.GetRequiredService<Microsoft.Extensions.Configuration.IConfiguration>()),previousSerial);
            }
            var addMealCard=Miscellaneous.Services.Implements.MiscellaneousService.HasHuneMealPackage(connection,null,id);
            jobs.Add(new(Guid.NewGuid(),id,room,guest,arrival.ToString("yyyy-MM-ddTHH:mm:ss"),departure.ToString("yyyy-MM-ddTHH:mm:ss"),selection.TerminateOld,selection.OpenBolt,lockAddress,oldCard,addMealCard,HttpContext.Session.GetString("LoginName")??""));
        }
        if(selection.TerminateOld&&jobs.GroupBy(job=>job.Room,StringComparer.OrdinalIgnoreCase).Any(group=>group.Count()>1))
            return BadRequest(new{message="When Terminate old card is enabled, select only one replacement guest per room. Issue roommate cards afterwards with this option OFF."});
        foreach(var job in jobs)HttpContext.Session.SetString("HuneJob:"+job.OperationId,JsonSerializer.Serialize(job));
        return Json(jobs);
    }

    [HttpPost,ValidateAntiForgeryToken,RequireFunction("fo_HuneKeyRoom_web")]
    public IActionResult RecordHuneKey([FromBody] HuneBatchResult result)
    {
        var raw=HttpContext.Session.GetString("HuneJob:"+result.OperationId);
        if(raw==null)return BadRequest(new{message="The key operation has expired. Keep the written card for inspection."});
        var job=JsonSerializer.Deserialize<HuneBatchJob>(raw)!;
        if(result.CardNo<1 || string.IsNullOrWhiteSpace(result.Serial) || result.Serial.Length>32 || !result.Serial.All(char.IsAsciiDigit))return BadRequest(new{message="Invalid card result."});
        return BadRequest(new{message="Use HuneLockerAgent to record verified card results."});
    }
    internal static object SaveHuneAgentKey(HuneBatchJob job,HuneBatchResult result,int userId,string smc,DateTime physicalExpiry){
        using var connection=new SqlConnection(DBUtils.GetDBConnectionString());connection.Open();
        using var transaction=connection.BeginTransaction();
        using var command=connection.CreateCommand();command.Transaction=transaction;
        command.CommandText=@"IF NOT EXISTS(SELECT 1 FROM dbo.HuneReservationKeyIssue WITH(UPDLOCK,HOLDLOCK) WHERE OperationID=@operation)
BEGIN
 IF NOT EXISTS(SELECT 1 FROM dbo.Reservation WITH(UPDLOCK,HOLDLOCK) WHERE ID=@id AND RoomNo=@room AND Status IN(0,1,5,6)) THROW 50000,'Reservation changed after the card was written. Inspect the card.',1;
 INSERT dbo.HuneReservationKeyIssue(OperationID,ReservationID,RoomNo,Serial,CardNo,InAt,OutAt,IssuedAt,UserID,TerminateOld,OpenBolt)
 VALUES(@operation,@id,@room,@serial,@card,@arrival,@departure,SYSDATETIME(),@user,@terminate,@openbolt);
 IF @terminate=1
 BEGIN
  DECLARE @replacementIssue bigint=CONVERT(bigint,SCOPE_IDENTITY());
  UPDATE r SET KeyRoomStatus=N'' FROM dbo.Reservation r
  WHERE r.RoomNo=@room AND r.ID<>@id AND r.Status IN(0,1,5,6)
  AND NOT EXISTS(SELECT 1 FROM dbo.HuneReservationKeyIssue newerKey WHERE newerKey.ReservationID=r.ID AND newerKey.ID>@replacementIssue);
 END;
 UPDATE dbo.Reservation SET KeyRoomStatus=N'X' WHERE ID=@id;
END";
        command.Parameters.Add("@operation",SqlDbType.UniqueIdentifier).Value=result.OperationId;
        command.Parameters.Add("@id",SqlDbType.Int).Value=job.ReservationId;
        command.Parameters.Add("@room",SqlDbType.NVarChar,50).Value=job.Room;
        command.Parameters.Add("@serial",SqlDbType.NVarChar,32).Value=result.Serial;
        command.Parameters.Add("@card",SqlDbType.Int).Value=result.CardNo;
        command.Parameters.Add("@arrival",SqlDbType.DateTime2).Value=DateTime.Parse(job.InAt,CultureInfo.InvariantCulture);
        command.Parameters.Add("@departure",SqlDbType.DateTime2).Value=DateTime.Parse(job.OutAt,CultureInfo.InvariantCulture);
        command.Parameters.Add("@user",SqlDbType.Int).Value=userId;
        command.Parameters.Add("@terminate",SqlDbType.Bit).Value=job.TerminateOld;
        command.Parameters.Add("@openbolt",SqlDbType.Bit).Value=job.OpenBolt;
        var addMealCard=job.AddMealCard&&Miscellaneous.Services.Implements.MiscellaneousService.HasHuneMealPackage(connection,transaction,job.ReservationId);
        if(addMealCard)Miscellaneous.Services.Implements.MiscellaneousService.AssignHuneMealCard(connection,transaction,job.ReservationId,Miscellaneous.Services.Implements.MiscellaneousService.HuneMealCardId(result.Serial),userId,job.UserName);
        command.ExecuteNonQuery();
        SmcHuneCardIntegration.Record(connection,transaction,smc,job,result.Serial,physicalExpiry);
        transaction.Commit();
        return new{reservationId=job.ReservationId,cardNo=result.CardNo,serial=result.Serial,room=job.Room,terminateOld=job.TerminateOld,mealCardId=addMealCard?Miscellaneous.Services.Implements.MiscellaneousService.HuneMealCardId(result.Serial):null};
    }
}
