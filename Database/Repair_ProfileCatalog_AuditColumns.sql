-- Compatibility fields required by the web catalog models.
-- Existing CreatedDate/UpdatedDate columns and values are preserved.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.Title', N'CreateDate') IS NULL
    ALTER TABLE dbo.Title ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Title', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Title ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Language', N'CreateDate') IS NULL
    ALTER TABLE dbo.Language ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Language', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Language ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Nationality', N'CreateDate') IS NULL
    ALTER TABLE dbo.Nationality ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Nationality', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Nationality ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Country', N'CreateDate') IS NULL
    ALTER TABLE dbo.Country ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Country', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Country ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.City', N'CreateDate') IS NULL
    ALTER TABLE dbo.City ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.City', N'UpdateDate') IS NULL
    ALTER TABLE dbo.City ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.State', N'CreateDate') IS NULL
    ALTER TABLE dbo.State ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.State', N'UpdateDate') IS NULL
    ALTER TABLE dbo.State ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.VIP', N'CreateDate') IS NULL
    ALTER TABLE dbo.VIP ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.VIP', N'UpdateDate') IS NULL
    ALTER TABLE dbo.VIP ADD UpdateDate datetime NULL;
COMMIT TRANSACTION;
