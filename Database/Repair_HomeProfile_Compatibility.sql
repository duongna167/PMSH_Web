-- Add optional fields read by the PMSH_Web catalog models.
-- No existing business values or Windows procedures are changed.
IF COL_LENGTH(N'dbo.Zone', N'CreateDate') IS NULL
    ALTER TABLE dbo.Zone ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Zone', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Zone ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.RoomType', N'IsWeb') IS NULL
    ALTER TABLE dbo.RoomType ADD IsWeb bit NULL;
IF COL_LENGTH(N'dbo.RoomType', N'Pic') IS NULL
    ALTER TABLE dbo.RoomType ADD Pic nvarchar(50) NULL;
