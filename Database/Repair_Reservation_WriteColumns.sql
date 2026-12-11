-- Optional fields written by PMSH_Web ReservationModel.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.Reservation',N'IsWeb') IS NULL
    ALTER TABLE dbo.Reservation ADD IsWeb bit NULL CONSTRAINT DF_Reservation_IsWeb DEFAULT (0);
IF COL_LENGTH(N'dbo.Reservation',N'WebName') IS NULL
    ALTER TABLE dbo.Reservation ADD WebName nvarchar(50) NULL;
IF COL_LENGTH(N'dbo.Reservation',N'StatusTransfer') IS NULL
    ALTER TABLE dbo.Reservation ADD StatusTransfer int NULL CONSTRAINT DF_Reservation_StatusTransfer DEFAULT (0);
COMMIT TRANSACTION;
