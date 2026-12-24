-- Remove the BusinessDate restriction; keep the existing inclusive arrival range.
-- Shared procedure: affects every caller, including staying form3.
SET NOCOUNT ON;
DECLARE @sql nvarchar(max) = OBJECT_DEFINITION(OBJECT_ID(N'dbo.spGuestStayOver_New1'));
IF @sql IS NULL THROW 50001, 'spGuestStayOver_New1 definition is unavailable.', 1;
DECLARE @predicate nvarchar(200) = N'and a.ArrivalDate = (select BusinessDate from BusinessDate)';
IF CHARINDEX(@predicate, @sql) = 0
    THROW 50002, 'Expected BusinessDate predicate not found. Review the procedure before applying.', 1;
SET @sql = REPLACE(@sql, @predicate, N'-- ArrivalDate is filtered by @FromDate and @ToDate above.');
SET @sql = REPLACE(@sql, N'CREATE PROCEDURE', N'ALTER PROCEDURE');
EXEC sys.sp_executesql @sql;
GO
