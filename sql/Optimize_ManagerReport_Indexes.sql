-- Cover the Manager Report posting-date queries without reading wide FolioDetail rows.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.FolioDetail')
      AND name = N'IX_FolioDetail_ManagerReport_StatusDate'
)
BEGIN
    DECLARE @IndexOptions NVARCHAR(80) =
        CASE WHEN CONVERT(INT, SERVERPROPERTY('EngineEdition')) = 3
             THEN N' WITH (ONLINE = ON, MAXDOP = 2)'
             ELSE N''
        END;

    DECLARE @IndexSql NVARCHAR(MAX) = N'
        CREATE NONCLUSTERED INDEX IX_FolioDetail_ManagerReport_StatusDate
        ON dbo.FolioDetail ([Status], TransactionDate)
        INCLUDE (OriginReservationID, TransactionGroupID, IsSplit, PostType, RowState, CurrencyID, Amount)'
        + @IndexOptions + N';';

    EXEC sys.sp_executesql @IndexSql;
END;
GO
