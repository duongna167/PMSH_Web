using System.Data;
using System.Text.Json;
using Microsoft.Data.SqlClient;
var configuration=JsonDocument.Parse(File.ReadAllText(args[0]));var root=configuration.RootElement;
var sourceBuilder=new SqlConnectionStringBuilder(root.GetProperty("ConnectionStrings").GetProperty("DefaultConnection").GetString()){InitialCatalog=root.GetProperty("SmcPayment").GetProperty("SsmcDatabase").GetString()};
string booking=root.GetProperty("SmcPayment").GetProperty("BookingDatabase").GetString()!;
var definitions=new Dictionary<string,string>();
using(var source=new SqlConnection(sourceBuilder.ConnectionString)){source.Open();foreach(var name in new[]{"spSmcPrepareCardReplacement","spSmcCompleteCardReplacement"}){using var command=new SqlCommand("SELECT definition FROM sys.sql_modules WHERE object_id=OBJECT_ID(@name)",source);command.Parameters.AddWithValue("@name","dbo."+name);definitions[name]=Convert.ToString(command.ExecuteScalar())??throw new Exception("Procedure definition missing.");}}
string test="PMSH_SmcReplaceTest_"+Guid.NewGuid().ToString("N")[..12];
if(!System.Text.RegularExpressions.Regex.IsMatch(test,"^PMSH_SmcReplaceTest_[a-f0-9]{12}$"))throw new Exception("Invalid test database name.");
using var master=new SqlConnection("Data Source=.;Initial Catalog=master;Integrated Security=True;Encrypt=False;TrustServerCertificate=True;Connect Timeout=10");
SqlConnection? connection=null;bool created=false;
void Exec(string sql,SqlTransaction? tx=null){using var command=new SqlCommand(sql,connection,tx){CommandTimeout=30};command.ExecuteNonQuery();}
object? Value(string sql){using var command=new SqlCommand(sql,connection);return command.ExecuteScalar();}
void Assert(bool ok,string message){if(!ok)throw new Exception("FAIL "+message);Console.WriteLine("PASS "+message);}
try{
 master.Open();using(var local=new SqlCommand("SELECT CONVERT(nvarchar(128),SERVERPROPERTY('MachineName'))",master))if(!string.Equals(Convert.ToString(local.ExecuteScalar()),Environment.MachineName,StringComparison.OrdinalIgnoreCase))throw new Exception("Test SQL Server must be on this computer.");
 using(var create=new SqlCommand($"IF DB_ID(N'{test}') IS NOT NULL THROW 51000,'Refusing existing test DB',1;CREATE DATABASE [{test}]",master)){create.ExecuteNonQuery();created=true;}
 connection=new SqlConnection($"Data Source=.;Initial Catalog={test};Integrated Security=True;Encrypt=False;TrustServerCertificate=True");connection.Open();
 Exec("""
CREATE TABLE dbo.IdentityKey(ID varchar(21) PRIMARY KEY,IdentityKeyTypeCode varchar(20),Status int,CanSell bit,DoorStatus int,UpdatedDate datetime,UpdatedBy nvarchar(100));
CREATE TABLE dbo.SmcCardReplacement(OperationID uniqueidentifier PRIMARY KEY,OldCardCode varchar(21),NewCardCode varchar(21),AccountID int NULL,State varchar(20),Actor nvarchar(100),CompletedAt datetime2 NULL);
CREATE TABLE dbo.Account(ID int PRIMARY KEY,IdentityKeyCode varchar(21),Status int,TotalAmount decimal(18,2),UpdatedDate datetime,UpdatedBy nvarchar(100));
CREATE TABLE dbo.AccountWalletEntry(ID bigint PRIMARY KEY,AccountID int,TransactionID bigint,FundType tinyint,VoucherBatchID bigint NULL,Amount decimal(18,2),FolioDetailID int NULL,OriginalEntryID bigint NULL,ForfeitedVoucherAmount decimal(18,2));
CREATE TABLE dbo.AccountVoucherBatch(ID bigint PRIMARY KEY,AccountID int,AccountDetailID int,OriginalAmount decimal(18,2),RemainingAmount decimal(18,2),ExpireDate date,Status tinyint);
CREATE TABLE dbo.FolioDetail(ID int PRIMARY KEY,IdentityKeyCode varchar(21),PostType int,Status int,IssuedDate datetime2(3),ExpirationDate datetime2(3),ToTime datetime2(3),Quantity int,TransactionCode nvarchar(250),PackageCode nvarchar(250),UpdatedDate datetime,UpdatedBy nvarchar(100));
CREATE TABLE dbo.SmcCardServiceHistory(CardCode varchar(21),FolioDetailID int,PRIMARY KEY(CardCode,FolioDetailID));
CREATE TABLE dbo.GateLog(CardNo varchar(21),FolioDetailID int,UsageCount int);
CREATE TABLE dbo.Tbl_OpenClose(IdentityKey varchar(21),Status int,UpdatedDate datetime,UpdatedBy nvarchar(100));
CREATE TABLE dbo.EmployeeFamilyCardBenefit(CardCode varchar(21));
CREATE TABLE dbo.SmcPmsKeyCard(CardCode varchar(21));
CREATE TABLE dbo.HCard(CardID varchar(21),Status int,UpdatedDate datetime,UpdatedBy nvarchar(100));
""");
 // No expired service exists in this wallet fixture; its archive dependency is isolated.
 Exec("CREATE PROCEDURE dbo.spSmcArchiveExpiredCardServices @card varchar(21),@operation uniqueidentifier AS BEGIN RETURN;END;");
 foreach(var definition in definitions.Values){var sql=definition.Replace("["+booking+"]","["+test+"]",StringComparison.OrdinalIgnoreCase);if(sql.Contains("["+booking+"].",StringComparison.OrdinalIgnoreCase))throw new Exception("Live database reference not rewritten.");Exec(sql);}
 Assert(Convert.ToInt32(Value($"SELECT COUNT(*) FROM sys.sql_expression_dependencies WHERE referenced_database_name IS NOT NULL AND referenced_database_name<>N'{test}'"))==0,"test procedures reference isolated fixture database only");
 Exec("""
INSERT dbo.IdentityKey(ID,IdentityKeyTypeCode,Status,CanSell,DoorStatus) VALUES('OLD00001','T',1,0,0),('NEW00001','T',1,1,0),('OLD00002','T',1,0,0),('NEW00002','T',1,1,0);
INSERT dbo.Account(ID,IdentityKeyCode,Status,TotalAmount) VALUES(1,'OLD00001',1,700000),(2,'OLD00002',1,700000);
INSERT dbo.AccountWalletEntry(ID,AccountID,TransactionID,FundType,VoucherBatchID,Amount,ForfeitedVoucherAmount) VALUES(1,1,1,1,NULL,500000,0),(2,1,2,2,1,200000,0),(3,2,3,1,NULL,500000,0),(4,2,4,2,2,200000,0);
INSERT dbo.AccountVoucherBatch(ID,AccountID,AccountDetailID,OriginalAmount,RemainingAmount,ExpireDate,Status) VALUES(1,1,1,200000,200000,DATEADD(day,3,GETDATE()),1),(2,2,2,200000,200000,DATEADD(day,3,GETDATE()),1);
INSERT dbo.FolioDetail(ID,IdentityKeyCode,PostType,Status,IssuedDate,ExpirationDate,ToTime,Quantity,TransactionCode,PackageCode) VALUES(1,'OLD00001',1,1,GETDATE(),DATEADD(day,2,GETDATE()),DATEADD(day,2,GETDATE()),3,N'TEST',N'PACKAGE');
INSERT dbo.GateLog VALUES('OLD00001',1,2);
""");
 var operation=Guid.NewGuid();using(var tx=connection.BeginTransaction()){try{Exec($"EXEC dbo.spSmcPrepareCardReplacement '{operation}','OLD00001','NEW00001','fixture';EXEC dbo.spSmcCompleteCardReplacement '{operation}';",tx);tx.Commit();}catch{tx.Rollback();throw;}}
 Assert(Convert.ToDecimal(Value("SELECT ISNULL(SUM(TotalAmount),0) FROM dbo.Account WHERE IdentityKeyCode='OLD00001' AND Status=1"))==0,"old card has zero account balance");
 Assert(Convert.ToDecimal(Value("SELECT SUM(TotalAmount) FROM dbo.Account WHERE IdentityKeyCode='NEW00001' AND Status=1"))==700000,"new card retains full 700000 balance");
 Assert(Convert.ToDecimal(Value("SELECT SUM(Amount) FROM dbo.AccountWalletEntry WHERE AccountID=1 AND FundType=1"))==500000,"normal funds preserved");
 Assert(Convert.ToDecimal(Value("SELECT SUM(Amount) FROM dbo.AccountWalletEntry WHERE AccountID=1 AND FundType=2"))==200000,"voucher funds preserved");
 Assert(Convert.ToInt32(Value("SELECT COUNT(*) FROM dbo.AccountWalletEntry WHERE AccountID=1"))==2,"no duplicated financial entries");
 Assert(Convert.ToInt32(Value("SELECT COUNT(*) FROM dbo.AccountVoucherBatch WHERE AccountID=1 AND RemainingAmount=200000 AND ExpireDate=CONVERT(date,DATEADD(day,3,GETDATE()))"))==1,"voucher expiry preserved");
 Assert(Convert.ToInt32(Value("SELECT COUNT(*) FROM dbo.IdentityKey WHERE ID='OLD00001' AND Status=2 AND CanSell=0"))==1,"lost old card disabled");
 using(var tx=connection.BeginTransaction()){Exec($"EXEC dbo.spSmcCompleteCardReplacement '{operation}'",tx);tx.Commit();}
 Assert(Convert.ToDecimal(Value("SELECT SUM(TotalAmount) FROM dbo.Account WHERE IdentityKeyCode='NEW00001'"))==700000,"duplicate completion does not transfer twice");
 Assert(Convert.ToInt32(Value("SELECT COUNT(*) FROM dbo.GateLog WHERE CardNo='NEW00001' AND UsageCount=2"))==1,"existing service counters preserved");
 Exec("CREATE TRIGGER dbo.InjectReplacementFailure ON dbo.Account AFTER UPDATE AS BEGIN IF EXISTS(SELECT 1 FROM inserted WHERE ID=2 AND IdentityKeyCode='NEW00002')UPDATE dbo.Account SET TotalAmount=TotalAmount+1 WHERE ID=2;END;");
 bool rejected=false;var failure=Guid.NewGuid();using(var tx=connection.BeginTransaction()){try{Exec($"EXEC dbo.spSmcPrepareCardReplacement '{failure}','OLD00002','NEW00002','fixture';EXEC dbo.spSmcCompleteCardReplacement '{failure}'",tx);tx.Commit();}catch{rejected=true;try{tx.Rollback();}catch{}}}
 Assert(rejected,"wallet invariant violation rejects replacement");
 Assert(Convert.ToInt32(Value("SELECT COUNT(*) FROM dbo.Account WHERE ID=2 AND IdentityKeyCode='OLD00002' AND TotalAmount=700000"))==1,"failure restores old account and balance");
 Assert(Convert.ToInt32(Value("SELECT COUNT(*) FROM dbo.IdentityKey WHERE ID='NEW00002' AND CanSell=1"))==1,"failure restores unused destination card");
 Console.WriteLine("Synthetic local balances only. No live funds or physical card accessed.");
}finally{
 connection?.Dispose();SqlConnection.ClearAllPools();
 if(created&&System.Text.RegularExpressions.Regex.IsMatch(test,"^PMSH_SmcReplaceTest_[a-f0-9]{12}$")){using var drop=new SqlCommand($"DROP DATABASE [{test}]",master);drop.ExecuteNonQuery();Console.WriteLine("Isolated test database removed.");}
}
