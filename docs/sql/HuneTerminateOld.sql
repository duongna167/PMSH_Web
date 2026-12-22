IF COL_LENGTH(N'dbo.HuneReservationKeyIssue',N'TerminateOld') IS NULL
 ALTER TABLE dbo.HuneReservationKeyIssue ADD TerminateOld bit NOT NULL CONSTRAINT DF_HuneReservationKeyIssue_TerminateOld DEFAULT(0);
