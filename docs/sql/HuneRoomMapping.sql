IF OBJECT_ID(N'dbo.HuneRoomMapping',N'U') IS NULL
CREATE TABLE dbo.HuneRoomMapping(
 RoomNo nvarchar(50) NOT NULL CONSTRAINT PK_HuneRoomMapping PRIMARY KEY,
 LockAddress varchar(11) NOT NULL,
 IsActive bit NOT NULL CONSTRAINT DF_HuneRoomMapping_Active DEFAULT(1),
 UpdatedAt datetime2 NOT NULL CONSTRAINT DF_HuneRoomMapping_Date DEFAULT(SYSDATETIME()),
 CONSTRAINT CK_HuneRoomMapping_Address CHECK(LEN(LockAddress)=11 AND LockAddress NOT LIKE '%[^0-9]%')
);
