using BaseBusiness.util;
using Microsoft.Data.SqlClient;
using System.Data;

namespace FrontDesk.Services.Implements;
public static class HuneKeyGuestSearch
{
 public static string StatusPredicate(int typeSearch)=>typeSearch switch {
  0=>"a.Status=0",
  1=>"a.Status IN(1,6)",
  2=>"a.ArrivalDate>=@tomorrow AND a.ArrivalDate<@afterTomorrow",
  3=>"a.Status IN(1,5)",
  _=>throw new ArgumentOutOfRangeException(nameof(typeSearch))
 };
 public static DataTable Search(DateTime businessDate,int typeSearch,string room,string name,string group,string company,string confirmationNo,string crsNo,int zoneId,int guestType){
  using var connection=new SqlConnection(DBUtils.GetDBConnectionString());
  using var command=connection.CreateCommand();
  command.CommandText=@"SELECT CONVERT(bit,0) AS [Select],a.KeyRoomStatus,a.RoomNo,a.ID AS ReservationID,a.CardID AS MealCardId,a.ReservationNo,a.ProfileIndividualID,
 a.RoomNo AS Room,a.LastName AS Name,a.CRSNo,a.ETA,a.ETD,a.RoomType,a.ConfirmationNo,a.ArrivalDate AS Arrival,a.DepartureDate AS Departure,
 a.BalanceVND,a.BalanceUSD,dbo.fnGetRsvStatus(a.Status) AS Status,a.CompanyName AS Company,a.GroupCode AS [Group],
 a.BusinessBlockCode AS BlockCode,a.AgentName AS Agent,a.SourceName AS Source,a.MarketCode AS Market,
 a.Rate,a.NoOfAdult AS Adult,a.NoOfChild AS Child,a.NoOfChild1 AS Child1,a.NoOfChild2 AS Child2,
 ISNULL(a.CompanyName,N'')+ISNULL(a.AgentName,N'')+ISNULL(a.SourceName,N'') AS ReservationHolder,a.RateCode,a.Packages,a.Comment,
 CASE WHEN a.ReservationNo=0 THEN 'M' WHEN a.MainGuest=1 THEN 'X' ELSE '' END AS MainGuest,a.Color
 FROM dbo.Reservation a
 WHERE a.IsPasserBy=0
 AND a.ReservationNo>0
 AND a.RoomID>0
 AND NULLIF(LTRIM(RTRIM(a.RoomNo)),N'') IS NOT NULL
 AND EXISTS(SELECT 1 FROM dbo.Room assignedRoom WHERE assignedRoom.ID=a.RoomID)
 AND ("+StatusPredicate(typeSearch)+@")
 AND (@room=N'' OR a.RoomNo=@room)
 AND (@name=N'' OR a.LastName LIKE N'%'+@name+N'%')
 AND (@group=N'' OR a.GroupCode LIKE N'%'+@group+N'%')
 AND (@company=N'' OR a.CompanyName LIKE N'%'+@company+N'%')
 AND (@confirmation=N'' OR a.ConfirmationNo=@confirmation)
 AND (@crs=N'' OR a.CRSNo=@crs)
 AND (@guest=0 OR (@guest=1 AND a.MainGuest=1) OR (@guest=2 AND a.MainGuest=0))
 AND (@zone=0 OR (a.ReservationNo>0 AND EXISTS(SELECT 1 FROM dbo.Room r WHERE r.ID=a.RoomID AND r.ZoneID=@zone)))
 ORDER BY CASE WHEN a.ReservationNo=0 THEN 1 ELSE 0 END,a.RoomNo,a.ID";
  command.Parameters.Add("@tomorrow",SqlDbType.DateTime).Value=businessDate.Date.AddDays(1);
  command.Parameters.Add("@afterTomorrow",SqlDbType.DateTime).Value=businessDate.Date.AddDays(2);
  command.Parameters.Add("@room",SqlDbType.NVarChar,30).Value=room??"";
  command.Parameters.Add("@name",SqlDbType.NVarChar,150).Value=name??"";
  command.Parameters.Add("@group",SqlDbType.NVarChar,150).Value=group??"";
  command.Parameters.Add("@company",SqlDbType.NVarChar,150).Value=company??"";
  command.Parameters.Add("@confirmation",SqlDbType.NVarChar,50).Value=confirmationNo??"";
  command.Parameters.Add("@crs",SqlDbType.NVarChar,35).Value=crsNo??"";
  command.Parameters.Add("@guest",SqlDbType.Int).Value=guestType;
  command.Parameters.Add("@zone",SqlDbType.Int).Value=zoneId;
  var table=new DataTable();using var adapter=new SqlDataAdapter(command);adapter.Fill(table);return table;
 }
}
