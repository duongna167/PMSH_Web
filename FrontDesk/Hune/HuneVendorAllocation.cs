using Microsoft.Data.SqlClient;
using System.Data;

namespace FrontDesk.Hune;

static class HuneVendorAllocation
{
 internal static SqlConnection Open(string connectionString){
  if(string.IsNullOrWhiteSpace(connectionString))throw new InvalidOperationException("HData is required to allocate a unique card number. Card was not written.");
  var builder=new SqlConnectionStringBuilder(connectionString){ApplicationIntent=ApplicationIntent.ReadWrite};
  var connection=new SqlConnection(builder.ConnectionString);connection.Open();return connection;
 }
 internal static int Reserve(SqlConnection connection,SqlTransaction transaction,Guid operation,string serial,string room){
  using var command=connection.CreateCommand();command.Transaction=transaction;command.CommandTimeout=20;
  command.CommandText=@"DECLARE @lock int;
EXEC @lock=sys.sp_getapplock @Resource=N'oneS_LockerIssue',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=15000;
IF @lock<0 THROW 50000,'Card number allocator is busy. No card was written.',1;
IF EXISTS(SELECT 1 FROM dbo.HunePmsCardAllocation WITH(UPDLOCK,HOLDLOCK) WHERE OperationID=@operation) THROW 50000,'Operation was already allocated. Inspect the card before retrying.',1;
DECLARE @next bigint,@issued bigint,@prefix nvarchar(6)=CONVERT(char(6),GETDATE(),12),@seq int,@bill nvarchar(10);
SELECT @next=ISNULL(MAX(CONVERT(bigint,CardNo)),0)+1 FROM dbo.H_Card WITH(TABLOCKX,HOLDLOCK);
SELECT @issued=ISNULL(MAX(CASE WHEN LEN(LTRIM(RTRIM(CardNo)))>0 AND LTRIM(RTRIM(CardNo)) NOT LIKE N'%[^0-9]%' THEN CONVERT(bigint,CardNo) ELSE 0 END),0)+1 FROM dbo.H_IssueCard WITH(HOLDLOCK);
IF @issued>@next SET @next=@issued;
IF @next>2147483647 THROW 50000,'Hune CardNo limit reached. No card was written.',1;
SELECT @seq=ISNULL(MAX(CASE WHEN RIGHT(BillNo,4) NOT LIKE N'%[^0-9]%' THEN CONVERT(int,RIGHT(BillNo,4)) ELSE 0 END),0)+1 FROM(
 SELECT BillNo FROM dbo.H_Card WHERE BillNo LIKE @prefix+N'%' AND LEN(BillNo)=10
 UNION ALL SELECT BillNo FROM dbo.H_Lodge WHERE BillNo LIKE @prefix+N'%' AND LEN(BillNo)=10) b;
IF @seq>9999 THROW 50000,'Daily Hune bill number limit reached. No card was written.',1;
SET @bill=@prefix+RIGHT(N'0000'+CONVERT(nvarchar(4),@seq),4);
INSERT dbo.H_Card(CardNo,IssueTime,BillNo) VALUES(CONVERT(int,@next),GETDATE(),@bill);
INSERT dbo.HunePmsCardAllocation(OperationID,CardNo,Serial,RoomNo,BillNo,State,CreatedAt) VALUES(@operation,CONVERT(int,@next),@serial,@room,@bill,0,SYSDATETIME());
SELECT CONVERT(int,@next);";
  command.Parameters.Add("@operation",SqlDbType.UniqueIdentifier).Value=operation;
  command.Parameters.Add("@serial",SqlDbType.NVarChar,32).Value=serial;
  command.Parameters.Add("@room",SqlDbType.NVarChar,50).Value=room;
  return (int)command.ExecuteScalar()!;
 }
 public static int Reserve(string connectionString,Guid operation,string serial,string room){
  using var connection=Open(connectionString);using var transaction=connection.BeginTransaction(IsolationLevel.Serializable);
  var number=Reserve(connection,transaction,operation,serial,room);transaction.Commit();return number;
 }
 public static void StartWrite(string connectionString,Guid operation){
  using var connection=Open(connectionString);using var command=connection.CreateCommand();
  command.CommandText="UPDATE dbo.HunePmsCardAllocation SET State=1,UpdatedAt=SYSDATETIME() WHERE OperationID=@id AND State=0";
  command.Parameters.Add("@id",SqlDbType.UniqueIdentifier).Value=operation;
  if(command.ExecuteNonQuery()!=1)throw new InvalidOperationException("This card operation has already started. Inspect the card; do not rewrite automatically.");
 }
 public static void RegisterVerified(SqlConnection connection,SqlTransaction transaction,Guid operation,HuneIssueData request,int oldCardNo){
  using var command=connection.CreateCommand();command.Transaction=transaction;
  command.CommandText=@"SET NOCOUNT ON;
IF @terminate=1
BEGIN
 UPDATE dbo.H_Room SET Roldpass=RPass,RPass=@roomPass WHERE RoomAddr=@address AND RPass=@previousPass;
 IF @@ROWCOUNT<>1 THROW 50000,'Room password changed concurrently. Keep the card for inspection; no automatic retry.',1;
END;
IF EXISTS(SELECT 1 FROM dbo.H_IssueCard WHERE CardNo=@card) THROW 50000,'Allocated CardNo already exists in Hune issue history. Inspect the card.',1;
 INSERT dbo.H_IssueCard(CardNo,CardOldNo,BillNo,RoomAddr,RoomName,InTime,OutTime,Keeper,CardType,Department,TimeSlice,isEnd,Serial,IssueTime,opCode,BlackList,AlwaysOpen,OpenBolt,TerminateOldCard,MultiDoor,OpenTimes)
 SELECT @card,@old,a.BillNo,@address,(SELECT TOP(1) RoomName FROM dbo.H_Room WHERE RoomAddr=@address),@arrival,@departure,@guest,N'14',N'',
 N'00-01-02-03-04-05-06-07-08-09-10-11-12-13-14-15-16-17-18-19-20-21-22-23',0,@roomPass,GETDATE(),N'001',0,0,@openbolt,@terminate,1,255
 FROM dbo.HunePmsCardAllocation a WHERE a.OperationID=@operation AND a.CardNo=CONVERT(int,@card);
SELECT @@ROWCOUNT;";
  command.Parameters.Add("@operation",SqlDbType.UniqueIdentifier).Value=operation;
  command.Parameters.Add("@card",SqlDbType.NVarChar,12).Value=request.CardNo.ToString(System.Globalization.CultureInfo.InvariantCulture);
  command.Parameters.Add("@old",SqlDbType.NVarChar,12).Value=oldCardNo.ToString(System.Globalization.CultureInfo.InvariantCulture);
  command.Parameters.Add("@address",SqlDbType.NVarChar,12).Value=request.Address!;
  command.Parameters.Add("@roomPass",SqlDbType.NVarChar,12).Value=request.RoomPass!;
  command.Parameters.Add("@terminate",SqlDbType.SmallInt).Value=request.TerminateOld?1:0;
  command.Parameters.Add("@openbolt",SqlDbType.SmallInt).Value=request.OpenBolt?1:0;
  command.Parameters.Add("@previousPass",SqlDbType.NVarChar,12).Value=(object?)request.PreviousRoomPass??DBNull.Value;
  var guest=request.GuestName??"PMS guest";command.Parameters.Add("@guest",SqlDbType.NVarChar,50).Value=guest.Length>50?guest[..50]:guest;
  command.Parameters.Add("@arrival",SqlDbType.DateTime).Value=request.InAt;
  command.Parameters.Add("@departure",SqlDbType.DateTime).Value=request.OutAt;
  if(Convert.ToInt32(command.ExecuteScalar())!=1)throw new InvalidOperationException("Card allocation record missing.");
 }
 public static bool Finish(string connectionString,Guid operation,bool verified,HuneIssueData request,int oldCardNo){
  try{using var connection=Open(connectionString);using var transaction=connection.BeginTransaction(IsolationLevel.Serializable);
   using(var previous=connection.CreateCommand()){previous.Transaction=transaction;previous.CommandText="SELECT State FROM dbo.HunePmsCardAllocation WITH(UPDLOCK,HOLDLOCK) WHERE OperationID=@operation";previous.Parameters.Add("@operation",SqlDbType.UniqueIdentifier).Value=operation;if(Convert.ToInt32(previous.ExecuteScalar())==2){transaction.Commit();return true;}}
   if(verified)RegisterVerified(connection,transaction,operation,request,oldCardNo);
   using var command=connection.CreateCommand();command.Transaction=transaction;
   command.CommandText="UPDATE dbo.HunePmsCardAllocation SET State=@state,UpdatedAt=SYSDATETIME() WHERE OperationID=@id";
   command.Parameters.Add("@state",SqlDbType.Int).Value=verified?2:3;command.Parameters.Add("@id",SqlDbType.UniqueIdentifier).Value=operation;
   if(command.ExecuteNonQuery()!=1)throw new InvalidOperationException("Card allocation journal missing.");transaction.Commit();return true;
  }catch{return false;}
 }
}
