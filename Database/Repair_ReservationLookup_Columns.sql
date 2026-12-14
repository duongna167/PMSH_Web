-- Compatibility with the lookup models used by New Reservation.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.Market', N'CreateDate') IS NULL
    ALTER TABLE dbo.Market ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Market', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Market ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.MarketType', N'CreateDate') IS NULL
    ALTER TABLE dbo.MarketType ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.MarketType', N'UpdateDate') IS NULL
    ALTER TABLE dbo.MarketType ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Source', N'CreateDate') IS NULL
    ALTER TABLE dbo.Source ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Source', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Source ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Room', N'BlockID') IS NULL
    ALTER TABLE dbo.Room ADD BlockID int NULL CONSTRAINT DF_Room_BlockID_Web DEFAULT (0) WITH VALUES;
IF COL_LENGTH(N'dbo.Room', N'TransactionCode') IS NULL
    ALTER TABLE dbo.Room ADD TransactionCode nvarchar(50) NULL;

-- RoomType.InActive stays bit; RoomTypeModel now uses bool.
COMMIT TRANSACTION;
