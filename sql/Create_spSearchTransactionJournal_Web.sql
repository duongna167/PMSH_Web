-- Posting Journal web procedures: safe List Of Room filtering (SQL Server 2014 compatible).
-- Preserves the shared legacy procedures and the existing report projections/filters.
-- Input: empty for all rooms, otherwise up to 100 comma-separated 1-10 digit room numbers.
-- Leading zeros are significant. No quoted SQL-list syntax is accepted.
-- XML is passed as a bound sp_executesql parameter; room text is not concatenated into SQL.
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'dbo.spSearchTransactionJournalByTotalWeb', N'P') IS NULL
    EXEC(N'CREATE PROCEDURE dbo.spSearchTransactionJournalByTotalWeb AS RETURN 0;');
GO
ALTER PROCEDURE [dbo].[spSearchTransactionJournalByTotalWeb] 
	@CashierNo nvarchar(max),
	@GroupID nvarchar(30),
	@SubgroupID nvarchar(30),
	@TransactionCodeList nvarchar(max),
	@RoomNoList nvarchar(max),
	@FromDate nvarchar(20),
	@ToDate nvarchar(20),
	@FromProfitCode nvarchar(10),
	@ToProfitCode nvarchar(10)
As
Begin
    SET NOCOUNT ON;
    -- Room numbers are data, never part of the dynamic SQL text.
    IF DATALENGTH(ISNULL(@RoomNoList, N'')) > 4000
    BEGIN
        RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
        RETURN;
    END;
    SET @RoomNoList = LTRIM(RTRIM(ISNULL(@RoomNoList, N'')));
    DECLARE @RoomNumbers XML;
    SET @RoomNumbers = N'<rooms/>';
    IF @RoomNoList <> N''
    BEGIN
        IF @RoomNoList COLLATE Latin1_General_BIN2 LIKE N'%[^0-9, ]%'
        BEGIN
            RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
            RETURN;
        END;
        SET @RoomNumbers = CONVERT(XML, N'<rooms><room>' +
            REPLACE(@RoomNoList, N',', N'</room><room>') + N'</room></rooms>');
        IF (SELECT COUNT(*) FROM @RoomNumbers.nodes('/rooms/room') AS rooms(r)) > 100
            OR EXISTS (
                SELECT 1
                FROM @RoomNumbers.nodes('/rooms/room') AS rooms(r)
                WHERE LEN(LTRIM(RTRIM(r.value('.', 'nvarchar(4000)')))) NOT BETWEEN 1 AND 10
                   OR LTRIM(RTRIM(r.value('.', 'nvarchar(4000)'))) COLLATE Latin1_General_BIN2 LIKE N'%[^0-9]%'
            )
        BEGIN
            RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
            RETURN;
        END;
    END;

	-- 0: Khai báo biến
	declare @Command nvarchar(max)
	declare @Command1 nvarchar(max)
	--deposit code
	DECLARE @DepositCode NVARCHAR(30)
	SET @DepositCode =dbo.fnGetConfigsystem('DEPOSIT')
	--deposit Local
	DECLARE @DepositCode_1 NVARCHAR(30)
	SET @DepositCode_1 =dbo.fnGetConfigsystem('CheckedInDepositCode')	
	
	-- 1: Lấy command của Folio
		set @Command='select '+
						'a.ConfirmationNo,d.CRSNo,a.ID as FolioNo,a.AccountName,c.RoomNo as Room,b.SubgroupCode,b.GroupCode,'+
						'b.TransactionCode,b.Description,b.Supplement,b.Reference,b.TransactionDate as Time,b.TransactionDate,'+
						'a.ReservationID,a.FolioNo as WinNo,b.UserName as CashierNo,b.ShiftID,b.InvoiceNo,'+
						'c.MarketCode as Market,c.SourceCode as Source,c.Packages as Package,c.OriginCode as Origin,c.CompanyName as Company,c.GroupCode as [Group],c.AgentName as Agent,'+
						'c.CompanyName+c.AgentName+c.SourceName as ReservationHolder,c.Country,'+
						'd.MarketCode as Market_C,d.SourceCode as Source_C,d.OriginCode as Origin_C,c.CompanyName as Company_C,c.GroupCode as [Group_C],c.AgentName as Agent_C,'+
						'd.CompanyName+d.AgentName as ReservationHolder_C,CASE WHEN d.ProfileAgentID <> 0 THEN d.ProfileAgentID ELSE d.ProfileCompanyID END AS HolderCode, d.Country as Country_C,'+
						'Case when b.ProfitCenterCode='''' then ''0'' else b.ProfitCenterCode end as ProfitCenterCode,'+
						'Case when (b.CurrencyID=''VND'' and b.GroupType=1) then b.Amount else 0.00 end as CreditVND,'+
						'Case when (b.CurrencyID=''VND'' and b.GroupType!=1) then b.Amount else 0.00 end as DebitVND,'+
						'Case when (b.CurrencyID=''USD'' and b.GroupType=1) then b.Amount else 0.00 end as CreditUSD,'+
						'Case when (b.CurrencyID=''USD'' and b.GroupType!=1) then b.Amount else 0.00 end as DebitUSD, '+
						'c.ArrivalDate, c.DepartureDate, c.Country AS Nationality, p.Code AS ProfileCode '+
					'from dbo.Folio as a WITH (NOLOCK),
						  dbo.FolioDetail as b WITH (NOLOCK),
						  dbo.Reservation as c WITH (NOLOCK),
						  dbo.Reservation as d WITH (NOLOCK),
						  dbo.Profile p WITH (NOLOCK) '+
					'where b.Status=0 and a.ID=b.FolioID and c.ID=b.OriginReservationID and d.ID=b.ReservationID and a.ProfileID = p.ID '+
					'And b.TransactionCode <> '''+@DepositCode+ ''' And b.TransactionCode <> '''+@DepositCode_1+ ''' ' +
					'and DateDiff(day,b.TransactionDate,'''+@FromDate+''')<=0 '+
					'and DateDiff(day,b.TransactionDate,'''+@ToDate+''')>=0 '+
					--'AND Convert(int,b.ProfitCenterCode)>=0 AND Convert(int,b.ProfitCenterCode) <=16 '+
					'AND RowState=1'
	-- Gán Expression
		if(@CashierNo!='')
			set @Command=@Command+' and b.UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
		if(@RoomNoList!='')
			set @Command=@Command+' AND c.RoomNo IN (SELECT LTRIM(RTRIM(r.value(''.'', ''nvarchar(10)''))) FROM @RoomNumbers.nodes(''/rooms/room'') AS rooms(r))'
		--set @Command=@Command+' AND Convert(int,b.ProfitCenterCode)>='+@FromProfitCode +' AND Convert(int,b.ProfitCenterCode) <='+@ToProfitCode
		if(@TransactionCodeList!='')
			set @Command=@Command+' AND b.TransactionCode in ('''+ @TransactionCodeList+''')'
		else
			Begin
				if(@SubgroupID!='0')
					set @Command=@Command+' AND b.TransactionSubgroupID='+@SubgroupID
				else
					Begin
						if(@GroupID!='0')
							set @Command=@Command+' AND b.TransactionGroupID='+@GroupID
					End
			End
			
	--2: Lấy command1 của DepositPayment
		set @Command1='select '+
						'b.ConfirmationNo,b.CRSNo,0 as FolioNo, b.LastName as AccountName, b.RoomNo as Room,'+
						'c.SubgroupCode,c.GroupCode,a.TransactionCode, a.Description, a.Supplement, a.Reference,'+
						'a.TransactionDate as Time,a.TransactionDate, a.ReservationID, 0 as WinNo,a.UserName as CashierNo,'+
						'a.ShiftID,0 as InvoiceNo, b.MarketCode as Market, b.SourceCode as Source,b.Packages as Package,b.OriginCode as Origin,b.CompanyName as Company,b.GroupCode as [Group],b.AgentName as Agent,'+
						'b.CompanyName+b.AgentName+b.SourceName as ReservationHolder, b.Country,'+
						'b.MarketCode as Market_C, b.SourceCode as Source_C,b.OriginCode as Origin_C,b.CompanyName as Company_C,b.GroupCode as [Group_C],b.AgentName as Agent_C,'+
						'b.CompanyName+b.AgentName+b.SourceName as ReservationHolder_C, 0 AS HolderCode, b.Country as Country_C,'+
						'0 as ProfitCenterCode,'+
						'Case when (a.CurrencyID=''VND'') then 1*a.Amount else 0.00 end as CreditVND,'+
						'0.00 as DebitVND,'+
						'Case when (a.CurrencyID=''USD'') then 1*a.Amount else 0.00 end as CreditUSD,'+
						'0.00 as DebitUSD, b.ArrivalDate, b.DepartureDate, b.Country AS Nationality, p.Code AS ProfileCode '+
					'from dbo.DepositPayment as a WITH (NOLOCK) JOIN
						  dbo.Reservation as b WITH (NOLOCK) ON a.ReservationID = b.ID JOIN
						  dbo.Transactions as c WITH (NOLOCK) ON a.TransactionCode=c.Code LEFT JOIN
						  dbo.Profile p WITH (NOLOCK) ON b.ProfileIndividualID = p.ID  '+
					'where a.IsProcess=0 '+
					'And a.TransactionCode <> '''+@DepositCode+ ''' And a.TransactionCode <> '''+@DepositCode_1+ ''' ' +
					'and DateDiff(day,a.TransactionDate,'''+@FromDate+''')<=0 '+
					'and DateDiff(day,a.TransactionDate,'''+@ToDate+''')>=0 '
	-- Gán Expression
		if(@CashierNo!='')
			set @Command1=@Command1+' and a.UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
		if(@RoomNoList!='')
			set @Command1=@Command1+' AND b.RoomNo IN (SELECT LTRIM(RTRIM(r.value(''.'', ''nvarchar(10)''))) FROM @RoomNumbers.nodes(''/rooms/room'') AS rooms(r))'
		if(@TransactionCodeList!='')
			set @Command1=@Command1+' AND a.TransactionCode in ('''+ @TransactionCodeList+''')'
		else
			Begin
				if(@SubgroupID!='0')
					set @Command1=@Command1+' AND c.TransactionSubgroupID='+@SubgroupID
				else
					Begin
						if(@GroupID!='0')
							set @Command1=@Command1+' AND c.TransactionGroupID='+@GroupID
					End
			End
	--3: Lấy ra command cuối cùng
	Set @Command='select * from ( '+@Command+ ' Union All '+@Command1+') as x Order by x.TransactionCode,x.TransactionDate'		
	--print @command
	EXEC sys.sp_executesql @Command, N'@RoomNumbers XML', @RoomNumbers = @RoomNumbers;
END
GO

IF OBJECT_ID(N'dbo.spSearchTransactionJournalByNotVatInforWeb', N'P') IS NULL
    EXEC(N'CREATE PROCEDURE dbo.spSearchTransactionJournalByNotVatInforWeb AS RETURN 0;');
GO
ALTER PROCEDURE [dbo].[spSearchTransactionJournalByNotVatInforWeb] 
	@CashierNo nvarchar(max),
	@GroupID nvarchar(30),
	@SubgroupID nvarchar(30),
	@TransactionCodeList nvarchar(max),
	@RoomNoList nvarchar(max),
	@FromDate nvarchar(20),
	@ToDate nvarchar(20),
	@FromProfitCode nvarchar(10),
	@ToProfitCode nvarchar(10)
As
Begin
    SET NOCOUNT ON;
    -- Room numbers are data, never part of the dynamic SQL text.
    IF DATALENGTH(ISNULL(@RoomNoList, N'')) > 4000
    BEGIN
        RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
        RETURN;
    END;
    SET @RoomNoList = LTRIM(RTRIM(ISNULL(@RoomNoList, N'')));
    DECLARE @RoomNumbers XML;
    SET @RoomNumbers = N'<rooms/>';
    IF @RoomNoList <> N''
    BEGIN
        IF @RoomNoList COLLATE Latin1_General_BIN2 LIKE N'%[^0-9, ]%'
        BEGIN
            RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
            RETURN;
        END;
        SET @RoomNumbers = CONVERT(XML, N'<rooms><room>' +
            REPLACE(@RoomNoList, N',', N'</room><room>') + N'</room></rooms>');
        IF (SELECT COUNT(*) FROM @RoomNumbers.nodes('/rooms/room') AS rooms(r)) > 100
            OR EXISTS (
                SELECT 1
                FROM @RoomNumbers.nodes('/rooms/room') AS rooms(r)
                WHERE LEN(LTRIM(RTRIM(r.value('.', 'nvarchar(4000)')))) NOT BETWEEN 1 AND 10
                   OR LTRIM(RTRIM(r.value('.', 'nvarchar(4000)'))) COLLATE Latin1_General_BIN2 LIKE N'%[^0-9]%'
            )
        BEGIN
            RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
            RETURN;
        END;
    END;

	-----declare Khai bao bien
	declare @Command nvarchar(max)
	declare @Command1 nvarchar(max)
	--deposit code
	DECLARE @DepositCode NVARCHAR(30)
	SET @DepositCode =dbo.fnGetConfigsystem('DEPOSIT')
	--deposit Local
	DECLARE @DepositCode_1 NVARCHAR(30)
	SET @DepositCode_1 =dbo.fnGetConfigsystem('CheckedInDepositCode')	
	
	-- 1: Lấy command của Folio
	set @Command='select '+
						'a.ConfirmationNo,d.CRSNo,a.ID as FolioNo,a.AccountName,c.RoomNo as Room,b.SubgroupCode,b.GroupCode,'+
						'b.TransactionCode,b.Description,b.Supplement,b.Reference,b.TransactionDate as Time,b.TransactionDate,'+
						'a.ReservationID,a.FolioNo as WinNo,b.UserName as CashierNo,b.ShiftID,b.InvoiceNo,'+
						'c.MarketCode as Market,c.SourceCode as Source,c.Packages as Package,c.OriginCode as Origin,c.CompanyName as Company,c.GroupCode as [Group],c.AgentName as Agent,'+
						'c.CompanyName+c.AgentName+c.SourceName as ReservationHolder,c.Country,'+
						'd.MarketCode as Market_C,d.SourceCode as Source_C,d.OriginCode as Origin_C,c.CompanyName as Company_C,c.GroupCode as [Group_C],c.AgentName as Agent_C,'+
						'd.CompanyName+d.AgentName as ReservationHolder_C,CASE WHEN d.ProfileAgentID <> 0 THEN d.ProfileAgentID ELSE d.ProfileCompanyID END AS HolderCode, d.Country as Country_C,'+
						'Case when b.ProfitCenterCode='''' then ''0'' else b.ProfitCenterCode end as ProfitCenterCode,'+
						'Case when (b.CurrencyID=''VND'' and b.GroupType=1) then b.Amount else 0.00 end as CreditVND,'+
						'Case when (b.CurrencyID=''VND'' and b.GroupType!=1) then b.Amount else 0.00 end as DebitVND,'+
						'Case when (b.CurrencyID=''USD'' and b.GroupType=1) then b.Amount else 0.00 end as CreditUSD,'+
						'Case when (b.CurrencyID=''USD'' and b.GroupType!=1) then b.Amount else 0.00 end as DebitUSD, '+
						'c.ArrivalDate, c.DepartureDate, c.Country AS Nationality, p.Code AS ProfileCode '+
				'from	dbo.Folio as a WITH (NOLOCK),
						dbo.FolioDetail as b WITH (NOLOCK),
						dbo.Reservation as c WITH (NOLOCK),
						dbo.Reservation as d WITH (NOLOCK),
						dbo.Profile p WITH (NOLOCK) '+
				'where b.Status=0 and a.ID=b.FolioID and c.ID=b.OriginReservationID and d.ID=b.ReservationID and a.ProfileID = p.ID '+
				'and DateDiff(day,b.TransactionDate,'''+@FromDate+''')<=0 '+
				'and DateDiff(day,b.TransactionDate,'''+@ToDate+''')>=0 '+
				'And b.TransactionCode <> '''+@DepositCode+ ''' And b.TransactionCode <> '''+@DepositCode_1+ ''' ' +
				--'AND Convert(int,b.ProfitCenterCode)>=0 AND Convert(int,b.ProfitCenterCode) <=16 '+
				'AND (PostType=1 or (PostType>1 and RowState=PostType-1))'
	-----Gan gia tri cho Expression
	if(@CashierNo!='')
		set @Command=@Command+' and b.UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
	--
	if(@RoomNoList!='')
		set @Command=@Command+' AND c.RoomNo IN (SELECT LTRIM(RTRIM(r.value(''.'', ''nvarchar(10)''))) FROM @RoomNumbers.nodes(''/rooms/room'') AS rooms(r))'
	--
	--set @Command=@Command+' AND Convert(int,b.ProfitCenterCode)>='+@FromProfitCode +' AND Convert(int,b.ProfitCenterCode) <='+@ToProfitCode
	--
	if(@TransactionCodeList!='')
		set @Command=@Command+' AND b.TransactionCode in ('''+ @TransactionCodeList+''')'
	else
		Begin
			if(@SubgroupID!='0')
				set @Command=@Command+' AND b.TransactionSubgroupID='+@SubgroupID
			else
				Begin
					if(@GroupID!='0')
						set @Command=@Command+' AND b.TransactionGroupID='+@GroupID
				End
		End
	--2: Lấy command1 của DepositPayment
		set @Command1='select '+
						'b.ConfirmationNo,b.CRSNo,0 as FolioNo, b.LastName as AccountName, b.RoomNo as Room,'+
						'c.SubgroupCode,c.GroupCode,a.TransactionCode, a.Description, a.Supplement, a.Reference,'+
						'a.TransactionDate as Time,a.TransactionDate, a.ReservationID, 0 as WinNo,a.UserName as CashierNo,'+
						'a.ShiftID,0 as InvoiceNo, b.MarketCode as Market, b.SourceCode as Source,b.Packages as Package,b.OriginCode as Origin,b.CompanyName as Company,b.GroupCode as [Group],b.AgentName as Agent,'+
						'b.CompanyName+b.AgentName+b.SourceName as ReservationHolder,b.Country,'+
						'b.MarketCode as Market_C, b.SourceCode as Source_C,b.OriginCode as Origin_C,b.CompanyName as Company_C,b.GroupCode as [Group_C],b.AgentName as Agent_C,'+
						'b.CompanyName+b.AgentName+b.SourceName as ReservationHolder_C,0 AS HolderCode, b.Country as Country_C,'+
						'0 as ProfitCenterCode,'+
						'Case when (a.CurrencyID=''VND'') then 1*a.Amount else 0.00 end as CreditVND,'+
						'0.00 as DebitVND,'+
						'Case when (a.CurrencyID=''USD'') then 1*a.Amount else 0.00 end as CreditUSD,'+
						'0.00 as DebitUSD, b.ArrivalDate, b.DepartureDate, b.Country AS Nationality, p.Code AS ProfileCode '+
					'from dbo.DepositPayment as a,
						dbo.Reservation as b,
						dbo.Transactions as c,
						dbo.Profile p WITH (NOLOCK) '+
					'where a.ReservationID = b.ID and a.TransactionCode=c.Code and b.ProfileIndividualID = p.ID and a.IsProcess=0 '+
					'And a.TransactionCode <> '''+@DepositCode+ ''' And a.TransactionCode <> '''+@DepositCode_1+ ''' ' +
					'and DateDiff(day,a.TransactionDate,'''+@FromDate+''')<=0 '+
					'and DateDiff(day,a.TransactionDate,'''+@ToDate+''')>=0 '
	-- Gán Expression
		if(@CashierNo!='')
			set @Command1=@Command1+' and a.UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
		if(@RoomNoList!='')
			set @Command1=@Command1+' AND b.RoomNo IN (SELECT LTRIM(RTRIM(r.value(''.'', ''nvarchar(10)''))) FROM @RoomNumbers.nodes(''/rooms/room'') AS rooms(r))'
		if(@TransactionCodeList!='')
			set @Command1=@Command1+' AND a.TransactionCode in ('''+ @TransactionCodeList+''')'
		else
			Begin
				if(@SubgroupID!='0')
					set @Command1=@Command1+' AND c.TransactionSubgroupID='+@SubgroupID
				else
					Begin
						if(@GroupID!='0')
							set @Command1=@Command1+' AND c.TransactionGroupID='+@GroupID
					End
			End
	--3: Lấy ra command cuối cùng
	Set @Command='select * from ( '+@Command+ ' Union All '+@Command1+') as x Order by x.TransactionCode,x.TransactionDate'
	-----Excute query
	--print @command
	EXEC sys.sp_executesql @Command, N'@RoomNumbers XML', @RoomNumbers = @RoomNumbers;
END
GO

IF OBJECT_ID(N'dbo.spSearchTransactionJournalByVatInforWeb', N'P') IS NULL
    EXEC(N'CREATE PROCEDURE dbo.spSearchTransactionJournalByVatInforWeb AS RETURN 0;');
GO
ALTER PROCEDURE [dbo].[spSearchTransactionJournalByVatInforWeb] 
	@CashierNo nvarchar(max),
	@GroupID nvarchar(30),
	@SubgroupID nvarchar(30),
	@TransactionCodeList nvarchar(max),
	@RoomNoList nvarchar(max),
	@FromDate nvarchar(20),
	@ToDate nvarchar(20),
	@FromProfitCode nvarchar(10),
	@ToProfitCode nvarchar(10)
As
Begin
    SET NOCOUNT ON;
    -- Room numbers are data, never part of the dynamic SQL text.
    IF DATALENGTH(ISNULL(@RoomNoList, N'')) > 4000
    BEGIN
        RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
        RETURN;
    END;
    SET @RoomNoList = LTRIM(RTRIM(ISNULL(@RoomNoList, N'')));
    DECLARE @RoomNumbers XML;
    SET @RoomNumbers = N'<rooms/>';
    IF @RoomNoList <> N''
    BEGIN
        IF @RoomNoList COLLATE Latin1_General_BIN2 LIKE N'%[^0-9, ]%'
        BEGIN
            RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
            RETURN;
        END;
        SET @RoomNumbers = CONVERT(XML, N'<rooms><room>' +
            REPLACE(@RoomNoList, N',', N'</room><room>') + N'</room></rooms>');
        IF (SELECT COUNT(*) FROM @RoomNumbers.nodes('/rooms/room') AS rooms(r)) > 100
            OR EXISTS (
                SELECT 1
                FROM @RoomNumbers.nodes('/rooms/room') AS rooms(r)
                WHERE LEN(LTRIM(RTRIM(r.value('.', 'nvarchar(4000)')))) NOT BETWEEN 1 AND 10
                   OR LTRIM(RTRIM(r.value('.', 'nvarchar(4000)'))) COLLATE Latin1_General_BIN2 LIKE N'%[^0-9]%'
            )
        BEGIN
            RAISERROR(N'Invalid List Of Room. Use up to 100 comma-separated room numbers, each containing 1 to 10 digits.', 16, 1);
            RETURN;
        END;
    END;

	-- Begin: Khai báo biến
	declare @Mode int
	declare @Command nvarchar(max)
	declare @Expression nvarchar(max)
	declare @Command1 nvarchar(max)
	--deposit code
	DECLARE @DepositCode NVARCHAR(30)
	SET @DepositCode =dbo.fnGetConfigsystem('DEPOSIT')
	--deposit Local
	DECLARE @DepositCode_1 NVARCHAR(30)
	SET @DepositCode_1 =dbo.fnGetConfigsystem('CheckedInDepositCode')	
	-- 0: Lấy Mode và Set Expression
		if(@GroupID='' and @SubgroupID='' and @TransactionCodeList='')
			set @Mode=0
		else
			set @Mode=1
		-- Set Expression nếu cần
		if(@Mode=1)
			Begin
				set @Expression='select InvoiceNo from FolioDetail Where DateDiff(day,TransactionDate,'''+@FromDate+''')<=0 and DateDiff(day,TransactionDate,'''+@ToDate+''')>=0 '+
							'and IsSplit=0' --and Convert(int,ProfitCenterCode)>=0 AND Convert(int,ProfitCenterCode) <=16 
				if(@CashierNo!='')
					set @Expression=@Expression+' and UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
				if(@TransactionCodeList!='')
					set @Expression=@Expression+' AND TransactionCode in ('''+ @TransactionCodeList+''')'
				if(@SubgroupID!='0')
					set @Expression=@Expression+' AND TransactionSubGroupID='+@SubgroupID
				if(@GroupID!='0')
					set @Expression=@Expression+' AND TransactionGroupID='+@GroupID
			End
	-- 1: Lấy command của Folio
	set @Command='select '+
						'a.ConfirmationNo,d.CRSNo,a.ID as FolioNo,a.AccountName,c.RoomNo as Room,b.SubgroupCode,b.GroupCode,'+
						'b.TransactionCode,b.Description,b.Supplement,b.Reference,b.TransactionDate as Time,b.TransactionDate,'+
						'a.ReservationID,a.FolioNo as WinNo,b.UserName as CashierNo,b.ShiftID,b.InvoiceNo,'+
						'c.MarketCode as Market,c.SourceCode as Source,c.Packages as Package,c.OriginCode as Origin,c.CompanyName as Company,c.GroupCode as [Group],c.AgentName as Agent,'+
						'c.CompanyName+c.AgentName+c.SourceName as ReservationHolder,c.Country,'+
						'd.MarketCode as Market_C,d.SourceCode as Source_C,d.OriginCode as Origin_C,c.CompanyName as Company_C,c.GroupCode as [Group_C],c.AgentName as Agent_C,'+
						'd.CompanyName+d.AgentName as ReservationHolder_C,CASE WHEN d.ProfileAgentID <> 0 THEN d.ProfileAgentID ELSE d.ProfileCompanyID END AS HolderCode, d.Country as Country_C,'+
						'Case when b.ProfitCenterCode='''' then ''0'' else b.ProfitCenterCode end as ProfitCenterCode,'+
						'Case when (b.CurrencyID=''VND'' and b.GroupType=1) then b.Amount else 0.00 end as CreditVND,'+
						'Case when (b.CurrencyID=''VND'' and b.GroupType!=1) then b.Amount else 0.00 end as DebitVND,'+
						'Case when (b.CurrencyID=''USD'' and b.GroupType=1) then b.Amount else 0.00 end as CreditUSD,'+
						'Case when (b.CurrencyID=''USD'' and b.GroupType!=1) then b.Amount else 0.00 end as DebitUSD, '+
						'c.ArrivalDate, c.DepartureDate, c.Country AS Nationality, p.Code AS ProfileCode '+
				'from	dbo.Folio as a WITH (NOLOCK),
						dbo.FolioDetail as b WITH (NOLOCK),
						dbo.Reservation as c WITH (NOLOCK),
						dbo.Reservation as d WITH (NOLOCK),
						dbo.Profile p WITH (NOLOCK) '+
				'where b.Status=0 and a.ID=b.FolioID and c.ID=b.OriginReservationID and d.ID=b.ReservationID and a.ProfileID = p.ID '+
				'And b.TransactionCode <> '''+@DepositCode+ ''' And b.TransactionCode <> '''+@DepositCode_1+ ''' ' +
				'and DateDiff(day,b.TransactionDate,'''+@FromDate+''')<=0 '+
				'and DateDiff(day,b.TransactionDate,'''+@ToDate+''')>=0 '+
				--'AND Convert(int,b.ProfitCenterCode)>=0 AND Convert(int,b.ProfitCenterCode) <=16 '+
				'AND IsSplit=0'
	-----Gan gia tri cho Expression
	if(@CashierNo!='')
		set @Command=@Command+' and b.UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
	--
	if(@RoomNoList!='')
		set @Command=@Command+' AND c.RoomNo IN (SELECT LTRIM(RTRIM(r.value(''.'', ''nvarchar(10)''))) FROM @RoomNumbers.nodes(''/rooms/room'') AS rooms(r))'
	-- Mode
	if(@Mode=1)
		set @Command=@Command+ ' AND b.InvoiceNo in('+@Expression+')'
	
	--2: Lấy command1 của DepositPayment
		set @Command1='select '+
						'b.ConfirmationNo,b.CRSNo,0 as FolioNo, b.LastName as AccountName, b.RoomNo as Room,'+
						'c.SubgroupCode,c.GroupCode,a.TransactionCode, a.Description, a.Supplement, a.Reference,'+
						'a.TransactionDate as Time,a.TransactionDate, a.ReservationID, 0 as WinNo,a.UserName as CashierNo,'+
						'a.ShiftID,0 as InvoiceNo, b.MarketCode as Market, b.SourceCode as Source,b.Packages as Package,b.OriginCode as Origin,b.CompanyName as Company,b.GroupCode as [Group],b.AgentName as Agent,'+
						'b.CompanyName+b.AgentName+b.SourceName as ReservationHolder,b.Country,'+
						'b.MarketCode as Market_C, b.SourceCode as Source_C,b.OriginCode as Origin_C,b.CompanyName as Company_C,b.GroupCode as [Group_C],b.AgentName as Agent_C,'+
						'b.CompanyName+b.AgentName+b.SourceName as ReservationHolder_C,0 AS HolderCode, b.Country as Country_C,'+
						'0 as ProfitCenterCode,'+
						'Case when (a.CurrencyID=''VND'') then 1*a.Amount else 0.00 end as CreditVND,'+
						'0.00 as DebitVND,'+
						'Case when (a.CurrencyID=''USD'') then 1*a.Amount else 0.00 end as CreditUSD,'+
						'0.00 as DebitUSD, b.ArrivalDate, b.DepartureDate, b.Country AS Nationality, p.Code AS ProfileCode  '+
					'from dbo.DepositPayment as a,
						dbo.Reservation as b,
						dbo.Transactions as c,
						dbo.Profile p WITH (NOLOCK) '+
					'where a.ReservationID = b.ID and a.TransactionCode=c.Code and b.ProfileIndividualID = p.ID and a.IsProcess=0 '+
					'And a.TransactionCode <> '''+@DepositCode+ ''' And a.TransactionCode <> '''+@DepositCode_1+ ''' ' +
					'and DateDiff(day,a.TransactionDate,'''+@FromDate+''')<=0 '+
					'and DateDiff(day,a.TransactionDate,'''+@ToDate+''')>=0 '
	-- Gán Expression
		if(@CashierNo!='')
			set @Command1=@Command1+' and a.UserName  IN ('+ char(39)+@CashierNo+ char(39) +') '
		if(@RoomNoList!='')
			set @Command1=@Command1+' AND b.RoomNo IN (SELECT LTRIM(RTRIM(r.value(''.'', ''nvarchar(10)''))) FROM @RoomNumbers.nodes(''/rooms/room'') AS rooms(r))'
		if(@TransactionCodeList!='')
			set @Command1=@Command1+' AND a.TransactionCode in ('''+ @TransactionCodeList+''')'
		else
			Begin
				if(@SubgroupID!='0')
					set @Command1=@Command1+' AND c.TransactionSubgroupID='+@SubgroupID
				else
					Begin
						if(@GroupID!='0')
							set @Command1=@Command1+' AND c.TransactionGroupID='+@GroupID
					End
			End
	--3: Lấy ra command cuối cùng
	Set @Command='select * from ( '+@Command+ ' Union All '+@Command1+') as x Order by x.TransactionCode,x.TransactionDate'
	-----Excute query
	--print @command
	EXEC sys.sp_executesql @Command, N'@RoomNumbers XML', @RoomNumbers = @RoomNumbers;
END
GO
