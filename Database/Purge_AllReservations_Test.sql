/* Reservation-only cleanup for the configured test database.
   Default is a count-only preview. Execution requires setting @Execute to 1.
   Keeps guest/configuration catalogs, HK/maintenance status, Business Date and identity sequences.
   No hardware/card-system database commands are issued. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Execute bit = 0;
IF DB_NAME() <> N'oneSPMS_new' THROW 51000, 'This cleanup is restricted to oneSPMS_new.', 1;
IF EXISTS(SELECT 1 FROM dbo.ConfigSystem WHERE KeyName='RunNightAudit' AND KeyValue IN('1','true'))
    THROW 51000, 'Night Audit is running; cleanup was not started.', 1;
IF EXISTS(SELECT 1 FROM dbo.HuneAgentOperation WHERE State IN('Prepared','Reconciling','Pending'))
    THROW 51000, 'A room-card operation is active; cleanup was not started.', 1;

DECLARE @Plan TABLE(Seq int IDENTITY PRIMARY KEY, TableName sysname UNIQUE, Predicate nvarchar(max));
-- Financial children before their folio headers. A positive PMS folio reference is
-- also removed when it is an old orphan, since no reservations/folios will remain.
INSERT @Plan(TableName,Predicate) VALUES
 ('PrintVoucherHistory','FolioDetailID>0'),
 ('EInvoiceProviderExecutionLog','FolioVATID>0'),
 ('tblAdjustInvoiceLog','FolioVATID>0'),
 ('tblInvoiceChangeLog','FolioVATID>0'),
 ('tblPulishInvoiceLog','FolioVATID>0'),
 ('tblUploadInvoiceLog','FolioVATID>0'),
 ('FolioVATDetail',NULL),('FolioVAT',NULL),
 ('ARAccountReceivableTrans','FolioID>0 OR FolioDetailID>0'),
 ('AccountReceivableTrans','FolioID>0'),('ARPayment','FolioID>0'),
 ('ExchangeHistory','FromFolioDetaiID>0 OR ToFolioDetailID>0'),
 ('PostingHistory',NULL),('FolioDetail',NULL),('Folio',NULL),
 ('AdvanceBill',NULL),('CancellationCharge',NULL),('CancellationRsq',NULL),
 ('DepositTransfer',NULL),('DepositPayment',NULL),('DepositRsq',NULL),
 ('ExchangeCurrency',NULL),
 ('HuneLostCardReport',NULL),('HuneReservationKeyIssue',NULL),('HuneAgentOperation',NULL),
 ('MealChangeHistory',NULL),('MealDailyUsing',NULL),
 ('Interface_SmartCard',NULL),('VincardCutKey',NULL),
 ('Interface',NULL),('TelephoneSwitch',NULL),
 ('ConfirmationLetter',NULL),('SurveyEmails','ReservationID>0'),
 ('PaymentMethod','ReservationID>0'),('RestaurantPayment','ReservationID>0'),
 ('RestaurantTransReceipt','ReservationID>0'),('tmpRestaurantTransReceipt','ReservationID>0'),
 ('WaitList',NULL),('RoomMove',NULL),('Routing',NULL),('RoutingPM',NULL),
 ('ReservationAccompany',NULL),('ReservationAlerts',NULL),('ReservationAmountByCurrency',NULL),
 ('ReservationCancellation',NULL),('ReservationCommission',NULL),('ReservationConfirmationForm',NULL),
 ('ReservationCreditCard',NULL),('ReservationFixedCharge',NULL),
 ('ReservationGroupAmountByCurrency',NULL),('ReservationGroup',NULL),
 ('ReservationItemInventory',NULL),('ReservationMemberCard',NULL),('ReservationOptions',NULL),
 ('ReservationPackage',NULL),('ReservationPromotion',NULL),('ReservationRate',NULL),
 ('ReservationSpecial',NULL),('ReservationTraces',NULL),('ReservationUserActivityLogTemp',NULL),
 ('Message',NULL),('WakeUpCall',NULL),('dat',NULL),
 ('ActivityLog','TableName IN (''Reservation'',''ReservationPackage'',''ReservationRate'',''ReservationOptions'',''ReservationGroup'',''Folio'',''FolioDetail'',''RoomMove'',''Routing'')'),
 ('History','TableName IN (''Reservation'',''ReservationPackage'',''ReservationRate'',''ReservationOptions'',''ReservationGroup'',''Folio'',''FolioDetail'',''RoomMove'',''Routing'')'),
 ('RoomStatusHistory','Action IN (''Check In'',''Check Out'',''Room Move'',''Room Move status repair'')'),
 ('tmpGuestLedgerDetail',NULL),('tmpGuestTrialBalance',NULL),('tmpReservationSummary',NULL),
 ('tmpRmgHouseAssignment',NULL),('tmpRptHouseStatus',NULL),('tmpRptRevenueOrigin',NULL);

-- Rebuildable room/reservation availability and reporting caches, not room inventory/configuration.
INSERT @Plan(TableName,Predicate)
SELECT name,NULL FROM sys.tables
WHERE schema_id=SCHEMA_ID('dbo') AND name LIKE 'rmgtmp%'
    AND name NOT IN(SELECT TableName FROM @Plan);
DELETE p FROM @Plan p WHERE OBJECT_ID(N'dbo.'+QUOTENAME(TableName),'U') IS NULL;
-- Room/Reservation/Package/Profile and all other catalog tables are intentionally
-- absent from this child-delete plan. The reservation root is deleted separately.
IF EXISTS(SELECT 1 FROM @Plan WHERE TableName IN('Room','Profile','Package','PackageDetail','RoomType','RateCode','Users','ReservationType'))
    THROW 51000, 'A catalog table was unexpectedly included in the cleanup plan.', 1;

DECLARE @Counts TABLE(TableName sysname, RowsAffected bigint, Operation varchar(12));
DECLARE @Table sysname,@Predicate nvarchar(max),@Sql nvarchar(max),@Rows bigint;
DECLARE plan_cursor CURSOR LOCAL FAST_FORWARD FOR SELECT TableName,Predicate FROM @Plan ORDER BY Seq;
OPEN plan_cursor;
FETCH NEXT FROM plan_cursor INTO @Table,@Predicate;
WHILE @@FETCH_STATUS=0
BEGIN
    SET @Sql=N'SELECT @n=COUNT_BIG(*) FROM dbo.'+QUOTENAME(@Table)
        +CASE WHEN @Predicate IS NULL THEN N'' ELSE N' WHERE '+@Predicate END;
    EXEC sys.sp_executesql @Sql,N'@n bigint OUTPUT',@n=@Rows OUTPUT;
    INSERT @Counts VALUES(@Table,@Rows,'Preview');
    FETCH NEXT FROM plan_cursor INTO @Table,@Predicate;
END;
CLOSE plan_cursor;
DEALLOCATE plan_cursor;
SELECT DB_NAME() DatabaseName,TableName,RowsAffected,Operation FROM @Counts WHERE RowsAffected>0 ORDER BY TableName;
SELECT COUNT(*) ReservationsToDelete FROM dbo.Reservation;
IF @Execute=0 RETURN;
DELETE @Counts;

BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @LockResult int;
    EXEC @LockResult=sys.sp_getapplock @Resource='PMS:ReservationCleanup',@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=10000;
    IF @LockResult<0 THROW 51000, 'Cannot acquire the reservation cleanup lock.', 1;
    SELECT ID INTO #DeletedReservations FROM dbo.Reservation WITH(TABLOCKX,HOLDLOCK);
    SELECT DISTINCT ProfileIndividualID ID INTO #GuestProfiles FROM dbo.Reservation WHERE ProfileIndividualID>0;
    SELECT ID,HKStatusID,RoomStatus INTO #RoomCondition FROM dbo.Room;
    SELECT 'Profile' TableName,COUNT_BIG(*) N INTO #CatalogCounts FROM dbo.Profile
    UNION ALL SELECT 'Room',COUNT_BIG(*) FROM dbo.Room
    UNION ALL SELECT 'RoomType',COUNT_BIG(*) FROM dbo.RoomType
    UNION ALL SELECT 'Package',COUNT_BIG(*) FROM dbo.Package
    UNION ALL SELECT 'PackageDetail',COUNT_BIG(*) FROM dbo.PackageDetail
    UNION ALL SELECT 'RateCode',COUNT_BIG(*) FROM dbo.RateCode
    UNION ALL SELECT 'ReservationType',COUNT_BIG(*) FROM dbo.ReservationType
    UNION ALL SELECT 'Users',COUNT_BIG(*) FROM dbo.Users;

    DECLARE delete_cursor CURSOR LOCAL FAST_FORWARD FOR SELECT TableName,Predicate FROM @Plan ORDER BY Seq;
    OPEN delete_cursor;
    FETCH NEXT FROM delete_cursor INTO @Table,@Predicate;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SET @Sql=N'DELETE FROM dbo.'+QUOTENAME(@Table)
            +CASE WHEN @Predicate IS NULL THEN N'' ELSE N' WHERE '+@Predicate END+N'; SET @n=@@ROWCOUNT;';
        EXEC sys.sp_executesql @Sql,N'@n bigint OUTPUT',@n=@Rows OUTPUT;
        INSERT @Counts VALUES(@Table,@Rows,'Delete');
        FETCH NEXT FROM delete_cursor INTO @Table,@Predicate;
    END;
    CLOSE delete_cursor;
    DEALLOCATE delete_cursor;
    DELETE FROM dbo.Reservation;
    INSERT @Counts VALUES('Reservation',@@ROWCOUNT,'Delete');
    UPDATE dbo.Profile SET FirstReservation='19000101',LastReservation='19000101',RoomNights=0
    WHERE ID IN(SELECT ID FROM #GuestProfiles);
    INSERT @Counts VALUES('Profile stay statistics',@@ROWCOUNT,'Reset');
    UPDATE dbo.Room SET FOStatus=0,HKFOStatus=0,CurrResvStatus=0,FOPerson=0,HKPersons=0,MainGuestNationality=''
    WHERE ISNULL(FOStatus,0)<>0 OR ISNULL(HKFOStatus,0)<>0 OR ISNULL(CurrResvStatus,0)<>0
        OR ISNULL(FOPerson,0)<>0 OR ISNULL(HKPersons,0)<>0 OR ISNULL(MainGuestNationality,'')<>'';
    INSERT @Counts VALUES('Room occupancy',@@ROWCOUNT,'Reset');

    -- Verify the selected cleanup scope, including old positive reservation-ID orphans.
    DECLARE verify_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT DISTINCT t.name,c.name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
        WHERE t.schema_id=SCHEMA_ID('dbo') AND c.name IN('ReservationID','FromReservationID','ToReservationID','OriginReservationID','ReservationPostID');
    DECLARE @Column sysname;
    OPEN verify_cursor;
    FETCH NEXT FROM verify_cursor INTO @Table,@Column;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SET @Sql=N'SELECT @n=COUNT_BIG(*) FROM dbo.'+QUOTENAME(@Table)+N' WHERE '+QUOTENAME(@Column)+N'>0;';
        EXEC sys.sp_executesql @Sql,N'@n bigint OUTPUT',@n=@Rows OUTPUT;
        IF @Rows>0
        BEGIN
            DECLARE @Error nvarchar(2048)=N'Reservation-linked rows remain in '+@Table+N'.'+@Column+N'; cleanup rolled back.';
            THROW 51000,@Error,1;
        END;
        FETCH NEXT FROM verify_cursor INTO @Table,@Column;
    END;
    CLOSE verify_cursor;
    DEALLOCATE verify_cursor;
    IF EXISTS(SELECT 1 FROM dbo.Reservation) OR EXISTS(SELECT 1 FROM dbo.Folio) OR EXISTS(SELECT 1 FROM dbo.FolioDetail)
        THROW 51000, 'Reservation or folio rows remain; cleanup rolled back.', 1;
    IF EXISTS(SELECT 1 FROM dbo.Room WHERE FOStatus<>0 OR HKFOStatus<>0 OR CurrResvStatus<>0)
        THROW 51000, 'A room is still marked occupied; cleanup rolled back.', 1;
    IF EXISTS(SELECT 1 FROM #RoomCondition before JOIN dbo.Room after ON after.ID=before.ID
        WHERE ISNULL(before.HKStatusID,-1)<>ISNULL(after.HKStatusID,-1) OR ISNULL(before.RoomStatus,-1)<>ISNULL(after.RoomStatus,-1))
        THROW 51000, 'Housekeeping/maintenance condition changed; cleanup rolled back.', 1;
    DECLARE catalog_cursor CURSOR LOCAL FAST_FORWARD FOR SELECT TableName,N FROM #CatalogCounts;
    DECLARE @Before bigint;
    OPEN catalog_cursor;
    FETCH NEXT FROM catalog_cursor INTO @Table,@Before;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SET @Sql=N'SELECT @n=COUNT_BIG(*) FROM dbo.'+QUOTENAME(@Table);
        EXEC sys.sp_executesql @Sql,N'@n bigint OUTPUT',@n=@Rows OUTPUT;
        IF @Rows<>@Before THROW 51000, 'A catalog count changed; cleanup rolled back.', 1;
        FETCH NEXT FROM catalog_cursor INTO @Table,@Before;
    END;
    CLOSE catalog_cursor;
    DEALLOCATE catalog_cursor;
    COMMIT;
    SELECT DB_NAME() DatabaseName,TableName,RowsAffected,Operation FROM @Counts WHERE RowsAffected>0 ORDER BY Operation,TableName;
    SELECT 'Committed' Result,(SELECT COUNT(*) FROM dbo.Reservation) RemainingReservations,
        (SELECT COUNT(*) FROM dbo.Folio) RemainingFolios,(SELECT COUNT(*) FROM dbo.FolioDetail) RemainingFolioDetails,
        (SELECT BusinessDate FROM dbo.BusinessDate) BusinessDate;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    THROW;
END CATCH;
