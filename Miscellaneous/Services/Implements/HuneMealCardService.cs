using System.Data;
using System.Globalization;
using Microsoft.Data.SqlClient;
namespace Miscellaneous.Services.Implements;
public sealed class HuneMealCardException(string message):InvalidOperationException(message);
public partial class MiscellaneousService{
 public static bool HasHuneMealPackage(SqlConnection connection,SqlTransaction? transaction,int reservationId){
  using var command=new SqlCommand(@"SELECT CASE WHEN EXISTS(
 SELECT 1 FROM dbo.Reservation guest
 CROSS APPLY(SELECT COALESCE((SELECT TOP(1) main.ID FROM dbo.Reservation main
 WHERE guest.MainGuest=0 AND guest.NoOfRoom=0 AND guest.PostingMaster=0
 AND main.ShareRoom=guest.ShareRoom AND main.ConfirmationNo=guest.ConfirmationNo
 AND main.MainGuest=1 AND main.NoOfRoom>0
 AND NOT EXISTS(SELECT 1 FROM dbo.ReservationPackage ownPackage WHERE ownPackage.ReservationID=guest.ID)
 AND EXISTS(SELECT 1 FROM dbo.ReservationPackage mainPackage WHERE mainPackage.ReservationID=main.ID)
 ORDER BY main.ID),guest.ID) AS OwnerID) packageOwner
 JOIN dbo.ReservationPackage rp ON rp.ReservationID=packageOwner.OwnerID
 JOIN dbo.Package p ON p.ID=rp.PackageID
 WHERE guest.ID=@id AND (p.Breakfast=1 OR p.Lunch=1 OR p.Dinner=1)
 ) THEN 1 ELSE 0 END",connection,transaction);
  command.Parameters.Add("@id",SqlDbType.Int).Value=reservationId;return Convert.ToInt32(command.ExecuteScalar())==1;
 }
 public static string HuneMealCardId(string serial){
  if(!long.TryParse(serial,NumberStyles.None,CultureInfo.InvariantCulture,out var value))throw new HuneMealCardException("Invalid Hune serial for meal card. No card was written.");
  var hex=value.ToString("X8",CultureInfo.InvariantCulture);if(hex.Length>8)hex=hex[^8..];
  var reversed=hex.Substring(6,2)+hex.Substring(4,2)+hex.Substring(2,2)+hex.Substring(0,2);
  return int.Parse(reversed.Substring(2,2),NumberStyles.HexNumber,CultureInfo.InvariantCulture).ToString("D3",CultureInfo.InvariantCulture)+int.Parse(reversed.Substring(4,4),NumberStyles.HexNumber,CultureInfo.InvariantCulture).ToString("D5",CultureInfo.InvariantCulture);
 }
 public static void ValidateHuneMealCard(SqlConnection connection,SqlTransaction transaction,int reservationId,string cardId){
  using(var card=new SqlCommand("SELECT COUNT(*) FROM dbo.Card WITH(UPDLOCK,HOLDLOCK) WHERE ID=@card",connection,transaction)){
   card.Parameters.Add("@card",SqlDbType.NVarChar,21).Value=cardId;
   if(Convert.ToInt32(card.ExecuteScalar())!=1)throw new HuneMealCardException("Meal card "+cardId+" is not registered in Card Management. Register it before cutting a key for this reservation with meals.");
  }
  var guest=ReadCardGuest(connection,transaction,reservationId);
  if(guest==null||!IsActive(guest.Status))throw new HuneMealCardException("Reservation does not allow assigning a meal card.");
  using var duplicate=new SqlCommand("SELECT COUNT(*) FROM dbo.Reservation WITH(UPDLOCK,HOLDLOCK) WHERE CardID=@card AND ID<>@id AND Status IN(0,1,5,6)",connection,transaction);
  duplicate.Parameters.Add("@card",SqlDbType.NVarChar,21).Value=cardId;duplicate.Parameters.Add("@id",SqlDbType.Int).Value=reservationId;
  if(Convert.ToInt32(duplicate.ExecuteScalar())>0)throw new HuneMealCardException("Meal card "+cardId+" is already assigned to another active guest.");
 }
 public static void AssignHuneMealCard(SqlConnection connection,SqlTransaction transaction,int reservationId,string cardId,int userId,string userName){
  ValidateHuneMealCard(connection,transaction,reservationId,cardId);
  var guest=ReadCardGuest(connection,transaction,reservationId)!;if(guest.CardId==cardId)return;
  using var config=new SqlCommand("SELECT TOP 1 KeyValue FROM dbo.ConfigSystem WHERE KeyName='IF_IN'",connection,transaction);
  bool sendInterface=Convert.ToString(config.ExecuteScalar())!="0";
  UpdateGuestCard(connection,transaction,guest,cardId,guest.CardId,cardId,guest.CardId.Length>0?"Replace card":"Add card",userId,userName);
  if(sendInterface){
   if(guest.CardId.Length>0)InsertCardInterface(connection,transaction,"SCC",guest,guest.CardId);
   InsertCardInterface(connection,transaction,"SCN",guest,cardId);
  }
 }
}
