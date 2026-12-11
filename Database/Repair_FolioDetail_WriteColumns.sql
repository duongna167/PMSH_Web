-- Fields written by the web posting model. Existing ledger values preserved.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.FolioDetail',N'IsPrintVAT') IS NULL
    ALTER TABLE dbo.FolioDetail ADD IsPrintVAT int NULL CONSTRAINT DF_FolioDetail_IsPrintVAT_Web DEFAULT (0);
IF COL_LENGTH(N'dbo.FolioDetail',N'IsTransfer') IS NULL
    ALTER TABLE dbo.FolioDetail ADD IsTransfer bit NULL CONSTRAINT DF_FolioDetail_IsTransfer_Web DEFAULT (0);
IF COL_LENGTH(N'dbo.FolioDetail',N'POS_Unclose') IS NULL
    ALTER TABLE dbo.FolioDetail ADD POS_Unclose nvarchar(50) NULL;
COMMIT TRANSACTION;
