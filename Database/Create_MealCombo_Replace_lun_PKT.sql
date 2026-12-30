/* Catalog change requested for the test PMS: remove lun / PKT and create Combo.
   Execute as a single transaction. Existing BV / DN / LN and their prices stay intact.
   Combo details cover the common current validity window, so it cannot be selected
   with only some of its meals in date. Does not modify existing reservations. */
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF DB_NAME()<>N'oneSPMS_new' THROW 51000,'This change is restricted to oneSPMS_new.',1;
BEGIN TRY
    BEGIN TRANSACTION;
    SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    SELECT ID,Code INTO #Remove FROM dbo.Package WITH(UPDLOCK,HOLDLOCK) WHERE Code IN('lun','PKT');
    IF (SELECT COUNT(*) FROM #Remove)<>2 THROW 51000,'Expected exactly the lun and PKT packages; no changes made.',1;
    IF EXISTS(SELECT 1 FROM dbo.Package WHERE Code='Combo') THROW 51000,'Combo already exists; no changes made.',1;
    IF (SELECT COUNT(*) FROM dbo.Package WHERE Code IN('BV','DN','LN') AND Active=1)<>3
        THROW 51000,'The three active source packages BV, DN and LN are required.',1;

    -- Guard every numeric package reference before deleting the two obsolete headers.
    DECLARE references_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT t.name FROM sys.tables t JOIN sys.columns c ON c.object_id=t.object_id
        WHERE t.schema_id=SCHEMA_ID('dbo') AND c.name='PackageID'
            AND t.name NOT IN('PackageDetail','PackageDetailtmp');
    DECLARE @Table sysname,@Sql nvarchar(max),@References bigint;
    OPEN references_cursor;
    FETCH NEXT FROM references_cursor INTO @Table;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SET @Sql=N'SELECT @n=COUNT_BIG(*) FROM dbo.'+QUOTENAME(@Table)+N' WHERE PackageID IN(SELECT ID FROM #Remove);';
        EXEC sys.sp_executesql @Sql,N'@n bigint OUTPUT',@n=@References OUTPUT;
        IF @References>0
        BEGIN
            DECLARE @Error nvarchar(2048)=N'An obsolete package is still used in '+@Table+N'; catalog change rolled back.';
            THROW 51000,@Error,1;
        END;
        FETCH NEXT FROM references_cursor INTO @Table;
    END;
    CLOSE references_cursor;
    DEALLOCATE references_cursor;

    DECLARE @Today date=(SELECT TOP(1) BusinessDate FROM dbo.BusinessDate);
    SELECT detail.*,source.Code SourceCode INTO #Components
    FROM dbo.PackageDetail detail JOIN dbo.Package source ON source.ID=detail.PackageID
    WHERE source.Code IN('BV','DN','LN') AND detail.StartDate<=@Today AND detail.EndDate>=@Today;
    IF (SELECT COUNT(DISTINCT SourceCode) FROM #Components)<>3
        THROW 51000,'Each source package must have current details.',1;
    IF (SELECT COUNT(DISTINCT CurrencyID) FROM #Components)<>1
        THROW 51000,'Source package currencies differ.',1;
    DECLARE @Begin datetime=(SELECT MAX(StartDate) FROM #Components),@End datetime=(SELECT MIN(EndDate) FROM #Components);
    IF @Begin>@End OR @End<DATEADD(day,1,@Today) THROW 51000,'No common package validity window covers the current stay.',1;

    INSERT dbo.Package(Code,Name,Description,Type,ForecastGroupID,PackageList,TaxInclusive,TransCodeAlt,
        ArticlesCodeAlt,Allowance,TrnCodeProfit,TrnCodeLoss,IncludedInRate,RateSeparateLine,RateCombineLine,
        UserInsertID,CreateDate,UserUpdateID,UpdateDate,Safari,Active,Breakfast,Lunch,Dinner,VAP,TextInNightAudit)
    SELECT 'Combo',N'Combo',N'Combo BV + DN + LN',Type,ForecastGroupID,'',TaxInclusive,TransCodeAlt,
        ArticlesCodeAlt,Allowance,TrnCodeProfit,TrnCodeLoss,1,0,0,
        0,GETDATE(),0,GETDATE(),Safari,1,1,1,1,VAP,N'Combo BV + DN + LN'
    FROM dbo.Package WHERE Code='BV';
    DECLARE @ComboID int=CONVERT(int,SCOPE_IDENTITY());
    INSERT dbo.PackageDetail(PackageID,SeasonID,StartDate,EndDate,TransCode,ArticlesCode,TransCodeOver,
        ArticlesCodeOver,Description,Price,CurrencyID,AllowanceAmount,RhythmPostingID,CalculationRuleID,
        PostingDate,PostingDay,PriceAfterTax,IsTaxInclude,UserInsertID,CreateDate,UserUpdateID,UpdateDate)
    SELECT @ComboID,SeasonID,@Begin,@End,TransCode,ArticlesCode,TransCodeOver,ArticlesCodeOver,
        Description,Price,CurrencyID,AllowanceAmount,RhythmPostingID,CalculationRuleID,
        PostingDate,PostingDay,PriceAfterTax,IsTaxInclude,0,GETDATE(),0,GETDATE()
    FROM #Components;

    -- Exercise the same procedure used by New Reservation's package picker.
    CREATE TABLE #Preview(Code nvarchar(255),TransCode nvarchar(100),ArticlesCode nvarchar(100),
        Name nvarchar(255),Price decimal(28,6),PriceAfterTax decimal(28,6),IsTaxInclude bit,
        CurrencyID nvarchar(20),StartDate datetime,EndDate datetime,PostingDate datetime,
        PostingDay nvarchar(255),PostingRhythmID int,PackageID int,PackageDetailID int,
        Description nvarchar(1000),CalculationRuleID int);
    DECLARE @Departure datetime=DATEADD(day,1,@Today);
    INSERT #Preview EXEC dbo.spReservationPackageScreen @PackageID=@ComboID,@ArrivalDate=@Today,@DepartureDate=@Departure;
    IF (SELECT COUNT(*) FROM #Preview)<>(SELECT COUNT(*) FROM #Components)
        THROW 51000,'The reservation picker did not return every Combo component.',1;

    DELETE FROM dbo.PackageDetailtmp WHERE PackageID IN(SELECT ID FROM #Remove);
    DELETE FROM dbo.PackageDetail WHERE PackageID IN(SELECT ID FROM #Remove);
    DELETE FROM dbo.Package WHERE ID IN(SELECT ID FROM #Remove);
    IF EXISTS(SELECT 1 FROM dbo.Package WHERE Code IN('lun','PKT')) THROW 51000,'An obsolete package remains.',1;
    IF NOT EXISTS(SELECT 1 FROM dbo.Package WHERE ID=@ComboID AND Breakfast=1 AND Lunch=1 AND Dinner=1 AND IncludedInRate=1)
        THROW 51000,'Combo meal flags are incomplete.',1;
    COMMIT;
    SELECT 'Committed' Result,@ComboID ComboID,@Begin ValidFrom,@End ValidTo,
        (SELECT COUNT(*) FROM #Preview) DetailRows,(SELECT SUM(PriceAfterTax) FROM #Preview) PriceAfterTax;
    SELECT ID,Code,Description,Active,IncludedInRate,Breakfast,Lunch,Dinner FROM dbo.Package ORDER BY Code;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT>0 ROLLBACK;
    THROW;
END CATCH;
