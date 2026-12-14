-- Required by PMSH_Web ProfileModel for create/update operations.
-- Preserve existing rows; old clients may continue omitting these fields.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.Profile', N'MarketID') IS NULL
    ALTER TABLE dbo.Profile ADD MarketID int NULL
        CONSTRAINT DF_Profile_MarketID DEFAULT (0);
IF COL_LENGTH(N'dbo.Profile', N'IsTransfer') IS NULL
    ALTER TABLE dbo.Profile ADD IsTransfer bit NULL
        CONSTRAINT DF_Profile_IsTransfer DEFAULT (0);
COMMIT TRANSACTION;
