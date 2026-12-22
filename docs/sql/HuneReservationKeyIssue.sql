SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF OBJECT_ID(N'dbo.HuneReservationKeyIssue',N'U') IS NULL
BEGIN
 CREATE TABLE dbo.HuneReservationKeyIssue(
 ID bigint IDENTITY(1,1) NOT NULL PRIMARY KEY,
 OperationID uniqueidentifier NOT NULL UNIQUE,
 ReservationID int NOT NULL, RoomNo nvarchar(50) NOT NULL,
 Serial nvarchar(32) NOT NULL, CardNo int NOT NULL,
 InAt datetime2 NOT NULL, OutAt datetime2 NOT NULL,
 IssuedAt datetime2 NOT NULL, UserID int NOT NULL);
 CREATE INDEX IX_HuneReservationKeyIssue_Reservation ON dbo.HuneReservationKeyIssue(ReservationID,ID DESC);
END;
COMMIT;
