-- WinForm form1/form2 call this procedure with only @FromDate and @ToDate.
-- Add an optional @Country default; preserve the original query and filters.
SET NOCOUNT ON;
DECLARE @sql nvarchar(max) = OBJECT_DEFINITION(OBJECT_ID(N'dbo.spGuestStayOver_New1'));
IF @sql IS NULL THROW 50001, 'spGuestStayOver_New1 definition is unavailable.', 1;
IF @sql LIKE N'%@Country nvarchar(50) = N''ALL''%'
    RETURN;
IF @sql NOT LIKE N'%@Country nvarchar(50)%'
    THROW 50002, 'Unexpected @Country declaration; review the procedure manually.', 1;
SET @sql = REPLACE(@sql, N'CREATE PROCEDURE', N'ALTER PROCEDURE');
SET @sql = REPLACE(@sql, N'@Country nvarchar(50)', N'@Country nvarchar(50) = N''ALL''');
EXEC sys.sp_executesql @sql;
GO
