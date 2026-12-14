-- Nguoi tao: Trung | 14/12/2026
-- Hoan tac dbo.RoomType.InActive tu int ve bit tren oneSPMS_new.
-- 0 = dang hoat dong; 1 = ngung hoat dong. Khong UPDATE gia tri trang thai.
-- Chay cung ban code RoomTypeModel.InActive kieu bool.
-- Khong chay lai buoc TYPE_WIDEN RoomType.InActive trong goi tong hop cu.
USE [oneSPMS_new];
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'oneSPMS_new'
    THROW 51000, N'Sai database. Chi chay tren oneSPMS_new.', 1;
IF CONVERT(nvarchar(128), SERVERPROPERTY('MachineName')) <> N'Hung-TK'
    THROW 51000, N'Sai server. Can server 192.168.0.106 (Hung-TK).', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, N'Dang co transaction mo. Hay chay trong cua so query moi.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @type sysname, @nullable bit, @defaultName sysname,
            @defaultDefinition nvarchar(max), @sql nvarchar(max);
    SELECT @type = TYPE_NAME(c.user_type_id), @nullable = c.is_nullable,
           @defaultName = d.name, @defaultDefinition = d.definition
    FROM sys.columns c
    LEFT JOIN sys.default_constraints d ON d.object_id = c.default_object_id
    WHERE c.object_id = OBJECT_ID(N'dbo.RoomType') AND c.name = N'InActive';

    IF @type IS NULL OR @type NOT IN (N'int', N'bit')
        THROW 51000, N'Thieu RoomType.InActive hoac kieu du lieu khac int/bit. Chua thay doi.', 1;

    -- Khoa bang trong luc kiem tra va doi kieu de tranh phat sinh gia tri moi.
    EXEC sys.sp_executesql N'
        IF EXISTS (SELECT 1 FROM dbo.RoomType WITH (TABLOCKX, HOLDLOCK)
                   WHERE InActive IS NOT NULL AND InActive NOT IN (0, 1))
            THROW 51000, N''InActive co gia tri ngoai 0/1. Khong doi sang bit.'', 1;';

    IF @type = N'int'
    BEGIN
        IF @defaultName IS NOT NULL
        BEGIN
            SET @sql = N'ALTER TABLE dbo.RoomType DROP CONSTRAINT ' + QUOTENAME(@defaultName);
            EXEC sys.sp_executesql @sql;
        END;

        SET @sql = N'ALTER TABLE dbo.RoomType ALTER COLUMN InActive bit '
                   + CASE WHEN @nullable = 1 THEN N'NULL' ELSE N'NOT NULL' END;
        EXEC sys.sp_executesql @sql;

        IF @defaultName IS NOT NULL
        BEGIN
            SET @sql = N'ALTER TABLE dbo.RoomType ADD CONSTRAINT ' + QUOTENAME(@defaultName)
                       + N' DEFAULT ' + @defaultDefinition + N' FOR InActive';
            EXEC sys.sp_executesql @sql;
        END;
    END;

    IF NOT EXISTS (SELECT 1 FROM sys.columns
                   WHERE object_id = OBJECT_ID(N'dbo.RoomType') AND name = N'InActive'
                     AND TYPE_NAME(user_type_id) = N'bit' AND is_nullable = @nullable)
        THROW 51000, N'Kiem tra sau chuyen doi khong dat. Rollback.', 1;

    COMMIT TRANSACTION;
    SELECT N'OK - RoomType.InActive la bit; giu nguyen gia tri 0/1/NULL.' AS KetQua;
    EXEC sys.sp_executesql N'SELECT InActive, COUNT_BIG(*) AS SoDong FROM dbo.RoomType GROUP BY InActive;';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
