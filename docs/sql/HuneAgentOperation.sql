IF OBJECT_ID(N'dbo.HuneAgentOperation',N'U') IS NULL
CREATE TABLE dbo.HuneAgentOperation(
 OperationID uniqueidentifier NOT NULL CONSTRAINT PK_HuneAgentOperation PRIMARY KEY,
 Station nvarchar(64) NOT NULL,OwnerID int NOT NULL,ProtectedPayload nvarchar(max) NOT NULL,
 State varchar(24) NOT NULL,ResultJson nvarchar(max) NULL,
 CreatedAt datetime2 NOT NULL DEFAULT(SYSDATETIME()),UpdatedAt datetime2 NOT NULL DEFAULT(SYSDATETIME())
);
