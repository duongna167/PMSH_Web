-- Compatibility with the lookup models used by New Reservation.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.Market', N'CreateDate') IS NULL
    ALTER TABLE dbo.Market ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Market', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Market ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.MarketType', N'CreateDate') IS NULL
    ALTER TABLE dbo.MarketType ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.MarketType', N'UpdateDate') IS NULL
    ALTER TABLE dbo.MarketType ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Source', N'CreateDate') IS NULL
    ALTER TABLE dbo.Source ADD CreateDate datetime NULL;
IF COL_LENGTH(N'dbo.Source', N'UpdateDate') IS NULL
    ALTER TABLE dbo.Source ADD UpdateDate datetime NULL;
IF COL_LENGTH(N'dbo.Room', N'BlockID') IS NULL
    ALTER TABLE dbo.Room ADD BlockID int NULL CONSTRAINT DF_Room_BlockID_Web DEFAULT (0) WITH VALUES;
IF COL_LENGTH(N'dbo.Room', N'TransactionCode') IS NULL
    ALTER TABLE dbo.Room ADD TransactionCode nvarchar(50) NULL;

-- Widen 0/1 to int as required by RoomTypeModel.InActive; preserve values,
-- nullability and any existing default definition.
IF EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID(N'dbo.RoomType')
           AND name=N'InActive' AND TYPE_NAME(user_type_id)=N'bit')
BEGIN
    DECLARE @defaultName sysname, @defaultDefinition nvarchar(max), @nullable bit, @sql nvarchar(max);
    SELECT @defaultName=d.name, @defaultDefinition=d.definition, @nullable=c.is_nullable
    FROM sys.columns c LEFT JOIN sys.default_constraints d ON d.object_id=c.default_object_id
    WHERE c.object_id=OBJECT_ID(N'dbo.RoomType') AND c.name=N'InActive';
    IF @defaultName IS NOT NULL
    BEGIN
        SET @sql=N'ALTER TABLE dbo.RoomType DROP CONSTRAINT '+QUOTENAME(@defaultName);
        EXEC(@sql);
    END
    SET @sql=N'ALTER TABLE dbo.RoomType ALTER COLUMN InActive int '+CASE WHEN @nullable=1 THEN N'NULL' ELSE N'NOT NULL' END;
    EXEC(@sql);
    IF @defaultName IS NOT NULL
    BEGIN
        SET @sql=N'ALTER TABLE dbo.RoomType ADD CONSTRAINT '+QUOTENAME(@defaultName)+N' DEFAULT '+@defaultDefinition+N' FOR InActive';
        EXEC(@sql);
    END
END
COMMIT TRANSACTION;
