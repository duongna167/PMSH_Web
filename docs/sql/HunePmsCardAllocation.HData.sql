SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.HunePmsCardAllocation',N'U') IS NULL
 CREATE TABLE dbo.HunePmsCardAllocation(
 OperationID uniqueidentifier NOT NULL PRIMARY KEY,CardNo int NOT NULL UNIQUE,
 Serial nvarchar(32) NOT NULL,RoomNo nvarchar(50) NOT NULL,BillNo nvarchar(10) NOT NULL,
 State int NOT NULL,CreatedAt datetime2 NOT NULL,UpdatedAt datetime2 NULL);
COMMIT;
