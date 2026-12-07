SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @definition nvarchar(max) = OBJECT_DEFINITION(OBJECT_ID(N'dbo.spProfileExport'));
IF @definition IS NULL
    THROW 50000, 'Cannot read dbo.spProfileExport.', 1;

DECLARE @incorrect nvarchar(max) = N'(isnull((a.CompanyName),'''') + isnull((a.AgentName),'''')) AS Telephone--[ReservationHolder]';
IF CHARINDEX(@incorrect, @definition) > 0
BEGIN
    SET @definition = REPLACE(@definition, @incorrect, N'b.Telephone AS Telephone');
    SET @definition = REPLACE(@definition, N'CREATE PROCEDURE [dbo].[spProfileExport]', N'ALTER PROCEDURE [dbo].[spProfileExport]');
    EXEC sys.sp_executesql @definition;
END
ELSE IF CHARINDEX(N'b.Telephone AS Telephone', @definition) = 0
    THROW 50001, 'Unexpected spProfileExport definition. Verify Telephone mapping before applying.', 1;

COMMIT TRANSACTION;
