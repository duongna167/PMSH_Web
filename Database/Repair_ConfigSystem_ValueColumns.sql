-- Optional configuration fields required by ConfigSystemModel.
-- Existing RoomCharge, service charge and VAT settings are preserved.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.ConfigSystem',N'KeyValue1') IS NULL
    ALTER TABLE dbo.ConfigSystem ADD KeyValue1 nvarchar(100) NULL;
IF COL_LENGTH(N'dbo.ConfigSystem',N'KeyValue2') IS NULL
    ALTER TABLE dbo.ConfigSystem ADD KeyValue2 nvarchar(100) NULL;
IF COL_LENGTH(N'dbo.ConfigSystem',N'KeyValue3') IS NULL
    ALTER TABLE dbo.ConfigSystem ADD KeyValue3 nvarchar(100) NULL;
COMMIT TRANSACTION;
