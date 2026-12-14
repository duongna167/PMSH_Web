-- Exact operations applied to oneSPMS_WEB during this audit.
-- Preserve the verified backup and inspect the apply journal before reuse.
-- These batches describe the original upgrade; CREATE statements are not rerunnable.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
GO

-- followup_module spOOOSload
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE dbo.[spOOOSload]
    @Status int,
    @RoomNo nvarchar(300),
    @RoomClassID int,
    @FromDate datetime,
    @ToDate datetime,
    @Zone nvarchar(200) = N''
AS
BEGIN
    DECLARE @sql nvarchar(4000);

    SET @sql = '
    SELECT a.ID, 
           a.Code,
           a.RoomNo as ''Room No'',
		          a.RoomID as ''RoomID'',
           d.Code as ''Room Type'',
           c.Floor,
           z.Code as ''Zone'',
           a.FromDateOOO as ''From Date'', 
           a.ToDateOOO as ''To Date'', 
           ''No Of Nights'' = DATEDIFF(day, a.FromDateOOO, a.ToDateOOO),
           h.Code as ''Reason Code'', 
           a.ReasonNote as ''Reason'',
		      a.ReasonID as ''ReasonID'',
			  a.ReturnStatus as ReturnStatusID,
           ''Status'' = CASE
                           WHEN a.OOOStatus = 1 THEN ''OOO''
                           WHEN a.OOOStatus = 2 THEN ''OOS''
                       END,
           ''Return Status'' = dbo.fnGetHkpStatus(a.ReturnStatus),
           e.FirstName + '' '' + e.MiddleName + '' '' + e.LastName as ''User Create'', 
           a.CreateDate as ''Created Date'', 
           f.FirstName + '' '' + f.MiddleName + '' '' + f.LastName as ''User Update'', 
           a.UpdateDate as ''Updated Date''
    FROM BusinessBlock AS a 
         LEFT OUTER JOIN [Users] AS e ON a.UserInsertID = e.ID
         LEFT OUTER JOIN Users AS f ON a.UserUpdateID = f.ID,
         Room AS c, 
         RoomType AS d, 
         Zone AS z, 
         Comment AS h
    WHERE a.RoomID > 0 
      AND a.RoomID = c.ID 
      AND c.ZoneID = z.ID  
      AND DATEDIFF(day, a.ToDateOOO, ''' + CONVERT(nvarchar, @FromDate, 120) + ''') <= 0
      AND DATEDIFF(day, a.FromDateOOO, ''' + CONVERT(nvarchar, @ToDate, 120) + ''') >= 0
      AND c.RoomTypeID = d.ID 
      AND a.ReasonID = h.ID ';

    DECLARE @condition nvarchar(2000) = '';

    -- Lá»c theo Status
    IF (@Status <> 0)
        SET @condition = @condition + ' AND a.OOOStatus = ' + CONVERT(nvarchar, @Status);

    -- Lá»c theo RoomNo
    IF (@RoomNo <> '')
        SET @condition = @condition + ' AND c.RoomNo IN (' + CHAR(39) + REPLACE(@RoomNo, ',', CHAR(39) + ',' + CHAR(39)) + CHAR(39) + ')';

    -- Lá»c theo RoomClassID
    IF (@RoomClassID <> 0)
        SET @condition = @condition + ' AND d.RoomClassID = ' + CONVERT(nvarchar, @RoomClassID);

    -- Lá»c theo Zone
    IF (ISNULL(@Zone, '') <> '')
        SET @condition = @condition + ' AND z.Code IN (SELECT value FROM dbo.STRING_SPLIT(''' + @Zone + ''', '',''))';

    EXEC(@sql + @condition + ' ORDER BY a.CreateDate DESC');
END
GO

-- followup_module spReservationAssignRoom
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE dbo.[spReservationAssignRoom]
    @Name nvarchar(50),
    @RoomType nvarchar(20),
    @Group nvarchar(150),
    @ReservationType nvarchar(100),
    @BusinessBlock nvarchar(30),
    @VIP nvarchar(50),
    @CRSNo nvarchar(30),
    @ConfirmationNo nvarchar(50),
    @ArrivalDate datetime,
    @RoomNo nvarchar(20),
    @Zone nvarchar(100) = N''
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)

SET @sql ='SELECT dbo.fnGetHkpStatus(b.HKStatusID) AS [HKStatus],
		  a.RoomNo,
		  a.RoomType, 
		  a.ConfirmationNo,
		  a.CRSNo,
		  a.ReservationNo,
		  a.LastName AS GuestName, 
		  a.ETA,
		  a.NoOfRoom Rms, 
          a.DepartureDate, 
		  a.NoOfAdult Adults, 
		  a.NoOfChild Child,
		  a.NoOfChild1 Child1, 
		  a.NoOfChild2 Child2,
		  Case when a.MainGuest = 1 then '+char(39)+ 'X' +char(39)+' ELSE  '+char(39)+ '' +char(39)+' END AS [MG],
		  a.ReservationTypeCode, 
		  a.AgentName AS Agent,
		  a.SourceName AS Source, 
          a.CompanyName AS Company, 
		  a.GroupName AS [Group], 
		  a.ID, 
		  a.ProfileIndividualID, 
          a.RoomTypeID,
		  a.RoomID,
		  a.Color,
		  a.ShareRoom,
		  a.Status,
		  a.RateCodeID
FROM      dbo.Reservation a WITH (NOLOCK) LEFT JOIN
		  dbo.Room b WITH (NOLOCK) ON a.RoomID = b.ID
		    LEFT JOIN dbo.RoomType rt WITH (NOLOCK) ON a.RoomType = rt.Code
WHERE	  DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,@ArrivalDate) + ''') = 0 
		  AND (a.Status = 0 OR a.Status = 5)
		  AND a.MainGuest = 1 
		  AND a.ReservationNo > 0 '

SET @Condition = '';

IF(@Name IS NOT NULL AND @Name <> '')
	SET @Condition =@Condition + ' AND a.LastName like N'+char(39)+  '%'+@Name+'%' +char(39)+' '

IF(@RoomType <> '')
	SET @Condition = @Condition + ' AND a.RoomType = '+ char(39)+@RoomType+ char(39) 

IF(@Group IS NOT NULL AND @Group <> '')
	SET @Condition = @Condition + ' AND a.GroupName like N'+char(39)+ '%'+@Group+'%' +char(39)+' ' 

IF(@ReservationType IS NOT NULL AND @ReservationType <> '')
	SET @Condition =@Condition + ' AND a.ReservationTypeCode like N'+char(39)+  '%'+@ReservationType+'%' +char(39)+' '

IF(@BusinessBlock IS NOT NULL AND @BusinessBlock <> '')
	SET @Condition =@Condition + ' AND a.BusinessBlockCode like N'+char(39)+  '%'+@BusinessBlock+'%' +char(39)+' '

IF(@VIP IS NOT NULL AND @VIP <> '')
	SET @Condition =@Condition + ' AND a.VIP like N'+char(39)+  '%'+@VIP+'%' +char(39)+' '

IF(@ConfirmationNo <> '')
	SET @Condition = @Condition + ' AND a.ConfirmationNo = '+ char(39)+@ConfirmationNo+ char(39) 

IF(@CRSNo <> '')
	SET @Condition = @Condition + ' AND a.CRSNo = '+ char(39)+@CRSNo+ char(39) 

IF(@RoomNo <> '')
	SET @Condition = @Condition + ' AND a.RoomNo IN ('+ char(39)+@RoomNo+ char(39)+') '
	IF(ISNULL(@Zone, '') <> '')
        SET @Condition += ' AND rt.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(''' + @Zone + ''', '','')) '


exec(@sql + @Condition + ' ORDER BY a.ID DESC')

END







































GO

-- followup_module spRptHistoryAndForecast
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE [dbo].[spRptHistoryAndForecast]
    @FromDate datetime = '2023/07/01',
    @ToDate   datetime = '2023/07/31',
    @Zone NVARCHAR(100) = NULL
AS
DECLARE @BusinessDate datetime
SET @BusinessDate = (SELECT TOP 1 BusinessDate FROM BusinessDate)

DECLARE @TotalRoom FLOAT
SET @TotalRoom = (
    SELECT COUNT(r.ID)
    FROM Room r
    JOIN RoomType rt ON r.RoomTypeCode = rt.Code
    WHERE rt.ID <> 8
      AND (
        @Zone IS NULL OR @Zone = ''
        OR EXISTS (
            SELECT 1 
            FROM dbo.STRING_SPLIT(REPLACE(@Zone, '''', ''), ',') z
            WHERE LTRIM(RTRIM(z.value)) = CAST(rt.ZoneCode AS NVARCHAR)
        )
      )
)

BEGIN
    SET NOCOUNT ON;

    -- HISTORY
    SELECT 'History' as Groups 
        ,a.Date
        ,ISNULL(g.NoOfRoom,0) As TotalOcc
        ,ISNULL(b.ID,0) as ArrRoom
        ,COUNT(CASE WHEN a.MarketID = 10 THEN 1 END) AS Comp
        ,COUNT(CASE WHEN a.MarketID = 10 THEN 1 END) AS HouseUse
        ,g.NoOfAdult as Adul
        ,ISNULL(c.ID,0) as DepRoom
        ,ISNULL(d.ID,0) as DayUse	
        ,ISNULL(e.ID,0) as OOO
        ,ISNULL(f.ID,0) as Noshow
        ,((g.NoOfRoom/(@TotalRoom)) * 100) as OCC
        ,SUM(a.amount) as RoomRevenue
        ,SUM(a.amount) / NULLIF(ISNULL(g.NoOfRoom,0) - COUNT(CASE WHEN a.MarketID = 10 THEN 1 END), 0) AS AverageRate
    FROM
    (
        SELECT
            CONVERT(VARCHAR,d.TransactionDate,111) AS Date
            ,SUM(c.NoOfRoom) NoOfRoom	
            ,SUM(c.NoOfAdult+c.NoOfChild+c.NoOfChild1) as Adl
            ,c.MarketID
            ,SUM(d.amount) as amount
        FROM Reservation c WITH (NOLOCK)
            ,Market m WITH (NOLOCK)
            ,FolioDetail d WITH (NOLOCK)
            ,RoomType e WITH (NOLOCK)
            ,MarketType mt WITH (NOLOCK) 
        WHERE c.ID = d.OriginReservationID 
            AND m.ID = c.MarketID 
            AND c.Status NOT IN (3,4,7)
            AND d.RoomTypeID = e.ID 
            AND e.IsPseudo <> 1	
            AND mt.ID = m.MarketTypeID
            AND d.TransactionGroupID = 1
            AND e.Code <> 'DMR'
            AND c.MainGuest = 1 
            AND d.IsSplit = 1
            AND d.TransactionCode in (1001)
            AND DATEDIFF(DAY,d.TransactionDate,@FromDate) <= 0		
            AND DATEDIFF(DAY,d.TransactionDate,@ToDate) >= 0 
            AND DATEDIFF(DAY,@BusinessDate,d.TransactionDate) < 0
            AND (
                @Zone IS NULL OR @Zone = ''
                OR EXISTS (
                    SELECT 1 
                    FROM dbo.STRING_SPLIT(REPLACE(@Zone, '''', ''), ',') z
                    WHERE LTRIM(RTRIM(z.value)) = CAST(e.ZoneCode AS NVARCHAR)
                )
            )
        GROUP BY CONVERT(VARCHAR,d.TransactionDate,111), c.MarketID
    ) a 
    LEFT JOIN (SELECT ArrivalDate, COUNT(ID) as ID FROM Reservation WHERE Status = 5 GROUP BY ArrivalDate) b ON b.ArrivalDate = a.Date
    LEFT JOIN (SELECT DepartureDate, COUNT(ID) as ID FROM Reservation WHERE Status = 6 GROUP BY DepartureDate) c ON c.DepartureDate = a.Date
    LEFT JOIN (SELECT ArrivalDate, COUNT(ID) as ID FROM Reservation WHERE ArrivalDate = DepartureDate GROUP BY ArrivalDate) d ON d.ArrivalDate = a.Date
    LEFT JOIN (SELECT COUNT(ID) as ID FROM BusinessBlock WHERE OOOStatus = 1 AND DATEDIFF(DAY,ToDateOOO,@ToDate) <= 0 AND DATEDIFF(DAY,FromDateOOO,@FromDate) >= 0) e ON 1=1
    LEFT JOIN (SELECT COUNT(ID) as ID, ArrivalDate FROM Reservation WHERE Status = 7 GROUP BY ArrivalDate) f ON f.ArrivalDate = a.Date
    LEFT JOIN (
        SELECT a.RateDate, SUM(a.NoOfRoom) NoOfRoom, SUM(a.NoOfAdult) NoOfAdult
        FROM (
            SELECT rr.ReservationID, SUM(c.NoOfRoom) NoOfRoom, SUM(c.NoOfAdult)+SUM(c.NoOfChild)+SUM(c.NoOfChild1) NoOfAdult, rr.RateDate
            FROM ReservationRate rr 
            LEFT JOIN Reservation c WITH (NOLOCK) ON c.ID = rr.ReservationID AND DATEDIFF(DAY, c.ArrivalDate, c.DepartureDate) <> 0
            WHERE c.Status NOT IN (3,4,7) AND c.MainGuest = 1 
                AND DATEDIFF(DAY,RateDate,@FromDate) <= 0 
                AND DATEDIFF(DAY,RateDate,@ToDate) >= 0
            GROUP BY rr.ReservationID, rr.RateDate
        ) a
        GROUP BY a.RateDate
    ) g ON DATEDIFF(DAY,g.RateDate,a.Date) = 0
    GROUP BY a.Date,b.ID,c.ID,d.ID,e.ID,f.ID,g.NoOfRoom,g.NoOfAdult

    UNION

    -- FORECAST
    SELECT 'Forecast' as Groups 
        ,a.Date
        ,ISNULL(SUM(a.NoOfRoom),0) As TotalOcc
        ,ISNULL(b.ID,0) as ArrRoom
        ,COUNT(CASE WHEN a.MarketID = 10 THEN 1 END) AS Comp
        ,COUNT(CASE WHEN a.MarketID = 10 THEN 1 END) AS HouseUse
        ,SUM(a.Adl) as Adul
        ,ISNULL(c.ID,0) as DepRoom
        ,ISNULL(d.ID,0) as DayUse	
        ,ISNULL(e.ID,0) as OOO
        ,ISNULL(f.ID,0) as Noshow
        ,((SUM(a.NoOfRoom)/(@TotalRoom)) * 100) as OCC
        ,SUM(a.amount) as RoomRevenue
        ,SUM(a.amount) / (ISNULL(SUM(a.NoOfRoom),0) - COUNT(CASE WHEN a.MarketID = 10 THEN 1 END)) AverageRate
    FROM
    (
        SELECT
            CONVERT(VARCHAR,d.RateDate,111) AS Date
            ,SUM(c.NoOfRoom) NoOfRoom	
            ,SUM(c.NoOfAdult+c.NoOfChild+c.NoOfChild1) as Adl
            ,c.MarketID
            ,SUM(d.RoomRevenueAfterTax) as amount
        FROM Reservation c WITH (NOLOCK)
            ,Market m WITH (NOLOCK)
            ,ReservationRate d WITH (NOLOCK)
            ,RoomType e WITH (NOLOCK)
            ,MarketType mt WITH (NOLOCK) 
        WHERE c.ID = d.ReservationID 
            AND m.ID = d.MarketID 
            AND c.Status NOT IN (3,4,7)
            AND d.RoomTypeID = e.ID 
            AND e.IsPseudo <> 1	
            AND mt.ID = m.MarketTypeID
            AND e.Code <> 'DMR'
            AND c.MainGuest = 1 
            AND DATEDIFF(DAY,@FromDate,d.RateDate) >= 0 
            AND DATEDIFF(DAY,@ToDate,d.RateDate) <= 0
            AND DATEDIFF(DAY,@BusinessDate,d.RateDate) >= 0
            AND (
                @Zone IS NULL OR @Zone = ''
                OR EXISTS (
                    SELECT 1 
                    FROM dbo.STRING_SPLIT(REPLACE(@Zone, '''', ''), ',') z
                    WHERE LTRIM(RTRIM(z.value)) = CAST(e.ZoneCode AS NVARCHAR)
                )
            )
        GROUP BY CONVERT(VARCHAR,d.RateDate,111), c.MarketID
    ) a 
    LEFT JOIN (SELECT ArrivalDate, COUNT(ID) as ID FROM Reservation WHERE Status = 5 GROUP BY ArrivalDate) b ON b.ArrivalDate = a.Date
    LEFT JOIN (SELECT DepartureDate, COUNT(ID) as ID FROM Reservation WHERE Status = 6 GROUP BY DepartureDate) c ON c.DepartureDate = a.Date
    LEFT JOIN (SELECT ArrivalDate, COUNT(ID) as ID FROM Reservation WHERE ArrivalDate = DepartureDate GROUP BY ArrivalDate) d ON d.ArrivalDate = a.Date
    LEFT JOIN (SELECT COUNT(ID) as ID FROM BusinessBlock WHERE OOOStatus = 1 AND DATEDIFF(DAY,ToDateOOO,@ToDate) <= 0 AND DATEDIFF(DAY,FromDateOOO,@FromDate) >= 0) e ON 1=1
    LEFT JOIN (SELECT COUNT(ID) as ID, ArrivalDate FROM Reservation WHERE Status = 7 GROUP BY ArrivalDate) f ON f.ArrivalDate = a.Date 
    GROUP BY a.Date,b.ID,c.ID,d.ID,e.ID,f.ID
    ORDER BY date
END

GO

-- followup_module spRptReservationStatistic
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE dbo.[spRptReservationStatistic]
    @Month datetime = '09/02/2018',
    @zone nvarchar(max) = NULL
AS
BEGIN
    -- thinh them: lay ra tong so ngay trong 1 thang
    declare @TotalDays int;
    set @TotalDays = (SELECT DATEPART(dd, DATEADD(dd, DATEPART(dd, DATEADD(mm, 1, @Month)) * -1, DATEADD(mm, 1, @Month))));
    declare @RoomInventory int = (isnull((select Count(a.ID) from Room as a, RoomType as b where a.RoomTypeCode = b.Code and b.IsPseudo <> 1 AND (b.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ) * @TotalDays, 1));

    IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[dbo].[rmgtmpReservationStatistic]') AND type in (N'U'))
        DROP TABLE [dbo].[rmgtmpReservationStatistic];

    CREATE TABLE [dbo].[rmgtmpReservationStatistic](
        [MarketID] [int],	
        [MarketCode] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,	
        [NoOfRoom] [int],
        [RoomRevenue] [decimal](38),
        [FBRevenue] [decimal](38),
        [MISCRevenue] [decimal](38),
        [ADR] [decimal](38),
        [OCCPercent] [decimal](18, 3),
        [NoOfGuest] [int],
        [PecentMultiOcc] [decimal](18, 3),
        [MultiOcc] [decimal](18, 3),
        [SingleOcc] [decimal](18, 3),
        DaysOfMonth [decimal](18, 3)
    ) ON [PRIMARY];

    declare @sql nvarchar(2000);
    set @sql = 'insert into [rmgtmpReservationStatistic]([MarketID],[MarketCode],[NoOfRoom],[RoomRevenue],[FBRevenue],[MISCRevenue],[ADR],[OCCPercent],[NoOfGuest],[PecentMultiOcc],[MultiOcc],[SingleOcc], [DaysOfMonth]) select ID, Code, 0,0,0,0,0,0,0,0,0,0,0 from Market';
    exec(@sql + ' order by Code');
    declare @MasterCur nvarchar(3);
    set @MasterCur = dbo.getMasterCurrency();

    update [rmgtmpReservationStatistic] 
    set [DaysOfMonth] = (isnull((select Count(a.ID) from Room as a, RoomType as b where a.RoomTypeCode = b.Code and b.IsPseudo <> 1 AND (b.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ) * @TotalDays, 1));

    update [rmgtmpReservationStatistic] 
    set [NoOfRoom] = isnull((select sum(a.noofroom) from Reservation as a
    join RoomType as r on a.RoomType = r.Code
    join reservationrate as b WITH (NOLOCK) on a.ID = b.ReservationID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month) 
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.ReservationNo > 0 and a.MainGuest = 1 and a.RoomType <> 'XXX' and a.Status <> 7
    and ( @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [MultiOcc] = isnull((select sum(a.noofroom) from Reservation as a
     join RoomType as r on a.RoomType = r.Code
    join reservationrate as b WITH (NOLOCK) on a.ID = b.ReservationID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month) 
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.ReservationNo > 0 and a.MainGuest = 1 AND a.NoOfAdult + a.NoOfChild + a.NoOfChild1 > 1 and a.RoomType <> 'XXX' and a.Status <> 7
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [SingleOcc] = isnull((select sum(a.noofroom) from Reservation as a
      join RoomType as r on a.RoomType = r.Code
    join reservationrate as b WITH (NOLOCK) on a.ID = b.ReservationID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month) 
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.ReservationNo > 0 and a.MainGuest = 1 AND a.NoOfAdult + a.NoOfChild + a.NoOfChild1 = 1 and a.RoomType <> 'XXX' and a.Status <> 7
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [NoOfGuest] = isnull((select sum(((a.NoOfAdult) + (a.NoOfChild) + (a.NoOfChild1) * (a.noofnight)) * (a.Noofroom)) from Reservation as a
      join RoomType as r on a.RoomType = r.Code
    join reservationrate b on a.ID = b.ReservationID
    join ReservationType as c on a.ReservationTypeID = c.ID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month)
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.MainGuest = 1 and a.RoomType <> 'XXX' and a.Status <> 7
    and c.Deduct = 1 and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [OCCPercent] = case when DaysOfMonth <> 0 then NoOfRoom / DaysOfMonth * 100 else 0 end;

    -- Prevent divide by zero by checking if TotalDays is not zero
   update [rmgtmpReservationStatistic] 
set [PecentMultiOcc] = case 
    when @TotalDays <> 0 then 
        [MultiOcc] * 100 / NULLIF((select Count(a.ID) 
                                   from Room as a WITH (NOLOCK), RoomType as b WITH (NOLOCK) 
                                   where a.RoomTypeID = b.ID and b.IsPseudo <> 1 
                                   AND (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR b.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) 
                                  ) * @TotalDays, 0)
    else 0 
end;

    update [rmgtmpReservationStatistic] 
    set [RoomRevenue] = isnull((select sum(b.AmountBeforeTax) from FolioDetail as b WITH (NOLOCK)
    join Transactions as c WITH (NOLOCK) on b.TransactionCode = c.Code
    join Reservation as d WITH (NOLOCK) on d.ID = b.ReservationID
      join RoomType as r on d.RoomType = r.Code
    where d.MarketID = [rmgtmpReservationStatistic].MarketID
    and datediff(month, @Month, b.TransactionDate) = 0 
    and b.GroupCode = 'ROOM'
    and ((b.IsSplit = 1 and b.RowState = 1) or (b.IsSplit = 1 and b.RowState = 2))
    and b.Status = 0
    and d.RoomType <> 'XXX'
    and d.Status not in (3, 4, 7)
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [FBRevenue] = isnull((select sum(b.AmountBeforeTax) from FolioDetail as b WITH (NOLOCK)
    join Transactions as c WITH (NOLOCK) on b.TransactionCode = c.Code
    join Reservation as d WITH (NOLOCK) on d.ID = b.ReservationID
     join RoomType as r on d.RoomType = r.Code
    where d.MarketID = [rmgtmpReservationStatistic].MarketID
    and datediff(month, @Month, b.TransactionDate) = 0 
    and b.GroupCode = 'F&B'
    and ((b.IsSplit = 1 and b.RowState = 1) or (b.IsSplit = 1 and b.RowState = 2))
    and b.Status = 0
    and d.RoomType <> 'XXX'
    and d.Status not in (3, 4, 7)
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [MISCRevenue] = isnull((select sum(b.AmountBeforeTax) from FolioDetail as b WITH (NOLOCK)
    join Transactions as c WITH (NOLOCK) on b.TransactionCode = c.Code
    join Reservation as d WITH (NOLOCK) on d.ID = b.ReservationID
        join RoomType as r on d.RoomType = r.Code
    where d.MarketID = [rmgtmpReservationStatistic].MarketID
    and datediff(month, @Month, b.TransactionDate) = 0 
    and b.GroupCode = 'MIS'
    and ((b.IsSplit = 1 and b.RowState = 1) or (b.IsSplit = 1 and b.RowState = 2))
    and b.Status = 0
    and d.RoomType <> 'XXX'
    and d.Status not in (3, 4, 7)
    and ( @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '' 
    OR r.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(@zone, ','))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [ADR] = case when NoOfRoom <> 0 then [RoomRevenue] / NoOfRoom else [RoomRevenue] end;

    select MarketCode as 'Market Code', NoOfRoom as 'No. Of Rooms', RoomRevenue as 'Room Revenue', FBRevenue as 'F&B Revenue', 
        MISCRevenue as 'MISC Revenue', ADR, convert(decimal(18, 2), OCCPercent) as '% Occ', NoOfGuest as 'No. of Guest', 
        convert(decimal(18, 2), PecentMultiOcc) as '% Multi Occ', MultiOcc as 'Multi Occ', SingleOcc as 'Single Occ'
    from [rmgtmpReservationStatistic];
END;
GO

-- followup_module spRptReservationStatistic_a1a2
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE [dbo].[spRptReservationStatistic_a1a2]
    @FromDate   DATETIME,
    @ToDate     DATETIME,
    @Zone       NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    ------------------------------------------------------------
    -- Chuáº©n bá»‹ biáº¿n
    ------------------------------------------------------------
    DECLARE @TotalDays INT;
    SET @TotalDays = DATEDIFF(DAY, @FromDate, @ToDate) + 1;

    -- Loáº¡i bá» dáº¥u nhÃ¡y Ä‘Æ¡n thá»«a: náº¿u @Zone = N'A1'',''A2' thÃ¬ sau REPLACE sáº½ thÃ nh A1,A2
    DECLARE @ZoneClean NVARCHAR(MAX) = CASE WHEN @Zone IS NULL THEN NULL ELSE REPLACE(@Zone, '''', '') END;

    ------------------------------------------------------------
    -- TÃ­nh tá»•ng phÃ²ng tá»“n kho (sá»‘ phÃ²ng * sá»‘ ngÃ y)
    ------------------------------------------------------------
    DECLARE @RoomCount INT;
    SELECT @RoomCount =
        COUNT(r.ID)
    FROM Room r
    INNER JOIN RoomType rt ON r.RoomTypeCode = rt.Code
    WHERE rt.IsPseudo <> 1
      AND (
          @Zone IS NULL
          OR LTRIM(RTRIM(@Zone)) = ''
          OR rt.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
      );

    DECLARE @RoomInventory INT = ISNULL(@RoomCount * @TotalDays, 1);

    ------------------------------------------------------------
    -- Táº¡o báº£ng táº¡m
    ------------------------------------------------------------
    IF OBJECT_ID(N'[dbo].[rmgtmpReservationStatistic]', N'U') IS NOT NULL
        DROP TABLE [dbo].[rmgtmpReservationStatistic];

    CREATE TABLE [dbo].[rmgtmpReservationStatistic](
        [MarketID]        INT,
        [MarketCode]      NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
        [NoOfRoom]        INT,
        [RoomRevenue]     DECIMAL(38,2),
        [FBRevenue]       DECIMAL(38,2),
        [MISCRevenue]     DECIMAL(38,2),
        [ADR]             DECIMAL(38,2),
        [OCCPercent]      DECIMAL(18,3),
        [NoOfGuest]       INT,
        [PecentMultiOcc]  DECIMAL(18,3),
        [MultiOcc]        DECIMAL(18,3),
        [SingleOcc]       DECIMAL(18,3),
        [DaysOfMonth]     DECIMAL(18,3)
    ) ON [PRIMARY];

    ------------------------------------------------------------
    -- Khá»Ÿi táº¡o dá»¯ liá»‡u tá»« báº£ng Market
    ------------------------------------------------------------
    INSERT INTO [rmgtmpReservationStatistic](
        [MarketID],[MarketCode],[NoOfRoom],[RoomRevenue],[FBRevenue],[MISCRevenue],[ADR],[OCCPercent],[NoOfGuest],[PecentMultiOcc],[MultiOcc],[SingleOcc],[DaysOfMonth]
    )
    SELECT ID, Code, 0,0,0,0,0,0,0,0,0,0,0
    FROM Market
    ORDER BY Code;

    -- set DaysOfMonth = RoomInventory (sá»‘ phÃ²ng * sá»‘ ngÃ y)
    UPDATE rm
    SET DaysOfMonth = @RoomInventory
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- Cáº­p nháº­t NoOfRoom (tá»•ng phÃ²ng theo reservationrate trong khoáº£ng ngÃ y)
    ------------------------------------------------------------
    UPDATE rm
    SET NoOfRoom = ISNULL((
        SELECT SUM(a.NoOfRoom)
        FROM Reservation a
        INNER JOIN RoomType r ON a.RoomType = r.Code
        INNER JOIN ReservationRate b ON a.ID = b.ReservationID
        WHERE a.MarketID = rm.MarketID
          AND b.RateDate BETWEEN @FromDate AND @ToDate
          AND a.Status NOT IN (3,4,7)
          AND a.ReservationNo > 0
          AND a.MainGuest = 1
          AND a.RoomType <> 'XXX'
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- MultiOcc
    ------------------------------------------------------------
    UPDATE rm
    SET MultiOcc = ISNULL((
        SELECT SUM(a.NoOfRoom)
        FROM Reservation a
        INNER JOIN RoomType r ON a.RoomType = r.Code
        INNER JOIN ReservationRate b ON a.ID = b.ReservationID
        WHERE a.MarketID = rm.MarketID
          AND b.RateDate BETWEEN @FromDate AND @ToDate
          AND a.Status NOT IN (3,4,7)
          AND a.ReservationNo > 0
          AND a.MainGuest = 1
          AND (a.NoOfAdult + a.NoOfChild + a.NoOfChild1) > 1
          AND a.RoomType <> 'XXX'
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- SingleOcc
    ------------------------------------------------------------
    UPDATE rm
    SET SingleOcc = ISNULL((
        SELECT SUM(a.NoOfRoom)
        FROM Reservation a
        INNER JOIN RoomType r ON a.RoomType = r.Code
        INNER JOIN ReservationRate b ON a.ID = b.ReservationID
        WHERE a.MarketID = rm.MarketID
          AND b.RateDate BETWEEN @FromDate AND @ToDate
          AND a.Status NOT IN (3,4,7)
          AND a.ReservationNo > 0
          AND a.MainGuest = 1
          AND (a.NoOfAdult + a.NoOfChild + a.NoOfChild1) = 1
          AND a.RoomType <> 'XXX'
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- NoOfGuest
    -- CÃ´ng thá»©c: ((NoOfAdult + NoOfChild + NoOfChild1) * NoOfNight) * NoOfRoom
    ------------------------------------------------------------
    UPDATE rm
    SET NoOfGuest = ISNULL((
        SELECT SUM( ( (ISNULL(a.NoOfAdult,0) + ISNULL(a.NoOfChild,0) + ISNULL(a.NoOfChild1,0)) * ISNULL(a.NoOfNight,0) ) * ISNULL(a.NoOfRoom,0) )
        FROM Reservation a
        INNER JOIN RoomType r ON a.RoomType = r.Code
        INNER JOIN ReservationRate b ON a.ID = b.ReservationID
        INNER JOIN ReservationType c ON a.ReservationTypeID = c.ID
        WHERE a.MarketID = rm.MarketID
          AND b.RateDate BETWEEN @FromDate AND @ToDate
          AND a.Status NOT IN (3,4,7)
          AND a.MainGuest = 1
          AND a.RoomType <> 'XXX'
          AND c.Deduct = 1
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- OCCPercent
    ------------------------------------------------------------
    UPDATE rm
    SET OCCPercent = CASE WHEN DaysOfMonth <> 0 THEN (CAST(NoOfRoom AS DECIMAL(38,6)) / CAST(DaysOfMonth AS DECIMAL(38,6))) * 100.0 ELSE 0 END
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- PecentMultiOcc (tÃ­nh % theo tá»•ng inventory)
    ------------------------------------------------------------
    UPDATE rm
    SET PecentMultiOcc = CASE
        WHEN @TotalDays <> 0 THEN
            MultiOcc * 100.0 / NULLIF((
                SELECT COUNT(r.ID)
                FROM Room r
                INNER JOIN RoomType rt ON r.RoomTypeCode = rt.Code
                WHERE rt.IsPseudo <> 1
                  AND (
                        @Zone IS NULL
                     OR LTRIM(RTRIM(@Zone)) = ''
                     OR rt.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
                  )
            ) * @TotalDays, 0)
        ELSE 0
    END
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- RoomRevenue
    ------------------------------------------------------------
    UPDATE rm
    SET RoomRevenue = ISNULL((
        SELECT SUM(b.AmountBeforeTax)
        FROM FolioDetail b
        INNER JOIN Transactions c ON b.TransactionCode = c.Code
        INNER JOIN Reservation d ON d.ID = b.ReservationID
        INNER JOIN RoomType r ON d.RoomType = r.Code
        WHERE d.MarketID = rm.MarketID
          AND b.TransactionDate BETWEEN @FromDate AND @ToDate
          AND b.GroupCode = 'ROOM'
          AND ((b.IsSplit = 1 AND b.RowState IN (1,2)))
          AND b.Status = 0
          AND d.RoomType <> 'XXX'
          AND d.Status NOT IN (3,4,7)
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- FBRevenue
    ------------------------------------------------------------
    UPDATE rm
    SET FBRevenue = ISNULL((
        SELECT SUM(b.AmountBeforeTax)
        FROM FolioDetail b
        INNER JOIN Transactions c ON b.TransactionCode = c.Code
        INNER JOIN Reservation d ON d.ID = b.ReservationID
        INNER JOIN RoomType r ON d.RoomType = r.Code
        WHERE d.MarketID = rm.MarketID
          AND b.TransactionDate BETWEEN @FromDate AND @ToDate
          AND b.GroupCode = 'F&B'
          AND ((b.IsSplit = 1 AND b.RowState IN (1,2)))
          AND b.Status = 0
          AND d.RoomType <> 'XXX'
          AND d.Status NOT IN (3,4,7)
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- MISCRevenue
    ------------------------------------------------------------
    UPDATE rm
    SET MISCRevenue = ISNULL((
        SELECT SUM(b.AmountBeforeTax)
        FROM FolioDetail b
        INNER JOIN Transactions c ON b.TransactionCode = c.Code
        INNER JOIN Reservation d ON d.ID = b.ReservationID
        INNER JOIN RoomType r ON d.RoomType = r.Code
        WHERE d.MarketID = rm.MarketID
          AND b.TransactionDate BETWEEN @FromDate AND @ToDate
          AND b.GroupCode = 'MIS'
          AND ((b.IsSplit = 1 AND b.RowState IN (1,2)))
          AND b.Status = 0
          AND d.RoomType <> 'XXX'
          AND d.Status NOT IN (3,4,7)
          AND (
                @Zone IS NULL
             OR LTRIM(RTRIM(@Zone)) = ''
             OR r.ZoneCode IN (SELECT LTRIM(RTRIM(value)) FROM dbo.STRING_SPLIT(@ZoneClean, ','))
          )
    ), 0)
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- ADR
    ------------------------------------------------------------
    UPDATE rm
    SET ADR = CASE WHEN NoOfRoom <> 0 THEN RoomRevenue / NoOfRoom ELSE RoomRevenue END
    FROM rmgtmpReservationStatistic rm;

    ------------------------------------------------------------
    -- Káº¿t xuáº¥t káº¿t quáº£
    ------------------------------------------------------------
    SELECT
        MarketCode AS [Market Code],
        NoOfRoom AS [No. Of Rooms],
        RoomRevenue AS [Room Revenue],
        FBRevenue AS [F&B Revenue],
        MISCRevenue AS [MISC Revenue],
        ADR,
        CONVERT(DECIMAL(18,2), OCCPercent) AS [% Occ],
        NoOfGuest AS [No. of Guest],
        CONVERT(DECIMAL(18,2), PecentMultiOcc) AS [% Multi Occ],
        MultiOcc AS [Multi Occ],
        SingleOcc AS [Single Occ]
    FROM rmgtmpReservationStatistic
    ORDER BY MarketCode;

END;

GO

-- followup_module spTasksheetStatusScreenSearch
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE dbo.[spTasksheetStatusScreenSearch]
    @FromDate datetime,
    @ToDate datetime,
    @RoomNo varchar(100),
    @AttendantID varchar(100),
    @Zone varchar(100) = ''
AS
BEGIN
	DECLARE @sql nvarchar(4000)

	SET @sql ='
	SELECT	colIndex, RoomNo, RoomType, HKStatusID, FOStatus,
			(Attendant + '' ('' + ''Rooms: '' + CONVERT(VARCHAR,Rooms) + '' - Credits: '' + CONVERT(VARCHAR,Credits) + '')'') AS Attendant,
			TaskDate, TimeIn, TimeOut, TasksheetID, AttendantID,
			Complete, Rooms, Credits
	FROM
	(
		SELECT	
				ROW_NUMBER() OVER(order by b.ID) AS [colIndex],
				d.RoomNo,
				d.RoomType,
				dbo.fnGetHkpStatus(c.HKStatusID) AS HKStatusID,
				dbo.fnGetFOStatus(c.FOStatus) AS FOStatus,		
				CASE WHEN a.AttendantID = 0 THEN  ''Unknow Name'' ELSE (CONVERT(VARCHAR,b.ID) + '' - '' + b.Name) END AS Attendant,
				a.TasksheetDate AS TaskDate,
				d.TimeIn,
				d.TimeOut,
				a.ID AS TasksheetID,
				a.AttendantID,
				CASE WHEN a.Status = 1 THEN ''Completed'' ELSE ''Pending'' END AS Complete,
				(SELECT COUNT(RoomNo) 
				 FROM dbo.hkpTaskSheetDetail pa WITH (NOLOCK),
				      dbo.hkpTaskSheet pb WITH (NOLOCK) 
				 WHERE pa.TaskSheetID = pb.ID 
				       AND (pb.AttendantID = a.AttendantID)) AS Rooms,
				(SELECT SUM(Credit) 
				 FROM dbo.hkpTaskSheetDetail pa WITH (NOLOCK),
				      dbo.hkpTaskSheet pb WITH (NOLOCK) 
				 WHERE pa.TaskSheetID = pb.ID 
				       AND (pb.AttendantID = a.AttendantID)) AS Credits
		FROM	dbo.hkpTaskSheet a WITH (NOLOCK) 
				JOIN dbo.hkpTaskSheetDetail d WITH (NOLOCK) ON a.ID = d.TasksheetID 
				LEFT JOIN dbo.hkpAttendant b WITH (NOLOCK) ON a.AttendantID = b.ID 
				LEFT JOIN dbo.Room c WITH (NOLOCK) ON d.RoomNo = c.RoomNo
 	LEFT JOIN dbo.RoomType rt WITH (NOLOCK) ON c.RoomTypeCode = rt.Code
		WHERE	DATEDIFF(day,a.TasksheetDate,''' + CONVERT(varchar,@FromDate) + ''') <= 0
				AND DATEDIFF(day,a.TasksheetDate,''' + CONVERT(varchar,@ToDate) + ''') >= 0 '

	IF(ISNULL(@Zone,'') <> '')
		SET @sql = @sql + ' AND rt.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(''' + @Zone + ''', '','')) '

	SET @sql = @sql + ') AS a WHERE a.TasksheetID > 0'				  

	IF(@RoomNo <> '')
		SET @sql = @sql + ' AND a.RoomNo IN (''' + @RoomNo + ''')'
	
	IF(@AttendantID <> '')
		SET @sql = @sql + ' AND a.AttendantID IN (''' + @AttendantID + ''')'

	EXEC(@sql + ' ORDER BY a.TaskDate ')
	PRINT(@sql + ' ORDER BY a.TaskDate ')
END
GO

-- followup_module spTurndownTasksheetDailySearchV2Web
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
ALTER PROCEDURE [dbo].[spTurndownTasksheetDailySearchV2Web]
    @BusinessDate DATETIME,
    @HKStatusID VARCHAR(100),
    @AttendantID VARCHAR(100),
    @TasksheetNo VARCHAR(100),
    @FacilityCode VARCHAR(max),
    @zone VARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @sql NVARCHAR(MAX);

    -- 1. Xá»¬ LÃ FACILITY CODE (DÃ¹ng FOR XML PATH thay cho STRING_AGG)
    -- Má»¥c tiÃªu: Biáº¿n "123,AM" thÃ nh "[123],[AM]"
    DECLARE @CleanFacilityCode NVARCHAR(MAX) = '';
    
    SET @CleanFacilityCode = STUFF((
        SELECT ',' + QUOTENAME(LTRIM(RTRIM(value)))
        FROM dbo.STRING_SPLIT(@FacilityCode, ',')
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 1, '');

    -- 2. Dá»ŒN Dáº¸P Dáº¤U NHÃY ÄÆ N TRONG ID LIST
    SET @HKStatusID = REPLACE(@HKStatusID, '''', '');
    SET @AttendantID = REPLACE(@AttendantID, '''', '');
    SET @TasksheetNo = REPLACE(@TasksheetNo, '''', '');

    -- 3. XÃ‚Y Dá»°NG SQL Äá»˜NG
    SET @sql = '
    SELECT a.*, b.* FROM (
        SELECT
            ROW_NUMBER() OVER(order by b.ID, d.RoomNo) AS [colIndex],
            a.TasksheetNo,
            d.RoomNo, 
            d.RoomType,              
            d.Credit AS Credits, 
            a.FacilityTask,
            dbo.fnGetHkpStatus(c.HKStatusID) AS HKStatusID,
            d.TimeIn,
            d.TimeOut,
            dbo.fnGetFOStatus(c.FOStatus) AS FOStatus,
            d.TaskNote AS Description,
            CASE WHEN a.AttendantID = 0 THEN ''Unknow Name'' 
                 ELSE (CONVERT(VARCHAR,b.ID) + '' - '' + b.Name) END AS Attendant,
            a.AttendantID,
            a.ID AS TasksheetID,
            d.ID AS TasksheetDetailID,
            0 AS ReservationID,
            c.HKStatusID AS Color,                         
            c.ID AS RoomID,
            CASE WHEN a.Status = 1 THEN ''Completed'' ELSE ''Pending'' END AS Complete
        FROM dbo.hkpTaskSheet a WITH (NOLOCK)
        JOIN dbo.hkpTaskSheetDetail d WITH (NOLOCK) ON d.TasksheetID = a.ID 
        LEFT JOIN dbo.hkpAttendant b WITH (NOLOCK) ON a.AttendantID = b.ID 
        LEFT JOIN dbo.Room c WITH (NOLOCK) ON d.RoomNo = c.RoomNo
        LEFT JOIN dbo.RoomType rt WITH (NOLOCK) ON c.RoomTypeCode = rt.Code
        WHERE DATEDIFF(DAY, a.TasksheetDate, @BDate) = 0'

    IF (ISNULL(@zone,'') <> '')
        SET @sql = @sql + ' AND rt.ZoneCode IN (SELECT value FROM dbo.STRING_SPLIT(''' + @zone + ''', '','')) '

    SET @sql = @sql + '
    ) AS a
    LEFT JOIN (
        SELECT * FROM (
            SELECT b.ID, c.Code, d.Quantity
            FROM dbo.hkpTaskSheet a WITH (NOLOCK),
                 dbo.hkpTaskSheetDetail b WITH (NOLOCK),
                 dbo.hkpTaskSheetFacility d WITH (NOLOCK),
                 dbo.hkpFacilityCode c WITH (NOLOCK)
            WHERE a.ID = b.TaskSheetID 
              AND d.FacilityCodeID = c.ID
              AND b.ID = d.TaskSheetDetailID
              AND DATEDIFF(DAY, a.TasksheetDate, @BDate) = 0 
        ) AS temp
        PIVOT (
            SUM(Quantity) 
            FOR Code IN (' + @CleanFacilityCode + ')
        ) AS PivotTable
    ) AS b
    ON a.TasksheetDetailID = b.ID
    WHERE a.TasksheetID > 0 '

    -- ThÃªm cÃ¡c Ä‘iá»u kiá»‡n lá»c ID
    IF(@HKStatusID <> '')
        SET @sql = @sql + ' AND (a.Color IN (' + @HKStatusID + ') OR a.Color = 7) '
    
    IF(@AttendantID <> '')
        SET @sql = @sql + ' AND a.AttendantID IN (' + @AttendantID + ') '

    IF(@TasksheetNo <> '')
        SET @sql = @sql + ' AND a.TasksheetNo IN (' + @TasksheetNo + ') '

    -- Thá»±c thi
    EXEC sp_executesql @sql, N'@BDate DATETIME', @BDate = @BusinessDate;
END




























--
--set ANSI_NULLS ON
--set QUOTED_IDENTIFIER ON
--go
--
--
--
--
-- =============================================
-- Author	  :	datdp
-- Create date: 21/11/2011
-- Description:	...
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec[spTurndownTasksheetDailySearch] '2011/11/4','','',''
--==============================================
--
--ALTER PROCEDURE [dbo].[spTurndownTasksheetDailySearch]
--	@BusinessDate DATETIME,
--	@HKStatusID VARCHAR(100),
--	@AttendantID VARCHAR(100),
--	@FacilityCode VARCHAR(max)
--
--AS
--BEGIN
--	
--	DECLARE @sql NVARCHAR(4000)
--	
--	SET @sql = 'SELECT
--						ROW_NUMBER() OVER(order by b.ID) AS [colIndex],
--						a.RoomNo, 
--						a.RoomType, 			
--						a.Credit AS Credits, 
--						a.FacilityTask,
--						dbo.fnGetHkpStatus(c.HKStatusID) AS HKStatusID,
--						a.TimeIn,
--						a.TimeOut,
--						dbo.fnGetFOStatus(a.FOStatus) AS FOStatus,
--						0 AS [MW],
--						0 AS [BR],
--						0 AS [YK],
--						0 AS [SL],
--						0 AS [BT],
--						0 AS [FT],
--						0 AS [TB],
--						0 AS [TR],
--						0 AS [HT],
--						0 AS [BM],
--						0 AS [AM],
--						a.Description,
--						CASE WHEN a.AttendantID = 0 THEN  ''Unknow Name'' ELSE (CONVERT(VARCHAR,b.ID) + '' - '' + b.Name) END AS Attendant,
--						a.AttendantID,
--						a.ID AS TasksheetID,
--						0 AS ReservationID,
--						c.HKStatusID AS Color,						
--						c.ID AS RoomID						
--				FROM	dbo.hkpTaskSheet a WITH (NOLOCK) LEFT JOIN
--						dbo.hkpAttendant b WITH (NOLOCK) ON a.AttendantID = b.ID LEFT JOIN
--						dbo.Room c WITH (NOLOCK) ON a.RoomNo = c.RoomNo
--				WHERE	DATEDIFF(DAY, a.TaskDate, ''' + Convert(varchar,@BusinessDate) + ''') = 0 '
--
--IF(@HKStatusID <> '')
--	SET @sql =@sql + 'AND (c.HKStatusID IN ('+ char(39)+@HKStatusID+ char(39) +') OR c.HKStatusID = 7) '
--	
--IF(@AttendantID <> '')
--	SET @sql =@sql + 'AND a.AttendantID IN ('+ char(39)+@AttendantID+ char(39) +') '
--
--	
--EXEC(@sql + 'ORDER BY b.ID, a.RoomNo')
--
--END




GO

-- followup_module spSearchPostingHistoryGeneral
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO

-- =============================================
-- Author:		Mr.KIEN
-- Create date: 22/11/2010
-- Description:	Tìm kiếm thông tin của posting history của FOlio
-- Exec spSearchPostingHistoryGeneral '','','','','2010/1/1','2010/12/12','',''
-- =============================================
ALTER PROCEDURE [dbo].[spSearchPostingHistoryGeneral]
	@FromFolioID nvarchar(200),
	@ToFolioID nvarchar(200),
	@FromRoom nvarchar(200) = N'',
	@ToRoom nvarchar(200) = N'',
	@FromDate nvarchar(15),
	@ToDate nvarchar(15),
	@ActionType nvarchar(50),
	@User nvarchar(500)
AS
BEGIN
	-- Khai báo biến
	Declare @Command nvarchar(max)
	-- Gán thông tin của command
	SET @Command='Select a.Property,a.ActionText,a.TransactionDate,a.ActionDate,a.ActionUser,'+
					'Case when (a.ActionType=7 and e.RoomNo!='''') then a.ReasonText+'' >>> R[''+e.RoomNo+'']-F[''+Convert(nvarchar,c.ID)+''] ''+c.AccountName'+
					'     when (a.ActionType=7 and e.RoomNo='''') then a.ReasonText+'' >>> R[M]-F[''+Convert(nvarchar,c.ID)+''] ''+c.AccountName'+
					'     else a.ReasonText '+
					'End as MoreInformation,'+
					'a.Machine,a.InvoiceNo,a.ActionType,a.Action_FolioID as FromFolioID,b.AccountName as FromName,Case when d.RoomNo='''' then ''M'' else d.RoomNo END as FromRoom,'+
					'a.AfterAction_FolioID as ToFolioID,c.AccountName as ToName,Case when e.RoomNo='''' then ''M'' else e.RoomNo END as ToRoom '+
				 'from PostingHistory as a WITH (NOLOCK) ,Folio as b WITH (NOLOCK)  ,Folio as c WITH (NOLOCK)  ,Reservation as d WITH (NOLOCK)  ,Reservation as e WITH (NOLOCK) '+
				 'Where a.Action_FolioID=b.ID AND b.ReservationID=d.ID AND a.AfterAction_FolioID=c.ID and c.ReservationID=e.ID '
	-- Expression Date
	SET @Command=@Command+'AND DateDiff(DAY,a.ActionDate,'''+@FromDate+''')<=0 '	
	SET @Command=@Command+'AND DateDiff(DAY,a.ActionDate,'''+@ToDate+''')>=0 '	
	-- Expression Type
	if(@ActionType!='')
		SET @Command=@Command+'AND a.ActionType in('+@ActionType+') '
	-- Express From-To
	if(@FromFolioID!='')
		SET @Command=@Command+'AND b.ID in('+@FromFolioID+') '
	if(@FromRoom!='')
		SET @Command=@Command+'AND d.RoomNo in('''+@FromRoom+''') '
	if(@ToFolioID!='')
		SET @Command=@Command+'AND c.ID in('+@ToFolioID+') '
	if(@ToRoom!='')
		SET @Command=@Command+'AND e.RoomNo in('''+@ToRoom+''') '	
	-- Expression User
	if(@User!='')
		SET @Command=@Command+'AND a.ActionUser in('''+@User+''') '
	-- Thực thi phương thức
	SET @Command=@Command+'Order by a.Action_FolioID,a.ActionDate'
	Exec(@Command)				 
	--print @Command
END


GO

-- followup_module spTurndownTasksheets
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO







-- =============================================
-- Author	  :	datdp
-- Create date: 21/11/2011
-- Description:	...
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec[spTurndownTasksheets] ''
--==============================================

ALTER PROCEDURE [dbo].[spTurndownTasksheets]
	@RoomNo varchar(255), @SectionID varchar(150) = ''
	

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	
SET @sql ='SELECT	a.ID,
					a.RoomNo,
					a.RoomTypeCode,
					a.HKStatusID,
					a.FOStatus,
					a.Floor,
					a.ZoneID,
					a.DaySectionID AS SectionID,
					0 AS AttendantID,
					0 AS flag
			FROM	dbo.Room a WITH (NOLOCK) JOIN
					dbo.RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID 				
			WHERE	b.IsPseudo = 0 '					  

IF(@RoomNo <> '')
	SET @sql = @sql + ' AND a.ID IN ('+ char(39)+@RoomNo+ char(39) +') '


IF NULLIF(@SectionID,'') IS NOT NULL
    SET @sql=@sql+N' AND CONVERT(varchar(20),a.DaySectionID) IN (SELECT Value FROM dbo.STRING_SPLIT(@SectionFilter,'',''))';
SET @sql=@sql+N' ORDER BY a.DaySectionID';
EXEC sys.sp_executesql @sql,N'@SectionFilter varchar(150)',@SectionFilter=@SectionID;
-- legacy sort/execution replaced
-- EXEC(@sql + ' ORDER BY a.DaySectionID')


END













GO

-- create_index dbo.einvoiceproviderbodyfield.UX_EInvoiceProviderBodyField_Scalar
CREATE UNIQUE NONCLUSTERED INDEX [UX_EInvoiceProviderBodyField_Scalar] ON [dbo].[EInvoiceProviderBodyField] ([ProviderID] ASC,[OperationCode] ASC,[JsonPath] ASC) WHERE ([CollectionName] IS NULL AND [ItemPath] IS NULL AND [Inactive]=(0));
GO

-- create_index dbo.einvoiceproviderbodyfield.UX_EInvoiceProviderBodyField_Collection
CREATE UNIQUE NONCLUSTERED INDEX [UX_EInvoiceProviderBodyField_Collection] ON [dbo].[EInvoiceProviderBodyField] ([ProviderID] ASC,[OperationCode] ASC,[CollectionName] ASC,[ItemPath] ASC,[JsonPath] ASC) WHERE ([CollectionName] IS NOT NULL AND [ItemPath] IS NOT NULL AND [Inactive]=(0));
GO

-- create_index dbo.einvoiceproviderexecutionlog.IX_EInvoiceProviderExecutionLog_Folio
CREATE NONCLUSTERED INDEX [IX_EInvoiceProviderExecutionLog_Folio] ON [dbo].[EInvoiceProviderExecutionLog] ([PropertyID] ASC,[FolioVATID] ASC,[CreatedDate] ASC);
GO

-- create_index dbo.einvoiceproviderexecutionlog.IX_EInvoiceExecutionLog_DuplicateCheck
CREATE NONCLUSTERED INDEX [IX_EInvoiceExecutionLog_DuplicateCheck] ON [dbo].[EInvoiceProviderExecutionLog] ([PropertyID] ASC,[SourceType] ASC,[SourceRecordID] ASC,[ProviderID] ASC,[OperationID] ASC,[ProviderSuccess] ASC);
GO

-- create_index dbo.einvoiceprovidermapping.UX_EInvoiceProviderMapping_Operation_Location_Path
CREATE UNIQUE NONCLUSTERED INDEX [UX_EInvoiceProviderMapping_Operation_Location_Path] ON [dbo].[EInvoiceProviderMapping] ([OperationID] ASC,[MappingLocation] ASC,[TargetPath] ASC);
GO

-- create_index dbo.einvoiceprovideroperation.UX_EInvoiceProviderOperation_Provider_Code
CREATE UNIQUE NONCLUSTERED INDEX [UX_EInvoiceProviderOperation_Provider_Code] ON [dbo].[EInvoiceProviderOperation] ([ProviderID] ASC,[OperationCode] ASC);
GO

-- create_index dbo.property_einvoiceprovider.IX_Property_EInvoiceProvider_PropertyID
CREATE NONCLUSTERED INDEX [IX_Property_EInvoiceProvider_PropertyID] ON [dbo].[Property_EInvoiceProvider] ([PropertyID] ASC,[Inactive] ASC,[IsDefault] ASC);
GO