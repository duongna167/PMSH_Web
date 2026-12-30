using BaseBusiness.util;
using Microsoft.Data.SqlClient;
using System;
using var connection=new SqlConnection(Environment.GetEnvironmentVariable("PMSH_MEAL_CHECK_CONNECTION") ?? "Data Source=.;Initial Catalog=master;Integrated Security=True;Encrypt=False;TrustServerCertificate=True");
connection.Open();
void Exec(string sql){using var cmd=new SqlCommand(sql,connection);cmd.ExecuteNonQuery();}
int Scalar(string sql){using var cmd=new SqlCommand(sql,connection);return Convert.ToInt32(cmd.ExecuteScalar());}
void Check(bool ok,string name){if(!ok)throw new Exception(name);Console.WriteLine("PASS "+name);}
string Sync(int id=1)=>ReservationMealSync.BuildSql(id,new DateTime(2026,12,29)).Replace("dbo.ReservationRate","#Rates").Replace("dbo.ReservationPackage","#RP").Replace("dbo.Reservation","#Guests").Replace("dbo.Package","#Packages");
Exec("""
CREATE TABLE #Guests(ID int,ShareRoom int,ConfirmationNo int,MainGuest bit,NoOfRoom int,PostingMaster bit,ArrivalDate date,DepartureDate date,FixedMeal bit,Breakfast bit,Lunch bit,Dinner bit);
CREATE TABLE #Rates(ReservationID int,RateDate date,FixedMeal bit,Breakfast bit,Lunch bit,Dinner bit);
CREATE TABLE #RP(ReservationID int,PackageID int,BeginDate date,EndDate date);
CREATE TABLE #Packages(ID int,Breakfast bit,Lunch bit,Dinner bit);
INSERT #Guests VALUES(1,1,100,1,1,0,'20261228','20261231',0,0,0,0),(2,1,100,0,0,0,'20261228','20261231',0,0,0,0),(3,1,999,1,1,0,'20261228','20261231',0,0,0,0);
INSERT #Rates VALUES(1,'20261229',0,1,1,1),(1,'20261230',1,1,0,0),(1,'20261228',0,1,1,1),(2,'20261229',0,0,0,0),(3,'20261229',0,0,0,0);
INSERT #Packages VALUES(1,0,1,0),(2,1,0,0),(3,0,0,1),(4,1,1,1);
INSERT #RP VALUES(1,1,'20261228','20261231');
""");
Exec(Sync());
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=1 AND RateDate='20261229' AND Breakfast=0 AND Lunch=1 AND Dinner=0")==1,"lunch-only bit flags stay 0/1/0");
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=2 AND Lunch=1 AND Breakfast=0 AND Dinner=0")==1,"sharer inherits main packages");
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=3 AND Lunch=0")==1,"different confirmation not overwritten");
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE FixedMeal=1 AND Breakfast=1 AND Lunch=0")==1,"manual FixedMeal preserved");
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE RateDate='20261228' AND Breakfast=1 AND Dinner=1")==1,"historical meals preserved");
Exec("INSERT #RP VALUES(1,2,'20261228','20261231'),(1,3,'20261228','20261231');"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=1 AND RateDate='20261229' AND Breakfast=1 AND Lunch=1 AND Dinner=1")==1,"separate breakfast lunch dinner packages combine");
Exec("DELETE #RP;INSERT #RP VALUES(1,4,'20261228','20261231');"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=1 AND RateDate='20261229' AND Breakfast=1 AND Lunch=1 AND Dinner=1")==1,"single full-board package stays 1/1/1");
Check(Scalar("SELECT COUNT(*) FROM #Guests WHERE ID IN(1,2) AND Breakfast=1 AND Lunch=0 AND Dinner=0")==2,"departure breakfast only for main guest and sharer");
Exec("UPDATE #Guests SET FixedMeal=1,Lunch=1 WHERE ID=1;UPDATE #Rates SET FixedMeal=1,Dinner=0 WHERE ReservationID=1 AND RateDate='20261228';"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Guests WHERE ID=1 AND FixedMeal=1 AND Breakfast=1 AND Lunch=1 AND Dinner=0")==1,"manually transferred departure lunch survives package synchronization");
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=1 AND RateDate='20261228' AND FixedMeal=1 AND Dinner=0")==1,"the transferred arrival dinner is not granted again");
Exec("UPDATE #Guests SET FixedMeal=0 WHERE ID=1;");
Exec("INSERT #RP VALUES(2,1,'20261228','20261231');"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=2 AND Breakfast=0 AND Lunch=1 AND Dinner=0")==1,"independent sharer package not overwritten");
Exec("DELETE #RP;"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID IN(1,2) AND RateDate='20261229' AND Breakfast=0 AND Lunch=0 AND Dinner=0")==2,"removal clears stale future flags");
Exec("UPDATE #Guests SET ArrivalDate='20261229' WHERE ID IN(1,2);INSERT #RP VALUES(1,4,'20261229','20261231');"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Rates WHERE ReservationID=1 AND RateDate='20261229' AND Breakfast=0 AND Lunch=0 AND Dinner=1")==1,"arrival dinner only as WinForm");
Exec("DELETE #RP;BEGIN TRANSACTION;INSERT #RP VALUES(1,1,'20261228','20261231');"+Sync());
Check(Scalar("SELECT COUNT(*) FROM #Guests WHERE ID=1 AND Breakfast=0 AND Lunch=0 AND Dinner=0")==1,"a lunch-only package does not grant departure meals");
Exec("ROLLBACK TRANSACTION;");
Console.WriteLine("Only local temporary fixture tables used. No customer data changed.");
