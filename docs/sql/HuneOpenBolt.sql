IF COL_LENGTH(N'dbo.HuneReservationKeyIssue',N'OpenBolt') IS NULL
 ALTER TABLE dbo.HuneReservationKeyIssue ADD OpenBolt bit NOT NULL CONSTRAINT DF_HuneReservationKeyIssue_OpenBolt DEFAULT(0);
