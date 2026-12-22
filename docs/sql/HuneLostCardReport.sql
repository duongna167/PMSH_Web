SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.HuneLostCardReport',N'U') IS NULL
 CREATE TABLE dbo.HuneLostCardReport(
 ID uniqueidentifier NOT NULL PRIMARY KEY,IssueID bigint NOT NULL UNIQUE,
 ReservationID int NOT NULL,RoomNo nvarchar(50) NOT NULL,
 Serial nvarchar(32) NOT NULL,CardNo int NOT NULL,
 State nvarchar(40) NOT NULL,ReportedAt datetime2 NOT NULL,UserID int NOT NULL);
COMMIT;
