/*
    Người sửa : Việt Anh
    Ngày sửa  : 02/12/2026
    DB đích   : [OneSPMS_DHC_0805_V3]
    Nguồn     : [oneSPMSh_Tach_A1A2]  (chỉ đọc, không bị thay đổi)
    Nội dung  : Script 2/2 - cập nhật 60 hàm/proc/view mà WEB ĐANG GỌI và đang KHÁC A1A2, cho giống A1A2.
                Trước khi ghi đè, bản V3 cũ được lưu vào bảng dbo.ProcBackup_V3_20261202 (có thể khôi phục bằng cách chạy lại phần Definition).
                Chạy SAU script 1 (script 1 tạo cột/bảng mà proc A1A2 cần).
                KHÔNG đụng các proc V3 dài hơn A1A2 và proc web không gọi (xem file báo cáo Excel).
*/
USE [OneSPMS_DHC_0805_V3]
GO
IF OBJECT_ID(N'dbo.ProcBackup_V3_20261202', N'U') IS NULL
CREATE TABLE dbo.ProcBackup_V3_20261202 (ID int IDENTITY(1,1) PRIMARY KEY, ObjectName sysname NOT NULL, ObjectType varchar(5) NULL, Definition nvarchar(max) NULL, BackupDate datetime NOT NULL DEFAULT GETDATE())
GO
INSERT INTO dbo.ProcBackup_V3_20261202 (ObjectName, ObjectType, Definition)
SELECT o.name, o.type, m.definition FROM sys.objects o JOIN sys.sql_modules m ON m.object_id = o.object_id
WHERE o.name IN (N'spAllotmentSearch',N'spCheckOverBooking',N'spDialInformationExt',N'spExportPayment',N'spExportQuerySum',N'spFrmhkpEmployeeSearch',N'spGetRoomOCC',N'spGuestProfileSearch',N'spGuestStayOver_New',N'spHkpRoomStatus',N'spMeal_SearchCustom',N'spOOOSload',N'spPermissionAndShortcutKey_Search',N'spReservationAssignRoom',N'spReservationComments',N'spReservationSearch',N'spReservationSearchByCard',N'spReservationSearchConfNo',N'spRmgRoomPlan',N'spRptAlerts',N'spRptAnnualRoomOccupancy',N'spRptARLedger',N'spRptArrivalDetailed',N'spRptBookingSource',N'spRptCahierSummary',N'spRptDailyMinibarReport',N'spRptDailyPickup',N'spRptDepartures',N'spRptDetailTAProduction',N'spRptGuestsInHouseByGroup',N'spRptGuestsInHouseByRoom',N'spRptJournalByArticleRoom',N'spRptJournalByCashier',N'spRptJournalByTransactionCode',N'spRptManagerReport',N'spRptMarketReportFolio',N'spRptNational',N'spRptNationalCompareStatistics',N'spRptNoShow',N'spRptProfileProductivity',N'spRptReservationByCompany',N'spRptReservationStatistic',N'spRptReturnGuest',N'spRptRevenue_MonthlyByHolderReport',N'spRptRevenueBy',N'spRptRevenueSummary',N'spRptRoomAttendantDailyWorkSheet',N'spRptRoomOccupancy',N'spRptSalesInChargeActivity',N'spRptStatisticRoomType',N'spRptSupChecklistFloor',N'spSearchFolio',N'spSearchPostingHistoryGeneral',N'spSearchTransactionByVATForGuest',N'spSearchUsers',N'spTaskAssignmentSearch',N'spTasksheetAutomatically',N'spTasksheetDetailSearch',N'spTasksheetStatusScreenSearch',N'spTelephoneSwitchSearch')
  AND NOT EXISTS (SELECT 1 FROM dbo.ProcBackup_V3_20261202 b WHERE b.ObjectName = o.name)
GO

IF OBJECT_ID(N'dbo.[spAllotmentSearch]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spAllotmentSearch]
    @Code varchar(50),
    @MarketID varchar(50),
    @AllotmentTypeID varchar(50),
    @ProfileID varchar(10),
    @IsDefault varchar(10),
    @Zone varchar(200)  -- VD: ''Z1'',''Z2'',''Z3''
AS
BEGIN
    DECLARE @sql varchar(4000)
    DECLARE @Condition varchar(4000)

    SET @sql = ''
    SELECT DISTINCT
           a.ID, 
           a.Code, 
           a.Name [AllotmentName], 
           a.AccountName, 
           a.MarketID,					
           CASE WHEN CONVERT(varchar,a.CuttOfDay) = 0 THEN '''''''' ELSE CONVERT(varchar,a.CuttOfDay) END AS CuttOfDay,
           CASE WHEN a.CuttOfDay = -1 THEN CONVERT(varchar,a.CuttOfDate,104) ELSE '''''''' END AS CuttOfDate,
           a.AllotmentTypeID,
           a.CreateBy,
           a.CreateDate,
           a.UpdateBy,
           a.UpdateDate,
           a.ProfileID,
           a.IsDefault
    FROM dbo.Allotment a WITH (NOLOCK)
    LEFT JOIN Reservation r WITH (NOLOCK) 
           ON r.AllotmentID = a.ID AND r.AllotmentID <> 0
    LEFT JOIN RoomType rt WITH (NOLOCK) 
           ON rt.Code = r.RoomType
    WHERE a.ID <> 0 ''

    SET @Condition = ''''

    IF(@Code <> '''')
        SET @Condition += '' AND a.Code = '' + CHAR(39) + @Code + CHAR(39) 

    IF(@MarketID <> '''')
        SET @Condition += '' AND a.MarketID = '' + CHAR(39) + @MarketID + CHAR(39) 

    IF(@AllotmentTypeID <> '''')
        SET @Condition += '' AND a.AllotmentTypeID = '' + CHAR(39) + @AllotmentTypeID + CHAR(39) 

    IF(@ProfileID <> '''')
        SET @Condition += '' AND a.ProfileID = '' + CHAR(39) + @ProfileID + CHAR(39) 

    IF(@IsDefault <> '''')
        SET @Condition += '' AND a.IsDefault = '' + CHAR(39) + @IsDefault + CHAR(39) 

    -- Lọc theo ZoneCode dạng IN (''Z1'',''Z2'')
   IF(@Zone <> '''')
BEGIN
    SET @Zone = '''''''' + REPLACE(@Zone, '','', '''''','''''') + ''''''''
    SET @Condition += '' AND rt.ZoneCode IN ('' + @Zone + '')''
END

    EXEC(@sql + @Condition + '' ORDER BY a.IsDefault DESC, a.Name'')
END')
GO
IF OBJECT_ID(N'dbo.[spCheckOverBooking]') IS NOT NULL
EXEC(N'







-- =============================================
-- Author	  :	datdp
-- Create date: 01/01/2011
-- Description:	Check Overbook by defaul and setup overbook
-- =============================================
-- Author	  :	<datdp>
-- Update date: <02/01/2011>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
--  exec [spCheckOverBooking] ''214'',''04/29/2018'', 186152, 0
--==============================================

ALTER PROCEDURE [dbo].[spCheckOverBooking]
	@RoomTypeID int = 5,
	@Date datetime = ''2018-02-11'',
	@ReservationID int = 81415,
	@BlockID int = 0

AS


BEGIN

-- 1.Total Room - Table OverBooking
	DECLARE @Hotel_OB int
	SET @Hotel_OB = ISNULL((SELECT OverbookLevel FROM Overbooking WITH (NOLOCK)
					WHERE RoomTypeID = 0 
					AND datediff(day, Date,@Date )=0), 0)
-- 2.Total Room by RoomType - Table Overbooking
	DECLARE @RT_OB int
	SET @RT_OB = ISNULL((SELECT OverbookLevel FROM Overbooking WITH (NOLOCK)
					WHERE RoomTypeID = @RoomTypeID
					AND datediff(day, Date, @Date) = 0), 0)

-- 3.Total Room Sold
	DECLARE @Hotel_Sold int
	SET @Hotel_Sold =		
		--T?ng s? phòng dã bán
		ISNULL((SELECT SUM(c.NoOfRoom) AS RoomSold
				FROM dbo.RoomType as a WITH (NOLOCK), 
					dbo.ReservationRate as b WITH (NOLOCK), 
					dbo.Reservation as c WITH (NOLOCK), 
					dbo.ReservationType as d 
				WHERE a.ID = b.RoomTypeID 
					AND b.ReservationID = c.ID 
					AND c.ReservationTypeID = d.ID 
					AND d.Deduct = 1
					AND c.Status <> 2
					AND c.Status <> 3
					AND c.Status <> 4
					AND c.Status <> 7 
					AND c.MainGuest = 1 
					AND c.ID <> @ReservationID
					AND c.RoomType <> ''H8''
					AND datediff(day,b.RateDate,@Date)=0 ),0)
		+
		--T?ng s? phòng OOO
		ISNULL((SELECT count(a.ID) 
				FROM BusinessBlock as a WITH (NOLOCK)
				WHERE a.RoomID <> 0
					AND datediff(day,a.FromDateOOO, @Date)>=0 
					AND datediff(day,a.ToDateOOO, @Date)< 0 ),0)

-- 4.Total Room Sold by Room Type
	DECLARE @RT_Sold int
	SET @RT_Sold =		
	--T?ng s? phòng dã bán
	ISNULL((SELECT SUM(c.NoOfRoom) AS RoomSold
			FROM dbo.RoomType as a WITH (NOLOCK), 
				dbo.ReservationRate as b WITH (NOLOCK), 
				dbo.Reservation as c WITH (NOLOCK), 
				dbo.ReservationType as d WITH (NOLOCK)
			WHERE a.ID = @RoomTypeID 
				AND a.ID = b.RoomTypeID 
				AND b.ReservationID = c.ID 
				AND c.ReservationTypeID = d.ID 
				AND d.Deduct = 1
				AND c.Status <> 2 
				AND c.Status <> 3
				AND c.Status <> 4
				AND c.Status <> 7
				AND c.ID <> @ReservationID
				AND c.RoomType <> ''H8''
				AND datediff(day,b.RateDate,@Date)=0 ),0)
	+
	--T?ng s? phòng OOO
	ISNULL((SELECT count(a.ID) 
			FROM BusinessBlock as a WITH (NOLOCK), Room as b WITH (NOLOCK)
			WHERE a.RoomID = b.ID
				AND datediff(day,a.FromDateOOO, @Date)>=0 
				AND datediff(day,a.ToDateOOO, @Date)< 0 
				AND b.RoomTypeID = @RoomTypeID),0)

-- 5.Total Available by RoomType, Date - Default
	DECLARE @Availble int
	SET @Availble =
	--T?ng s? phòng khách s?n có
	ISNULL((SELECT COUNT(b.RoomNo) AS TotalRoom
			FROM dbo.RoomType as a WITH (NOLOCK), dbo.Room as b WITH (NOLOCK)
			WHERE a.ID = b.RoomTypeID and a.ID = @RoomTypeID),0) 
	 -
	 (
	 --t?ng s? phòng dã phân cho Allotment  --th?nh thêm
	 ISNULL((SELECT SUM(b.Quantity) 
						FROM dbo.Allotment a WITH (NOLOCK), dbo.AllotmentDetail b WITH (NOLOCK)						
						WHERE a.ID = b.AllotmentID
						AND b.RoomTypeID = @RoomTypeID
						AND datediff(day, b.AllotmentDate, @Date)=0 
						AND (@BlockID=0 or (@BlockID <> 0  and a.ID = @BlockID))), 0)

	---
	----t?ng s? phòng dã bán c?a Allotment
	-- ISNULL((SELECT SUM(b.Quantity) 
	--					FROM dbo.Allotment a WITH (NOLOCK), dbo.AllotmentDetail b WITH (NOLOCK)						
	--					WHERE a.ID = b.AllotmentID
	--					AND b.RoomTypeID = @RoomTypeID
	--					AND datediff(day, b.AllotmentDate, @Date)=0 
	--					AND (@BlockID=0 or (@BlockID <> 0  and a.ID = @BlockID))), 0)
	)

	---
	-- (
	-- --t?ng s? phòng dã phân cho BookingTourSeries  --th?nh thêm
	-- ISNULL((SELECT SUM(b.Quantity) 
	--					FROM BookingTourSeries a WITH (NOLOCK), BookingTourSeriesDetail b WITH (NOLOCK)						
	--					WHERE a.ID = b.BookingTourSeriesID
	--					AND b.RoomTypeID = @RoomTypeID
	--					AND datediff(day, b.BookingDate, @Date)=0 
	--					--AND (@BlockID=0 or (@BlockID <> 0  and a.ID = @BlockID))
	--					), 0)
	-- )
	 -
	--T?ng s? phòng dã bán
	ISNULL((SELECT SUM(c.NoOfRoom) AS RoomSold
			FROM dbo.RoomType as a WITH (NOLOCK), 
				dbo.ReservationRate as b WITH (NOLOCK), 
				dbo.Reservation as c WITH (NOLOCK), 
				dbo.ReservationType as d WITH (NOLOCK)
			WHERE a.ID = @RoomTypeID 
				AND a.ID = b.RoomTypeID 
				AND b.ReservationID = c.ID 
				AND c.ReservationTypeID = d.ID 
				AND d.Deduct = 1
				AND c.Status <> 2
				AND c.Status <> 3 
				AND c.Status <> 4
				AND c.Status <> 7
				AND c.ID <> @ReservationID
				AND c.RoomType <> ''H8''		
				AND c.MainGuest = 1 
				AND datediff(day,b.RateDate,@Date)=0 
				
				--thinh them: khoong lay so phong da ban cua Allotment
				and (c.AllotmentID=0 or c.AllotmentID is null)

				),0)
	-
	--T?ng s? phòng OOS
	ISNULL((SELECT count(a.ID) 
			FROM BusinessBlock as a WITH (NOLOCK), Room as b WITH (NOLOCK)
			WHERE a.RoomID = b.ID
			    AND OOOStatus =1 -- l?y c? OOS
				AND datediff(day,a.FromDateOOO, @Date)>=0 
				AND datediff(day,a.ToDateOOO, @Date)< 0 
				AND b.RoomTypeID = @RoomTypeID),0)
-- 6.Allotment
	declare @Allotment int
	IF(@BlockID <> 0)
		begin			
			SET @Allotment = --5678 --OLD
				--Xác d?nh t?ng s? Allotment c?a công ty, d?i lý
				ISNULL((SELECT SUM(b.Quantity) 
						FROM dbo.Allotment a WITH (NOLOCK), dbo.AllotmentDetail b WITH (NOLOCK)						
						WHERE a.ID = b.AllotmentID
						AND b.RoomTypeID = @RoomTypeID
						AND datediff(day, b.AllotmentDate, @Date)=0 
						AND a.ID = @BlockID), 0)
				-
				--T?ng s? Phòng mà Ð?i lý,Công ty dã d?t
				ISNULL((SELECT SUM(a.NoOfRoom) FROM dbo.Reservation a WITH (NOLOCK)
						WHERE a.AllotmentID = @BlockID 
						AND a.RoomTypeID = @RoomTypeID
						AND a.ID <> @ReservationID AND a.MainGuest=1 AND a.Status NOT IN (3,4,7)
						AND datediff(day, a.ArrivalDate, @Date)>=0 
						AND datediff(day, a.DepartureDate, @Date)<0),0)
		end
	else 
		begin 
			set @Allotment = ISNULL((SELECT SUM(b.Quantity) 
						FROM dbo.Allotment a WITH (NOLOCK), dbo.AllotmentDetail b WITH (NOLOCK)						
						WHERE a.ID = b.AllotmentID
						AND b.RoomTypeID = @RoomTypeID
						AND datediff(day, b.AllotmentDate, @Date)=0 
						), 0)
		end
			
-- 7.Return value
SELECT	@Hotel_OB AS [Hotel_OB],
		@RT_OB AS [RT_OB],
		@Hotel_Sold AS [Hotel_Sold],
		@RT_Sold AS [RT_Sold],
		@Availble AS [Available],
		@Allotment AS [Allotment]

END











-------- 6.Allotment
------	declare @Allotment int
------	IF(@BlockID <> 0)
------		begin			
------			SET @Allotment = 
------				--Xác d?nh t?ng s? Allotment mà các d?i lý, Công ty còn
------				isnull((SELECT sum(Quantity) FROM BusinessBlock a WITH (NOLOCK), BusinessBlockDetail b WITH (NOLOCK)
------						, BBStatus c
------						WHERE b.RoomTypeID = @RoomTypeID and a.ID=b.BusinessBlockID and a.StatusCode=c.Code
------						AND datediff(day,b.Date, @Date)=0 and c.[Action]=1 and a.ID = @BlockID),0) 
------				-
------				--T?ng s? Phòng mà Ð?i lý,Công ty dã d?t
------				isnull((SELECT sum(NoOfRoom) FROM Reservation WITH (NOLOCK)
------						WHERE BusinessBlockID = @BlockID 
------						AND RoomTypeID = @RoomTypeID
------						AND ID <> @ReservationID and MainGuest=1 and Status not in (3,4,7)
------						AND datediff(day,ArrivalDate,@Date)>=0 
------						AND datediff(day,DepartureDate,@Date)<0),0)
------		end


')
GO
IF OBJECT_ID(N'dbo.[spDialInformationExt]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spDialInformationExt]
    @FromDate datetime,
    @PhoneNo nvarchar(50),
    @ToDate datetime,
    @view int,          -- 0:all,1:Room,2:extension
    @Zone nvarchar(200) -- VD: ''HT,HB''
AS
BEGIN
    DECLARE @sql varchar(8000)
    SET @sql =
    ''
    SELECT a.FromPhoneNo AS ''''From Phone No'''', 
           a.ToPhoneNo   AS ''''To Phone No'''', 
           a.TimeStart   AS ''''Time Start'''',
           a.TimeEnd     AS ''''Time End'''', 
           Duration      = CONVERT(varchar, DATEDIFF(second, a.TimeStart,a.TimeEnd)) + ''''s'''',
           a.AreaName    AS Area, 
           a.Amount, 
           a.Currency
    FROM DialInformation a WITH (NOLOCK)
    WHERE DATEDIFF(day, a.TimeStart, '''''' + CONVERT(varchar,@FromDate, 120) + '''''') <= 0 
      AND DATEDIFF(day, a.TimeStart, '''''' + CONVERT(varchar,@ToDate, 120) + '''''') >= 0 
      AND Amount > 0 
      AND LEN(ToPhoneNo) > 6 
      AND LEN(FromPhoneNo) > 0 
      AND DATEDIFF(second, a.TimeStart,a.TimeEnd) > 0
      AND a.FromPhoneNo LIKE '''''' + @PhoneNo + ''%''''''
    
    DECLARE @condition varchar(8000)
    SET @condition = ''''

    IF(@view = 1)
        SET @condition = @condition + '' AND a.FromPhoneNo IN (SELECT PhoneExtension FROM Room) ''
    IF(@view = 2)
        SET @condition = @condition + '' AND a.FromPhoneNo NOT IN (SELECT PhoneExtension FROM Room) ''

    -- lọc theo Zone nếu có, join qua RoomNo
   -- lọc theo Zone nếu có, join qua RoomNo
IF(ISNULL(@Zone, '''') <> '''')
    SET @condition = @condition + '' 
    AND a.RoomNo IN (
        SELECT r.RoomNo
        FROM Room r
        JOIN RoomType rt ON r.RoomTypeCode = rt.Code
      WHERE rt.ZoneCode IN ('''''' + @Zone + '''''')
    )''

    EXEC(@sql + @condition)
END

')
GO
IF OBJECT_ID(N'dbo.[spExportPayment]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <01.10.10>
-- Description:	<>
-- exec spExportPayment ''2018-02-02''
-- =============================================

ALTER PROCEDURE [dbo].[spExportPayment]
@dtpFromDate AS datetime
AS

BEGIN
		WITH 
			a as (Select '''' as Code, 
			SUM(Case When dbo.FolioDetail.CurrencyID =''USD'' then Amount else 0 end) As AmountUSD,
			SUM(Case When dbo.FolioDetail.CurrencyID =''VND'' then Amount else 0 end) As AmountVND			
			--Sum(AmountMaster) As Amount 
        FROM dbo.FolioDetail WITH (NOLOCK) 
        Where (dbo.FolioDetail.Status =0 And dbo.FolioDetail.GroupType =1 And RowState = 1  And datediff(day,TransactionDate,@dtpFromDate)=0) 

		--and FolioDetail.TransactionCode <> 8508

		OR (

			dbo.FolioDetail.Status =0 And dbo.FolioDetail.GroupType <> 1 And RowState = 1 --IsSplit =0 
			And datediff(day,TransactionDate, @dtpFromDate)=0 And 
			dbo.FolioDetail.TransactionNo in  -- Lay cac code adj
			(select Distinct x.TransactionNo From 
                (Select Distinct TransactionNo, TransactionCode From FolioDetail WITH (NOLOCK) where  datediff(day,TransactionDate, @dtpFromDate)=0 And IsSplit =0 ) as x, 
                (Select Distinct AdjustmentCode from Transactions WITH (NOLOCK) where AdjustmentCode!='''' and AdjustmentCode is not null) as y 
             where x.TransactionCode = y.AdjustmentCode 
            ) 
			And 
			dbo.FolioDetail.TransactionNo not in  -- Loai cac code wapper
			(select a.TransactionNo From  
              (Select Distinct TransactionNo, TransactionCode From FolioDetail WITH (NOLOCK) where  datediff(day,TransactionDate,@dtpFromDate)=0 And GroupType>1 ) as a  
			)  
			)
			)
           ,b as (Select TransactionCode, 
			SUM(Case When dbo.DepositPayment.CurrencyID =''USD'' then 1 * Amount else 0 end) As AmountUSD, --thịnh sửa -1 thành 1
			SUM(Case When dbo.DepositPayment.CurrencyID =''VND'' then 1 * Amount else 0 end) As AmountVND	--thịnh sửa -1 thành 1
			--1*sum(AmountMaster)as Amount  
			FROM dbo.DepositPayment Where DATEDIFF(day, dbo.DepositPayment.TransactionDate ,@dtpFromDate) = 0 
			And dbo.DepositPayment.IsProcess =0 and DepositPayment.TransactionCode <> 8508 Group By TransactionCode ) 
			--IsProcess: chỉ lấy các khoản Deposit của khách chưa check in (nếu khách check in thì IsProcess = 1)
        Select Sum(AmountUSD) as AmountUSD, Sum(AmountVND) as AmountVND 
		from 
		(
			select a.Code,a.AmountUSD + ISNULL(b.AmountUSD,0) * (-1) AS AmountUSD
			, a.AmountVND   AS AmountVND 
			From a 
			left join b on a.Code=b.TransactionCode and b.TransactionCode is not null 
		--)x
        Union 
        Select b.TransactionCode as Code, b.AmountUSD as AmountUSD, b.AmountVND as AmountVND  from b left join a on a.Code=b.TransactionCode where a.Code is null) x 
END

')
GO
IF OBJECT_ID(N'dbo.[spExportQuerySum]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <01.10.10>
-- Description:	<L?y danh sách các ch?c nang khi ch?y Night Audit>
-- exec [spExportQuerySum] ''12/31/11''
-- =============================================

ALTER PROCEDURE [dbo].[spExportQuerySum]
@dtpFromDate AS datetime = ''2018-08-03''
AS

begin
--deposit code
DECLARE @DepositCode NVARCHAR(30)
SET @DepositCode =dbo.fnGetConfigsystem(''DEPOSIT'')
--select @DepositCode
--deposit Local
DECLARE @DepositCode_1 NVARCHAR(30)
SET @DepositCode_1 =dbo.fnGetConfigsystem(''CheckedInDepositCode'')
--select @DepositCode_1
--lay ra cac khoan doanh thu
select 0 as Type,
	 Max(b.ID) As ID, b.GroupType, b.GroupCode, b.SubGroupCode,  b.Code, Max(a.RoomTypeID) as RoomTypeID, 
     SUM(Case When a.CurrencyID =''USD'' then 1*a.Amount else 0 end) As CreditUSD, 
     0 As DebitUSD, 	 	 
	 SUM(Case When a.CurrencyID =''VND'' then 1*a.Amount else 0 end) As CreditVND,
	 0 As DebitVND, 
     b.Description 
from FolioDetail a with (nolock) 
join Transactions b with (nolock) on a.TransactionCode = b.Code
where a.Status = 0
and a.IsSplit = 1
and a.GroupType <> 1
and DATEDIFF(day, a.TransactionDate, @dtpFromDate) = 0
and a.Amount > 0
and a.TransactionCode<> 8903
And a.TransactionNo in 
     (select x.TransactionNo From 
            (Select Distinct a.TransactionNo, a.TransactionCode From FolioDetail WITH (NOLOCK) where  datediff(day,a.TransactionDate,@dtpFromDate)=0 And IsSplit =0 ) as x, 
            (Select Distinct AdjustmentCode from Transactions where AdjustmentCode!='''' and AdjustmentCode is not null) as y 
            --where x.TransactionCode = y.AdjustmentCode 
      ) 
and a.TransactionNo in 
(select a.TransactionNo From  
    (Select Distinct TransactionNo, TransactionCode From FolioDetail WITH (NOLOCK) where  datediff(day,TransactionDate, @dtpFromDate)=0 And IsSplit =0 ) as a  
)
--group by b.GroupType, b.GroupCode, b.SubGroupCode,  b.Code, b.Description
group By b.GroupCode, b.SubGroupCode,b.GroupType, b.Code, b.Description  

union all

--lay ra cac khoan giam tru
select 1 as Type,
	 Max(b.ID) As ID, b.GroupType, b.GroupCode, b.SubGroupCode,  b.Code, Max(a.RoomTypeID) as RoomTypeID, 
     SUM(Case When a.CurrencyID =''USD'' then -1*a.Amount else 0 end) As DebitUSD, 
     0 As CreditUSD, 	 	 
	 SUM(Case When a.CurrencyID =''VND'' then -1*a.Amount else 0 end) As DebitVND,
	 0 As CreditVND, 
     b.Description  
from FolioDetail a with (nolock) 
join Transactions b with (nolock) on a.TransactionCode = b.Code
where a.Status = 0
and a.IsSplit = 1
and a.GroupType <> 1
and DATEDIFF(day, a.TransactionDate, @dtpFromDate) = 0
and a.Amount < 0
and a.TransactionCode<> 8903
and a.TransactionNo in 
(select a.TransactionNo From  
    (Select Distinct TransactionNo, TransactionCode From FolioDetail WITH (NOLOCK) where  datediff(day,TransactionDate, @dtpFromDate)=0 And IsSplit =0 ) as a  
)
--group by b.GroupType, b.GroupCode, b.SubGroupCode,  b.Code, b.Description
group By b.GroupCode, b.SubGroupCode,b.GroupType, b.Code, b.Description  

union all

--lay ra cac khoan payment
select 0 as Type,
	 Max(b.ID) As ID, b.GroupType, b.GroupCode, b.SubGroupCode,  b.Code, Max(a.RoomTypeID) as RoomTypeID, 
     0 As CreditUSD, 
     SUM(Case when a.CurrencyID =''USD'' then -1*a.Amount else 0 end) + isnull(-1*de.CreditUSD,0) As DebitUSD, 	 	 
	 0 As CreditVND,
	 SUM(Case when a.CurrencyID =''VND'' then -1*a.Amount else 0 end) + isnull(-1*de.CreditVND,0) As DebitVND, 
     b.Description  
from FolioDetail a with (nolock) 
join Transactions b with (nolock) on a.TransactionCode = b.Code
left join
						(
						--select TransactionCode, sum(Amount) as Amount from DepositPayment 
						--where 1=1
						--and datediff(day, transactiondate, @dtpFromDate) = 0
						----and TransactionCode=''9000''
						--group by TransactionCode

						select a.TransactionCode,
								sum(Case when (a.CurrencyID=''USD'') then 1*a.Amount else 0.00 end) as CreditUSD,
								sum(Case when (a.CurrencyID=''VND'') then 1*a.Amount else 0.00 end) as CreditVND,
								a.Description
								from dbo.DepositPayment as a WITH (NOLOCK) JOIN
								dbo.Reservation as b WITH (NOLOCK) ON a.ReservationID = b.ID JOIN
								dbo.Transactions as c WITH (NOLOCK) ON a.TransactionCode=c.Code LEFT JOIN
								dbo.Profile p WITH (NOLOCK) ON b.ProfileIndividualID = p.ID 
								where a.IsProcess=0 
								And a.TransactionCode <> @DepositCode And a.TransactionCode <> @DepositCode_1 
								and DateDiff(day,a.TransactionDate,@dtpFromDate)<=0 
								and DateDiff(day,a.TransactionDate,@dtpFromDate)>=0 
								group by a.TransactionCode, a.Description
						) de on de.TransactionCode = a.TransactionCode


where a.Status = 0
and (a.IsSplit = 1 or (a.IsSplit = 0 and a.PostType = 1 and a.RowState = 1))
and a.GroupType = 1
and DATEDIFF(day, a.TransactionDate, @dtpFromDate) = 0
--and a.Amount > 0
and a.TransactionCode<> 8903
and a.TransactionNo in 
(select a.TransactionNo From  
    (Select Distinct TransactionNo, TransactionCode From FolioDetail WITH (NOLOCK) where  datediff(day,TransactionDate, @dtpFromDate)=0 And IsSplit =0 ) as a  
)
--And a.TransactionCode <> @DepositCode And a.TransactionCode <> @DepositCode_1

--group by b.GroupType, b.GroupCode, b.SubGroupCode,  b.Code, b.Description
group By b.GroupCode, b.SubGroupCode,b.GroupType, b.Code, b.Description, isnull(-1*de.CreditVND,0), isnull(-1*de.CreditUSD,0)

--union all

--select 0 as Type,
--	0 As ID, 1 as GroupType, ''PAY'' GroupCode, ''Orther'' SubGroupCode, ''8900'' Code, 0 as RoomTypeID, 
--     0 As DebitUSD, 
--     SUM(Case when a.CurrencyID =''USD'' then a.Amount else 0 end) As CreditUSD, 	 	 
--	 0 As DebitVND,
--	 SUM(Case when a.CurrencyID =''VND'' then a.Amount else 0 end) As CreditVND, 
--     ''Deposit'' Description  
--	--SUM(Case When a.CurrencyID =''USD'' then 1 * Amount else 0 end) As AmountUSD,
--	--SUM(Case When a.CurrencyID =''VND'' then 1 * Amount else 0 end) As AmountVND		
--FROM dbo.DepositPayment a Where DATEDIFF(day, a.TransactionDate ,@dtpFromDate) = 0 
--And a.IsProcess =0 
--And a.TransactionCode <> @DepositCode And a.TransactionCode <> @DepositCode_1
----Group By TransactionCode--, a.Description

end')
GO
IF OBJECT_ID(N'dbo.[spFrmhkpEmployeeSearch]') IS NOT NULL
EXEC(N'

ALTER PROCEDURE [dbo].[spFrmhkpEmployeeSearch]
	-- Add the parameters for the stored procedure here
	@Code nvarchar(100) = '''',
	@Name nvarchar(150) = '''',
	@Inactive bit = 0
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    -- Insert statements for procedure here
	SELECT	--[Code],
			[Name],
			--[Description],
			
			
			CASE WHEN Inactive = 0 THEN ''''  ELSE ''YES'' END AS [InactiveText],
			[CreatedBy], [CreatedDate], [UpdatedBy], [UpdatedDate],
			[ID], [Inactive],[Description]
	FROM	hkpEmployee  with (nolock)
			
	WHERE	(@Name = '''' OR (@Name <> '''' AND Name LIKE ''%'' + @Name + ''%''))
			--(@Code = '''' OR (@Code <> '''' AND Code = @Code))
			--AND (@Name = '''' OR (@Name <> '''' AND Name LIKE ''%'' + @Name + ''%''))
			AND ((@Inactive = 0 AND [Inactive] = 0) OR (@Inactive = 1 AND [Inactive] IN (0,1)))
END;




')
GO
IF OBJECT_ID(N'dbo.[spGetRoomOCC]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spGetRoomOCC]
	@roomStatus varchar(30) = '''', 
	@serviceStatus int = 0,
	@roomNo varchar(max) = '''',
    @zone varchar(100) = '''' -- Thêm tham số zone
AS
BEGIN
	SET NOCOUNT ON;

    DECLARE @sql varchar(max)
    SET @sql = ''
	SELECT r.ID
		,convert(bit, 0) AS [Check]
		,r.RoomNo
		,r.RoomTypeCode
		,dbo.fnGetHkpStatus(r.HKStatusID) AS [HKStatus]
		,dbo.fnGetFOStatus(r.FOStatus) AS [FOStatus]
		,CASE r.GuestServiceStatus
			WHEN 1 THEN ''''Make Up Room''''
			WHEN 2 THEN ''''Do Not Disturb''''
			END AS [GuestServiceStatus]
		,r.[Floor]
		,dbo.fnGetRoomResvStatus(r.CurrResvStatus) AS [ReservationStatus]
		,max(rs.ID) AS [ResvID]
		,r.CreateDate AS [CreatedDate]
		,r.UpdateDate AS [UpdatedDate]
		,u1.LoginName AS [CreatedBy]
		,u2.LoginName AS [UpdatedBy]
	FROM Room r 
        LEFT JOIN Users u1 ON r.UserInsertID = u1.ID 
        LEFT JOIN Users u2 ON r.UserUpdateID = u2.ID 
        LEFT JOIN RoomType rt ON r.RoomTypeID = rt.ID 
        LEFT JOIN Reservation rs ON rs.RoomID = r.ID
	WHERE r.FOStatus = 1 
        AND rt.IsPseudo = 0''
	
	IF (@roomStatus <> '''')
		SET @sql = @sql + '' AND r.HKStatusID IN ('' + @roomStatus + '')''
	IF (@roomStatus = '''')
		SET @sql = @sql + '' AND r.HKStatusID IN (1,2,3,4,5,6)''
	IF (@serviceStatus > 0)
		SET @sql = @sql + '' AND r.GuestServiceStatus = '' + convert(varchar, @serviceStatus)
	IF (@roomNo <> '''')
		SET @sql = @sql + '' AND r.RoomNo IN ('' + @roomNo + '')''
    -- Thêm điều kiện zone
IF (ISNULL(@zone, '''') <> '''')
BEGIN
    SET @zone = '''''''' + REPLACE(@zone, '','', '''''','''''') + ''''''''
    SET @sql = @sql + '' AND rt.ZoneCode IN ('' + @zone + '')''
END

	
	SET @sql = @sql + ''
	GROUP BY r.ID
		,r.RoomNo
		,r.RoomTypeCode
		,dbo.fnGetHkpStatus(r.HKStatusID)
		,dbo.fnGetFOStatus(r.FOStatus)
		,r.GuestServiceStatus
		,r.[Floor]
		,dbo.fnGetRoomResvStatus(r.CurrResvStatus)
		,r.CreateDate
		,r.UpdateDate
		,u1.LoginName
		,u2.LoginName''
	
	PRINT(@sql)
	EXEC(@sql)
END')
GO
IF OBJECT_ID(N'dbo.[spGuestProfileSearch]') IS NOT NULL
EXEC(N'-- spGuestProfileSearch ''2023-03-21'',''2023-03-21''
ALTER  PROCEDURE [dbo].[spGuestProfileSearch]
@fromdate Datetime,
@todate Datetime

AS
BEGIN	
	SET NOCOUNT ON;
	WITH tbRsv AS
	(
		SELECT  ROW_NUMBER() over(partition by p.Firstname order by a.CheckOutDate desc) as _Row, 
			a.Title as TitleName, p.Firstname + '' '' + p.MiddleName as Firstname, p.LastName, 
				p.Email, p.Telephone + '' '' + p.HandPhone  as Phone, p.City, p.PassPort as Passpost, a.State, dbo.Country.Name as Country, dbo.Nationality.Code as Nationality, a.ArrivalDate as CheckInDate,a.DepartureDate as CheckOutDate, a.RoomNo ,'''' as nps
				,p.PassPort as ID, a.Language, a.ConfirmationNo, a.OriginCode, s.Description as SourceCode, a.MarketCode, p.FullAccount, FD.RoomID, FD.RoomType,
				a.NoOfNight, a.NoOfAdult as NoOfAdults, a.RateCode, a.AgentName, p.VIPReason, a.Rate, a.MemberNo CRSNo,

				(select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''Room'' and FD.FolioID=F.ID and FD.CurrencyID=''VND'' and RowState = PostType) as RoomRevenueLocal, 
				
				(select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''F&B'' and FD.FolioID=F.ID and FD.CurrencyID=''VND'' and RowState =  1 and IsSplit=1) as FBRevenueLocal, 
				
				isnull((select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''Room'' and FD.FolioID=F.ID and FD.CurrencyID=''VND'' and RowState = PostType) ,0) + 
				isnull((select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''F&B'' and FD.FolioID=F.ID and FD.CurrencyID=''VND'' and RowState =  1 and IsSplit=1),0)
				as TotalRevenueLocal,

				(select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''Room'' and FD.FolioID=F.ID and FD.CurrencyID=''USD''  and RowState = PostType) as RoomRevenueUSD,
				
				(select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''F&B'' and FD.FolioID=F.ID and FD.CurrencyID=''USD'' and RowState =  1 and IsSplit=1) as FBRevenueUSD, 
				
				isnull((select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''Room'' and FD.FolioID=F.ID and FD.CurrencyID=''USD''  and RowState = PostType),0) +
				isnull((select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''F&B'' and FD.FolioID=F.ID and FD.CurrencyID=''USD'' and RowState =  1 and IsSplit=1),0)
				 as TotalRevenueUSD,
				
				--(select sum(FD.AmountBeforeTax) from FolioDetail FD inner join Reservation R on FD.ReservationID=R.ID
				--inner join Profile Pf on R.ProfileIndividualID=Pf.ID where FD.GroupCode=''MIS'' and FD.FolioID=F.ID and FD.CurrencyID=''VND'' and RowState = PostType) as MisRevenueLocal, 
			

				FD.CurrencyMaster, 
				(select top 1 E.ExChangeRate from ExchangeRate E, Reservation R 
				where DATEDIFF(day,E.DateTime,R.CheckOutDate)=0 and E.FromCurrencyID=''USD'' order by E.DateTime desc ) as ExChangeRate

		FROM    dbo.Profile p INNER JOIN
				--dbo.Title t on t.id = p.TitleID INNER JOIN
				dbo.Reservation a WITH (NOLOCK) ON p.ID = a.ProfileIndividualID 
				INNER JOIN dbo.Folio F WITH (NOLOCK) ON F.ReservationID= a.ID
				INNER JOIN dbo.FolioDetail FD WITH (NOLOCK) ON FD.FolioID=F.ID
				LEFT JOIN dbo.Country ON p.CountryID = dbo.Country.ID 
				LEFT JOIN dbo.Nationality ON p.NationalityID = dbo.Nationality.ID
				INNER JOIN dbo.Source s WITH(NOLOCK) ON a.SourceID = s.ID

		WHERE   ((datediff(day,a.CheckOutDate,@fromdate  )<=0 and  datediff(day,a.CheckOutDate,@todate )>=0 and a.Status IN (2)) or 
				(datediff(day,a.CheckInDate,@fromdate  )<=0 and  datediff(day,a.CheckInDate,@todate )>=0 and a.Status IN (1)))-- ngọc thêm
		And RoomNo >0 and a.ReservationNo>0 AND a.RoomType <> ''XXX'' 

		 
	)
	SELECT	a.*
	FROM	tbRsv a 
	where a._row = 1
END')
GO
IF OBJECT_ID(N'dbo.[spGuestStayOver_New]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<oneS>
-- Create date: <12/11/2025>
-- Description:	<Guest Stay over by date>
-- EXEC [spGuestStayOver_New] ''2025/6/18'',''2025/6/30''
-- =============================================
ALTER PROCEDURE [dbo].[spGuestStayOver_New]
	@FromDate DATETIME,
	@ToDate DATETIME
AS
BEGIN	
	SET NOCOUNT ON;
	WITH tbRsv AS
	(
		SELECT	DISTINCT a.ID,a.CRSNo,a.ConfirmationNo,a.Lastname, case when a.Title = ''Mr.'' then ''Nam'' else case when a.Title =''Mrs.'' or a.Title =''Ms.'' then N''Nữ'' end end as Title,a.Country,
				a.ArrivalDate,a.DepartureDate,a.ShareRoom,a.MainGuest,a.NoOfAdult,
				a.NoOfChild,a.NoOfChild1,a.NoOfChild2,a.NoOfRoom,a.RoomType,a.RoomNo,				
				CASE WHEN a.AgentName <> '''' THEN a.AgentName ELSE a.CompanyName END AS ReservationHolder,
				CASE WHEN a.ProfileAgentID > 0 THEN a.ProfileAgentID ELSE a.ProfileCompanyID END AS ProfileID,
				COUNT(a.ID)*a.NoOfRoom AS RoomNight
		FROM	dbo.Reservation a WITH (NOLOCK),
				dbo.ReservationRate b WITH (NOLOCK)
		WHERE	a.ID = b.ReservationID AND a.ReservationNo>0
				AND DATEDIFF(DAY,b.RateDate,@FromDate) <= 0
				AND DATEDIFF(DAY,b.RateDate,@ToDate) >= 0
				AND a.RoomType <> ''XXX'' AND a.Status NOT IN (3,4,7)
		GROUP BY a.ID,a.CRSNo,a.ConfirmationNo,a.Lastname,a.Title,a.Country,a.ArrivalDate,a.DepartureDate,
				a.NoOfAdult,a.NoOfChild,a.NoOfChild1,a.ShareRoom,a.MainGuest,a.NoOfChild2,a.NoOfRoom,
				a.RoomType,a.RoomNo,a.ProfileAgentID,a.ProfileCompanyID,a.AgentName,a.CompanyName
	)
	SELECT	a.*,b.Code
	FROM	tbRsv a LEFT JOIN
			dbo.Profile b WITH (NOLOCK) ON a.ProfileID = b.ID
	ORDER BY a.ShareRoom,a.MainGuest DESC,a.RoomNo
END

')
GO
IF OBJECT_ID(N'dbo.[spHkpRoomStatus]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		DucNT
-- Create date:  17/09/2009
-- Updated date: <datdp, 28.03.2013>
-- Description:	Thống kê các phòng và tình trạng phòng
-- =============================================
ALTER PROCEDURE [dbo].[spHkpRoomStatus]
	@CurrentDate datetime = ''2013/3/29'',	
	@Clean bit = 1,
	@Dirty bit = 1,
	@Pickup bit =1,
	@Inspected bit = 1,
	@OOOrder bit = 1,
	@OOService bit =1,
	@Vacant bit= 1,
	@Occupied bit =1,	
	@Arrivals bit = 0,
	@Arrived bit = 0,
	@Stayover bit = 0,
	@DayUse bit = 0,
	@DueOut bit = 0,
	@Departed bit = 0,
	@NotReserved bit = 0,
	@Departured bit = 0,
	@StartRoomNo nvarchar(50) = '''',
	@ToRoom nvarchar(50) = '''',
	@RoomTypeID nvarchar(100) = '''',
	@ZoneID nvarchar(100) = ''''
AS
BEGIN
	DECLARE	@Sql	nvarchar(4000)
	DECLARE	@Condition	nvarchar(2000)	
	SET @Sql = ''
		declare @BusinessDate datetime
		set  @BusinessDate = (select top 1 BusinessDate from BusinessDate)
		SELECT 	a.ID,a.[Room Number],a.[Room Type],a.[Room Status], a.[FO Status],a.Floor,a.[Room Class], a.[HKStatusID], 
				a.[Reservation Status], b.Arrival, a.RoomName
		FROM 			
			(
				SELECT  a.ID, a.RoomNo as ''''Room Number'''', b.Code as ''''Room Type'''', ''''Room Status'''' = [dbo].[fnGetHkpStatus](a.HKStatusID), 
						''''FO Status'''' = case when a.FOStatus = 0 then ''''Vacant'''' when a.FOStatus = 1 then ''''Occupied'''' end , 
						a.Floor, c.Code as ''''Room Class'''', ''''HKStatusID'''' = a.HKStatusID,  
						''''Reservation Status'''' = case 
								when a.CurrResvStatus = 0 then ''''Arrivals''''
								when a.CurrResvStatus = 1 then ''''Arrived''''
								when a.CurrResvStatus = 2 then ''''Stayover''''
								when a.CurrResvStatus = 3 then ''''Day Use''''
								when a.CurrResvStatus = 4 then ''''Due Out''''
								when a.CurrResvStatus = 5 then ''''Departed''''
								when a.CurrResvStatus = 6 then ''''Not Reserved''''
								when a.CurrResvStatus = 7 then ''''Departured/Arrival'''' end, 
						a.FOStatus, a.CurrResvStatus, a.RoomNo,a.RoomTypeID,b.ZoneID,
						a.RoomName, b.ZoneCode, b.Code
				FROM	dbo.Room as a with (nolock)
						left join dbo.RoomType as b with (nolock) on a.RoomTypeID = b.ID 
						left join dbo.RoomClass as c with (nolock) on b.RoomClassID = c.ID
						--, dbo.RoomType as b with (nolock), dbo.RoomClass as c with (nolock)
				WHERE	--a.RoomTypeID = b.ID and b.RoomClassID = c.ID and 
						b.IsPseudo <> 1
			) AS a	
			LEFT JOIN					
			(
				SELECT  MIN(a.ArrivalDate) AS Arrival, a.RoomID, b.FOStatus
				FROM	dbo.Reservation a with (nolock), dbo.Room b with (nolock)
				WHERE	a.RoomID = b.ID and datediff(day,@BusinessDate,a.ArrivalDate)>=0 
						and a.Status not in (3,4,7) and a.ReservationNo > 0 and a.MainGuest =1
						AND b.FOStatus = 0
				GROUP BY a.RoomID, b.FOStatus
			) AS b	ON a.ID = b.RoomID AND a.FOStatus = b.FOStatus
		WHERE a.ID > 0 ''
	set @Condition = '' ''
-- Xét từng điều kiện tìm kiếm có trên form so sánh với kết quả từ @SQL	

	if(@Clean = 0 and @Dirty = 0 and @Inspected = 0 and @Pickup = 0 and @OOOrder =0 and @OOService =0 and @Vacant =0 
		and @Occupied = 0 and @Arrivals = 0 and @Arrived=0 and @Stayover=0 and @DayUse=0 and @DueOut=0 and @Departed =0 and @NotReserved=0 and @Departured=0)
	set @Condition = @Condition +'' AND (a.HKStatusID = 0''
	else set @Condition = @Condition +'' AND (a.HKStatusID = 0''
	
	if(@Clean=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 1 '' 
	if(@Dirty=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 2''
	if(@Inspected=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 4 ''
	if(@Pickup=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 3 '' 
	if(@OOOrder=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 5 '' 
	if(@OOService=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 6 '' 
	if(@DueOut=1)
	set @Condition = @Condition +'' OR a.HKStatusID = 7'' 
	set @Condition = @Condition + '') and (a.FOStatus=9 ''
	if(@Vacant=1)	
	set @Condition = @Condition +'' or a.FOStatus = 0'' 
	if(@Occupied=1)
	set @Condition = @Condition +'' OR a.FOStatus = 1'' 
	set @Condition = @Condition + '') and (a.CurrResvStatus is null''

	if(@Arrivals=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 0'' 
	if(@Arrived=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 1'' 
	if(@Stayover=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 2'' 
	if(@DayUse=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 3'' 	
	if(@DueOut=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 4''
	if(@Departed=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 5''
	if(@NotReserved=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 6''
	if(@Departured=1)
	set @Condition = @Condition +'' OR a.CurrResvStatus = 7''

	if(@Arrivals=0 and @Arrived=0 and @Stayover=0 and @DayUse=0 and @DueOut=0 and @Departed=0 and @NotReserved=0 and @Departured=0)
	set @Condition = @Condition + '' OR 0<>99 ''
	set @Condition = @Condition + '')''

	if(@StartRoomNo<>'''' and @ToRoom<>'''')
	set @Condition = @Condition +'' and a.RoomNo >=  ''''''+ @StartRoomNo+'''''' and a.RoomNo<=''''''+@ToRoom+'''''' ''	
	if(@StartRoomNo<>'''' and @ToRoom='''')
	set @Condition = @Condition +'' and a.RoomNo >=  ''''''+ @StartRoomNo+''''''''
	if(@StartRoomNo='''' and @ToRoom<>'''')
	set @Condition = @Condition +'' and a.RoomNo <=  ''''''+ @ToRoom+''''''''	
	
	if(@RoomTypeID<>'''')
		SET @Condition = @Condition + '' AND a.Code IN (''+ char(39)+@RoomTypeID+ char(39)+'') ''
	IF(@ZoneID <> '''')
		SET @Condition = @Condition + '' AND a.ZoneCode IN (''+ char(39)+@ZoneID+ char(39)+'') ''
print(@sql)
--print(@condition)
	exec (@Sql + @Condition + ''   Order by a.RoomNo ASC'')
	
END



')
GO
IF OBJECT_ID(N'dbo.[spMeal_SearchCustom]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Tuan,PM>
-- Create date: <12/11/2014>
-- Description:	<Search Profile Reservation>
-- spMeal_SearchCustom ''2024-09-2'',''2024-09-3'',1,''''
ALTER PROCEDURE [dbo].[spMeal_SearchCustom]
	@FromDate DATETIME=''2000-01-01'',
	@ToDate DATETIME = ''2015-01-01'',
	@MealShiftID VARCHAR(5) ,
	@RoomNo VARCHAR(20)
AS
BEGIN
	DECLARE @sql nvarchar(max)
	DECLARE @sql1 nvarchar(max)
	DECLARE @sql2 nvarchar(max)
	SET @sql1 = '' union all
			SELECT ROW_NUMBER() OVER(ORDER BY a.UsingDate) STT,
			a.ID,a.ReservationID,a.UsingDate
			,b.RoomNo,b.RoomType,c.Account,c.ID as ProfileID,
			CASE a.MealShiftID WHEN 1 THEN N''''BreakFast'''' WHEN 2 THEN N''''Lunch'''' ELSE N''''Dinner'''' END AS MealShift,
			e.Name as Zone,f.RestaurantName		
					
			 FROM [10.204.116.40].[oneSPMSh_Condotel_TEST].[dbo].MealDailyUsing a WITH (NOLOCK)
			 JOIN [10.204.116.40].[oneSPMSh_Condotel_TEST].[dbo].Reservation b WITH (NOLOCK) ON a.ReservationID=b.ID
		 JOIN [10.204.116.40].[oneSPMSh_Condotel_TEST].[dbo].[Profile] c WITH (NOLOCK) ON b.ProfileIndividualID=c.ID
			 left JOIN [10.204.116.40].[oneSPMSh_Condotel_TEST].[dbo].RoomType d WITH (NOLOCK) ON b.RoomTypeID=d.ID
			 left JOIN [10.204.116.40].[oneSPMSh_Condotel_TEST].[dbo].Zone e WITH (NOLOCK) ON d.ZoneID=e.ID
			 left join [10.204.116.40].[oneSPMSh_Condotel_TEST].[dbo].MealConfig f with(Nolock) on a.MealConfigID=f.ID



			
			
			WHERE b.[Status] NOT IN (3,4,7) 
			AND DATEDIFF(DAY,''''''+Convert(VARCHAR,@FromDate)+'''''',a.UsingDate)>=0
			AND DATEDIFF(DAY,''''''+Convert(VARCHAR,@ToDate)+'''''',a.UsingDate)<=0 
			AND a.Inactive=0 ''
			
			IF(@MealShiftID<>0)
				SET @sql1=@sql1+ '' and a.MealShiftID = ''+ @MealShiftID +'' ''
			IF(@RoomNo<>'''')
				SET @sql1 = @sql1 + '' AND b.RoomNo = ''+ char(39)+ @RoomNo+ char(39) +'' ''
    SET @sql2 = ''
			SELECT ROW_NUMBER() OVER(ORDER BY a.UsingDate) STT,
			a.ID,a.ReservationID,a.UsingDate
			,b.RoomNo,b.RoomType,c.Account,c.ID as ProfileID,
			CASE a.MealShiftID WHEN 1 THEN N''''BreakFast'''' WHEN 2 THEN N''''Lunch'''' ELSE N''''Dinner'''' END AS MealShift,
			e.Name as Zone,f.RestaurantName		
					
			FROM MealDailyUsing a WITH (NOLOCK)
			JOIN Reservation b WITH (NOLOCK) ON a.ReservationID=b.ID
			JOIN [Profile] c WITH (NOLOCK) ON b.ProfileIndividualID=c.ID
			left JOIN RoomType d WITH (NOLOCK) ON b.RoomTypeID=d.ID
			left JOIN Zone e WITH (NOLOCK) ON d.ZoneID=e.ID
			left join MealConfig f with(Nolock) on a.MealConfigID=f.ID
			
			WHERE b.[Status] NOT IN (3,4,7) 
			AND DATEDIFF(DAY,''''''+Convert(VARCHAR,@FromDate)+'''''',a.UsingDate)>=0
			AND DATEDIFF(DAY,''''''+Convert(VARCHAR,@ToDate)+'''''',a.UsingDate)<=0 
			AND a.Inactive=0 ''
			
			IF(@MealShiftID<>0)
				SET @sql2=@sql2+ '' and a.MealShiftID = ''+ @MealShiftID +'' ''
			IF(@RoomNo<>'''')
				SET @sql2 = @sql2 + '' AND b.RoomNo = ''+ char(39)+ @RoomNo+ char(39) +'' ''
				
				set @sql = @sql2+@sql1


				--PRINT(@sql)
				
				--EXEC (@sql + '' order by a.UsingDate'')
				EXEC (@sql)



	--DECLARE @sql nvarchar(max)
 --   SET @sql = ''
	--		SELECT ROW_NUMBER() OVER(ORDER BY a.UsingDate) STT,
	--		a.ID,a.ReservationID,a.UsingDate
	--		,b.RoomNo,b.RoomType,c.Account, b.Title as Title,c.ID as ProfileID, 
	--		CASE a.MealShiftID WHEN 1 THEN N''''BreakFast'''' WHEN 2 THEN N''''Lunch'''' ELSE N''''Dinner'''' END AS MealShift,
	--		e.Name as Zone, N''''Coral'''' as RestaurantName		
					
	--		FROM MealDailyUsing a WITH (NOLOCK)
	--		JOIN Reservation b WITH (NOLOCK) ON a.ReservationID=b.ID
	--		JOIN [Profile] c WITH (NOLOCK) ON b.ProfileIndividualID=c.ID
	--		left JOIN RoomType d WITH (NOLOCK) ON b.RoomTypeID=d.ID
	--		left JOIN Zone e WITH (NOLOCK) ON d.ZoneID=e.ID
	--		left join MealConfig f with(Nolock) on a.MealConfigID=f.ID
			
	--		WHERE b.[Status] NOT IN (3,4,7) 
	--		AND DATEDIFF(DAY,''''''+Convert(VARCHAR,@FromDate)+'''''',a.UsingDate)>=0
	--		AND DATEDIFF(DAY,''''''+Convert(VARCHAR,@ToDate)+'''''',a.UsingDate)<=0 
	--		AND a.Inactive=0 ''
			
	--		IF(@MealShiftID<>0)
	--			SET @sql=@sql+ '' and a.MealShiftID = ''+ @MealShiftID +'' ''
	--		IF(@RoomNo<>'''')
	--			SET @sql = @sql + '' AND b.RoomNo = ''+ char(39)+ @RoomNo+ char(39) +'' ''
				
	--			PRINT(@sql)
				
	--			EXEC (@sql + '' order by a.UsingDate'')
	
END


')
GO
IF OBJECT_ID(N'dbo.[spOOOSload]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spOOOSload]
    @Status int,
    @RoomNo nvarchar(300),    
    @RoomClassID int,
    @FromDate datetime,
    @ToDate datetime,
    @Zone nvarchar(200) -- thêm tham số zone
AS
BEGIN
    DECLARE @sql nvarchar(4000);

    SET @sql = ''
    SELECT a.ID, 
           a.Code,
           a.RoomNo as ''''Room No'''',
		          a.RoomID as ''''RoomID'''',
           d.Code as ''''Room Type'''',
           c.Floor,
           z.Code as ''''Zone'''',
           a.FromDateOOO as ''''From Date'''', 
           a.ToDateOOO as ''''To Date'''', 
           ''''No Of Nights'''' = DATEDIFF(day, a.FromDateOOO, a.ToDateOOO),
           h.Code as ''''Reason Code'''', 
           a.ReasonNote as ''''Reason'''',
		      a.ReasonID as ''''ReasonID'''',
			  a.ReturnStatus as ReturnStatusID,
           ''''Status'''' = CASE
                           WHEN a.OOOStatus = 1 THEN ''''OOO''''
                           WHEN a.OOOStatus = 2 THEN ''''OOS''''
                       END,
           ''''Return Status'''' = dbo.fnGetHkpStatus(a.ReturnStatus),
           e.FirstName + '''' '''' + e.MiddleName + '''' '''' + e.LastName as ''''User Create'''', 
           a.CreateDate as ''''Created Date'''', 
           f.FirstName + '''' '''' + f.MiddleName + '''' '''' + f.LastName as ''''User Update'''', 
           a.UpdateDate as ''''Updated Date''''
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
      AND DATEDIFF(day, a.ToDateOOO, '''''' + CONVERT(nvarchar, @FromDate, 120) + '''''') <= 0
      AND DATEDIFF(day, a.FromDateOOO, '''''' + CONVERT(nvarchar, @ToDate, 120) + '''''') >= 0
      AND c.RoomTypeID = d.ID 
      AND a.ReasonID = h.ID '';

    DECLARE @condition nvarchar(2000) = '''';

    -- Lọc theo Status
    IF (@Status <> 0)
        SET @condition = @condition + '' AND a.OOOStatus = '' + CONVERT(nvarchar, @Status);

    -- Lọc theo RoomNo
    IF (@RoomNo <> '''')
        SET @condition = @condition + '' AND c.RoomNo IN ('' + CHAR(39) + REPLACE(@RoomNo, '','', CHAR(39) + '','' + CHAR(39)) + CHAR(39) + '')'';

    -- Lọc theo RoomClassID
    IF (@RoomClassID <> 0)
        SET @condition = @condition + '' AND d.RoomClassID = '' + CONVERT(nvarchar, @RoomClassID);

    -- Lọc theo Zone
    IF (ISNULL(@Zone, '''') <> '''')
        SET @condition = @condition + '' AND z.Code IN (SELECT value FROM STRING_SPLIT('''''' + @Zone + '''''', '''',''''))'';

    EXEC(@sql + @condition + '' ORDER BY a.CreateDate DESC'');
END')
GO
IF OBJECT_ID(N'dbo.[spPermissionAndShortcutKey_Search]') IS NOT NULL
EXEC(N'
ALTER PROCEDURE [dbo].[spPermissionAndShortcutKey_Search] 
    @Code NVARCHAR(100) = '''',
    @Name NVARCHAR(100) = '''',
    @IsDataRight BIT = 1
AS
BEGIN

    /* ============================
       CASE 1: FUNCTION RIGHT
    ============================ */
    IF (@IsDataRight = 0)
    BEGIN
        ;WITH tmpParent AS
        (
            SELECT 
                (a.ID * -1) AS ID,
                a.Code,
                a.Name,
                (a.ParentID * -1) AS ParentID,
                '''' AS ShiftKey,
                '''' AS CtrlKey,
                '''' AS AltKey,
                '''' AS ShortcutKey,
                '''' AS MappingLinkWeb,
                a.IsHide
            FROM FormAndFunctionGroup a WITH (NOLOCK)

            UNION ALL

            SELECT 
                (a.ID * -1) AS ID,
                a.Code,
                a.Name,
                (a.ParentID * -1) AS ParentID,
                '''' AS ShiftKey,
                '''' AS CtrlKey,
                '''' AS AltKey,
                '''' AS ShortcutKey,
                '''' AS MappingLinkWeb,
                a.IsHide
            FROM FormAndFunctionGroup a WITH (NOLOCK)
            JOIN tmpParent b ON a.ID = b.ParentID * -1
        )

        SELECT 
            a.ID,
            a.Code,
            a.Name,
            a.ParentID,
            a.ShiftKey,
            a.CtrlKey,
            a.AltKey,
            a.ShortcutKey,
            a.strShiftKey + a.strCtrltKey + a.strAltKey + a.ShortcutKey AS strShortcutKey,
            a.MappingLinkWeb,
            a.IsHide
        FROM
        (
            SELECT 
                a.ID,
                a.Code,
                a.Name,
                a.ParentID,
                ABS(a.ID) AS OrderBy,

                ISNULL(a.ShiftKey, '''') AS ShiftKey,
                ISNULL(a.CtrlKey, '''') AS CtrlKey,
                ISNULL(a.AltKey, '''') AS AltKey,
                ISNULL(a.ShortcutKey, '''') AS ShortcutKey,

                CASE WHEN a.ShiftKey = 1 THEN ''Shift + '' ELSE '''' END AS strShiftKey,
                CASE WHEN a.CtrlKey  = 1 THEN ''Ctrl + ''  ELSE '''' END AS strCtrltKey,
                CASE WHEN a.AltKey   = 1 THEN '' Alt + ''  ELSE '''' END AS strAltKey,

                ISNULL(a.MappingLinkWeb, '''') AS MappingLinkWeb,
                a.IsHide
            FROM
            (
                -- FUNCTION
                SELECT 
                    a.ID,
                    a.Code,
                    a.Name,
                    (a.FormAndFunctionGroupID * -1) AS ParentID,
                    a.ShiftKey,
                    a.CtrlKey,
                    a.AltKey,
                    a.ShortcutKey,
                    ISNULL(a.MappingLinkWeb, '''') AS MappingLinkWeb,
                    a.IsHide
                FROM FormAndFunction a WITH (NOLOCK)
                WHERE a.Code LIKE ''%'' + @Code + ''%''
                  AND a.Name LIKE ''%'' + @Name + ''%''

                UNION

                -- GROUP
                SELECT 
                    a.ID,
                    a.Code,
                    a.Name,
                    a.ParentID,
                    a.ShiftKey,
                    a.CtrlKey,
                    a.AltKey,
                    a.ShortcutKey,
                    a.MappingLinkWeb,
                    a.IsHide
                FROM tmpParent a
            ) a
        ) a
        ORDER BY a.OrderBy
    END

    /* ============================
       CASE 2: DATA RIGHT
    ============================ */
    IF (@IsDataRight = 1)
    BEGIN
        ;WITH tmpParentData AS
        (
            SELECT 
                (a.ID * -1) AS ID,
                a.Code,
                a.Name,
                (a.ParentID * -1) AS ParentID,
                a.IsHide
            FROM FormAndFunctionDataGroup a WITH (NOLOCK)
            WHERE a.ID IN (
                SELECT a.FormAndFunctionDataGroupID
                FROM FormAndFunctionData a WITH (NOLOCK)
                WHERE a.Code LIKE ''%'' + @Code + ''%''
                  AND a.Name LIKE ''%'' + @Name + ''%''
            )

            UNION ALL

            SELECT 
                (a.ID * -1) AS ID,
                a.Code,
                a.Name,
                (a.ParentID * -1) AS ParentID,
                a.IsHide
            FROM FormAndFunctionDataGroup a WITH (NOLOCK)
        )

        SELECT 
            a.ID,
            a.Code,
            a.Name,
            a.ParentID,
            0 AS ShiftKey,
            0 AS CtrlKey,
            0 AS AltKey,
            0 AS ShortcutKey,
            '''' AS strShortcutKey,
            '''' AS MappingLinkWeb,
            a.IsHide
        FROM
        (
            SELECT 
                a.ID,
                a.Code,
                a.Name,
                a.ParentID,
                ABS(a.ID) AS OrderBy,
                a.IsHide
            FROM
            (
                SELECT 
                    a.ID,
                    a.Code,
                    a.Name,
                    (a.FormAndFunctionDataGroupID * -1) AS ParentID,
                    a.IsHide
                FROM FormAndFunctionData a WITH (NOLOCK)
                WHERE a.Code LIKE ''%'' + @Code + ''%''
                  AND a.Name LIKE ''%'' + @Name + ''%''

                UNION

                SELECT a.* FROM tmpParentData a
            ) a
        ) a
        ORDER BY a.OrderBy
    END

END
')
GO
IF OBJECT_ID(N'dbo.[spReservationAssignRoom]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spReservationAssignRoom]
	@Name Nvarchar(50),
	@RoomType Nvarchar(20),
	@Group Nvarchar(150),
	@ReservationType Nvarchar(100),
	@BusinessBlock Nvarchar(30),
	@VIP Nvarchar(50),
	@CRSNo Nvarchar(30),
	@ConfirmationNo Nvarchar(50),
	@ArrivalDate datetime,
	@RoomNo	Nvarchar(20),
	    @Zone nvarchar(100)

AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)

SET @sql =''SELECT dbo.fnGetHkpStatus(b.HKStatusID) AS [HKStatus],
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
		  Case when a.MainGuest = 1 then ''+char(39)+ ''X'' +char(39)+'' ELSE  ''+char(39)+ '''' +char(39)+'' END AS [MG],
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
WHERE	  DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@ArrivalDate) + '''''') = 0 
		  AND (a.Status = 0 OR a.Status = 5)
		  AND a.MainGuest = 1 
		  AND a.ReservationNo > 0 ''

SET @Condition = '''';

IF(@Name IS NOT NULL AND @Name <> '''')
	SET @Condition =@Condition + '' AND a.LastName like N''+char(39)+  ''%''+@Name+''%'' +char(39)+'' ''

IF(@RoomType <> '''')
	SET @Condition = @Condition + '' AND a.RoomType = ''+ char(39)+@RoomType+ char(39) 

IF(@Group IS NOT NULL AND @Group <> '''')
	SET @Condition = @Condition + '' AND a.GroupName like N''+char(39)+ ''%''+@Group+''%'' +char(39)+'' '' 

IF(@ReservationType IS NOT NULL AND @ReservationType <> '''')
	SET @Condition =@Condition + '' AND a.ReservationTypeCode like N''+char(39)+  ''%''+@ReservationType+''%'' +char(39)+'' ''

IF(@BusinessBlock IS NOT NULL AND @BusinessBlock <> '''')
	SET @Condition =@Condition + '' AND a.BusinessBlockCode like N''+char(39)+  ''%''+@BusinessBlock+''%'' +char(39)+'' ''

IF(@VIP IS NOT NULL AND @VIP <> '''')
	SET @Condition =@Condition + '' AND a.VIP like N''+char(39)+  ''%''+@VIP+''%'' +char(39)+'' ''

IF(@ConfirmationNo <> '''')
	SET @Condition = @Condition + '' AND a.ConfirmationNo = ''+ char(39)+@ConfirmationNo+ char(39) 

IF(@CRSNo <> '''')
	SET @Condition = @Condition + '' AND a.CRSNo = ''+ char(39)+@CRSNo+ char(39) 

IF(@RoomNo <> '''')
	SET @Condition = @Condition + '' AND a.RoomNo IN (''+ char(39)+@RoomNo+ char(39)+'') ''
	IF(ISNULL(@Zone, '''') <> '''')
        SET @Condition += '' AND rt.ZoneCode IN (SELECT value FROM STRING_SPLIT('''''' + @Zone + '''''', '''','''')) ''


exec(@sql + @Condition + '' ORDER BY a.ID DESC'')

END






































')
GO
IF OBJECT_ID(N'dbo.[spReservationComments]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- EXEC [dbo].[spReservationComments] ''2012/9/10'',''2018/9/10'',1,0,1
-- =============================================
ALTER PROCEDURE [dbo].[spReservationComments]
	@FromDate DATETIME,
	@ToDate DATETIME,
	@Status VARCHAR(15),
	@ViewBy INT,
	@Type INT
AS
BEGIN
	SET NOCOUNT ON;
IF(@Type= 0)
	BEGIN	
		DECLARE @Field VARCHAR(30)
		IF (@ViewBy = 0)
			BEGIN
			 SET @Field = ''ArrivalDate''
			END
		ELSE IF (@ViewBy = 1) 
			BEGIN
			 SET @Field = ''DepartureDate''
			END
		
		DECLARE @sql NVARCHAR(4000)
		SET @sql = ''
				SELECT	a.ConfirmationNo, a.RoomNo, 
						a.ArrivalDate, a.DepartureDate,
						a.Comment AS Comments,
						a.ID, a.MainGuest, a.LastName GuestName, a.Status
						,a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2
				FROM	dbo.Reservation a WITH (NOLOCK)
				WHERE	a.Status NOT IN (3,4,7)
						AND a.Comment <> ''+char(39)+''''+char(39)+'' 				
						AND ReservationNo > 0 ''
		
			SET @sql = @sql + '' AND datediff(day,a.'' + @Field + '', convert(datetime,'''''' + Convert(varchar,@FromDate) + '''''')) <= 0
								AND datediff(day,a.'' + @Field + '', convert(datetime,'''''' + Convert(varchar,@ToDate) + '''''')) >= 0 '' 
		IF(@Status <> '''')
			SET @sql = @sql + '' AND a.Status IN (''+ char(39)+@Status+ char(39) +'') ''
			
	PRINT(@sql)
	EXEC(@sql + '' ORDER BY a.RoomNo'')
		
   END
   
IF(@Type= 1)
	BEGIN
		DECLARE @sql_stay NVARCHAR(4000)
		SET @sql_stay = ''
				SELECT	DISTINCT a.ConfirmationNo, a.RoomNo, 
						a.ArrivalDate, a.DepartureDate,
						a.Comment AS Comments,
						a.ID, a.MainGuest, a.LastName GuestName, a.Status
						,a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2
				FROM	dbo.Reservation a WITH (NOLOCK),
						dbo.ReservationRate b WITH (NOLOCK)
				WHERE	a.ID = b.ReservationID
						AND a.Status NOT IN (3,4,7)
						AND a.Comment <> ''+char(39)+''''+char(39)+'' 
						AND ReservationNo > 0 ''
		
			SET @sql_stay = @sql_stay + '' AND datediff(day,b.RateDate, convert(datetime,'''''' + Convert(varchar,@FromDate) + '''''')) <= 0
								AND datediff(day,b.RateDate, convert(datetime,'''''' + Convert(varchar,@ToDate) + '''''')) >= 0 '' 
		IF(@Status <> '''')
			SET @sql_stay = @sql_stay + '' AND a.Status IN (''+ char(39)+@Status+ char(39) +'') ''
			
	PRINT(@sql_stay)
	EXEC(@sql_stay + '' ORDER BY a.RoomNo'')
		
   END
   
   
END

')
GO
IF OBJECT_ID(N'dbo.[spReservationSearch]') IS NOT NULL
EXEC(N'

-- =============================================
-- Author	  :	datdp
-- Create date: 21/12/2009
-- Description:	Tìm kiếm thông tin khách đặt phòng, Arrival, Guest In House
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec[spReservationSearch] ''0'','''','''','''','''','''','''','''','''','''',''2012/12/12'',''2012/12/31'',''44'','''','''','''','''','''','''','''','''','''','''','''','''','''','''','''',''''
--==============================================

ALTER PROCEDURE [dbo].[spReservationSearch]
	@SearchType int,
	@Name nvarchar(50),
	@FirstName nvarchar(50),
	@ReservationHolder nvarchar(150),			
	@ConfirmationNo nvarchar(50),	
	@CRSNo nvarchar(150),	
	@RoomNo nvarchar(50),
	@RoomType nvarchar(50),
	@Package nvarchar(20),	
	@Zone nvarchar(20),
	@ArrivalFrom datetime,
	@ArrivalTo datetime,
	@RoomSharer nvarchar(15),
	@CreateDate datetime,
	@CreateBy nvarchar(15),
	@Departure datetime,
	@StayOn datetime,
	@Market nvarchar(50),
	@Source nvarchar(50),
	@ReservationType nvarchar(50),
	@MemberType nvarchar(50),
	@ARNo nvarchar(50),
	@BusinessBlock nvarchar(50),
	@VIP nvarchar(50),
	@ChkVIPOnly nvarchar(10),
	@MasterFolio VARCHAR(3),
	@SpecialUpdatedDate DATETIME,
	@SaleInChagre VARCHAR(50),
	@RateCode NVARCHAR(100)

	, @IsTransfer varchar(50)='''' --thinh them
	, @VoucherNo varchar(50)='''' --thinh them
	, @Owner NVARCHAR(100)=''''


AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)

SET @sql =''SELECT     a.ConfirmationNo,
					  a.CRSNo,
					  Case when a.MainGuest = 1 then ''+char(39)+ ''X'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [MG],
					  Case when a.PostingMaster = 1 then ''+char(39)+ ''X'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [PM],	   
					  a.MainGuest,
					  a.Country as Nationality,
					  a.LastName AS GuestName,
					  a.NoOfRoom,
					  dbo.fnGetRoomtatus(c.FOStatus,c.HKStatusID) AS [RoomStatus],
					  a.RoomNo,
					  b.Code AS [RoomType],
					  a.ArrivalDate AS Arrival,
					  a.NoOfNight,
                      a.DepartureDate AS Departure,
					  a.NoOfAdult AS Adults,
					  a.NoOfChild AS Child,
					  a.NoOfChild1 AS Child1,
				      a.NoOfChild2 AS Child2,
					  dbo.fnGetRsvStatus(a.Status) AS Status,
					  a.Status AS ReservationStatus,
					  a.ReservationTypeCode,
--					  Convert(decimal(18,2),a.Rate) AS Price,
--					  Convert(decimal(18,2),a.RateAfterTax) AS PriceNet,
					  CASE WHEN a.DiscountRate <> 0 THEN CONVERT(DECIMAL(18,2),((a.Rate - (a.Rate*a.DiscountRate)/100) - a.DiscountAmount)) ELSE CONVERT(DECIMAL(18,2),(a.Rate - a.DiscountAmount)) END AS Price,
					  CASE WHEN a.DiscountRate <> 0 THEN CONVERT(DECIMAL(18,2),((a.RateAfterTax - (a.RateAfterTax*a.DiscountRate)/100) - a.DiscountAmount)) ELSE CONVERT(DECIMAL(18,2),(a.RateAfterTax - a.DiscountAmount)) END AS PriceNet,
					  a.CurrencyID AS Currency,
				      a.Packages,
					  a.RateCode,
					  a.ContactName AS Contact,
					  a.GroupCode,
					  (isnull((a.CompanyName),''+char(39)+''''+char(39)+'')
					  + isnull((a.AgentName),''+char(39)+''''+char(39)+'')
					  + isnull((a.SourceName),''+char(39)+''''+char(39)+'')) AS [ReservationHolder],
				      a.VIP,
					  a.MemberType,
					  a.MemberNo,
					  a.MarketCode,
					  a.SourceCode,
					  a.OriginCode,
					  a.BookerName,
					  Case when a.PrintRate = 1 then ''+char(39)+ ''Yes'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [PrintRate],
					  Case when a.PickupReqdID = 1 then ''+char(39)+ ''Yes'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [PickupReqdID],
					  Case when a.DropOffReqdID = 1 then ''+char(39)+ ''Yes'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [DropOffReqdID],
				      a.ARNo,
					  a.AllotmentCode,
					  a.DiscountRate,
					  a.DiscountAmount,
					  a.BalanceVND,
					  a.BalanceUSD,
					  a.Comment,
				      a.CreateBy,
					  a.CreateDate,
					  a.UpdateBy,
					  a.UpdateDate,
					  a.SpecialUpdateBy,
				      a.SpecialUpdateDate,
				      a.ETA,a.ETD,
					  CASE WHEN (a.Status = 1 OR a.Status = 6 OR a.Status = 2)
					  THEN LEFT(convert(varchar, CheckInDate, 108),5) ELSE ETA END AS CI,
					  CASE WHEN a.Status = 2
					  THEN LEFT(convert(CHAR(8), CheckOutDate, 108),5) ELSE ETD END AS CO,
					  a.ProfileComment,
					  a.CommentGroup,
					  a.DepositRequest,
					  a.DepositPayment,
					  a.FixedCharge,
					  a.ItemInventory,
				      a.Specials,
					  a.ID,
					  a.RoomID,
					  a.Color,
					  a.ProfileGroupID,
					  a.ShareRoom,
					  a.ProfileIndividualID,
					  b.IsPseudo,
					  a.PersonInChargeID,
					  case when (d.Code is not null) then d.Code else d1.Code end AS ProfileCode,
					  a.PickupTransportType, a.PickupTransportNo, a.PickupDescription,a.DropOffTransportType,a.DropOffTransportNo,a.DropOffDescription
					  , v.VoucherNo --thinh them
					  , a.Title --thinh them
					  , p.Code as PromotionCode
--  FROM			  dbo.Reservation a, dbo.RoomType b
--  WHERE			  a.RoomTypeID = b.ID
--					  AND (a.ReservationNo > 0
			  
	FROM			  dbo.Reservation a WITH (NOLOCK) INNER JOIN
                      dbo.RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID LEFT OUTER JOIN
					  dbo.Room c WITH (NOLOCK) ON a.RoomID = c.ID LEFT JOIN 
					  dbo.Profile d with (nolock) on a.ProfileAgentID = d.ID LEFT JOIN
					  dbo.Profile d1 with (nolock) on a.ProfileCompanyID = d1.ID
					  left join Voucher v on v.ID=a.VoucherID
					  left join ReservationPromotion p on p.ReservationID = a.ID --thinh  them
	WHERE			  a.ReservationNo >= 0 ''

SET @Condition = '''';

--thinh them tim kiem theo VoucherNo
IF(@VoucherNo <>'''')
	SET @Condition = @Condition + ''AND v.VoucherNo = ''''''+@VoucherNo+''''''''

--General
IF(@SearchType = 0)
	SET @Condition = @Condition + '' AND a.Status <> 3 AND a.Status <> 4 AND a.Status <> 7''

--GIH
IF(@SearchType = 1 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND (a.Status = 1 OR a.Status = 6)''
--Rsv
IF(@SearchType = 2 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND (a.Status = 0 OR a.Status = 5)''
--DI
IF(@SearchType = 3 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 5''
--CI
IF(@SearchType = 4 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 1''
--DO
IF(@SearchType = 5 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 6''
--CO
IF(@SearchType = 6 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 2''
--CL
IF(@SearchType = 7 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 3''
--NS
IF(@SearchType = 8 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 7''
--WL
IF(@SearchType = 9 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.Status = 4''
--DAY U
IF(@SearchType = 10 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.ArrivalDate,a.DepartureDate) = 0 ''
--Complementary
IF(@SearchType = 11 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND a.NoPost = 1''

--Arr && CI today
IF(@SearchType = 12 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND (a.Status = 5 
									OR (a.Status = 1 AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,dbo.getBusinessDate()) + '''''') = 0) )''
--CO today
IF(@SearchType = 13 AND @SearchType <> 0)
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,dbo.getBusinessDate()) + '''''') = 0 
									AND (a.Status = 1 OR a.Status = 6 OR a.Status = 2) ''


IF(@Name IS NOT NULL AND @Name <> '''')
	SET @Condition =@Condition + '' AND a.LastName like N''+char(39)+ ''%'' + @Name + ''%'' +char(39)+'' '' -- LIKE N''''%''+@Name+''%'''''' --

IF(@FirstName IS NOT NULL AND @FirstName <> '' '')
	SET @Condition = @Condition + '' AND a.Firstname like N''+char(39)+  ''''+@FirstName+''%'' +char(39)+'' ''

IF(@ReservationHolder IS NOT NULL AND @ReservationHolder <> '''')
	SET @Condition =@Condition + '' AND (a.AgentName like N''+char(39)+  ''%''+@ReservationHolder+''%'' +char(39)+'' 
								   OR a.CompanyName like N''+char(39)+  ''%''+@ReservationHolder+''%'' +char(39)+''
								   OR a.SourceName like N''+char(39)+  ''%''+@ReservationHolder+''%'' +char(39)+''
								   OR a.GroupName like N''+char(39)+  ''%''+@ReservationHolder+''%'' +char(39)+'') ''

IF(@ConfirmationNo <> '''')
	SET @Condition = @Condition + '' AND a.ConfirmationNo IN (''+ char(39)+@ConfirmationNo+ char(39)+'') ''

IF(@CRSNo <> '''')
	SET @Condition = @Condition + '' AND (a.CRSNo IN (''+ char(39)+@CRSNo+ char(39) +'') OR a.GroupCode IN (''+ char(39)+@CRSNo+ char(39) +'')) ''

IF(@RoomNo <> '''')
	SET @Condition = @Condition + '' AND a.RoomNo IN (''+ char(39)+@RoomNo+ char(39) +'') ''

IF(@RoomType <> '''')
	SET @Condition = @Condition + '' AND b.Code = ''+ char(39)+@RoomType+ char(39) 

IF(@Package IS NOT NULL AND @Package <> '''')
	SET @Condition = @Condition + '' AND a.Packages like N''+char(39)+ ''''+@Package+''%'' +char(39)+'' '' 

IF(@Zone <> '''')
	SET @Condition = @Condition + '' AND b.ZoneCode IN (''+ char(39)+@Zone+ char(39)+'') ''

IF(@ArrivalFrom <> '''' AND @SearchType <> 3 AND @SearchType <> 5)
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@ArrivalFrom) + '''''') <= 0 ''

IF(@ArrivalTo <> '''' AND @SearchType <> 3 AND @SearchType <> 5)
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@ArrivalTo) + '''''') >= 0 ''

IF(@RoomSharer = '''')
	SET @Condition = @Condition + '' AND a.MainGuest = 1''

--Create On
IF(@CreateDate <> '''')
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.CreateDate,'''''' + Convert(varchar,@CreateDate) + '''''') = 0 '' --OR DATEDIFF(day,a.SpecialUpdateDate,'''''' + Convert(varchar,@CreateDate) + '''''') = 0)''

IF(@CreateBy <> '''')
	SET @Condition = @Condition + '' AND a.CreateBy = ''+ char(39)+@CreateBy+ char(39) 

--DepartureDate
IF(@Departure <> '''')
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@Departure) + '''''') = 0
									AND a.Status <> 3 AND a.Status <> 4''
--Special Updated Date
IF(@SpecialUpdatedDate <> '''')
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.SpecialUpdateDate,'''''' + Convert(varchar,@SpecialUpdatedDate) + '''''') = 0 ''


--Stay On
IF(@StayOn <> '''')
	SET @Condition = @Condition + '' AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@StayOn) + '''''') >= 0
									AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@StayOn) + '''''') < 0	
									AND b.IsPseudo = 0''
-- Tinh ca day use
--	SET @Condition = @Condition + '' AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@StayOn) + '''''') >= 0
--									AND (DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@StayOn) + '''''') < 0	
--										OR DATEDIFF(day,a.DepartureDate,a.ArrivalDate) = 0
--										AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@StayOn) + '''''') = 0)									    								
--									AND a.Status NOT IN (3,4,7)
--									AND b.IsPseudo = 0''

IF(@Market IS NOT NULL AND @Market <> '''')
	SET @Condition = @Condition + '' AND a.MarketCode = ''+ char(39)+@Market+ char(39) 

IF(@Source IS NOT NULL AND @Source <> '''')
	SET @Condition = @Condition + '' AND a.SourceCode = ''+ char(39)+@Source+ char(39)

IF(@ReservationType IS NOT NULL AND @ReservationType <> '''')
	SET @Condition = @Condition + '' AND a.ReservationTypeCode like N''+char(39)+ ''%''+@ReservationType+''%'' +char(39)+'' '' 

IF(@MemberType IS NOT NULL AND @MemberType <> '''')
	SET @Condition = @Condition + '' AND a.MemberType = ''+ char(39)+@MemberType+ char(39)

IF(@ARNo IS NOT NULL AND @ARNo <> '''')
	SET @Condition = @Condition + '' AND a.ARNo = ''+ char(39)+@ARNo+ char(39)

IF(@BusinessBlock IS NOT NULL AND @BusinessBlock <> '''')
	SET @Condition = @Condition + '' AND a.BusinessBlockCode = ''+ char(39)+@BusinessBlock+ char(39)

IF(@RateCode <> '''')
	SET @Condition = @Condition + '' AND a.RateCode IN (''+ char(39)+@RateCode+ char(39)+'') ''

--Neu ma chon VIP
IF(@ChkVIPOnly = 1)
begin
	IF(@VIP <> '''')
		SET @Condition = @Condition + ''AND a.VIP = ''+ char(39)+@VIP+ char(39)

	IF(@VIP = '''')
		SET @Condition = @Condition + ''AND a.VIP <> ''+ char(39)+''''+ char(39)
end

IF(@MasterFolio = '''')
	SET @Condition = @Condition + '' AND a.ReservationNo > 0 ''

IF(@SaleInChagre <> '''')
	SET @Condition = @Condition + '' AND a.PersonInChargeID IN (''+ char(39)+@SaleInChagre+ char(39)+'') ''

-- Thêm đk check Owner

IF(@Owner <> '''')
	SET @Condition = @Condition + '' AND c.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)"
                                +" join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID"
                                +" join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID"
                                +" where a.GroupOwnerName = ''+ @Owner + '')"''

---------------------------------------------------------------------------------------------------
-- GIH + DI + CI + DO + CO
IF(@SearchType = 1 OR @SearchType = 3 OR @SearchType = 4 OR @SearchType = 5 OR @SearchType = 6)
	exec(@sql + @Condition +
	'' ORDER BY a.RoomNo ASC,[MG] DESC,ShareRoom,ID ASC'')
ELSE
	exec(@sql + @Condition +
--	'' ORDER BY ShareRoom, [ConfirmationNo], Arrival, RoomNo, [RoomType], ID ASC, NoOfRoom DESC '')
	'' ORDER BY Convert(int,[ConfirmationNo]) DESC, ShareRoom, ID ASC, [MG] DESC'')


END

')
GO
IF OBJECT_ID(N'dbo.[spReservationSearchByCard]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- [dbo].[spReservationSearchByCard] '''',''26077'','''','''','''','''','''','''','''','''','''','''','''','''','''',''''
-- =============================================
ALTER PROCEDURE [dbo].[spReservationSearchByCard]
	-- Add the parameters for the stored procedure here
	@FirstName NVARCHAR(20) = '''',
	@ConfirmationNo VARCHAR(10) ='''',
	@CRSNo NVARCHAR(25) = '''',
	@RoomNo NVARCHAR(50) = '''',
	@Zone NVARCHAR(20) = '''',
	@GuestName NVARCHAR(100) = '''',
	@RsvHolder NVARCHAR(200) = '''',
	@IsShowRS VARCHAR(5) = '''',
	@IsShowCard VARCHAR(5) = '''',
	@ArrFrom VARCHAR(10) = '''',
	@ArrTo VARCHAR(10) = '''',
	@Status VARCHAR(10) = '''',
	@CI_Day VARCHAR(3) = '''',
	@CO_Day VARCHAR(3) = '''',
	@FindCardID NVARCHAR(20) = '''',
	@ReservationID VARCHAR(MAX) = ''''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
SELECT	CONVERT(BIT,0) AS [Check],
			a.CardID,
			a.ConfirmationNo,
			Case when a.MainGuest = 1 then ''X'' ELSE ''''END AS [MainGuest],
			c.Code AS [Nat],
			e.Code as Title,
			b.Account,
			CASE WHEN Convert(varchar,b.DateOfBirth,101) = ''01/01/1900'' THEN ''''
			ELSE Convert(varchar,b.DateOfBirth,103) END AS DateOfBirth,
			b.PassPort,b.IdentityCard,
			a.RoomNo,
			a.RoomType,
			a.ArrivalDate,
			a.NoOfNight,
			a.DepartureDate,
			a.Packages as Package,
			a.NoOfAdult,a.NoOfChild,a.NoOfChild1,a.NoOfChild2,
			dbo.fnGetRsvStatus(a.[Status]) AS [StatusText],
			(isnull((a.CompanyName),'''')
			+ isnull((a.AgentName),'''')) AS [ReservationHolder],
			b.[Address],
			b.ID AS ProfileID,
			a.ID AS ReservationID,
			CASE WHEN a.CardID <> '''' THEN ''Y'' ELSE '''' END AS IsCard,
			a.[Status],
			a.Packages,
			a.Breakfast, a.Lunch,a.Dinner,
			a.ShareRoom
	FROM	dbo.Reservation a WITH (NOLOCK) JOIN
			dbo.[Profile] b WITH (NOLOCK) ON a.ProfileIndividualID =b.ID LEFT JOIN
			dbo.Nationality c WITH (NOLOCK) ON b.NationalityID =c.ID left JOIN
			dbo.Title e WITH (NOLOCK) ON b.TitleID=e.ID join
			dbo.RoomType d WITH (NOLOCK) ON a.RoomTypeID =d.ID			
	WHERE	a.[Status] IN (0,5,1,6) AND a.RoomType <> ''DMR'' and (a.Breakfast=1 or a.Dinner=1 or a.Lunch=1)
	        AND a.ReservationNo <> 0
			AND (@FirstName = '''' OR (@FirstName <> '''' AND a.FirstName LIKE ''%'' +@FirstName +''%''))
			AND (@ConfirmationNo = '''' OR (@ConfirmationNo <> '''' AND a.ConfirmationNo IN (SELECT ID FROM function_string_to_table(@ConfirmationNo,'',''))))
			AND (@CRSNo = '''' OR (@CRSNo <> '''' AND a.CRSNo IN (SELECT ID FROM function_string_to_table(@CRSNo,'',''))))
			AND (@RoomNo = '''' OR (@RoomNo <> '''' AND a.RoomNo IN (SELECT ID FROM function_string_to_table(@RoomNo,'',''))))
			AND (@Zone = '''' OR (@Zone <> '''' AND d.ZoneCode IN (SELECT ID FROM function_string_to_table(@Zone,'',''))))
			AND (@GuestName = '''' OR (@GuestName <> '''' AND a.LastName LIKE ''%'' +@GuestName +''%''))
			AND (@RsvHolder = '''' OR (@RsvHolder <> '''' AND (a.CompanyName LIKE ''%'' +@RsvHolder +''%'' OR a.AgentName  LIKE ''%'' +@RsvHolder +''%'')))
			AND (@IsShowRS = '''' OR (@IsShowRS <> '''' AND a.MainGuest = 1))
			AND (@IsShowCard = '''' OR (@IsShowCard <> '''' AND a.CardID = ''''))
			AND (@ArrFrom = '''' OR (@ArrFrom <> '''' AND DATEDIFF(DAY,a.ArrivalDate,@ArrFrom) <= 0))
			AND (@ArrTo = '''' OR (@ArrTo <> '''' AND DATEDIFF(DAY,a.ArrivalDate,@ArrTo) >= 0))
			AND (@Status = '''' OR (@Status <> '''' AND a.[Status] IN (SELECT ID FROM function_string_to_table(@Status,'',''))))
			AND (@CI_Day = '''' OR (@CI_Day <> '''' AND DATEDIFF(DAY,a.ArrivalDate,dbo.getBusinessDate()) = 0))
			AND (@CO_Day = '''' OR (@CO_Day <> '''' AND DATEDIFF(DAY,a.DepartureDate,dbo.getBusinessDate()) = 0))
			AND (@FindCardID = '''' OR (@FindCardID <> '''' AND a.CardID = @FindCardID))
			AND (@ReservationID = '''' OR (@ReservationID <> '''' AND a.[ID] NOT IN (SELECT ID FROM function_string_to_table(@ReservationID,'',''))))
	ORDER BY a.RoomNo ASC, a.MainGuest DESC, a.ShareRoom, a.ID DESC, b.ID DESC
			    
END

')
GO
IF OBJECT_ID(N'dbo.[spReservationSearchConfNo]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author	  :	datdp
-- Create date: 21/12/2009
-- Description:	Tìm kiếm thông tin khách đặt phòng, Arrival, Guest In House
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spReservationSearchConfNo] ''287'',0,''0'','''','''',''''
--==============================================

ALTER PROCEDURE [dbo].[spReservationSearchConfNo]
	@ConfirmationNo nvarchar(50),
	@Sorting nvarchar(2),
	@DisplayStatus nvarchar(2),
	@Name nvarchar(100),
	@RoomNo nvarchar(50),
	@MasterFolio VARCHAR(3)
AS
BEGIN	
	
	DECLARE @sql varchar(4000)
	DECLARE @Condition varchar(4000)	
	
SET @sql =''SELECT a.ConfirmationNo,		  	  
		  a.ReservationNo,					 
		  Case when a.MainGuest = 1 then ''+char(39)+ ''X'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [MG],
		  Case when a.PostingMaster = 1 then ''+char(39)+ ''X'' +char(39)+'' ELSE ''+char(39)+ '''' +char(39)+'' END AS [PM],	   
		  a.NoOfRoom AS Rms,
		  dbo.fnGetRoomtatus(c.FOStatus,c.HKStatusID) AS [RoomStatus],	
--		  dbo.fnGetFOStatus(c.FOStatus) AS FOStatus,
--		  dbo.fnGetHkpStatus(c.HKStatusID) AS HKStatus,
		  a.RoomNo, 
		  b.Code AS [RoomType], 
		  a.Country as Nationality,
		  a.LastName AS GuestName,
		  a.ArrivalDate AS Arrival, 
		  a.NoOfNight,
          a.DepartureDate AS Departure, 		   
		  a.NoOfAdult AS Adults, 
		  a.NoOfChild AS Child,
		  a.NoOfChild1 AS Child1,
		  a.NoOfChild2 AS Child2,
		  a.Packages,		  
--		  Convert(decimal(18,2),a.Rate) AS Price,
--		  Convert(decimal(18,2),a.RateAfterTax) AS PriceNet,
		  CASE WHEN a.DiscountRate <> 0 THEN CONVERT(DECIMAL(18,2),((a.Rate - (a.Rate*a.DiscountRate)/100) - a.DiscountAmount)) ELSE CONVERT(DECIMAL(18,2),(a.Rate - a.DiscountAmount)) END AS Price,
		  CASE WHEN a.DiscountRate <> 0 THEN CONVERT(DECIMAL(18,2),((a.RateAfterTax - (a.RateAfterTax*a.DiscountRate)/100) - a.DiscountAmount)) ELSE CONVERT(DECIMAL(18,2),(a.RateAfterTax - a.DiscountAmount)) END AS PriceNet,
		  a.CurrencyID AS Currency,
		  dbo.fnGetRsvStatus(a.Status) AS Status,		  
		  a.ReservationTypeCode AS [ReservationType],	  
		 (isnull((a.AgentName),''+char(39)+''''+char(39)+'') 
		+ isnull((a.CompanyName),''+char(39)+''''+char(39)+'') 
		+ isnull((a.SourceName),''+char(39)+''''+char(39)+'')) AS [ReservationHolder],
		  a.GroupCode,
		  a.MarketID,
		  a.SourceID,
		  a.AllotmentCode,
		  a.Comment,
		  a.ProfileComment,		  
		  a.BalanceVND,
		  a.BalanceUSD,
		  a.CreateBy,
		  a.CreateDate,
		  a.UpdateBy,
		  a.UpdateDate,
		  a.DepositRequest,
		  a.DepositPayment,
		  a.FixedCharge,
		  a.ItemInventory,
	      a.Specials,
		  a.CRSNo,
		  a.Color,
		  a.ProfileIndividualID,
		  a.ShareRoom,
		  a.RoomID,
		  a.Status AS ReservationStatus,
		  a.ID,
		  b.IsPseudo,
		  a.PickupTransportType, a.PickupTransportNo, a.DropOffTransportType,a.DropOffTransportNo

		  , a.ETA, a.ETD --thịnh thêm

FROM	  dbo.Reservation a WITH (NOLOCK) INNER JOIN
          dbo.RoomType b ON a.RoomTypeID = b.ID LEFT OUTER JOIN	                  
		  dbo.Room c WITH (NOLOCK) ON a.RoomID = c.ID 
WHERE	  a.ConfirmationNo =''+char(39)+ @ConfirmationNo+char(39)+''  
		 AND a.ReservationNo >= 0 ''
SET @Condition = '''';

IF(@RoomNo <> '''')
	SET @Condition = @Condition + '' AND a.RoomNo IN (''+ char(39)+@RoomNo+ char(39) +'') ''

IF(@Name IS NOT NULL AND @Name <> '''')
	SET @Condition =@Condition + '' AND a.LastName like N''+char(39)+  ''%''+@Name+''%'' +char(39)+'' ''

--Display
IF(@DisplayStatus = 0 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND (a.Status = 0 OR a.Status = 5)''

IF(@DisplayStatus = 1 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND (a.Status = 1 OR a.Status = 6)''

IF(@DisplayStatus = 2 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND a.Status = 2''

IF(@DisplayStatus = 3 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND a.Status = 3''

IF(@DisplayStatus = 4 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND a.Status = 4''

IF(@DisplayStatus = 7 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND a.Status = 7''

IF(@DisplayStatus = 10 AND @DisplayStatus <> '''')
	SET @Condition = @Condition + ''AND a.Status <> 3 AND a.Status <> 4 AND a.Status <> 7''

IF(@MasterFolio = '''')
	SET @Condition = @Condition + '' AND a.ReservationNo > 0 ''

--Order by theo số MG
if(@Sorting = 8)
	SET @Condition = @Condition + ''AND a.MainGuest = 1 ''

--Order by theo số RS
if(@Sorting = 9)
	SET @Condition = @Condition + ''AND a.MainGuest = 0 ''

--Order by theo chuẩn
if(@Sorting = 0)	
	SET @Condition = @Condition + ''ORDER BY a.ShareRoom, [MG] DESC, a.ID ASC''	

	--Order by theo số phòng - RoomNo
if(@Sorting = 1) 
 SET @Condition = @Condition + ''ORDER BY a.RoomNo, a.ShareRoom, [MG] DESC, a.ID ASC ''

--Order by theo Room Type
if(@Sorting = 2)
	SET @Condition = @Condition + ''ORDER BY b.Code, a.ShareRoom, [MG] DESC, a.ID ASC ''

--Order by theo số Tên khách - GuestName
if(@Sorting = 3)
	SET @Condition = @Condition + ''ORDER BY a.LastName, a.ID ASC ''

--Order by theo Arrival
if(@Sorting = 4)
	SET @Condition = @Condition + ''ORDER BY a.ArrivalDate, a.ID ASC''

--Order by theo Departure
if(@Sorting = 5)
	SET @Condition = @Condition + ''ORDER BY a.DepartureDate, a.ID ASC''

--Order by theo ReservationType
if(@Sorting = 6)
	SET @Condition = @Condition + ''ORDER BY a.ReservationTypeCode ''

--Order by theo Package
if(@Sorting = 7)
	SET @Condition = @Condition + ''ORDER BY a.Packages ''

Exec(@sql + @Condition)


END

')
GO
IF OBJECT_ID(N'dbo.[spRmgRoomPlan]') IS NOT NULL
EXEC(N'

-- =============================================
-- Author:		Ducnt
-- Create date: 30/12/09
-- Description:	lay Reservation theo RoomID hoac lay Room(@Select=0: lay Reservation, @Select = 1: lay Room)
-- =============================================

-- exec spRmgRoomPlan_New ''1/7/11'',''1/20/11'',1,''''

ALTER PROCEDURE [dbo].[spRmgRoomPlan]	
	@MinDate datetime,
	@MaxDate datetime,	
	@OrderByRoom bit
	,@Owner Nvarchar(50) =''''
AS
BEGIN
if (@Owner = '''')
begin
if(@OrderByRoom=1)
	begin
	(
		select ''RoomNo'' =	case 
						when a.IsBalcony = 0 and a.ConnectingRoomID<=0 then ''*''+ a.RoomNo 
						when a.IsBalcony = 0 and a.ConnectingRoomID>0 then ''*''+ a.RoomNo+''->''+c.RoomNo 
						when a.IsBalcony = 1 and a.ConnectingRoomID<=0 then a.RoomNo
						when a.IsBalcony = 1 and a.ConnectingRoomID>0 then a.RoomNo+''->''+c.RoomNo 
					end,
				a.ID as RoomID,b.Code as ''RoomTypeCode'', ''Status'' = dbo.fnGetHkpStatus(a.HKStatusID),
						''FOStatus'' = case
										when a.FOStatus = 0 then ''Vacant''
										when a.FOStatus = 1 then ''Occupied''
									end,
				a.HKStatusID as ''HKStatus'', 
				b.ZoneCode, 
				a.Smoking, a.Floor, a.ROomNo as ''RoomNumber'','' '' as Comment,
				'' ''as LastName, '' '' as ArrivalDate, '' '' as DepartureDate, '' '' as ConfirmationNo
				, '' '' as CreateDate,'' '' as PaymentMethod, '' '' as Agent, '' '' as Company, '' '' as ShareRoomName,
				'' '' as ReservationID,'' '' as ReservationStatus, '' '' as OOOID,'' '' as Code, '' '' as ''Description'', 
				0 as OOOStatus,b.DisplaySequence, ''Room'' as Type
		from	Room as a WITH (NOLOCK) left outer join 
				Room as c WITH (NOLOCK) on a.ConnectingRoomID = c.ID, 
				RoomType as b 
		where a.RoomTypeID = b.ID and b.IsPseudo <>1
	)
	union
	(
		select	'' '' as RoomNo, c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor], c.RoomNo as ''RoomNumber'', a.Comment, a.LastName,                
				a.ArrivalDate,a.DepartureDate,a.ConfirmationNo,a.CreateDate, a.PaymentMethod,a.AgentName as ''Agent'', 
				a.CompanyName as Company,    
				a.ShareRoomName, 
				--(SELECT CAST(LastName + '';'' AS VARCHAR(MAX)) FROM Reservation WITH (NOLOCK) WHERE (ShareRoom = a.ShareRoom AND Status IN (0,5,1,6) AND MainGuest = 0)  FOR XML PATH ('''')) ShareRoomName, 
				a.ID as ReservationID, a.Status as ReservationStatus,0 as OOOID,'' '' as Code,'' '' as Description,
				0 as OOOStatus,d.DisplaySequence, ''Reservation'' as [Type]
		from	Reservation a WITH (NOLOCK), 
				--ReservationRate b WITH (NOLOCK), 
				Room c WITH (NOLOCK), 
				RoomType d WITH (NOLOCK)
				where CONVERT(INT,a.ReservationNo) > 0
				--AND a.ID=b.ReservationID 
				and a.RoomID=c.ID and a.RoomTypeID=d.ID
				AND a.[Status] IN (0,5,1,6)	--and a.[Status] not in (2,3,4,7) 
			 --	and datediff(day,@MinDate,b.RateDate)>=-1 and datediff(day,@MaxDate,b.RateDate)<=0
				AND DATEDIFF(day,a.ArrivalDate,@MaxDate) >= 0 AND DATEDIFF(day,a.DepartureDate,@MinDate) <= 0
				and d.IsPseudo<>1 and a.MainGuest=1
	)
	Union
	(
		select	'' '' as RoomNo,  c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor],      c.RoomNo as ''RoomNumber'', '' '' as Comment, 
				'' '' as  LastName, a.FromDateOOO as ArrivalDate, a.ToDateOOO as DepartureDate,
				'' '' as	ConfirmationNo, '' '' as CreateDate, '' '' as PaymentMethod, '' '' as ''Agent'', '' '' as Company, 
				'' '' as ShareRoomName,  0 as ReservationID,0 as ReservationStatus, a.ID as OOOID,b.Code as Code, 
				convert(varchar,b.[Description]), a.OOOStatus, d.DisplaySequence, ''OOOS'' as [Type]
		from	BusinessBlock as a WITH (NOLOCK), 
				Comment as b, Room c WITH (NOLOCK), 
				RoomType d
		where	a.ReasonID = b.ID 
				and datediff(day,a.FromDateOOO,@MaxDate)>=0 
				and datediff(day,a.ToDateOOO,@MinDate)<=0 
				and b.Code <>'' '' and a.RoomID = c.ID and c.RoomTypeID = d.ID
	)
	order by RoomNumber, RoomTypeCode, RoomNo desc
end

------order by RoomTYpe
else 
	begin
	(
		select ''RoomNo'' = case 
							when a.IsBalcony = 0 and a.ConnectingRoomID<=0 then ''*''+ a.RoomNo 
							when a.IsBalcony = 0 and a.ConnectingRoomID>0 then ''*''+ a.RoomNo+''->''+c.RoomNo 
							when a.IsBalcony = 1 and a.ConnectingRoomID<=0 then a.RoomNo
							when a.IsBalcony = 1 and a.ConnectingRoomID>0 then a.RoomNo+''->''+c.RoomNo 
						  end,
				a.ID as RoomID, b.Code as ''RoomTypeCode'', ''Status'' = dbo.fnGetHkpStatus(a.HKStatusID),
				''FOStatus'' = case
								when a.FOStatus = 0 then ''Vacant''
								 when a.FOStatus = 1 then ''Occupied''
							 end,
				a.HKStatusID as ''HKStatus'', b.ZoneCode, a.Smoking, a.Floor, a.ROomNo as ''RoomNumber'','' '' as Comment,
				'' ''as LastName, '' '' as ArrivalDate, '' '' as DepartureDate, '' '' as ConfirmationNo
				, '' '' as CreateDate,'' '' as PaymentMethod, '' '' as Agent, '' '' as Company, '' '' as ShareRoomName,
				'' '' as ReservationID,'' '' as ReservationStatus, '' '' as OOOID,'' '' as Code, '' '' as ''Description'', 
				0 as OOOStatus,b.DisplaySequence, ''Room'' as Type
		from	Room as a WITH (NOLOCK) left outer join 
				Room as c WITH (NOLOCK) on a.ConnectingRoomID = c.ID, 
				RoomType as b 
		where	a.RoomTypeID = b.ID and b.IsPseudo <>1
	)
	union
	(
		select	'' '' as RoomNo, c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor], c.RoomNo as ''RoomNumber'',a.Comment,a.LastName,
				a.ArrivalDate,a.DepartureDate,a.ConfirmationNo,a.CreateDate,a.PaymentMethod,a.AgentName as ''Agent'', 
				a.CompanyName as Company, 
	--			a.ShareRoomName, 
				(SELECT CAST(LastName + '';'' AS VARCHAR(MAX)) FROM Reservation WITH (NOLOCK) WHERE (ShareRoom = a.ShareRoom AND Status IN (0,5,1,6) AND MainGuest = 0)  FOR XML PATH ('''')) ShareRoomName, 
				a.ID as ReservationID, a.Status as ReservationStatus,0 as OOOID,'' '' as Code,'' '' as Description,
				0 as OOOStatus,d.DisplaySequence, ''Reservation'' as [Type]
		from	Reservation a WITH (NOLOCK), 
				ReservationRate b WITH (NOLOCK), 
				Room c WITH (NOLOCK), 
				RoomType d 
		where a.ID=b.ReservationID and a.RoomID=c.ID
				and a.RoomTypeID=d.ID and a.Status not in (2,3,4,7) and datediff(day,@MinDate,b.RateDate)>=-1 
				and datediff(day,@MaxDate,b.RateDate)<=0 and d.IsPseudo<>1 and a.MainGuest=1
	)
	Union
	(
		select	'' '' as RoomNo,  c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor],      c.RoomNo as ''RoomNumber'', '' '' as Comment, 
				'' '' as  LastName, a.FromDateOOO as ArrivalDate, a.ToDateOOO as DepartureDate,'' '' as	ConfirmationNo, 
				'' '' as CreateDate, '' '' as PaymentMethod,'' '' as ''Agent'', '' '' as Company, '' '' as ShareRoomName,  
				0 as ReservationID, 0 as ReservationStatus, a.ID as OOOID,b.Code as Code, 
				convert(varchar,b.[Description]), a.OOOStatus, d.DisplaySequence, ''OOOS'' as [Type]
		from	BusinessBlock as a WITH (NOLOCK), 
				Comment as b, 
				Room c WITH (NOLOCK), 
				RoomType d
		where	a.ReasonID = b.ID 
				and datediff(day,a.FromDateOOO,@MaxDate)>=0 
				and datediff(day,a.ToDateOOO,@MinDate)<=0 
				and b.Code <>'' '' 
				and a.RoomID = c.ID 
				and c.RoomTypeID = d.ID
	)
	order by DisplaySequence, RoomNumber, RoomNo desc
end
end
if (@Owner <> '''')
begin
if(@OrderByRoom=1)
	begin
	(
		select ''RoomNo'' =	case 
						when a.IsBalcony = 0 and a.ConnectingRoomID<=0 then ''*''+ a.RoomNo 
						when a.IsBalcony = 0 and a.ConnectingRoomID>0 then ''*''+ a.RoomNo+''->''+c.RoomNo 
						when a.IsBalcony = 1 and a.ConnectingRoomID<=0 then a.RoomNo
						when a.IsBalcony = 1 and a.ConnectingRoomID>0 then a.RoomNo+''->''+c.RoomNo 
					end,
				a.ID as RoomID,b.Code as ''RoomTypeCode'', ''Status'' = dbo.fnGetHkpStatus(a.HKStatusID),
						''FOStatus'' = case
										when a.FOStatus = 0 then ''Vacant''
										when a.FOStatus = 1 then ''Occupied''
									end,
				a.HKStatusID as ''HKStatus'', 
				b.ZoneCode, 
				a.Smoking, a.Floor, a.ROomNo as ''RoomNumber'','' '' as Comment,
				'' ''as LastName, '' '' as ArrivalDate, '' '' as DepartureDate, '' '' as ConfirmationNo
				, '' '' as CreateDate,'' '' as PaymentMethod, '' '' as Agent, '' '' as Company, '' '' as ShareRoomName,
				'' '' as ReservationID,'' '' as ReservationStatus, '' '' as OOOID,'' '' as Code, '' '' as ''Description'', 
				0 as OOOStatus,b.DisplaySequence, ''Room'' as Type
		from	Room as a WITH (NOLOCK) left outer join 
				Room as c WITH (NOLOCK) on a.ConnectingRoomID = c.ID, 
				RoomType as b 
		where a.RoomTypeID = b.ID and b.IsPseudo <>1 and a.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)
                                 join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID
                                 join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID
                                 where a.GroupOwnerName = @Owner)
	)
	union
	(
		select	'' '' as RoomNo, c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor], c.RoomNo as ''RoomNumber'', a.Comment, a.LastName,                
				a.ArrivalDate,a.DepartureDate,a.ConfirmationNo,a.CreateDate, a.PaymentMethod,a.AgentName as ''Agent'', 
				a.CompanyName as Company,    
				a.ShareRoomName, 
				--(SELECT CAST(LastName + '';'' AS VARCHAR(MAX)) FROM Reservation WITH (NOLOCK) WHERE (ShareRoom = a.ShareRoom AND Status IN (0,5,1,6) AND MainGuest = 0)  FOR XML PATH ('''')) ShareRoomName, 
				a.ID as ReservationID, a.Status as ReservationStatus,0 as OOOID,'' '' as Code,'' '' as Description,
				0 as OOOStatus,d.DisplaySequence, ''Reservation'' as [Type]
		from	Reservation a WITH (NOLOCK), 
				--ReservationRate b WITH (NOLOCK), 
				Room c WITH (NOLOCK), 
				RoomType d WITH (NOLOCK)
				where CONVERT(INT,a.ReservationNo) > 0
				--AND a.ID=b.ReservationID 
				and a.RoomID=c.ID and a.RoomTypeID=d.ID
				AND a.[Status] IN (0,5,1,6)	--and a.[Status] not in (2,3,4,7) 
			 --	and datediff(day,@MinDate,b.RateDate)>=-1 and datediff(day,@MaxDate,b.RateDate)<=0
				AND DATEDIFF(day,a.ArrivalDate,@MaxDate) >= 0 AND DATEDIFF(day,a.DepartureDate,@MinDate) <= 0
				and d.IsPseudo<>1 and a.MainGuest=1
				and c.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)
                                 join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID
                                 join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID
                                 where a.GroupOwnerName = @Owner)
	)
	Union
	(
		select	'' '' as RoomNo,  c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor],      c.RoomNo as ''RoomNumber'', '' '' as Comment, 
				'' '' as  LastName, a.FromDateOOO as ArrivalDate, a.ToDateOOO as DepartureDate,
				'' '' as	ConfirmationNo, '' '' as CreateDate, '' '' as PaymentMethod, '' '' as ''Agent'', '' '' as Company, 
				'' '' as ShareRoomName,  0 as ReservationID,0 as ReservationStatus, a.ID as OOOID,b.Code as Code, 
				convert(varchar,b.[Description]), a.OOOStatus, d.DisplaySequence, ''OOOS'' as [Type]
		from	BusinessBlock as a WITH (NOLOCK), 
				Comment as b, Room c WITH (NOLOCK), 
				RoomType d
		where	a.ReasonID = b.ID 
				and datediff(day,a.FromDateOOO,@MaxDate)>=0 
				and datediff(day,a.ToDateOOO,@MinDate)<=0 
				and b.Code <>'' '' and a.RoomID = c.ID and c.RoomTypeID = d.ID
				and c.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)
                                 join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID
                                 join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID
                                 where a.GroupOwnerName = @Owner)
	)
	order by RoomNumber, RoomTypeCode, RoomNo desc
end

------order by RoomTYpe
else 
	begin
	(
		select ''RoomNo'' = case 
							when a.IsBalcony = 0 and a.ConnectingRoomID<=0 then ''*''+ a.RoomNo 
							when a.IsBalcony = 0 and a.ConnectingRoomID>0 then ''*''+ a.RoomNo+''->''+c.RoomNo 
							when a.IsBalcony = 1 and a.ConnectingRoomID<=0 then a.RoomNo
							when a.IsBalcony = 1 and a.ConnectingRoomID>0 then a.RoomNo+''->''+c.RoomNo 
						  end,
				a.ID as RoomID, b.Code as ''RoomTypeCode'', ''Status'' = dbo.fnGetHkpStatus(a.HKStatusID),
				''FOStatus'' = case
								when a.FOStatus = 0 then ''Vacant''
								 when a.FOStatus = 1 then ''Occupied''
							 end,
				a.HKStatusID as ''HKStatus'', b.ZoneCode, a.Smoking, a.Floor, a.ROomNo as ''RoomNumber'','' '' as Comment,
				'' ''as LastName, '' '' as ArrivalDate, '' '' as DepartureDate, '' '' as ConfirmationNo
				, '' '' as CreateDate,'' '' as PaymentMethod, '' '' as Agent, '' '' as Company, '' '' as ShareRoomName,
				'' '' as ReservationID,'' '' as ReservationStatus, '' '' as OOOID,'' '' as Code, '' '' as ''Description'', 
				0 as OOOStatus,b.DisplaySequence, ''Room'' as Type
		from	Room as a WITH (NOLOCK) left outer join 
				Room as c WITH (NOLOCK) on a.ConnectingRoomID = c.ID, 
				RoomType as b 
		where	a.RoomTypeID = b.ID and b.IsPseudo <>1 and a.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)
                                 join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID
                                 join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID
                                 where a.GroupOwnerName = @Owner)

	)
	union
	(
		select	'' '' as RoomNo, c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor], c.RoomNo as ''RoomNumber'',a.Comment,a.LastName,
				a.ArrivalDate,a.DepartureDate,a.ConfirmationNo,a.CreateDate,a.PaymentMethod,a.AgentName as ''Agent'', 
				a.CompanyName as Company, 
	--			a.ShareRoomName, 
				(SELECT CAST(LastName + '';'' AS VARCHAR(MAX)) FROM Reservation WITH (NOLOCK) WHERE (ShareRoom = a.ShareRoom AND Status IN (0,5,1,6) AND MainGuest = 0)  FOR XML PATH ('''')) ShareRoomName, 
				a.ID as ReservationID, a.Status as ReservationStatus,0 as OOOID,'' '' as Code,'' '' as Description,
				0 as OOOStatus,d.DisplaySequence, ''Reservation'' as [Type]
		from	Reservation a WITH (NOLOCK), 
				ReservationRate b WITH (NOLOCK), 
				Room c WITH (NOLOCK), 
				RoomType d 
		where a.ID=b.ReservationID and a.RoomID=c.ID
				and a.RoomTypeID=d.ID and a.Status not in (2,3,4,7) and datediff(day,@MinDate,b.RateDate)>=-1 
				and datediff(day,@MaxDate,b.RateDate)<=0 and d.IsPseudo<>1 and a.MainGuest=1
				and c.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)
                                 join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID
                                 join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID
                                 where a.GroupOwnerName = @Owner)
	)
	Union
	(
		select	'' '' as RoomNo,  c.ID as RoomID,c.RoomTypeCode, '' '' as Status, '' '' as FOStatus, '' '' as HKStatus, 
				'' '' as ZoneCode, '' '' as Smoking, '' '' as [Floor],      c.RoomNo as ''RoomNumber'', '' '' as Comment, 
				'' '' as  LastName, a.FromDateOOO as ArrivalDate, a.ToDateOOO as DepartureDate,'' '' as	ConfirmationNo, 
				'' '' as CreateDate, '' '' as PaymentMethod,'' '' as ''Agent'', '' '' as Company, '' '' as ShareRoomName,  
				0 as ReservationID, 0 as ReservationStatus, a.ID as OOOID,b.Code as Code, 
				convert(varchar,b.[Description]), a.OOOStatus, d.DisplaySequence, ''OOOS'' as [Type]
		from	BusinessBlock as a WITH (NOLOCK), 
				Comment as b, 
				Room c WITH (NOLOCK), 
				RoomType d
		where	a.ReasonID = b.ID 
				and datediff(day,a.FromDateOOO,@MaxDate)>=0 
				and datediff(day,a.ToDateOOO,@MinDate)<=0 
				and b.Code <>'' '' 
				and a.RoomID = c.ID 
				and c.RoomTypeID = d.ID
				and c.RoomNo in (select c.RoomNo from GroupOwner a with (nolock)
                                 join GroupAndOwner b with(nolock) on a.ID = B.GroupOwnerID
                                 join RoomOwnerProfile c with(nolock) on b.RoomOwnerID = c.ID
                                 where a.GroupOwnerName = @Owner)
	)
	order by DisplaySequence, RoomNumber, RoomNo desc
end
end
END























')
GO
IF OBJECT_ID(N'dbo.[spRptAlerts]') IS NOT NULL
EXEC(N'








-- =============================================
-- Author	  :	datdp
-- Create date: 25/02/2010
-- Description:	Danh sách khách đặt phòng theo từng tiêu chí đã chọn
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptAlerts] ''2016/06/11'',''2018/02/11'',''0'',''2, 3, 5''
-- exec [spRptAlerts] ''2016/06/11'',''2018/02/11'',''0'',''9''
--==============================================

ALTER PROCEDURE [dbo].[spRptAlerts]	
	@FromDate Datetime,
	@ToDate Datetime,	
	@Area INT,
	@AlertCode VARCHAR(50)=''''
	

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)	

	declare @Code varchar(100)

	set @Code  = (select top 1 Code from AlertsSetup where ID in (select ID from function_string_to_table(@AlertCode, '','')))

	SET @sql = ''SELECT	a.ConfirmationNo,
						a.RoomNo,  					  
						a.LastName AS GuestName, 
						a.ArrivalDate, 
						a.DepartureDate,					 
						a.RoomType,					 
						dbo.fnGetRsvStatus(a.Status) AS Status,
						b.Area AS AlertArea, 
						b.Code AS AlertCode,
						b.Description AS AlertDescription

						, b.WarningDay --thinh thêm

				FROM	dbo.Reservation a WITH (NOLOCK), 
						dbo.ReservationAlerts b WITH (NOLOCK),
						dbo.AlertsSetup c WITH (NOLOCK)
				WHERE	a.ID = b.ReservationID
						AND b.Code = c.Code  

						--and (Datediff(day, Dateadd(day, b.WarningDay, a.ArrivalDate),convert(nvarchar,@FromDate)) <= 0
						--and Datediff(day, Dateadd(day, b.WarningDay, a.ArrivalDate),convert(nvarchar,@ToDate)) >= 0)
						''						

-- Date range
SET @sql= @sql+ '' AND DATEDIFF(day,a.ArrivalDate,''''''+convert(nvarchar,@ToDate)+'''''') >= 0 
				  AND DATEDIFF(day,a.DepartureDate,''''''+convert(nvarchar,@FromDate)+'''''') < 0 ''

--Filter------------
IF(@Area = 1)
	SET @sql = @sql + '' AND b.Area = ''''Reservation'''' ''	

IF(@Area = 2)
	SET @sql = @sql + '' AND b.Area = ''''Check-In'''' ''	

IF(@Area = 3)
	SET @sql = @sql + '' AND b.Area = ''''Check-Out'''' ''	

IF(@Area = 4)
	SET @sql = @sql + '' AND b.Area = ''''Billing'''' ''
	
IF(@AlertCode <> '''')
	--SET @sql = @sql + '' AND c.ID IN (''+ char(39)+@AlertCode+ char(39)+'') ''  --Old
	
	--SET @sql = @sql + '' AND c.ID IN (''+@AlertCode+ '') ''	

	SET @sql = @sql + '' AND convert(varchar(50), c.ID) IN (''+@AlertCode+'') ''	--thinh sua

IF(@Code=''WD'')
	SET @sql = @sql + '' and (Datediff(day, Dateadd(day, -1 * b.WarningDay, a.ArrivalDate),''''''+convert(nvarchar,@FromDate)+'''''') <= 0 
						and Datediff(day, Dateadd(day, -1 * b.WarningDay, a.ArrivalDate),''''''+convert(nvarchar,@ToDate)+'''''') >= 0) ''
print @sql
EXEC(@sql)

END
 
	')
GO
IF OBJECT_ID(N'dbo.[spRptAnnualRoomOccupancy]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		oneS
-- Update date: <16/03/2019 11:40:00 AM>
-- Description:	<Description,,>
-- =============================================
--  spRptAnnualRoomOccupancy  ''3/3/11'',''2/2/12'',''h1'''',''''h2'',''[3],[4],[5],[6],[7],[8],[9],[10],[11],[12],[1],[2]''
--  spRptAnnualRoomOccupancy  ''1/1/11'',''12/1/12'',''h1'''',''''h2'',''[1],[2],[3],[4],[5],[6],[7],[8],[9],[10],[11],[12]''
--   spRptAnnualRoomOccupancy  ''3/1/11'',''3/12/12'',''h1'''',''''h2'',''[1]'',''''''1''''=isnull([1],0)''
ALTER PROCEDURE [dbo].[spRptAnnualRoomOccupancy]
	@FromDate datetime,
	@ToDate datetime,
	@Zone nvarchar(50),
	@Months varchar(225),
	@MonthNames varchar(2000)
AS
BEGIN
declare @sql varchar(max)
set @sql=
''
select  day, ''+@MonthNames+ ''
from
(
select x.day, sum(y.NoOfRoom) as NoOfRoom, x.[month]
	 from
(
	select a.Date,datepart(day,a.Date) as day,datepart(month,a.Date) as [month]  from RoomInventory a
	where datediff(month,''''''+convert(varchar,@FromDate)+'''''',a.Date)>=0 and datediff(month,''''''+convert(varchar,@ToDate)+'''''',a.Date)<=0	
	group by a.Date
) x
left join
(
	select sum(a.NoOfRoom) NoOfRoom,d.RateDate from Reservation a, ReservationType b, RoomType c, ReservationRate d
	where a.ReservationTypeID=b.ID and a.RoomTypeID=c.ID and a.ID=d.ReservationID and a.Status not in (3,4,7)
	and c.IsPseudo<>1 and  a.Mainguest=1 and b.Deduct=1 and a.ReservationNo>0 and
	((datediff(month,''''''+convert(varchar,@FromDate)+'''''',d.RateDate)>=0 and datediff(month,''''''+convert(varchar,@ToDate)+'''''',d.RateDate)<=0)
		or
	  (datediff(month,''''''+convert(varchar,@FromDate)+'''''',d.RateDate)=0 and datediff(month,''''''+convert(varchar,@ToDate)+'''''',d.RateDate)=0)		
	) and c.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')
	group by d.RateDate	
) y
on datediff(day,x.Date,y.RateDate)=0
group by day,[month]

) AS sql
pivot
(
	sum(NoOfRoom) for [month] in (''+@Months+'')	
)
AS PivotTable
order by day
''
exec(@sql)
--print @sql
END
')
GO
IF OBJECT_ID(N'dbo.[spRptARLedger]') IS NOT NULL
EXEC(N'

--spRptARLedger  ''2024-01-28''
ALTER PROCEDURE [dbo].[spRptARLedger]
	@date datetime
AS
BEGIN
	DECLARE @sql varchar(max)
	
	SET @sql = ''SELECT art.TransactionCode AS Code
		,ar.AccountNo AS [Acc. No]
		,ar.AccountName AS [Account Name]
		,fd.InvoiceNo AS [Inv. No]
		,fd.FolioID AS [Folio No.]
		,fd.CurrencyID AS Currency
		,sum(fd.Amount) AS Debit
		,0.00 AS Credit
		,art.Description
	FROM dbo.FolioDetail fd  JOIN
	dbo.ARAccountReceivableTrans art ON fd.FolioID = art.FolioID LEFT JOIN
	dbo.ARAccountReceivable ar ON art.AccountReceivableID = ar.ID
	WHERE datediff(day, fd.TransactionDate, '''''' + convert(varchar(30),@date) + '''''') = 0 
	AND fd.RowState = 1  And ar.AccountNo <> ''''''''
		
   GROUP BY art.TransactionCode,ar.AccountNo,ar.AccountName,fd.InvoiceNo,fd.FolioID,fd.CurrencyID,art.Description 
	UNION ALL
	SELECT p.TransactionCode AS Code
		,ar.AccountNo AS [Acc. No]
		,ar.AccountName AS [Account Name]
		,p.PayInvoice AS [Inv. No]
		,p.FolioID AS [Folio No.]
		,p.CurrencyID AS Currency
		,0.00 AS Debit
		,0-sum(p.Amount) AS Credit
		,p.Description
	FROM dbo.ARPayment p LEFT JOIN
	dbo.ARAccountReceivable ar ON p.AccountReceivableID = ar.ID
	WHERE datediff(day, p.TransactionDate, '''''' + convert(varchar(30),@date) + '''''') = 0
	GROUP BY p.TransactionCode,ar.AccountNo,ar.AccountName,p.PayInvoice,p.FolioID,p.CurrencyID,p.Description''
	
	exec(@sql)
END




--ALTER PROCEDURE [dbo].[spRptARLedger]
--	@date datetime
--AS
--BEGIN
--	DECLARE @sql varchar(max)
	
--	SET @sql = ''SELECT art.TransactionCode AS Code
--		,ar.AccountNo AS [Acc. No]
--		,ar.AccountName AS [Account Name]
--		,fd.InvoiceNo AS [Inv. No]
--		,fd.FolioID AS [Folio No.]
--		,fd.CurrencyID AS Currency
--		,sum(fd.Amount) AS Debit
--		,0.00 AS Credit
--		,art.Description
--	FROM dbo.FolioDetail fd  JOIN
--	dbo.ARAccountReceivableTrans art ON fd.FolioID = art.FolioID LEFT JOIN
--	dbo.ARAccountReceivable ar ON art.AccountReceivableID = ar.ID
--	WHERE datediff(day, fd.TransactionDate, '''''' + convert(varchar(30),@date) + '''''') = 0 
--	AND fd.RowState = 1  And ar.AccountNo <> ''''''''
		
--   GROUP BY art.TransactionCode,ar.AccountNo,ar.AccountName,fd.InvoiceNo,fd.FolioID,fd.CurrencyID,art.Description 
--	UNION ALL
--	SELECT p.TransactionCode AS Code
--		,ar.AccountNo AS [Acc. No]
--		,ar.AccountName AS [Account Name]
--		,p.PayInvoice AS [Inv. No]
--		,p.FolioID AS [Folio No.]
--		,p.CurrencyID AS Currency
--		,0.00 AS Debit
--		,0-sum(p.Amount) AS Credit
--		,p.Description
--	FROM dbo.ARPayment p LEFT JOIN
--	dbo.ARAccountReceivable ar ON p.AccountReceivableID = ar.ID
--	WHERE datediff(day, p.TransactionDate, '''''' + convert(varchar(30),@date) + '''''') = 0
--	GROUP BY p.TransactionCode,ar.AccountNo,ar.AccountName,p.PayInvoice,p.FolioID,p.CurrencyID,p.Description''
	
--	exec(@sql)
--END





')
GO
IF OBJECT_ID(N'dbo.[spRptArrivalDetailed]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author	  :	datdp
-- Create date: 25/02/2010
-- Description:	Danh sách khách đặt phòng theo từng tiêu chí đã chọn
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec spRptArrivalDetailed ''2014/06/06'',''2014/06/06'','''','''','''','''','''','''','''','''','''',''6'',''2014/06/06'', ''0'',''1'','''','''','''',''1''
--==============================================

ALTER PROCEDURE [dbo].[spRptArrivalDetailed]
	@FromDate Datetime,
	@ToDate Datetime,
	@RoomClass nvarchar(50),
	@RoomType nvarchar(50),
	@Market nvarchar(50),
	@Source nvarchar(50),
	@RateCode nvarchar(50),	
	@Pseudo varchar(10),
	@CheckedInToday nvarchar(10),
	@Cancellations nvarchar(10),
	@ZeroRateOnly nvarchar(10),
	@SortOrder nvarchar(20),
	@BusinessDate Datetime,
	@DisRoomSharer nvarchar(2),
	@SearchCriteria nvarchar(30),
	@CkhArrivalDate nvarchar(3),
	@VIP nvarchar(15),
	@ChkVIPOnly nvarchar(5),
	@NoPost VARCHAR(3)

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	
SET @sql =''SELECT a.RoomNo, 
				  b.Account AS [Name], 
				  a.ConfirmationNo, 
				  a.CompanyName AS Company, 
				  a.AgentName AS Agent, 
                  a.SourceName AS Source, 
				  a.BusinessBlockCode, 
				  a.ArrivalDate, 
				  a.NoOfNight AS RoomClassID,
			      a.DepartureDate, 
                  a.ETA, 
			      a.RoomType, 
				  a.PickupCarrierCode, 
				  a.PickupTransportType, 
                  (a.NoOfAdult * a.NoOfRoom) AS NoOfAdult , 
				  (a.NoOfChild * a.NoOfRoom) AS NoOfChild, 
				  (a.NoOfChild1 * a.NoOfRoom) AS NoOfChild1, 
				  (a.NoOfChild2 * a.NoOfRoom) AS NoOfChild2, 
			      a.NoOfRoom, 
				  a.MarketCode, 
                  a.SourceCode, 
			      a.ReservationTypeCode, 
			      dbo.fnGetRsvStatus(a.Status) AS Status,
				  a.RateCode, 
				  a.Rate, 
				  a.CurrencyID, 
                  a.PaymentMethod, 
				  a.CreditCardNo, 
				  a.ExpirationDate, 
				  SUM(d.AmountMaster) AS AmountMaster, 
				  d.CurrencyMaster, 
                  IsNull((select SUM(NoOfNight) FROM dbo.Reservation with (nolock) where (ProfileIndividualID = a.ProfileIndividualID) and status =2),0) AS RoomClassID, 
				  b.ID AS ProfileID,
				  a.NoPost,
				  c.IsPseudo,
				  a.ShareRoomName, 
                  a.AccompanyName, 
				  a.ItemInventory, 
				  a.FixedCharge,
			      a.Specials, 
			      a.Packages,
				  a.VIP,
				  a.ID AS EmployeeID,
			      a.RoutingTransaction,
				  a.RoutingToProfile,
				  b.Description AS Party,				 
				  a.Comment, 
				  Convert(int,a.PrintRate) AS PrintRate, 
				  a.MemberType,a.MemberNo,
			      CASE WHEN (b.StayNo = -1) THEN 0 					  
				  ELSE b.StayNo END AS PrevStays,
			      dbo.fnGetLastRoomByProfile(a.ProfileIndividualID) AS LastRoom,
			      --b.LastRoom AS LastRoom,
				  (isnull((a.CompanyName),''+char(39)+''''+char(39)+'') 
				  + isnull((a.AgentName),''+char(39)+''''+char(39)+'') 
				  + isnull((a.SourceName),''+char(39)+''''+char(39)+'')) AS [ReservationHolder],
				  a.GroupCode				  
		   FROM   dbo.Reservation a WITH (NOLOCK) INNER JOIN
                  dbo.Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID INNER JOIN
                  dbo.RoomType c WITH (NOLOCK) ON a.RoomTypeID = c.ID LEFT OUTER JOIN                  
                  dbo.DepositPayment d  WITH (NOLOCK) ON a.ID = d.ReservationID
		   WHERE  c.IsPseudo = 0 
			      AND a.Status <> 3
				  AND a.Status <> 4
				  AND a.Status <> 7
				  --AND (a.Status = 0 OR a.Status = 5)
				  AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 
				  AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 
			      AND a.ReservationNo > 0 
				  AND a.PostingMaster = 0 ''

SET @Condition = '''';

IF(@RoomClass <> '''')
	SET @Condition = @Condition + '' AND c.RoomClassCode IN (''+ char(39)+@RoomClass+ char(39)+'')''

IF(@RoomType <> '''')
	SET @Condition = @Condition + '' AND c.Code IN (''+ char(39)+@RoomType+ char(39)+'')'' --AND a.RoomType = ''+ char(39)+@RoomType+ char(39)

IF(@Market <> '''')
	SET @Condition = @Condition + '' AND a.MarketCode IN(''+ char(39)+@Market+ char(39)+ '')'' --AND a.MarketCode = ''+ char(39)+@Market+ char(39)

IF(@Source <> '''')
	SET @Condition = @Condition + '' AND a.SourceCode IN(''+ char(39)+@Source+ char(39)+ '')''  --AND a.SourceCode = ''+ char(39)+@Source+ char(39)

IF(@RateCode <> '''')
	SET @Condition = @Condition + '' AND a.RateCode IN(''+ char(39)+@RateCode+ char(39) + '')'' --AND a.RateCode = ''+ char(39)+@RateCode+ char(39)

IF(@Pseudo <> '''')
	SET @Condition = @Condition + '' OR c.IsPseudo = ''+ char(39)+@Pseudo+ char(39)

IF(@Cancellations <> '''')
	SET @Condition = @Condition + '' OR a.Status = ''+ char(39)+@Cancellations+ char(39)

IF(@ZeroRateOnly <> '''')
	SET @Condition = @Condition + '' AND a.Rate = 0.00 '' -- + char(39)+@Cancellations+ char(39)

--Checked in to day
IF(@CkhArrivalDate = 0)
begin
	IF(@CheckedInToday <> '''')
		SET @Condition = @Condition + '' OR (DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@BusinessDate) + '''''') = 0  AND a.Status = 1 )''
end

--0: Chỉ hiển thị MG; Nếu <> 0 hiển thị cả RoomSharer
IF(@DisRoomSharer = 0)
	SET @Condition = @Condition + '' AND a.MainGuest = 1''

--Departure to day
IF(@CkhArrivalDate = 1)
begin
	IF(@CheckedInToday <> '''')
		SET @Condition = @Condition + '' OR (DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@BusinessDate) + '''''') = 0  AND (a.Status =6 OR a.Status =1))'' 
end

--Neu ma chon VIP
IF(@ChkVIPOnly = 1)
begin
	IF(@VIP <> '''')
		SET @Condition = @Condition + ''AND a.VIP = ''+ char(39)+@VIP+ char(39)

	IF(@VIP = '''')
		SET @Condition = @Condition + ''AND a.VIP <> ''+ char(39)+''''+ char(39)
end

IF(@NoPost <> '''')
	SET @Condition = @Condition + ''AND a.NoPost = 1 ''
	
--Sort Order-------------------------
DECLARE @ViewSortOrder nvarchar(4000)
SET @ViewSortOrder = '''';

IF(@SortOrder = 0)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY b.Account ''

IF(@SortOrder = 1)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY a.MarketCode ''

IF(@SortOrder = 2)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY a.RoomType ''

IF(@SortOrder = 3)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY a.RoomNo ''

IF(@SortOrder = 4)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY a.SourceCode ''

IF(@SortOrder = 5)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY a.VIP ''

IF(@SortOrder = 6)
	SET @ViewSortOrder = @ViewSortOrder + '' ORDER BY ReservationHolder ''


--Search Criteria-------------------------------
DECLARE @ViewSearchCriteria nvarchar(4000)
SET @ViewSearchCriteria = '''';

IF(@SearchCriteria = 0)
	SET @ViewSearchCriteria = @ViewSearchCriteria + ''AND a.ID <> 0''
--Company
IF(@SearchCriteria = 1)
	SET @ViewSearchCriteria = @ViewSearchCriteria + ''AND a.ProfileCompanyID <> 0 AND a.ProfileAgentID = 0 AND a.ProfileSourceID = 0 AND a.ProfileGroupID = 0 ''
--Agent
IF(@SearchCriteria = 2)
	SET @ViewSearchCriteria = @ViewSearchCriteria + ''AND a.ProfileCompanyID = 0 AND a.ProfileAgentID <> 0 AND a.ProfileSourceID = 0 AND a.ProfileGroupID = 0 ''

--Source
IF(@SearchCriteria = 3)
	SET @ViewSearchCriteria = @ViewSearchCriteria + ''AND a.ProfileCompanyID = 0 AND a.ProfileAgentID = 0 AND a.ProfileSourceID <> 0 AND a.ProfileGroupID = 0 ''

--Group
IF(@SearchCriteria = 4)
	SET @ViewSearchCriteria = @ViewSearchCriteria + ''AND a.ProfileCompanyID = 0 AND a.ProfileAgentID = 0 AND a.ProfileSourceID = 0 AND a.ProfileGroupID <> 0 ''

--BlockCode
IF(@SearchCriteria = 5)
	SET @ViewSearchCriteria = @ViewSearchCriteria + ''AND a.BusinessBlockID <> 0''



exec(@sql + @Condition + @ViewSearchCriteria + 

		    ''GROUP BY a.RoomNo, 
				  b.Account, 
				  a.ConfirmationNo, 
				  a.CompanyName, 
				  a.AgentName, 
                  a.SourceName, 
				  a.BusinessBlockCode, 
				  a.ArrivalDate, 
				  a.NoOfNight,
				  a.DepartureDate, 
                  a.ETA, 
				  a.RoomType, 
				  a.PickupCarrierCode, 
				  a.PickupTransportType, 
                  a.NoOfAdult, 
				  a.NoOfChild, 
				  a.NoOfChild1, 
				  a.NoOfChild2,
				  a.NoOfRoom, 
				  a.MarketCode, 
                  a.SourceCode, 
				  a.ReservationTypeCode, 
				  a.RateCode, 
				  a.Rate, 
				  a.CurrencyID, 
                  a.PaymentMethod, 
				  a.CreditCardNo, 
				  a.ExpirationDate,
				  d.CurrencyMaster, 
                  c.RoomClassID, 
				  a.NoPost,
				  c.IsPseudo,
				  a.ShareRoomName, 
                  a.AccompanyName, 
				  a.ItemInventory, 
				  a.FixedCharge,
				  a.Specials, 
				  a.Packages,a.VIP,
				  a.ID ,
				  a.RoutingTransaction,
				  a.RoutingToProfile,
				  b.Description, 
				  a.Comment, 
			      a.PrintRate, 
				  a.MemberType,
				  a.MemberNo,
				  a.Status,
				  a.GroupCode,
				  b.StayNo,
				  b.LastRoom,
				  b.ID, a.ProfileIndividualID ''

			+ @ViewSortOrder )
END


')
GO
IF OBJECT_ID(N'dbo.[spRptBookingSource]') IS NOT NULL
EXEC(N'
ALTER PROCEDURE [dbo].[spRptBookingSource] 
	-- Add the parameters for the stored procedure here
	@From datetime = ''2018-08-17'',
	@To datetime = ''2018-08-19''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    -- Insert statements for procedure here
    -- spRptBookingSource
    
    WITH c AS (
		SELECT ID FROM dbo.Currency WHERE MasterStatus = 1
    ),
    x AS (
		SELECT
			a.[Source],
			--Count(case when a.RNActual <> 0 then a.RNActual end) AS RNActual, --thinh sua
			Sum(a.RNActual) AS RNActual, --thinh rao

			0.00 AS BUSMIXActual,
			CASE WHEN SUM(a.RNActual) != 0 THEN SUM(a.REVActual) / SUM(a.RNActual) ELSE 0 END AS ADRActual, --thinh rao
			--CASE WHEN Count(case when a.RNActual <> 0 then a.RNActual end) != 0 THEN SUM(a.REVActual) / Count(case when a.RNActual <> 0 then a.RNActual end) ELSE 0 END AS ADRActual, --thinh sua

			SUM(a.REVActual) AS REVActual,
			SUM(a.RNForcast) AS RNForcast,
			0.00 AS BUSMIXForcast,
			CASE WHEN SUM(a.RNForcast) != 0 THEN SUM(a.REVForcast) / SUM(a.RNForcast) ELSE 0 END AS ADRForcast,
			SUM(a.REVForcast) AS REVForcast
		FROM (
		select  * from (
			SELECT
				s.Name AS [Source],
				0.00  AS RNActual,
				0.00 AS REVActual,
				--CASE WHEN rr.CurrencyID = (SELECT * FROM c) THEN rr.RoomRevenueBeforeTax ELSE dbo.calExchangeCurrency(rr.RateDate, rr.CurrencyID, (SELECT * FROM c), rr.RoomRevenueBeforeTax) END AS REVActual,
				0.00 AS RNForcast,
				0.00 AS REVForcast,
				r.CurrencyID
			FROM
				dbo.[Source] s WITH(NOLOCK) LEFT JOIN
				dbo.Reservation r WITH(NOLOCK) ON s.ID = r.SourceID LEFT JOIN
				dbo.ReservationRate rr WITH(NOLOCK) ON r.ID = rr.ReservationID
			WHERE
				DATEDIFF(DAY, r.ArrivalDate , @From) <= 0 AND
				DATEDIFF(DAY, r.ArrivalDate, @To) >= 0 AND
				r.MainGuest = 1 AND
				r.Status NOT IN (3,4,7) AND
				r.ReservationNo > 0
			UNION ALL
			SELECT
				c.Name AS [Source],
				b.NoOfRoom AS RNActual,--- GiangNH rao
				--(datediff(day,@From,@To) + 1 ) as RNActual,--GiangNH them
				0.00 AS REVActual,
				0.00  AS RNForcast,
				0.00 AS REVForcast,
				a.CurrencyID
			FROM
				ReservationRate a with (nolock) 
				join Reservation b with (nolock) on a.ReservationID = b.ID
				join Source c with (nolock) on c.ID = b.SourceID 				
			WHERE
					DATEDIFF(DAY, a.RateDate, @From) <= 0 AND
					DATEDIFF(DAY, a.RateDate, @To) >= 0 
					and b.Status not in (3,4,7)
					and b.RoomType <> ''XXX''
				--DATEDIFF(DAY, r.ArrivalDate, @From) <= 0 AND
				--DATEDIFF(DAY, r.ArrivalDate, @To) >= 0 AND
				--r.MainGuest = 1 AND
				--r.Status NOT IN (3,4,7) AND
				--r.ReservationNo > 0
			UNION ALL
			SELECT
				s.Name AS [Source],
				0.00 AS RNActual,
				0.00 AS REVActual,
				r.NoOfNight  AS RNForcast,
				CASE WHEN rr.CurrencyID = (SELECT * FROM c) THEN rr.RoomRevenueBeforeTax ELSE dbo.calExchangeCurrency(rr.RateDate, rr.CurrencyID, (SELECT * FROM c), rr.RoomRevenueBeforeTax) END AS REVForcast,
				r.CurrencyID
			FROM
				dbo.[Source] s WITH(NOLOCK) LEFT JOIN
				dbo.Reservation r WITH(NOLOCK) ON s.ID = r.SourceID LEFT JOIN
				dbo.ReservationRate rr WITH(NOLOCK) ON r.ID = rr.ReservationID
			WHERE
				DATEDIFF(DAY, r.ArrivalDate, @From) <= 0 AND
				DATEDIFF(DAY, r.ArrivalDate, @To) >= 0 AND
				r.MainGuest = 1 AND
				r.Status NOT IN (3,4,7) AND
				r.ReservationNo > 0
			UNION ALL
			SELECT
				s.Name AS [Source],
				0.00 AS RNActual,
				c.AmountBeforeTax AS REVActual,
				0.00 AS RNForcast,
				0.00 AS REVForcast,
				--CASE WHEN rr.CurrencyID = (SELECT * FROM c) THEN rr.RoomRevenueBeforeTax ELSE dbo.calExchangeCurrency(rr.RateDate, rr.CurrencyID, (SELECT * FROM c), rr.RoomRevenueBeforeTax) END AS REVForcast,
				r.CurrencyID
			FROM   dbo.FolioDetail AS c, 
			dbo.Folio AS f,
			dbo.Source AS s,
			dbo.Reservation as r, 
			dbo.Transactions AS b ,
			dbo.TransactionSubGroup AS e, 
			dbo.TransactionGroup AS d
			WHERE 
			c.TransactionCode = b.Code AND
			b.TransactionSubGroupID = e.ID AND
			c.TransactionGroupID = d.ID AND
			c.FolioID = f.ID AND 
			f.ReservationID = r.ID AND
			r.SourceID = s.ID AND 	
			r.Status NOT IN (3,4,7) AND
			r.ReservationNo > 0 AND	
			c.Status =0 And d.Type <>1  And c.TransactionGroupID = 6 And --c.IsSplit = 0
			((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
			And c.Amount<>0
			--AND  DATEDIFF(DAY,c.TransactionDate,@From) <= 0 AND
			--DATEDIFF(DAY,c.TransactionDate,@To) >= 0
			AND DATEDIFF(DAY,c.TransactionDate,@From) <= 0 AND
   			DATEDIFF(DAY,c.TransactionDate,@To) >= 0 
			)a
		) a
		GROUP BY
			a.[Source]
	),
	y AS (
		SELECT
			SUM(x.RNActual) AS TotalRNActual,
			SUM(x.RNForcast) AS TotalRNForcast
		FROM x
	),
	z AS (
		SELECT
			SUM(x.REVActual) AS TotalREVActual,
			SUM(x.REVForcast) AS TotalREVForcast
		FROM x
	)
	
	SELECT
		x.[Source],
		x.RNActual,
		CASE WHEN y.TotalRNActual != 0 THEN x.RNActual / y.TotalRNActual * 100 ELSE 0 END AS BUSMIXActual,
		x.ADRActual,
		x.REVActual,
		CASE WHEN z.TotalREVActual != 0 THEN x.REVActual / z.TotalREVActual * 100 ELSE 0 END AS REVMIXActual,
		x.RNForcast,
		CASE WHEN y.TotalRNForcast != 0 THEN x.RNForcast / y.TotalRNForcast * 100 ELSE 0 END AS BUSMIXForcast,
		x.ADRForcast,
		x.REVForcast,
		CASE WHEN z.TotalREVForcast != 0 THEN x.REVForcast / z.TotalREVForcast * 100 ELSE 0 END AS REVMIXForcast
	FROM
		x, y, z
	ORDER BY
		x.[Source]
	-- spRptBookingSource
END
')
GO
IF OBJECT_ID(N'dbo.[spRptCahierSummary]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <09.09.09>
-- Description:	<Lấy danh sách các chức năng khi chạy Night Audit>
-- =============================================
-- spRptCahierSummary ''12/14/2010'',2 

ALTER PROCEDURE [dbo].[spRptCahierSummary]
@dtpFromDate AS datetime,
@cboType AS int
AS

--DECLARE @cboType As int
BEGIN	
	IF(@cboType =0) 
		SELECT     dbo.FolioDetail.ShiftID, dbo.FolioDetail.UserID, dbo.FolioDetail.UserName, dbo.FolioDetail.CashierNo, dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status, 
				   dbo.FolioDetail.TransactionCode, dbo.FolioDetail.Description, dbo.FolioDetail.CurrencyID,-1*Sum(dbo.FolioDetail.Amount) AS Amount, -1*Sum(dbo.FolioDetail.AmountMaster) As AmountMaster
		FROM       dbo.Shift WITH (NOLOCK) INNER JOIN
				   dbo.FolioDetail WITH (NOLOCK) ON dbo.Shift.ID = dbo.FolioDetail.ShiftID
		WHERE	   dbo.FolioDetail.GroupType =1 And DATEDIFF(day, dbo.Shift.LogoutTime ,@dtpFromDate) = 0 
				   And dbo.FolioDetail.Status =0 
				   AND dbo.Shift.Status=1
				   and dbo.FolioDetail.TransactionCode <> 8508
		GROUP BY   dbo.FolioDetail.UserID, dbo.FolioDetail.UserName, dbo.FolioDetail.CashierNo,
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.FolioDetail.TransactionCode, dbo.FolioDetail.Description, dbo.FolioDetail.CurrencyID, dbo.FolioDetail.ShiftID
		UNION

		SELECT     dbo.DepositPayment.ShiftID, dbo.DepositPayment.UserID, dbo.DepositPayment.UserName, dbo.DepositPayment.CashierNo, 
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.DepositPayment.TransactionCode, dbo.DepositPayment.Description, dbo.DepositPayment.CurrencyID,-1*Sum(dbo.DepositPayment.Amount) AS Amount, -1*Sum(dbo.DepositPayment.AmountMaster) As AmountMaster
		FROM       dbo.Shift WITH (NOLOCK) INNER JOIN
				   dbo.DepositPayment WITH (NOLOCK) ON dbo.Shift.ID = dbo.DepositPayment.ShiftID
		WHERE	   DATEDIFF(day, dbo.DepositPayment.TransactionDate ,@dtpFromDate) = 0 
				   And dbo.DepositPayment.IsProcess =0 
				   AND dbo.Shift.Status=1
				   and dbo.DepositPayment.TransactionCode <> 8508
		GROUP BY   dbo.DepositPayment.UserID, dbo.DepositPayment.UserName, dbo.DepositPayment.CashierNo,
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime,dbo.Shift.Status, 
				   dbo.DepositPayment.TransactionCode, dbo.DepositPayment.Description, dbo.DepositPayment.CurrencyID, dbo.DepositPayment.ShiftID
		ORDER BY   dbo.FolioDetail.CashierNo
	IF (@cboType =1) 
		SELECT     dbo.FolioDetail.ShiftID, dbo.FolioDetail.UserID, dbo.FolioDetail.UserName, dbo.FolioDetail.CashierNo,
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.FolioDetail.TransactionCode, dbo.FolioDetail.Description, dbo.FolioDetail.CurrencyID, -1*Sum(dbo.FolioDetail.Amount) AS Amount, -1*Sum(dbo.FolioDetail.AmountMaster) As AmountMaster
		FROM       dbo.Shift WITH (NOLOCK) INNER JOIN
				   dbo.FolioDetail WITH (NOLOCK) ON dbo.Shift.ID = dbo.FolioDetail.ShiftID
		WHERE	   dbo.FolioDetail.GroupType =1 And DATEDIFF(day, dbo.Shift.LogoutTime ,@dtpFromDate) = 0 
				   And dbo.FolioDetail.Status =0 
				   AND dbo.Shift.Status=0
				   and dbo.FolioDetail.TransactionCode <> 8508
		GROUP BY   dbo.FolioDetail.UserID, dbo.FolioDetail.UserName, dbo.FolioDetail.CashierNo, 
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.FolioDetail.TransactionCode, dbo.FolioDetail.Description, dbo.FolioDetail.CurrencyID, dbo.FolioDetail.ShiftID
		UNION

		SELECT     dbo.DepositPayment.ShiftID, dbo.DepositPayment.UserID, dbo.DepositPayment.UserName, dbo.DepositPayment.CashierNo, dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.DepositPayment.TransactionCode, dbo.DepositPayment.Description, dbo.DepositPayment.CurrencyID,-1*Sum(dbo.DepositPayment.Amount) AS Amount, -1*Sum(dbo.DepositPayment.AmountMaster) As AmountMaster
		FROM       dbo.Shift WITH (NOLOCK) INNER JOIN
				   dbo.DepositPayment WITH (NOLOCK) ON dbo.Shift.ID = dbo.DepositPayment.ShiftID
		WHERE	   DATEDIFF(day, dbo.DepositPayment.TransactionDate ,@dtpFromDate) = 0 
				   And dbo.DepositPayment.IsProcess =0 
				   AND dbo.Shift.Status=0
				   and dbo.DepositPayment.TransactionCode <> 8508
		GROUP BY   dbo.DepositPayment.UserID, dbo.DepositPayment.UserName, dbo.DepositPayment.CashierNo, 
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.DepositPayment.TransactionCode, dbo.DepositPayment.Description, dbo.DepositPayment.CurrencyID, dbo.DepositPayment.ShiftID
		ORDER BY   dbo.FolioDetail.CashierNo
	IF (@cboType =2) 
	
		SELECT     dbo.FolioDetail.ShiftID, dbo.FolioDetail.UserID, dbo.FolioDetail.UserName, dbo.FolioDetail.CashierNo, dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.FolioDetail.TransactionCode, dbo.FolioDetail.Description, dbo.FolioDetail.CurrencyID, -1*Sum(dbo.FolioDetail.Amount) AS Amount, -1*Sum(dbo.FolioDetail.AmountMaster) As AmountMaster
		FROM       dbo.Shift WITH (NOLOCK) INNER JOIN
				   dbo.FolioDetail WITH (NOLOCK) ON dbo.Shift.ID = dbo.FolioDetail.ShiftID
		WHERE	   dbo.FolioDetail.GroupType =1 And DATEDIFF(day, dbo.Shift.LogoutTime ,@dtpFromDate) = 0 
				   And dbo.FolioDetail.Status =0 
				   and dbo.FolioDetail.TransactionCode <> 8508
		GROUP BY   dbo.FolioDetail.UserID, dbo.FolioDetail.UserName, dbo.FolioDetail.CashierNo, 
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.FolioDetail.TransactionCode, dbo.FolioDetail.Description, dbo.FolioDetail.CurrencyID, dbo.FolioDetail.ShiftID
		UNION

		SELECT     dbo.DepositPayment.ShiftID, dbo.DepositPayment.UserID, dbo.DepositPayment.UserName, dbo.DepositPayment.CashierNo, dbo.Shift.LoginTime, dbo.Shift.LogoutTime, dbo.Shift.Status,
				   dbo.DepositPayment.TransactionCode, dbo.DepositPayment.Description, dbo.DepositPayment.CurrencyID,-1*Sum(dbo.DepositPayment.Amount) AS Amount, -1*Sum(dbo.DepositPayment.AmountMaster) As AmountMaster
		FROM       dbo.Shift WITH (NOLOCK) INNER JOIN
				   dbo.DepositPayment WITH (NOLOCK) ON dbo.Shift.ID = dbo.DepositPayment.ShiftID
		WHERE	   DATEDIFF(day, dbo.DepositPayment.TransactionDate ,@dtpFromDate) = 0 
				   And dbo.DepositPayment.IsProcess =0 
				   and dbo.DepositPayment.TransactionCode <> 8508
		GROUP BY   dbo.DepositPayment.UserID, dbo.DepositPayment.UserName, dbo.DepositPayment.CashierNo, 
				   dbo.Shift.LoginTime, dbo.Shift.LogoutTime,dbo.Shift.Status, 
				   dbo.DepositPayment.TransactionCode, dbo.DepositPayment.Description, dbo.DepositPayment.CurrencyID, dbo.DepositPayment.ShiftID
		ORDER BY   dbo.FolioDetail.CashierNo

END


')
GO
IF OBJECT_ID(N'dbo.[spRptDailyMinibarReport]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <16.03.10>
-- Description:	<So Journal theo thu ngan va Article Code>
-- exec [spRptJournalByArticleRoom] ''01/01/2011'', ''01/15/2011'','''','''','''','''','''','''',''''
-- =============================================


ALTER PROCEDURE [dbo].[spRptDailyMinibarReport]
	@dtpFromDate AS datetime,
	@dtpToDate AS datetime,
	@RoomClass AS nvarchar(100),
	@Room As nvarchar(100),
	@Transaction AS nvarchar(100),
	@Article As nvarchar(100),
	@CashierNo As nvarchar(25),
	@OrderBy As nvarchar(500),
	@NetDisp As nvarchar(10),
	@Zone As nvarchar(10),
	@PostBy As int
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	DECLARE @sqlOrderBy nvarchar(2000)
	SET @sqlOrderBy = '' ORDER BY h.RoomNo ''
SET @sql =''
	SELECT	  b.TransactionDate, h.RoomNo, a.AccountName, b.TransactionCode, c.Description AS TrnsDescription, b.ArticleCode, d.Description AS ArticleDescription,
              b.InvoiceNo, b.Supplement, b.Reference, b.CurrencyMaster, 
			  CASE WHEN b.AmountMaster < 0 THEN b.AmountMaster END AS DebitAmount, 
              CASE WHEN b.AmountMaster > 0 THEN b.AmountMaster END AS CreditAmount, b.AmountMaster, b.CashierNo, b.UserName, 
              f.Code AS RoomClass, m.Description as TransactionGroup, n.Description as TransactionSubGroup, b.Quantity, b.Price , b.AmountBeforeTax, b.Amount ,
			  e.ConfirmationNo, e.LastName, e.ArrivalDate, e.DepartureDate 
	FROM      dbo.Article AS d WITH (NOLOCK) RIGHT OUTER JOIN
              dbo.Folio AS a WITH (NOLOCK) LEFT OUTER JOIN
              dbo.FolioDetail AS b WITH (NOLOCK) ON a.ID = b.FolioID LEFT OUTER JOIN
              dbo.Reservation AS e WITH (NOLOCK) ON a.ReservationID = e.ID LEFT OUTER JOIN
              dbo.RoomClass AS f WITH (NOLOCK) INNER JOIN
              dbo.RoomType AS g WITH (NOLOCK) ON f.ID = g.RoomClassID LEFT OUTER JOIN
              dbo.Room AS h WITH (NOLOCK) ON g.ID = h.RoomTypeID ON e.RoomID = h.ID LEFT OUTER JOIN
              dbo.TransactionGroup AS m WITH (NOLOCK) INNER JOIN
              dbo.TransactionSubGroup AS n WITH (NOLOCK) ON m.ID = n.TransactionGroupID INNER JOIN
              dbo.Transactions AS c WITH (NOLOCK) ON n.ID = c.TransactionSubGroupID ON b.TransactionCode = c.Code ON d.Code = b.ArticleCode
	WHERE    ((b.PostType = 3 And b.RowState =2) Or (b.PostType = 2 And b.RowState =1)) 
		     And b.Status =0 And b.ArticleCode <>'''''''' 
			 and b.SubgroupCode =''''MINIBAR''''
			 AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
			 AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
		  ''
SET @Condition =''''

IF(@Transaction <> '''' And Len(@Transaction)>2)
	SET @Condition = @Condition + '' AND b.TransactionCode IN (''''''+ @Transaction +'''''')''

IF(@Article <> '''' And Len(@Article)>2)
	SET @Condition = @Condition + '' AND b.ArticleCode IN (''''''+ @Article +'''''')''

IF(@CashierNo <> '''' And Len(@CashierNo)>2)
	SET @Condition = @Condition + '' AND (b.CashierNo IN (''''''+ @CashierNo +'''''') OR b.UserName IN (''''''+ @CashierNo +''''''))''

IF(@RoomClass <> '''' And Len(@RoomClass)>2)
	SET @Condition = @Condition + '' AND f.Code IN (''''''+ @RoomClass +'''''')''

IF(@Room <> '''' And Len(@Room)>2)
	SET @Condition = @Condition + '' AND h.RoomNo IN (''''''+ @Room +'''''')''

IF(@Zone <> '''' And Len(@Zone)=2)
	SET @Condition = @Condition + '' AND g.ZoneCode IN (''''''+ @Zone +'''''')''

IF(@PostBy = 1) -- FO
	SET @Condition = @Condition + '' AND DATEDIFF(day,b.TransactionDate, e.DepartureDate) = 0 ''

IF(@PostBy = 2) -- HKP
	SET @Condition = @Condition + '' AND DATEDIFF(day,b.TransactionDate, e.DepartureDate) <> 0 ''

exec (@sql + @Condition + @sqlOrderBy)


END




')
GO
IF OBJECT_ID(N'dbo.[spRptDailyPickup]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spRptDailyPickup] 
	-- Add the parameters for the stored procedure here
	@Year datetime = ''2016-01-01'',
	@YearTo datetime = ''2017-01-01'',
	@Zone nvarchar(50) = NULL 
AS
BEGIN

	SET NOCOUNT ON;

	-- Thêm dấu , đầu cuối để so sánh dễ hơn
	DECLARE @ZoneList NVARCHAR(100)
	SET @ZoneList = '','' + ISNULL(@Zone, '''') + '',''

	SELECT 
		  ROW_NUMBER ( ) OVER ( order by a.ArrivalDate ) as No, a.ConfirmationNo,
		  a.LastName as GuestName, a.CompanyName + a.AgentName as Company, a.ArrivalDate, a.DepartureDate, 
		  a.NoOfRoom, a.NoOfNight, a.RoomType, a.RateAfterTax, a.NoOfRoom * a.NoOfNight *  a.RateAfterTax  as Total,  a.MarketCode, a.RateCode, a.CreateBy as CreatedBy
	FROM
		--dbo.[Source] s WITH(NOLOCK) LEFT JOIN
		dbo.Reservation a WITH(NOLOCK) 
		INNER JOIN dbo.RoomType r WITH (NOLOCK) ON a.RoomType = r.Code
		--Inner JOIN
		--dbo.ReservationRate b WITH(NOLOCK) ON a.ID = b.ReservationID
	WHERE
		--DATEDIFF(YEAR, a.ArrivalDate, @Year) = 0 AND DATEDIFF(MONTH, a.ArrivalDate, @Year) = 0 
		DATEDIFF(Day, a.CreateDate, @Year) <= 0 And  DATEDIFF(Day, a.CreateDate, @YearTo) >= 0
		AND
		MainGuest = 1 AND
		a.Status NOT IN (3,4,7)
		AND a.ReservationNo > 0 And a.RoomType <>''DMR''AND (
    @Zone IS NULL 
    OR LTRIM(RTRIM(@Zone)) = '''' 
    OR @ZoneList LIKE ''%,'' + CAST(r.ZoneCode AS NVARCHAR) + '',%''
)
END')
GO
IF OBJECT_ID(N'dbo.[spRptDepartures]') IS NOT NULL
EXEC(N'






-- =============================================
-- Author	  :	datdp
-- Create date: 25/02/2010
-- Description:	Danh sách khách đặt phòng theo từng tiêu chí đã chọn
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptDepartures] ''11/1/11'',''11/1/11'','''','''','''','''','''','''','''','''','''','''',''1'','''','''','''','''','''','''','''','''',''''
--==============================================

ALTER PROCEDURE [dbo].[spRptDepartures]
	--Date Range-----------
	@FromDate Datetime,
	@ToDate Datetime,
	--Filter---------------
	@RoomClass nvarchar(100),
	@RoomType nvarchar(50),
	@PaymentMethod nvarchar(50),
	@RateCode nvarchar(50),
	@BlockCode nvarchar(50),
	--Profile Type---------
	@Individual nvarchar(50),
	@Company nvarchar(50),
	@Agent nvarchar(50),
	@Source nvarchar(50),
	@Group nvarchar(50),
	--InClude--------------
	@PseudoRooms nvarchar(50),
	@DueOut nvarchar(50),
	@VIP nvarchar(50),
	@CheckedOut nvarchar(50),
	@ChkVIPOnly nvarchar(5),
	@LateCheckOut VARCHAR(3),
	@EarlyDep VARCHAR(3),
	@Zone VARCHAR(50),
	@DisRoomSharer nvarchar(2),
	--Sort Order----------
	@SortOrder nvarchar(10)
	

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)	
	DECLARE @Expression nvarchar(max)
	DECLARE @CurrencyMaster varchar(3)
	DECLARE @BusinessDate DATETIME
	SET @CurrencyMaster = dbo.getMasterCurrency()
	SET @BusinessDate = dbo.getBusinessDate()
	DECLARE @CurrUSD VARCHAR(3)
	DECLARE @CurrVND VARCHAR(3)
	SET @CurrUSD = ''USD''
	SET @CurrVND = ''VND''

--SET @Expression= @Expression+'' AND (DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 ''
--IF(@DueOut <> '''')
--	SET @Expression=@Expression+ '' OR a.Status = 6''
--IF(@PseudoRooms <> '''')
--	SET @Expression=@Expression+ '' OR (b.IsPseudo = 1 AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0)''
--SET @Expression= @Expression + '' ) ''

SET @sql = ''SELECT a.RoomNo, 
				  c.Account AS Name, 
				  (isnull((a.CompanyName),''+char(39)+''''+char(39)+'') 
				  + isnull((a.AgentName),''+char(39)+''''+char(39)+'') 
				  + isnull((a.SourceName),''+char(39)+''''+char(39)+'')) AS [ReservationHolder], 
				  dbo.fnGetRsvStatus(a.Status) AS Status,
				  a.VIP, 
				  a.ArrivalDate, 
				  a.DepartureDate, 
				  a.OriginalDepartureDate,
				  a.NoOfAdult, 
                  a.NoOfChild, 
				  a.NoOfChild1, 
				  a.NoOfChild2, 
				  (a.NoOfAdult +a.NoOfChild +a.NoOfChild1+ a.NoOfChild2) AS Prs,
				  a.NoOfRoom, 
				  a.NoOfNight, 
                  b.Code AS RoomType, 
				  a.BusinessBlockCode, 
				  a.RateCode, 
				  a.ReservationTypeCode AS ResType, 
				  CASE WHEN a.Status = 2 THEN RIGHT(CheckOutDate, 7) ELSE a.ETD END AS ETD,               
				  a.PaymentMethod,
				  a.BalanceUSD as FolioBalance,
			      a.ShareRoomName,
			      a.AccompanyName, 			      
			      (dbo.calExchangeCurrency_Market(a.DepartureDate , ''''''+@CurrUSD+'''''', ''+char(39)+@CurrencyMaster+char(39)+'', a.BalanceUSD)
				  + dbo.calExchangeCurrency_Market(a.DepartureDate, ''''''+@CurrVND+'''''', ''+char(39)+@CurrencyMaster+char(39)+'', a.BalanceVND)) AS Balance, 
				  ''''''+@CurrencyMaster+'''''' as CurrencyMaster,
				  a.Comment, 
				  a.Packages, 
				  a.Specials, 
				  a.ItemInventory,
				  a.ConfirmationNo as GroupCode
			FROM  dbo.Reservation a WITH (NOLOCK), 
				  dbo.RoomType b WITH (NOLOCK), 
				  dbo.Profile c WITH (NOLOCK),
				  dbo.Zone d WITH (NOLOCK)
			WHERE a.RoomTypeID = b.ID
				  AND a.ProfileIndividualID = c.ID AND b.ZoneID = d.ID
				  AND b.IsPseudo = 0
				  AND a.RoomID <> 0 
			      AND a.Status NOT IN (3,4,7)                 
				  AND a.ReservationNo > 0 
				  AND a.PostingMaster = 0 ''

SET @Condition = '''';

SET @Condition= @Condition+'' AND (DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 ''

IF(@DueOut <> '''')
	SET @Condition=@Condition+ '' OR a.Status = 6''

IF(@PseudoRooms <> '''')
	SET @Condition=@Condition+ '' OR (b.IsPseudo = 1 AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 AND DATEDIFF(day,a.DepartureDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0)''

SET @Condition= @Condition + '' ) ''

--Filter------------
IF(@RoomClass <> '''')
	SET @Condition = @Condition + '' AND b.RoomClassCode IN (''+ char(39)+@RoomClass+ char(39)+'') ''

IF(@RoomType <> '''')
	SET @Condition = @Condition + '' AND b.Code IN (''+char(39)+@RoomType+ char(39)+'')''

IF(@PaymentMethod <> '''')
	SET @Condition = @Condition + '' AND a.PaymentMethod IN (''+ char(39)+@PaymentMethod+ char(39)+'')''

IF(@RateCode <> '''')
	SET @Condition = @Condition + '' AND a.RateCode IN (''+ char(39)+@RateCode+ char(39)+'')''

IF(@BlockCode <> '''')
	SET @Condition = @Condition + '' AND a.BusinessBlockCode IN (''+ char(39)+@BlockCode+ char(39)+'')''

IF(@Zone <> '''')
	SET @Condition = @Condition + '' AND d.Code IN (''+ char(39)+@Zone+ char(39)+'')''


--Profile Type------
if(@Individual!='''')
	begin
		SET @Condition = @Condition +'' And ((a.ProfileAgentID=0 and a.ProfileCompanyID=0) ''
		if(@Company!='''')
			SET @Condition = @Condition +'' or ProfileCompanyID>0 ''
		if(@Agent!='''')
			SET @Condition = @Condition +'' or ProfileAgentID>0 ''  
		SET @Condition = @Condition +'') ''  
	end
if(@Individual='''')
	begin
		SET @Condition = @Condition +'' And (1=1 ''
		if(@Company!='''')
			SET @Condition = @Condition +'' or ProfileCompanyID > 0 ''
		if(@Agent!='''')
			SET @Condition = @Condition +'' or ProfileAgentID> 0 ''
		SET @Condition = @Condition +'')''
	end

--Neu ma chon VIP
IF(@ChkVIPOnly = 1)
	begin
		IF(@VIP <> '''')
			SET @Condition = @Condition + ''AND a.VIP = ''+ char(39)+@VIP+ char(39)

		IF(@VIP = '''')
			SET @Condition = @Condition + ''AND a.VIP <> ''+ char(39)+''''+ char(39)
	END
	
IF(@CheckedOut <> '''')
	SET @Condition = @Condition + '' AND a.Status = 2''
-- Late CO
IF(@LateCheckOut <> '''')
		SET @Condition = @Condition + '' AND a.Status = 2 AND datepart(hour, a.CheckOutDate) > 12 ''
-- Early Dep
IF(@EarlyDep <> '''')
		SET @Condition = @Condition + '' AND a.Status = 2 AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0 ''

--0: Chỉ hiển thị MG; Nếu <> 0 hiển thị cả RoomSharer
IF(@DisRoomSharer = 0)
	SET @Condition = @Condition + '' AND a.MainGuest = 1''


--@Condition--------
IF(@SortOrder = 0)
	SET @Condition = @Condition + '' ORDER BY c.Account''

IF(@SortOrder = 1)
	SET @Condition = @Condition + '' ORDER BY a.RoomNo''

IF(@SortOrder = 2)
	SET @Condition = @Condition + '' ORDER BY a.VIP''

IF(@SortOrder = 3)
	SET @Condition = @Condition + '' ORDER BY a.CompanyName''

IF(@SortOrder = 4)
	SET @Condition = @Condition + '' ORDER BY a.AgentName''

IF(@SortOrder = 5)
	SET @Condition = @Condition + '' ORDER BY a.SourceName''

IF(@SortOrder = 6)
	SET @Condition = @Condition + '' ORDER BY a.GroupName''


EXEC(@sql +@Condition)



END
 






























































')
GO
IF OBJECT_ID(N'dbo.[spRptDetailTAProduction]') IS NOT NULL
EXEC(N'
--- exec spRptDetailTAProduction ''2018-01-01'', ''2018-01-05'', ''[11],[21],[31],[41],[51]'', ''''''Date1''''= Convert(nvarchar,sum([11])),''''Date2'''' = Convert(nvarchar,sum([21])),''''Date3'''' = Convert(nvarchar,sum([31])),''''Date4'''' = Convert(nvarchar,sum([41])),''''Date5'''' = Convert(nvarchar,sum([51])) '', ''''''TotalAmount'''' = Convert(nvarchar,sum([11]) + sum([21]) + sum([31]) + sum([41]) + sum([51]) )''

ALTER proc [dbo].[spRptDetailTAProduction]
@FromDate varchar(50) = ''2018-01-01'',
@ToDate varchar(50) = ''2018-01-05'',
@ParaDate varchar(4000)=''[11],[21],[31],[41],[51]'',
@ParaDateConvert varchar(4000) =''''''Date1''''= Convert(nvarchar,sum([11])),''''Date2'''' = Convert(nvarchar,sum([21])),''''Date3'''' = Convert(nvarchar,sum([31])),''''Date4'''' = Convert(nvarchar,sum([41])),''''Date5'''' = Convert(nvarchar,sum([51])) '',
@ParaTotal varchar(4000) = ''''''TotalAmount'''' = Convert(nvarchar,sum([11]) + sum([21]) + sum([31]) + sum([41]) + sum([51]) )''
, @ViewBy int =0
as
begin

declare @sql varchar(4000)
set @sql=''
select ROW_NUMBER ( ) OVER ( order by ProfileName ) as No,
ProfileName, ''+@ParaDateConvert+'', ''+@ParaTotal+'' 
from (
	select a.AgentName as ProfileName,a.NoOfRoom, CONVERT(varchar(50), DAY(a.ArrivalDate)) + CONVERT(varchar(50), MONTH(a.ArrivalDate)) as [Date]
	from Reservation a  
	join Profile b on b.ID = a.ProfileAgentID 
	where a.Status not in (3,4,7) 
	and DATEDIFF(day,a.ArrivalDate, ''''''+@FromDate+'''''')<=0 
	and DATEDIFF(day,a.ArrivalDate, ''''''+@ToDate+'''''')>=0 
	and b.Type = 1 
	and a.RoomType <> ''''XXX''''

	union all

	select a.AgentName as ProfileName,a.NoOfRoom, CONVERT(varchar(50), DAY(d.RateDate)) + CONVERT(varchar(50), MONTH(d.RateDate)) as [Date]
	from Reservation a  
	join Profile b on b.ID = a.ProfileAgentID 
	join ReservationRate d on a.ID = d.ReservationID
	where a.Status not in (3,4,7) 
	and DATEDIFF(day,d.RateDate, ''''''+@FromDate+'''''')<=0 
	and DATEDIFF(day,d.RateDate, ''''''+@ToDate+'''''')>=0 
	and b.Type = 1 
	and a.RoomType <> ''''XXX''''
	and DATEDIFF(day,d.RateDate, a.ArrivalDate)<>0 
	--group by a.AgentName ,a.NoOfRoom, CONVERT(varchar(50), DAY(d.RateDate)) + CONVERT(varchar(50), MONTH(d.RateDate)) 

) a
pivot (
		sum(NoOfRoom) for [Date] in (''+@ParaDate+'') 
) as pivot1 
group by ProfileName
''

print (@sql)
exec (@sql)

--- exec spRptDetailTAProduction ''2018-01-01'', ''2018-01-05'', ''[11],[21],[31],[41],[51]'', ''''''Date1''''= Convert(nvarchar,sum([11])),''''Date2'''' = Convert(nvarchar,sum([21])),''''Date3'''' = Convert(nvarchar,sum([31])),''''Date4'''' = Convert(nvarchar,sum([41])),''''Date5'''' = Convert(nvarchar,sum([51])) '', ''''''TotalAmount'''' = Convert(nvarchar,sum([11]) + sum([21]) + sum([31]) + sum([41]) + sum([51]) )''

end

')
GO
IF OBJECT_ID(N'dbo.[spRptGuestsInHouseByGroup]') IS NOT NULL
EXEC(N'






-- =============================================
-- Author	  :	datdp
-- Create date: 26/02/2010
-- Description:	Danh sách khách đang ở trong phòng theo nhóm
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptGuestsInHouseByGroup] ''01/01/2009'',''12/12/2020'','''','''','''','''',''''
--==============================================

ALTER PROCEDURE [dbo].[spRptGuestsInHouseByGroup]	
	@FromDate datetime,
	@ToDate datetime,
	@RoomClass nvarchar(150),
	@BlockCode nvarchar(150),
	@VIPOnly nvarchar(11),
	@PrintRate nvarchar(11),
	@SortOrder nvarchar(15)

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	
SET @sql =''SELECT a.ID,
				  a.RoomNo, 
				  a.VIP, 
				  b.Account AS Name, 
				  a.BusinessBlockID, 
                  a.BusinessBlockCode, 
				  a.CompanyName AS Company, 
				  a.AgentName AS Agent, 
				  a.SourceName AS Source, 
                  a.ArrivalDate, 
				  a.DepartureDate, 
				  a.NoOfAdult, 
				  a.NoOfChild, 
				  a.NoOfChild1, 
                  a.NoOfRoom, 
				  a.NoOfNight, 
				  a.ReservationTypeCode, 
				  a.RoomType, 
                  a.PrintRate, 
				  a.NoPost, 
				  d.LoginName AS [User], 
				  a.CreateDate AS MadeOn, 
                  a.MarketCode, 
				  a.RateCode, 
				  a.Rate, 
				  a.CurrencyID,
				  a.AgentName AS [Group],
				  a.ShareRoom,
				  a.ShareRoomName,
				  a.AccompanyName
		    FROM  dbo.Reservation a WITH (NOLOCK) INNER JOIN
                  dbo.Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID INNER JOIN
                  dbo.RoomType c WITH (NOLOCK) ON a.RoomTypeID = c.ID LEFT OUTER JOIN				   
                  dbo.Users d ON a.UserInsertID = d.ID 
			WHERE a.ProfileAgentID <> 0 
			      AND a.RoomID <> 0
				  AND (a.Status = 1
				  OR a.Status = 2
				  OR a.Status = 6)
				  AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 
				  AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 
				  AND a.ReservationNo > 0 
				  AND a.PostingMaster = 0 '' 



SET @Condition = '''';

IF(@RoomClass <> '''')
	SET @Condition = @Condition + '' AND c.RoomClassCode IN (''+ char(39)+@RoomClass+ char(39)+'')''

IF(@BlockCode <> '''')
	SET @Condition = @Condition + '' AND a.BusinessBlockCode IN (''+ char(39)+@BlockCode+ char(39)+'')''

IF(@VIPOnly <> '''')
	SET @Condition = @Condition + '' AND a.VIP <> ''+ char(39)+ ''''+ char(39)

IF(@PrintRate <> '''')
	SET @Condition = @Condition + '' AND a.PrintRate = ''+ char(39)+@PrintRate+ char(39)

IF(@SortOrder = 0)
	SET @Condition = @Condition +''ORDER BY b.Account''

IF(@SortOrder = 1)
	SET @Condition = @Condition +''ORDER BY a.ArrivalDate''

IF(@SortOrder = 2)
	SET @Condition = @Condition +''ORDER BY a.BusinessBlockCode''

IF(@SortOrder = 3)
	SET @Condition = @Condition +''ORDER BY a.MarketCode''

IF(@SortOrder = 4)
	SET @Condition = @Condition +''ORDER BY a.RateCode''

IF(@SortOrder = 5)
	SET @Condition = @Condition +''ORDER BY a.RoomNo''

IF(@SortOrder = 6)
	SET @Condition = @Condition +''ORDER BY a.RoomType''


exec(@sql + @Condition)


END


















































')
GO
IF OBJECT_ID(N'dbo.[spRptGuestsInHouseByRoom]') IS NOT NULL
EXEC(N'









-- =============================================
-- Author	  :	datdp
-- Create date: 26/02/2010
-- Description:	Danh sách khách đang ở trong phòng
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptGuestsInHouseByRoom] '''','''','''',''0'',''0'',''0'',''0'',''0'',''1'',''1'',''0''
--==============================================
ALTER PROCEDURE [dbo].[spRptGuestsInHouseByRoom]	
	@RoomClass nvarchar(150),
	@RoomType varchar(80),	
	@Payment varchar(50),
	@Pseudo varchar(10),
	@VIP varchar(50),
	@ChkVIPOnly varchar(10),
	@Individual varchar(15),
	@BlockCode varchar(30),
	@DisRoomSharer nvarchar(2),
	@SortOrder varchar(10),
	@NoPost VARCHAR(3)

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)

	DECLARE @ViewDate nvarchar(4000)
	set @ViewDate = (select BusinessDate from BusinessDate)
	

select * from
(
SELECT a.RoomNo, 
				  c.Account AS Name, 
				  a.VIP, 				 
                  a.BusinessBlockCode AS BusinessBlock, 
				  (isnull((a.CompanyName),'''') 
				  + isnull((a.AgentName),'''') 
				  + isnull((a.SourceName),'''')) AS [ReservationHolder]	,
				  a.ArrivalDate, 
				  a.DepartureDate, 
				  a.ETD, 
			      a.RoomType, 
				  a.NoOfRoom,
				  a.NoOfAdult,
				  a.NoOfChild, 
				  a.NoOfChild1, 
				  a.NoOfChild2, 
				  a.PaymentMethod, 
				  a.RateCode, 
				  a.Rate, 
                  a.CurrencyID, 
				  CASE WHEN (c.ReturnGuest = -1) THEN 0 ELSE c.ReturnGuest END AS RoomClassID, 
				  a.ShareRoomName, 
				  a.AccompanyName, 
				  a.RoutingTransaction,
				  a.FixedCharge,
                  a.Packages, 
				  a.ItemInventory, 
				  a.Comment, 
				  a.Specials,
				  a.BalanceUSD AS Balance,
				  a.BalanceVND AS BalanceVND
				 
		   FROM   dbo.Reservation a WITH (NOLOCK), 
				  dbo.RoomType b WITH (NOLOCK), 
				  dbo.Profile c WITH (NOLOCK) 
		   WHERE  a.RoomTypeID = b.ID
				  AND a.ProfileIndividualID = c.ID 
				  AND a.RoomID <> 0 
				  AND (a.Status = 1 OR a.Status = 6)
				  AND a.ReservationNo > 0 
				  AND a.PostingMaster = 0 					
				and (@RoomClass = '''' or (@RoomClass <> '''' AND b.RoomClassCode IN (@RoomClass)))
				and (@RoomType = '''' or (@RoomType <> '''' AND b.Code IN (@RoomType)))
				and (@Payment = '''' or (@Payment IS NOT NULL AND @Payment <> '''' AND a.PaymentMethod = @Payment))
				and ((@Pseudo = 0 and b.IsPseudo = 0) or (@Pseudo <> 0 AND b.IsPseudo =1 ))
				--and ((@ChkVIPOnly = '''' and (@VIP <> '''' and a.VIP IN (@VIP)))	or (@ChkVIPOnly = '''' and (@VIP = '''' and a.VIP <> '''')))				
				AND ((@VIP = 0 AND (a.VIP <> '''' or a.VIP is not null)) OR (@VIP <> 0 AND a.VIP IN (@VIP))) 
				and (@Individual = 0 or (@Individual <> 0 AND a.ProfileGroupID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileAgentID = 0 AND a.ProfileSourceID = 0))
				and (@BlockCode = 0 or (@BlockCode IS NOT NULL AND @BlockCode <> 0 AND a.BusinessBlockCode = @BlockCode))
				and (@DisRoomSharer = 1 or (@DisRoomSharer = 0 AND a.MainGuest = 1)) 
				and (@NoPost = 0 or (@NoPost <> 0 AND a.NoPost = 1))

union all

SELECT a.RoomNo, 
				  c.Account AS Name, 
				  a.VIP, 				 
                  a.BusinessBlockCode AS BusinessBlock, 
				  (isnull((a.CompanyName),'''') 
				  + isnull((a.AgentName),'''') 
				  + isnull((a.SourceName),'''')) AS [ReservationHolder]	,
				  a.ArrivalDate, 
				  a.DepartureDate, 
				  a.ETD, 
			      a.RoomType, 
				  a.NoOfRoom,
				  a.NoOfAdult,
				  a.NoOfChild, 
				  a.NoOfChild1, 
				  a.NoOfChild2, 
				  a.PaymentMethod, 
				  a.RateCode, 
				  a.Rate, 
                  a.CurrencyID, 
				  CASE WHEN (c.ReturnGuest = -1) THEN 0 ELSE c.ReturnGuest END AS RoomClassID, 
				  a.ShareRoomName, 
				  a.AccompanyName, 
				  a.RoutingTransaction,
				  a.FixedCharge,
                  a.Packages, 
				  a.ItemInventory, 
				  a.Comment, 
				  a.Specials,
				  a.BalanceUSD AS Balance,
				  a.BalanceVND AS BalanceVND
				 
		   FROM   dbo.Reservation a WITH (NOLOCK), 
				  dbo.RoomType b WITH (NOLOCK), 
				  dbo.Profile c WITH (NOLOCK) 
		   WHERE  a.RoomTypeID = b.ID
				  AND a.ProfileIndividualID = c.ID 
				  AND a.RoomID <> 0 
				  --AND (a.Status = 1 OR a.Status = 6)
				  AND a.ReservationNo > 0 
				  AND a.PostingMaster = 0 	
				  and DATEDIFF(day, a.DepartureDate, @ViewDate)=0
				  and DATEDIFF(day, a.ArrivalDate, @ViewDate)=0
				  and a.Status in (2)		
								
				and (@RoomClass = '''' or (@RoomClass <> '''' AND b.RoomClassCode IN (@RoomClass)))
				and (@RoomType = '''' or (@RoomType <> '''' AND b.Code IN (@RoomType)))
				and (@Payment = '''' or (@Payment IS NOT NULL AND @Payment <> '''' AND a.PaymentMethod = @Payment))
				and ((@Pseudo = 0 and b.IsPseudo = 0) or (@Pseudo <> 0 AND b.IsPseudo =1 ))
				--and ((@ChkVIPOnly = '''' and (@VIP <> '''' and a.VIP IN (@VIP)))	or (@ChkVIPOnly = '''' and (@VIP = '''' and a.VIP <> '''')))				
				AND ((@VIP = 0 AND (a.VIP <> '''' or a.VIP is not null)) OR (@VIP <> 0 AND a.VIP IN (@VIP))) 
				and (@Individual = 0 or (@Individual <> 0 AND a.ProfileGroupID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileAgentID = 0 AND a.ProfileSourceID = 0))
				and (@BlockCode = 0 or (@BlockCode IS NOT NULL AND @BlockCode <> 0 AND a.BusinessBlockCode = @BlockCode))
				and (@DisRoomSharer = 1 or (@DisRoomSharer = 0 AND a.MainGuest = 1)) 
				and (@NoPost = 0 or (@NoPost <> 0 AND a.NoPost = 1))

) a
order by case when @SortOrder = ''0'' then a.Name 
								when @SortOrder = ''1'' then a.RoomNo
								when @SortOrder = ''2'' then a.VIP
								when @SortOrder = ''3'' then a.ETD end asc
END

























































')
GO
IF OBJECT_ID(N'dbo.[spRptJournalByArticleRoom]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <16.03.10>
-- Description:	<So Journal theo thu ngan va Article Code>
-- exec [spRptJournalByArticleRoom] ''01/01/2011'', ''01/15/2011'','''','''','''','''','''','''',''''
-- =============================================


ALTER PROCEDURE [dbo].[spRptJournalByArticleRoom]
	@dtpFromDate AS datetime,
	@dtpToDate AS datetime,
	@RoomClass AS nvarchar(100),
	@Room As nvarchar(100),
	@Transaction AS nvarchar(100),
	@Article As nvarchar(100),
	@CashierNo As nvarchar(25),
	@OrderBy As nvarchar(500),
	@NetDisp As nvarchar(10),
	@Zone As nvarchar(10),
	@PostBy As int
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	DECLARE @sqlOrderBy nvarchar(2000)
	IF(@OrderBy<>'''')
		SET @sqlOrderBy = '' ORDER BY '' + @OrderBy 
	ELSE
		SET @sqlOrderBy=''''
SET @sql =''
	SELECT	  b.TransactionDate, h.RoomNo, a.AccountName, b.TransactionCode, c.Description AS TrnsDescription, b.ArticleCode, d.Description AS ArticleDescription,
              b.InvoiceNo, b.Supplement, b.Reference, b.CurrencyMaster, 
			  CASE WHEN b.AmountMaster < 0 THEN b.AmountMaster END AS DebitAmount, 
              CASE WHEN b.AmountMaster > 0 THEN b.AmountMaster END AS CreditAmount, b.AmountMaster, b.CashierNo, b.UserName, 
              f.Code AS RoomClass, m.Description as TransactionGroup, n.Description as TransactionSubGroup, b.Quantity, b.Price , b.AmountBeforeTax, b.Amount ,
			  e.ConfirmationNo, e.LastName, e.ArrivalDate, e.DepartureDate 
	FROM      dbo.Article AS d WITH (NOLOCK) RIGHT OUTER JOIN
              dbo.Folio AS a WITH (NOLOCK) LEFT OUTER JOIN
              dbo.FolioDetail AS b WITH (NOLOCK) ON a.ID = b.FolioID LEFT OUTER JOIN
              dbo.Reservation AS e WITH (NOLOCK) ON a.ReservationID = e.ID LEFT OUTER JOIN
              dbo.RoomClass AS f WITH (NOLOCK) INNER JOIN
              dbo.RoomType AS g WITH (NOLOCK) ON f.ID = g.RoomClassID LEFT OUTER JOIN
              dbo.Room AS h WITH (NOLOCK) ON g.ID = h.RoomTypeID ON e.RoomID = h.ID LEFT OUTER JOIN
              dbo.TransactionGroup AS m WITH (NOLOCK) INNER JOIN
              dbo.TransactionSubGroup AS n WITH (NOLOCK) ON m.ID = n.TransactionGroupID INNER JOIN
              dbo.Transactions AS c ON n.ID = c.TransactionSubGroupID ON b.TransactionCode = c.Code ON d.Code = b.ArticleCode
	WHERE    ((b.PostType = 3 And b.RowState =2) Or (b.PostType = 2 And b.RowState =1)) And b.Status =0 And b.ArticleCode <>'''''''' AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
			 AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
		  ''
SET @Condition =''''

IF(@Transaction <> '''' And Len(@Transaction)>2)
	SET @Condition = @Condition + '' AND b.TransactionCode IN (''''''+ @Transaction +'''''')''

IF(@Article <> '''' And Len(@Article)>2)
	SET @Condition = @Condition + '' AND b.ArticleCode IN (''''''+ @Article +'''''')''

IF(@CashierNo <> '''' And Len(@CashierNo)>2)
	SET @Condition = @Condition + '' AND (b.CashierNo IN (''''''+ @CashierNo +'''''') OR b.UserName IN (''''''+ @CashierNo +''''''))''

IF(@RoomClass <> '''' And Len(@RoomClass)>2)
	SET @Condition = @Condition + '' AND f.Code IN (''''''+ @RoomClass +'''''')''

IF(@Room <> '''' And Len(@Room)>2)
	SET @Condition = @Condition + '' AND h.RoomNo IN (''''''+ @Room +'''''')''

IF(@Zone <> '''' And Len(@Zone)=2)
	SET @Condition = @Condition + '' AND g.ZoneCode IN (''''''+ @Zone +'''''')''

IF(@PostBy = 1) -- FO
	SET @Condition = @Condition + '' AND DATEDIFF(day,b.TransactionDate, e.DepartureDate) = 0 ''

IF(@PostBy = 2) -- HKP
	SET @Condition = @Condition + '' AND DATEDIFF(day,b.TransactionDate, e.DepartureDate) <> 0 ''

exec (@sql + @Condition + @sqlOrderBy)


END




')
GO
IF OBJECT_ID(N'dbo.[spRptJournalByCashier]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <16.03.10>
-- Description:	<So Journal theo thu ngan va Article Code>
-- exec spRptJournalByCashier ''02/04/2010'', ''02/04/2010'','''','''','''','''','''','''',''''
-- =============================================


ALTER PROCEDURE [dbo].[spRptJournalByCashier]
	@dtpFromDate AS datetime,
	@dtpToDate AS datetime,
	@RoomClass AS nvarchar(100),
	@Room As nvarchar(100),
	@Transaction AS nvarchar(100),
	@Article As nvarchar(100),
	@CashierNo As nvarchar(25),
	@OrderBy As nvarchar(500),
	@NetDisp As nvarchar(10)
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	DECLARE @sqlOrderBy nvarchar(2000)
	IF(@OrderBy<>'''')
		SET @sqlOrderBy = '' ORDER BY '' + @OrderBy 
	ELSE
		SET @sqlOrderBy=''''
IF(@NetDisp=''NET'')	
SET @sql =''
	SELECT	  b.TransactionDate, h.RoomNo, a.AccountName, b.TransactionCode, c.Description AS TrnsDescription, b.ArticleCode, d.Description AS ArticleDescription,
              b.InvoiceNo, b.Supplement, b.Reference, b.CurrencyMaster, CASE WHEN b.AmountMaster < 0 THEN b.AmountMaster END AS DebitAmount, 
              CASE WHEN b.AmountMaster > 0 THEN b.AmountMaster END AS CreditAmount, b.AmountMaster, b.CashierNo, b.UserName, 
              f.Code AS RoomClass, m.Description as TransactionGroup, n.Description as TransactionSubGroup, b.Price , b.AmountBeforeTax, b.Amount ,
			  b.Description as TransDescription
	FROM      dbo.Article AS d WITH (NOLOCK) RIGHT OUTER JOIN
              dbo.Folio AS a WITH (NOLOCK) LEFT OUTER JOIN
              dbo.FolioDetail AS b WITH (NOLOCK) ON a.ID = b.FolioID LEFT OUTER JOIN
              dbo.Reservation AS e WITH (NOLOCK) ON a.ReservationID = e.ID LEFT OUTER JOIN
              dbo.RoomClass AS f WITH (NOLOCK) INNER JOIN
              dbo.RoomType AS g WITH (NOLOCK) ON f.ID = g.RoomClassID LEFT OUTER JOIN
              dbo.Room AS h WITH (NOLOCK) ON g.ID = h.RoomTypeID ON e.RoomID = h.ID LEFT OUTER JOIN
              dbo.TransactionGroup AS m WITH (NOLOCK) INNER JOIN
              dbo.TransactionSubGroup AS n WITH (NOLOCK) ON m.ID = n.TransactionGroupID INNER JOIN
              dbo.Transactions AS c WITH (NOLOCK) ON n.ID = c.TransactionSubGroupID ON b.TransactionCode = c.Code ON d.Code = b.ArticleCode
	WHERE    ((b.PostType = 3 And b.RowState =2) Or (b.PostType = 2 And b.RowState =1)) And b.Status =0 And b.ArticleCode <>'''''''' AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
			 AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
		  ''
ELSE
SET @sql ='' 
	SELECT     b.TransactionDate, h.RoomNo, a.AccountName, Max(b.TransactionCode) AS TransactionCode, Max(c.Description) AS TrnsDescription, b.ArticleCode, 
               d .Description AS ArticleDescription, b.InvoiceNo, Max(b.Supplement) AS Expr1, b.Reference, b.CurrencyMaster, 
               SUM(CASE WHEN b.AmountMaster < 0 THEN b.AmountMaster END) AS DebitAmount, 
               SUM(CASE WHEN b.AmountMaster > 0 THEN b.AmountMaster END) AS CreditAmount, SUM(b.AmountMaster) AS AmountMaster, b.CashierNo, 
               b.UserName, f.Code AS RoomClass , m.Description as TransactionGroup, n.Description as TransactionSubGroup,
			   b.Description as TransDescription
	FROM       dbo.Article AS d WITH (NOLOCK) RIGHT OUTER JOIN
               dbo.Folio AS a WITH (NOLOCK) LEFT OUTER JOIN
               dbo.FolioDetail AS b WITH (NOLOCK) ON a.ID = b.FolioID LEFT OUTER JOIN
               dbo.Reservation AS e WITH (NOLOCK) ON a.ReservationID = e.ID LEFT OUTER JOIN
               dbo.RoomClass AS f WITH (NOLOCK) INNER JOIN
               dbo.RoomType AS g WITH (NOLOCK) ON f.ID = g.RoomClassID LEFT OUTER JOIN
               dbo.Room AS h WITH (NOLOCK) ON g.ID = h.RoomTypeID ON e.RoomID = h.ID LEFT OUTER JOIN
               dbo.TransactionGroup AS m WITH (NOLOCK) INNER JOIN
               dbo.TransactionSubGroup AS n WITH (NOLOCK) ON m.ID = n.TransactionGroupID INNER JOIN
               dbo.Transactions AS c ON n.ID = c.TransactionSubGroupID ON b.TransactionCode = c.Code ON d.Code = b.ArticleCode
	WHERE      b.RowState > 1 And b.Status =0 And b.PostType = b.RowState And b.ArticleCode <>'''''''' AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
			   AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
	GROUP BY   b.TransactionDate, h.RoomNo, a.AccountName, b.ArticleCode, d.Description , b.InvoiceNo, b.Reference, b.CurrencyMaster, 
               b.CashierNo, b.UserName, f.Code
	      ''
SET @Condition =''''

IF(@Transaction <> '''' And Len(@Transaction)>2)
	SET @Condition = @Condition + '' AND b.TransactionCode IN (''+ @Transaction +'')''

IF(@Article <> '''' And Len(@Article)>2)
	SET @Condition = @Condition + '' AND b.ArticleCode IN (''+ @Article +'')''

IF(@CashierNo <> '''' And Len(@CashierNo)>2)
	SET @Condition = @Condition + '' AND (b.CashierNo IN (''+ @CashierNo +'') OR b.UserName IN (''+ @CashierNo +''))''

IF(@RoomClass <> '''' And Len(@RoomClass)>2)
	SET @Condition = @Condition + '' AND f.Code IN (''+ @RoomClass +'')''

IF(@Room <> '''' And Len(@Room)>2)
	SET @Condition = @Condition + '' AND h.RoomNo IN (''+ @Room +'')''
	print (@sql + @Condition + @sqlOrderBy)
exec (@sql + @Condition + @sqlOrderBy)


END




')
GO
IF OBJECT_ID(N'dbo.[spRptJournalByTransactionCode]') IS NOT NULL
EXEC(N'

-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <16.03.10>
-- Description:	<So Journal theo thu ngan va Article Code>
-- spRptJournalByTransactionCode ''11/11/10'', ''12/12/10'','''','''',''2008'','''','''',''NET''
-- =============================================


ALTER PROCEDURE [dbo].[spRptJournalByTransactionCode]
	@dtpFromDate AS datetime,
	@dtpToDate AS datetime,
	@RoomClass AS nvarchar(100),
	@Room As nvarchar(100),
	@Transaction AS nvarchar(100),
	@CashierNo As nvarchar(25),
	@OrderBy As nvarchar(500),
	@NetDisp As nvarchar(10)
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	DECLARE @sqlOrderBy nvarchar(2000)
	IF(@OrderBy<>'''')
		SET @sqlOrderBy = '' ORDER BY '' + @OrderBy 
	ELSE
		SET @sqlOrderBy='' ORDER BY b.TransactionDate,h.RoomNo ''

IF(@NetDisp=''NET'')	
SET @sql =''
	SELECT   b.TransactionDate, e.RoomNo, a.AccountName, b.TransactionCode, c.Description AS TrnsDescription, b.ArticleCode, d.Description AS ArticleDescription,
             b.InvoiceNo, b.Supplement, b.Reference, b.CurrencyMaster, CASE WHEN b.GroupType = 0 THEN b.AmountMaster END AS DebitAmount, 
             CASE WHEN b.GroupType =1 THEN b.AmountMaster END AS CreditAmount, b.AmountMaster, b.CashierNo, b.UserName, 
             f.Code AS RoomClass
	FROM     dbo.Article AS d WITH (NOLOCK) RIGHT OUTER JOIN
			 dbo.Folio AS a WITH (NOLOCK) LEFT JOIN
			 dbo.FolioDetail AS b WITH (NOLOCK) ON a.ID = b.FolioID LEFT JOIN
			 dbo.Reservation AS e WITH (NOLOCK) ON a.ReservationID = e.ID LEFT JOIN
			 dbo.RoomClass AS f WITH (NOLOCK) LEFT JOIN
			 dbo.RoomType AS g WITH (NOLOCK) ON f.ID = g.RoomClassID LEFT JOIN
			 dbo.Room AS h WITH (NOLOCK) ON g.ID = h.RoomTypeID ON e.RoomID = h.ID LEFT OUTER JOIN
			 dbo.Transactions AS c WITH (NOLOCK) ON b.TransactionCode = c.Code ON d.Code = b.ArticleCode
	WHERE    b.isSplit =1 And  (b.GroupType =0 or b.GroupType =1) And DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
			 AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
		     AND b.Status = 0''
ELSE
SET @sql =''
	SELECT     b.TransactionDate, h.RoomNo, a.AccountName, MAX(b.TransactionCode) AS TransactionCode, c.Description AS TrnsDescription, b.ArticleCode, 
               d .Description AS ArticleDescription, b.InvoiceNo, Max(b.Supplement) AS Expr1, b.Reference, b.CurrencyMaster, 
               SUM(CASE WHEN b.GroupType = 0 THEN b.AmountMaster END) AS DebitAmount, 
               SUM(CASE WHEN b.GroupType =1 THEN b.AmountMaster END) AS CreditAmount, SUM(b.AmountMaster) AS AmountMaster, b.CashierNo, 
               b.UserName, f.Code AS RoomClass
	FROM       dbo.Article AS d WITH (NOLOCK) RIGHT OUTER JOIN
               dbo.Folio AS a WITH (NOLOCK) LEFT JOIN
               dbo.FolioDetail AS b WITH (NOLOCK) ON a.ID = b.FolioID LEFT JOIN
               dbo.Reservation AS e WITH (NOLOCK) ON a.ReservationID = e.ID LEFT JOIN
               dbo.RoomClass AS f WITH (NOLOCK) LEFT JOIN
               dbo.RoomType AS g WITH (NOLOCK) ON f.ID = g.RoomClassID LEFT JOIN
               dbo.Room AS h WITH (NOLOCK) ON g.ID = h.RoomTypeID ON e.RoomID = h.ID LEFT OUTER JOIN
               dbo.Transactions AS c WITH (NOLOCK) ON b.TransactionCode = c.Code ON d .Code = b.ArticleCode
	WHERE      b.isSplit = 0 And b.PostType = b.RowState And DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
			   AND DATEDIFF(day,b.TransactionDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
			   AND b.Status = 0
	GROUP BY   b.TransactionDate, h.RoomNo, a.AccountName, b.ArticleCode, d .Description , b.InvoiceNo, b.Reference, b.CurrencyMaster, 
               b.CashierNo, b.UserName, f.Code, c.Description
			''

SET @Condition =''''

IF(@Transaction <> '''' And Len(@Transaction)>2)
	SET @Condition = @Condition + '' AND b.TransactionCode IN (''+ @Transaction +'')''

IF(@CashierNo <> '''' And Len(@CashierNo)>2)
	SET @Condition = @Condition + '' AND (b.CashierNo IN (''+ @CashierNo +'') OR b.UserName IN (''+ @CashierNo +''))''

IF(@RoomClass <> '''' And Len(@RoomClass)>2)
	SET @Condition = @Condition + '' AND f.Code IN (''+ @RoomClass +'')''

IF(@Room <> '''' And Len(@Room)>2)
	SET @Condition = @Condition + '' AND h.RoomNo IN (''+ @Room +'')''

exec (@sql + @Condition + @sqlOrderBy)



END






')
GO
IF OBJECT_ID(N'dbo.[spRptManagerReport]') IS NOT NULL
EXEC(N'

-- =============================================
-- Description:	108 chỉ tiêu trên Management Report
-- =============================================
-- exec [spRptManagerReport] ''12/30/22'',''12/30/22'',''12/29/22'',''12/30/21'',''12/30/21'',''12/30/22'',''VND''
-- SELECT * FROM RptManagerReport
--==============================================

ALTER PROCEDURE [dbo].[spRptManagerReport]
	@BusinessDate datetime, -- Ngày xem
	@CurrentBusinessDate datetime, -- Ngày BusinessDate
	@LastBusinessDate datetime, -- (= BusinessDate - 1 năm),
	@Tomorrow datetime,
	@TomorrowLastYear DATETIME,
	@FirstDateYEAR DATETIME	,	
	@Currency VARCHAR(3)
AS
BEGIN
		--Tính số lượng phòng OOO
		DECLARE @CurrentDayOOO int
		DECLARE @CurrentMonthOOO int
		DECLARE @CurrentYearOOO int
		DECLARE @LastDayOOO int
		DECLARE @LastMonthOOO int
		DECLARE @LastYearOOO INT
		--
		DECLARE @MONTH INT
		DECLARE @YEAR INT
		DECLARE @LastMonth INT
		DECLARE @LastYear INT
		--
		SET @MONTH =datepart(day,@BusinessDate-1)
		SET @YEAR =DATEDIFF(day,@FirstDateYEAR,@BusinessDate)
		SET @LastMonth =datepart(day,@LastBusinessDate-1)
		SET @LastYear =DATEDIFF(day,DATEADD(YEAR,-1,@FirstDateYEAR),@LastBusinessDate)
		--
		

--1.Total Rooms in Hotel (available Total Room) - Rooms in the Hotel.  These are the physically configured rooms
DECLARE @TotalRooms int
SET @TotalRooms = ISNULL((select count(a.ID) as TotalPhysicalRoom FROM Room AS a WITH (NOLOCK), RoomType as b WHERE 
	 a.RoomTypeID = b.ID and b.IsPseudo <> 1),0)
--ISNULL((SELECT SUM(a.TotalRoom)-1 FROM dbo.RoomInventory as a  WITH (NOLOCK), RoomType as b  WITH (NOLOCK) WHERE a.RoomTypeID = b.ID AND b.IsPseudo <> 1 AND DATEDIFF(DAY,a.Date,@CurrentBusinessDate)=0),0)
DECLARE @TotalRooms1 int
SET @TotalRooms1 = ISNULL((SELECT SUM(a.TotalRoom) FROM dbo.RoomInventory as a  WITH (NOLOCK), RoomType as b  WITH (NOLOCK) WHERE a.RoomTypeID = b.ID AND b.IsPseudo <> 1 AND DATEDIFF(DAY,a.Date,DATEADD(YEAR,-1,@CurrentBusinessDate))=0),0)

UPDATE  RptManagerReport
SET		CurrentDay  = @TotalRooms,
		CurrentMonth= @TotalRooms*@MONTH,
		CurrentYear = @TotalRooms*@YEAR,
		LastDay		= @TotalRooms1,
		LastMonth	= @TotalRooms1*@LastMonth,
		LastYear	= @TotalRooms1*@LastYear
WHERE   Code = 1 

-- Get OOO

SET @CurrentDayOOO	= ISNULL((SELECT COUNT(DISTINCT RoomID) 
							  FROM BusinessBlock  WITH (NOLOCK)
							  WHERE OOOStatus = 1 
							  AND RoomID > 0
							  AND DATEDIFF(DAY,FROMDateOOO,@BusinessDate-1)>=0 
							  AND DATEDIFF(DAY,@BusinessDate-1,ToDateOOO)>=0), 0)

SET @CurrentMonthOOO= ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 1 
							  AND RoomID > 0
							  AND (DATEDIFF(MONTH, FROMDateOOO, @BusinessDate-1)= 0 OR DATEDIFF(MONTH,ToDateOOO, @BusinessDate-1)=0) 
							  AND (DATEDIFF(DAY, FROMDateOOO, @BusinessDate-1) >=0 OR DATEDIFF(DAY, ToDateOOO, @BusinessDate-1) >= 0)), 0)

SET @CurrentYearOOO = ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock  WITH (NOLOCK)
							  WHERE OOOStatus = 1 
							  AND RoomID > 0
							  AND (DATEDIFF(YEAR, FROMDateOOO,@BusinessDate-1)=0 OR DATEDIFF(YEAR,@BusinessDate-1,ToDateOOO)=0) 
							  AND (DATEDIFF(DAY,FROMDateOOO, @BusinessDate-1) >=0 OR DATEDIFF(DAY,ToDateOOO,@BusinessDate-1) >= 0)), 0)

SET @LastDayOOO		= ISNULL((SELECT COUNT(DISTINCT RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 1 
							  AND RoomID>0
							  AND DATEDIFF(DAY,FROMDateOOO,@LastBusinessDate-1)>=0 
							  AND DATEDIFF(DAY,@LastBusinessDate-1,ToDateOOO)>=0),0)

SET @LastMonthOOO	= ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 1 
							  AND RoomID > 0
							  AND (DATEDIFF(MONTH, FROMDateOOO,@LastBusinessDate-1)=0 OR DATEDIFF(MONTH, ToDateOOO, @LastBusinessDate-1)=0) 
							  AND (DATEDIFF(DAY,FROMDateOOO, @LastBusinessDate-1) >=0 OR DATEDIFF(DAY,ToDateOOO,@LastBusinessDate-1) >= 0)), 0)

SET @LastYearOOO	= ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 1 
							  AND RoomID > 0
							  AND (DATEDIFF(YEAR, FROMDateOOO, @LastBusinessDate-1)=0 OR DATEDIFF(YEAR,ToDateOOO, @LastBusinessDate-1)=0) 
							  AND (DATEDIFF(DAY,FROMDateOOO, @LastBusinessDate-1) >=0 OR DATEDIFF(DAY,ToDateOOO,@LastBusinessDate-1) >= 0)), 0)

--2.Rooms Occupied - Number of rooms In-House with a Front Office status of OCC

UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0) ,
						 --  + @CurrentDayOOO,		

		CurrentMonth= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1					  
							  AND DATEDIFF(MONTH,c.RateDate, @BusinessDate) = 0 --OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate) = 0) 
							  AND DATEDIFF(DAY,c.RateDate,@BusinessDate-1) >=0 --OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate) >= 0)), 0),
							  ),0),
							--+ @CurrentMonthOOO,
							/*
		CurrentMonth= 	IsNull((SELECT SUM(NoOfRoom*NoOfNight)
								FROM Profile a WITH (NOLOCK) , Nationality b WITH (NOLOCK) ,  Reservation c WITH (NOLOCK), ReservationRate r WITH (NOLOCK), 
								Roomtype d WITH (NOLOCK)
								WHERE a.NationalityID = b.ID AND 
								c.ID = r.ReservationID
								AND a.ID = c.ProfileIndividualID
								AND ReservationNo > 0
								AND c.RoomTypeID = d.ID
								AND c.Status IN (0,1,2,5,6) 
								AND c.ArrivalDate <> c.DepartureDate
								AND DATEDIFF(MONTH,r.RateDate, @BusinessDate) = 0 
								AND DATEDIFF(DAY,r.RateDate,@BusinessDate) >=0 	
								),0),	
			*/
		CurrentYear =  ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,c.RateDate, @BusinessDate-1) = 0 --OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate) = 0) 
							  AND DATEDIFF(DAY,c.RateDate,@BusinessDate-1) >=0 --OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate) >= 0)), 0)
							  ),0) ,
							--+ @CurrentYearOOO,

		LastDay		= ISNULL((SELECT  COUNT(a.id) 
							  FROM	  Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE	  a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),
						--+ @LastDayOOO,

		LastMonth	= ISNULL((SELECT COUNT(a.id) 
							  FROM	  Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE	  a.RoomTypeID = b.ID AND c.ReservationID = a.ID
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(MONTH,c.RateDate, @LastBusinessDate-1) = 0 --OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,c.RateDate,@LastBusinessDate-1) > = 0 --OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0)
							),0),
							--+ @LastMonthOOO,

		LastYear	= ISNULL((SELECT COUNT(a.id) 
							  FROM	  Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE	  a.RoomTypeID = b.ID AND c.ReservationID = a.ID
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 --OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 --OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
							 ),0)
							-- + @LastYearOOO
WHERE	Code = 2

--3.Total Rooms in Hotel minus OOO Rooms - Rooms Number of Physical Rooms in the Hotel minus OOO Rooms
UPDATE  RptManagerReport
SET		CurrentDay  = @TotalRooms 
					- @CurrentDayOOO,

		CurrentMonth= (@TotalRooms * @MONTH)
					- @CurrentMonthOOO,

		CurrentYear = (@TotalRooms * @YEAR)
					 - @CurrentYearOOO,

		LastDay		= @TotalRooms1 
				- @LastDayOOO,

		LastMonth	= (@TotalRooms1 * @LastMonth)
					- @LastMonthOOO,

		LastYear	= (@TotalRooms1 * @LastYear)
					- @LastYearOOO
WHERE   Code = 3 
--4.Available Rooms - ''Total Rooms in Hotel'', minus ''Rooms Occupied''
UPDATE  RptManagerReport
SET		CurrentDay  = ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) -- TotalRoom
					- ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),0),-- Room OCC
							 
		CurrentMonth= ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0),

		CurrentYear = ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0),

		LastDay		= ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0),

		LastMonth	= ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0),

		LastYear	= ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0)
WHERE   Code = 4 
--5.Available Rooms Minus OOO Rooms -  ''Total Rooms in Hotel'', minus ''Rooms Occupied'', minus Out of Order Rooms
UPDATE  RptManagerReport
SET		CurrentDay  = ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),0)
					- @CurrentDayOOO,				
							 
		CurrentMonth= ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0)
					- @CurrentMonthOOO,

		CurrentYear = ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0)
					- @CurrentYearOOO,

		LastDay		= ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0)
					- @LastDayOOO,
					
		LastMonth	= ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0)
					- @LastMonthOOO,

		LastYear	= ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) 
					- ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0)
					- @LastYearOOO
WHERE   Code = 5 
--6.Complimentary Rooms -Number of Rooms In-House that have a rate code marked as Complimentary.  Complimentary Reservations are determined by the Rate Code on the Reservation.  The Rate Code must have been configured as "Complimentary" by selecting the checkbox on the Rate Header
UPDATE  RptManagerReport
SET		CurrentDay  = ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							 
							  AND a.MainGuest = 1 AND c.MarketID=m.ID AND ( m.MarketTypeID = 1) --  m.GroupType = 3--(m.MarketTypeID = 18) 	
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
--							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),
							 
		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK),Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1) --(m.MarketTypeID = 18) 						  
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
--							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear = ISNULL((SELECT SUM(a.NoOfRoom) --COUNT(DISTINCT d.ReservationID*a.NoOfRoom)
							 FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1) --(m.MarketTypeID = 18) 	
							  AND a.status in (1,2,6)
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),							  

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							  
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1) --(m.MarketTypeID = 18) 
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
--							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND m.GroupType = 3--(m.MarketTypeID = 18) 								  
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
--							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 1)--(m.MarketTypeID = 18) 							  
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
--							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 6 

--7.House Use Rooms - Number of Rooms where the arrival date and departure date are equal to today.
UPDATE  RptManagerReport
SET		CurrentDay  = ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15)
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6,8)
							--AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0 ), 0),
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),
							 
		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15)						  
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
						--	  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear = ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15)
							  AND a.status in (1,2,6)
							  AND b.IsPseudo <> 1
					--		  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							  
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15)
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
						--	  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15)						  
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
						--	  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), Market m WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1 AND a.MarketID=m.ID AND ( m.MarketTypeID = 15)							  
							  AND b.IsPseudo <> 1
							  AND a.status in (1,2,6)
						--	  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 7

--8.Room Occupied minus Comp AND House Use - Number of Rooms In-House with a Front Office status of OCC, minus any Complimentary and House Use Rooms.  Complimentary & House Use Reservations are determined by the Rate Code on the Reservation.  The Rate code must have been configured as either "Complimentary" or "House Use" by selecting the check boxes on the Rate Header.

UPDATE  RptManagerReport
SET		CurrentDay  =	ISNULL((SELECT Currentday FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT SUM(Currentday) FROM RptManagerReport WHERE Code IN (6,7)),0), 	
							 
		CurrentMonth =	ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT SUM(CurrentMonth) FROM RptManagerReport WHERE Code IN (6,7)),0),

		CurrentYear =	ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT SUM(CurrentYear) FROM RptManagerReport WHERE Code IN (6,7)),0),

		LastDay		=	ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT SUM(LastDay) FROM RptManagerReport WHERE Code IN (6,7)),0),
					
		LastMonth	=	ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT SUM(LastMonth) FROM RptManagerReport WHERE Code IN (6,7)),0),

		LastYear	=	ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT SUM(LastYear) FROM RptManagerReport WHERE Code IN (6,7)),0)
WHERE Code = 8

--9.Room Occupied minus House Use - Number of Rooms In-House with a Front Office status of OCC, minus any House Use Rooms.  House Use Reservations are determined by the Rate Code on the Reservation.  The Rate code must have been configured as  "House Use" by selecting the checkbox on the Rate Header.

UPDATE  RptManagerReport
SET		CurrentDay  =	ISNULL((SELECT Currentday FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT Currentday FROM RptManagerReport WHERE Code=7),0), 	
							 
		CurrentMonth =	ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=7),0),

		CurrentYear =	ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=7),0),

		LastDay		=	ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=7),0),

		LastMonth	=	ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=7),0),

		LastYear	=	ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=7),0)
WHERE Code = 9

--10.Room Occupied minus Comp - Number of rooms In-House with a Front Office status of OCC minus any Complimentary Rooms.  Comlimentary Reservations are determined by the Rate Code on the Reservation.  The Rate Code must have been configured as "Complimentary" by selecting the checkbox on the Rate Header.
UPDATE  RptManagerReport
SET		CurrentDay  =	ISNULL((SELECT Currentday FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT Currentday FROM RptManagerReport WHERE Code=6),0), 	
							 
		CurrentMonth =	ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=6),0),

		CurrentYear =	ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=6),0),

		LastDay		=	ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=6),0),
					
		LastMonth	=	ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=6),0),

		LastYear	=	ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0) -
						ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=6),0)

WHERE Code = 10

--11.Day Use Room - Number of Rooms where the arrival date and departure date are equal to today.
UPDATE  RptManagerReport
SET		CurrentDay  = ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND a.status NOT IN (3,4,7)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate) =0), 0),
							 
		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM	Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
								  AND a.MainGuest = 1							  
								  AND b.IsPseudo <> 1
								  AND a.status NOT IN (3,4,7)
								  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
								  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
								  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear = ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
								  AND a.MainGuest = 1
								  AND a.status NOT IN (3,4,7)
								  AND b.IsPseudo <> 1
								  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
								  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
								  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							  
								  AND a.MainGuest = 1
								  AND b.IsPseudo <> 1
								  AND a.status NOT IN (3,4,7)
								  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
								  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
								  AND a.MainGuest = 1							  
								  AND b.IsPseudo <> 1
								  AND a.status NOT IN (3,4,7)
								  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
								  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
								  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
								  AND a.MainGuest = 1							  
								  AND b.IsPseudo <> 1
								  AND a.status NOT IN (3,4,7)
								  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) = 0
								  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
								  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 11

--12.Out of Order Rooms - Number of Rooms marked as Out of Order for today

UPDATE  RptManagerReport
SET		CurrentDay  = @CurrentDayOOO,				
							 
		CurrentMonth= @CurrentMonthOOO,

		CurrentYear = @CurrentYearOOO,

		LastDay		= @LastDayOOO,
					
		LastMonth	= @LastMonthOOO,

		LastYear	= @LastYearOOO

WHERE Code = 12 


--13.Out of Service Rooms - Number of Rooms marked as Out of Service for today
UPDATE  RptManagerReport
SET		CurrentDay  = ISNULL((SELECT COUNT(DISTINCT RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 2 
							  AND RoomID > 0
							  AND DATEDIFF(DAY,FROMDateOOO,@BusinessDate-1)>=0 
							  AND DATEDIFF(DAY,@BusinessDate-1,ToDateOOO)>=0), 0),				
							 
		CurrentMonth= ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 2 
							  AND RoomID > 0
							  AND (DATEDIFF(MONTH, FROMDateOOO, @BusinessDate-1)= 0 OR DATEDIFF(MONTH,ToDateOOO, @BusinessDate-1)=0) 
							  AND (DATEDIFF(DAY, FROMDateOOO, @BusinessDate-1) >=0 OR DATEDIFF(DAY, ToDateOOO, @BusinessDate-1) >= 0)), 0),

		CurrentYear = ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK) 
							  WHERE OOOStatus = 2 
							  AND RoomID > 0
							  AND (DATEDIFF(YEAR, FROMDateOOO,@BusinessDate-1)=0 OR DATEDIFF(YEAR,@BusinessDate-1,ToDateOOO)=0) 
							  AND (DATEDIFF(DAY,FROMDateOOO, @BusinessDate-1) >=0 OR DATEDIFF(DAY,ToDateOOO,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(DISTINCT RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 2 
							  AND RoomID>0
							  AND DATEDIFF(DAY,FROMDateOOO,@LastBusinessDate-1)>=0 
							  AND DATEDIFF(DAY,@LastBusinessDate-1,ToDateOOO)>=0),0),
					
		LastMonth	= ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 2 
							  AND RoomID > 0
							  AND (DATEDIFF(MONTH, FROMDateOOO,@LastBusinessDate-1)=0 OR DATEDIFF(MONTH, ToDateOOO, @LastBusinessDate-1)=0) 
							  AND (DATEDIFF(DAY,FROMDateOOO, @LastBusinessDate-1) >=0 OR DATEDIFF(DAY,ToDateOOO,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT DISTINCT COUNT(RoomID) 
							  FROM BusinessBlock WITH (NOLOCK)
							  WHERE OOOStatus = 2 
							  AND RoomID > 0
							  AND (DATEDIFF(YEAR, FROMDateOOO, @LastBusinessDate-1)=0 OR DATEDIFF(YEAR,ToDateOOO, @LastBusinessDate-1)=0) 
							  AND (DATEDIFF(DAY,FROMDateOOO, @LastBusinessDate-1) >=0 OR DATEDIFF(DAY,ToDateOOO,@LastBusinessDate-1) >= 0)), 0)
WHERE Code = 13 



--14.Adults In-House - Number of Adults for In House Reservations.  Determined by all reservations with a status of "Checked In" when the Business Date is rolled.  Does not include Day Use Reservations.

UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)							 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- Not Day-Use Room
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1	
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 14
--15.Children In-House - Number of Children for Rooms In House.  Does not include Children in Day Use rooms.

UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 15

--16.Total Persons In-House - Number of Adults and Children for Rooms In-House.  Does not include Adults and Children in Day Use Rooms.

UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=14),0) -- Total A
					+ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=15),0),-- Total C					

		CurrentMonth= ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=14),0) -- Total A
					+ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=15),0),-- Total C	

		CurrentYear = ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=14),0) -- Total A
					+ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=15),0),-- Total C

		LastDay		= ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=14),0) -- Total A
					+ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=15),0),-- Total C

		LastMonth	= ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=14),0) -- Total A
					+ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=15),0),-- Total C

		LastYear	= ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=14),0) -- Total A
					+ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=15),0)-- Total C
WHERE Code = 16


--17.Individual Persons In-House - Number of Adults and Children for Rooms In-House with no Block code attached to the reservation.  Does not include Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 17
--18.Block Persons In-House -  Number of Adults and Children for In House Rooms that have a Block code attached.  Does not include Persons in Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1 
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 18


--19.Member Persons In-House - Number of Adults and Children for Rooms In-House with a Membership Number attached to the reservation.  Does not include Adults and Children in Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MemberType <> '''' AND a.MemberNo <> '''' 
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate -1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
						      FROM Reservation a WITH (NOLOCK), Roomtype b  WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.MemberType <> '''' AND a.MemberNo <> ''''
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.MemberType <> '''' AND a.MemberNo <> ''''
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MemberType <> '''' AND a.MemberNo <> ''''
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MemberType <> '''' AND a.MemberNo <> ''''
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.MemberType <> '''' AND a.MemberNo <> ''''
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 19
--20.VIP Persons In-House - Number of Adults and Children for Rooms In-House with a VIP code attached to the profile.  Does not include Profiles attached to Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.VIPID <> 0 
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.VIPID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.VIPID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.VIPID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.VIPID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.VIPID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 20
--21.Individual Rooms In-House - Number of Rooms that do not have a block code attached to the reservation.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0											  
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0							  
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0							  
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0							  
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
						      AND a.MainGuest = 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0						  
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.BusinessBlockID = 0 AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileGroupID = 0						  
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 21


--22.Block Rooms In-House - Number of In House Rooms that have a block code attached to the reservation.  Does not include Day Use Rooms.

UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
						      AND a.MainGuest = 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND (a.BusinessBlockID <> 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 22
--23.Source Rooms In-House -  Number of Rooms that have a Source profile attached to the reservation.  Does not include Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileSourceID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileSourceID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileSourceID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileSourceID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
						      AND a.MainGuest = 1
							  AND a.ProfileSourceID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileSourceID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 23
--24.Company Rooms In-House - Number of Rooms that have a Company Profile attached to the reservation.  Does not include Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileCompanyID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileCompanyID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileCompanyID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileCompanyID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
						      AND a.MainGuest = 1
							  AND a.ProfileCompanyID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileCompanyID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 24


--25.Travel Agent Rooms In-House - Number of Rooms that have a Travel Agent profile attached to the reservation.  Does not include Day Use Reservations
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileAgentID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileAgentID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileAgentID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileAgentID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate-1) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
						      AND a.MainGuest = 1
							  AND a.ProfileAgentID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileAgentID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate-1) >= 0), 0)
WHERE Code = 25

--26.Group Rooms In-House - Number of Rooms that have a Group profile attached to the reservation.  Does not include Day Use Rooms.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 							
							  AND a.status IN (1,2,6) 							  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileGroupID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileGroupID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileGroupID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)						  
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileGroupID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
						      AND a.MainGuest = 1
							  AND a.ProfileGroupID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.MainGuest = 1
							  AND a.ProfileGroupID <> 0
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- NOT INclude DU Rooms
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 26
--27.Block In-House - Number of Blocks where the current Business Date falls between the start date and end date of the Block Header.
UPDATE  RptManagerReport
SET		CurrentDay  = 0,											 
		CurrentMonth= 0,
		CurrentYear = 0,
		LastDay		= 0,					
		LastMonth	= 0,
		LastYear	= 0
WHERE Code = 27

--28.Birthday''s In-House - Number of Rooms with the Birthday field from the Profile equal to today
UPDATE  RptManagerReport

SET     CurrentDay	= ISNULL((SELECT DISTINCT COUNT(a.RoomID) 
						      FROM dbo.Reservation a WITH (NOLOCK), dbo.Roomtype b WITH (NOLOCK), dbo.ReservationRate c WITH (NOLOCK), dbo.Profile d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID AND a.ProfileIndividualID = d.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, d.DateOfBirth,''01/01/1900'') <> 0
							  AND DATEPART(DAY,d.DateOfBirth) = DATEPART(DAY, @BusinessDate-1) 
							  AND DATEPART(MONTH, d.DateOfBirth) = DATEPART(MONTH, @BusinessDate-1)
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth = ISNULL((SELECT DISTINCT COUNT(a.RoomID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Profile c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ProfileIndividualID = c.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, c.DateOfBirth,''01/01/1900'') <> 0
							  AND DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate-1) 
							  AND DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate-1)
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT DISTINCT COUNT(a.RoomID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Profile c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ProfileIndividualID = c.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, c.DateOfBirth,''01/01/1900'') <> 0
							  AND DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate) 
							  AND DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate) >= 0)), 0),

		LastDay		= ISNULL((SELECT DISTINCT COUNT(a.RoomID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), dbo.Profile d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID AND a.ProfileIndividualID = d.ID
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, d.DateOfBirth,''01/01/1900'') <> 0
							  AND DATEPART(DAY,d.DateOfBirth) = DATEPART(DAY, @BusinessDate) 
							  AND DATEPART(MONTH, d.DateOfBirth) = DATEPART(MONTH, @BusinessDate)
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT DISTINCT COUNT(a.RoomID) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Profile c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ProfileIndividualID = c.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, c.DateOfBirth,''01/01/1900'') <> 0
							  AND DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate) 
							  AND DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT DISTINCT COUNT(a.RoomID) 
						      FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Profile c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ProfileIndividualID = c.ID 							   
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, c.DateOfBirth,''01/01/1900'') <> 0
							  AND DATEPART(DAY,c.DateOfBirth) = DATEPART(DAY, @BusinessDate) 
							  AND DATEPART(MONTH, c.DateOfBirth) = DATEPART(MONTH, @BusinessDate)
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0)							  
WHERE Code = 28

--29.% Room Occupied - Number of ''Rooms Occupied'', divided by ''Total Rooms in Hotel'', multiplied by 100.
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,		

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END					

WHERE Code = 29


--30.% Room Occupied minus Comp AND House Use -  Number of ''Rooms Occupied'' minus Complimentary & House Use Reservations, divided by ''Total Rooms in Hotel'', multiplied by 100. Complimentary & House Use Reservations are determined by the Rate Code on the Reservation. The Rate code must have been configured as either "Complimentary" or "House Use" by selecting the checkboxes on the Rate Header.
UPDATE  RptManagerReport
SET     CurrentDay	=CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=8),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  
					
		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=8),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=8),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=8),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,			

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=8),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=8),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END						
WHERE Code = 30

--31.% Room Occupied minus Comp AND House Use AND OOO - Number of ''Rooms Occupied'' minus Complimentary and House Use Reservations and Out of Order Rooms, divided by ''Total Rooms in Hotel'', multiplied by 100. Complimentary & House Use Reservations are determined by the Rate Code on the Reservation. The Rate code must have been configured as either "Complimentary" or "House Use" by selecting the check boxes on the Rate Header.
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=8),0) - @CurrentDayOOO)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,			  

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=8),0) - @CurrentMonthOOO)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,						 			

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=8),0) - @CurrentYearOOO)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,					 					

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=8),0) - @LastDayOOO)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=8),0) - @LastMonthOOO)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  				

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=8),0) - @LastYearOOO)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END				 				
WHERE Code = 31


--32.% Room Occupied minus Comp - Number of ''Rooms Occupied'' minus Complimentary Reservations, divided by ''Total Rooms in Hotel'', multiplied by 100. Complimentary Reservations are determined by the Rate Code on the Reservation. The Rate Code must have been configured as "Complimentary" by selecting the checkbox on the Rate Header.
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=10),0)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,				  				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=10),0)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  		

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=10),0)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,					

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=10),0)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=10),0)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,		

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=10),0)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END					

WHERE Code = 32


--33.% Room Occupied minus House -  Number of ''Rooms Occupied'' minus House Use Reservations, divided by ''Total Rooms in Hotel'', multiplied by 100. House Use Reservations are determined by the Rate Code on the Reservation. The Rate code must have been configured as "House Use" by selecting the checkbox on the Rate Header.
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=9),0)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,								

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=9),0)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=9),0)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,					

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=9),0)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=9),0)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,				

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=9),0)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END					

WHERE Code = 33


--34.% Room Occupied minus Comp AND OOO - Number of ''Rooms Occupied'' minus Complimentary Reservations and Out of Order Rooms, divided by ''Total Rooms in Hotel'', multiplied by 100. C83.
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=10),0)-@CurrentDayOOO)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,					 				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=10),0)-@CurrentMonthOOO)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					 			

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=10),0)-@CurrentYearOOO)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,					 					

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=10),0)-@LastDayOOO)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  			

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=10),0)-@LastMonthOOO)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,								

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=10),0)-@LastYearOOO)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END					  		

WHERE Code = 34


--35.% Room Occupied minus House AND OOO - Number of ''Rooms Occupied'' minus House Use Reservations AND Out of Order Rooms, divided by ''Total Rooms in Hotel'', multiplied by 100. C46
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=9),0)-@CurrentDayOOO)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,			  				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=9),0)-@CurrentMonthOOO)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,									

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=9),0)-@CurrentYearOOO)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,					 					

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=9),0)-@LastDayOOO)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,								

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=9),0)-@LastMonthOOO)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					 			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=9),0)-@LastYearOOO)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END
WHERE Code = 35


--36.% Room Occupied minus OOO - Number of ''Rooms Occupied'' minus Out of Order Rooms, divided by ''Total Rooms in Hotel'', multiplied by 100.
UPDATE  RptManagerReport
SET     CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),0)-@CurrentDayOOO)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,
					
		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0)-@CurrentMonthOOO)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					
					  			  					
		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0)-@CurrentYearOOO)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100
					  END,	 				

		LastDay		= CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0)-@LastDayOOO)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  			

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0)-@LastMonthOOO)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100
					  END,					  		

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0)-@LastYearOOO)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1))*100
					  END				 		

WHERE Code = 36


--37.Arrival Rooms - Number of Rooms with an Arrival Date equal to today.  Includes Day Use Reservations.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.MainGuest = 1	
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7								  					  
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7		
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, a.ArrivalDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0)
WHERE	Code = 37


--38.Arrival Persons -  Number of Adults AND Children with an Arrival Date equal to today.  Includes Persons FROM Day Use Reservations
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID
							  AND a.MainGuest = 1	
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		CurrentYear =  ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID							  
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY, a.ArrivalDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0)
WHERE	Code = 38


--39.Deducted Arrival - Number of Rooms with an Arrival Date equal to today, AND the reservation type is configured to Deduct FROM Inventory.  C69.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1	
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID							 	
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND DATEDIFF(DAY, a.ArrivalDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0)
WHERE	Code = 39
--40.Non-Deduct Arrival - Number of Rooms with an Arrival Date equal to today, AND the reservation type is configured as non-deduct.  Reservation Types are configured in System Configuration>Reservations>Codes>Reservation Types.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1	
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 0
							  AND DATEDIFF(DAY,a.ArrivalDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID							  	
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 0
							  AND DATEDIFF(DAY, a.ArrivalDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0), 0)
WHERE	Code = 40
--41.Walk-In Rooms - Number of Rooms WHERE the Walk-In button was used to make the reservation.  Will include Walk In Rooms for Day Use.  C15
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1	
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND DATEDIFF(DAY,a.ArrivalDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),							  

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID						  
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND DATEDIFF(DAY, a.ArrivalDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0)
WHERE	Code = 41
--42.Walk-in Persons - Number of Adults AND Children WHERE the Walk-In button was used to make the reservation.  Will include the Adults AND Children in a Walk In Reservation for a Day Use reservation
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1	
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND DATEDIFF(DAY,a.ArrivalDate, @BusinessDate-1) =0), 0),

		CurrentMonth= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),							  

		CurrentYear =  ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID						  	
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND DATEDIFF(DAY, a.ArrivalDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationType c WITH (NOLOCK), dbo.Market d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.ReservationTypeID = c.ID AND a.MarketID = d.ID
							  AND a.MainGuest = 1
							  AND a.status <> 4 AND a.status <> 3 AND a.Status <> 7	
							  AND b.IsPseudo <> 1
							  AND c.Deduct = 1
							  AND (a.IsWalkIn = 1 OR d.GroupType = 4)
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0)
WHERE	Code = 42


--43.Extended Stay Rooms - Number of Rooms In-House WHERE the original departure date is equal to current Business date
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @BusinessDate-1) =0
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a, Roomtype b 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @BusinessDate-1) =0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a, Roomtype b 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @BusinessDate-1) =0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT COUNT(a.ID) FROM Reservation a, Roomtype b , ReservationRate c
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @LastBusinessDate) =0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT COUNT(a.ID) FROM Reservation a, Roomtype b 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @LastBusinessDate) =0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT COUNT(a.ID) FROM Reservation a, Roomtype b 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @LastBusinessDate) =0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE	Code = 43
--44.Extended Stay Persons -  Number of Adults AND Children In-House WHERE an original departure date equal to the current Business date
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @BusinessDate-1) =0
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0
							  ), 0),								

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @BusinessDate-1) =0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @BusinessDate-1) =0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @LastBusinessDate) =0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @LastBusinessDate) =0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, a.DepartureDate) >=0
							  AND DATEDIFF(DAY,a.OriginalDepartureDate, @LastBusinessDate) =0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE	Code = 44
--45.Departure Rooms - Number of Rooms with a Departure Date equal to today.Includes Day Use Rooms
UPDATE RptManagerReport SET 

		CurrentDay =	ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation a WITH (NOLOCK), ReservationType b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND a.MainGuest=1
								AND a.Status NOT IN (3,4,7)
								AND b.Deduct=1 	
								AND c.IsPseudo <> 1				
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID 								
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1	
								AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0 
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0),0),

		CurrentYear =  ISNULL((	SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1	
								AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0),0),

		LastDay =		ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation a WITH (NOLOCK), ReservationType b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND a.MainGuest=1
								AND a.Status NOT IN (3,4,7)
								AND b.Deduct=1 	
								AND c.IsPseudo <> 1				
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),


		LastMonth =		ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID 								
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1	
								AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate)=0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0),0),

		LastYear =		ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1		
								AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0),0)
								
WHERE Code = 45 
--46 Departure Persons - Number of Adults AND Children with a Departure Date equal to today.  Includes Adults AND Children in Day Use Rooms.
UPDATE RptManagerReport SET 

		CurrentDay =	ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
								FROM Reservation a WITH (NOLOCK), ReservationType b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND a.MainGuest=1
								AND a.Status NOT IN (3,4,7)
								AND b.Deduct=1 	
								AND c.IsPseudo <> 1			
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID 								
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1	
								AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0 
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0),0),

		CurrentYear =  ISNULL((	SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1		
								AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0),0),

		LastDay =		ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
								FROM Reservation a WITH (NOLOCK), ReservationType b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND a.MainGuest=1
								AND a.Status NOT IN (3,4,7)
								AND b.Deduct=1 	
								AND c.IsPseudo <> 1			
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID 								
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1	
								AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate)=0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0),0),

		LastYear =		ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.ReservationTypeID = b.ID AND a.RoomTypeID=c.ID
								AND c.IsPseudo<>1
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7)
								AND c.IsPseudo <> 1	
								AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0),0)
				
WHERE Code = 46 
--47 Early Departure Rooms - Number of checked out rooms with an original departure date greater than the current Business Date
UPDATE RptManagerReport SET 

		CurrentDay = 	ISNULL((SELECT ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (2)
								AND a.MainGuest = 1
								AND c.IsPseudo <> 1		
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0								
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK) 
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (2)
								AND a.MainGuest=1 
								AND c.IsPseudo<>1								
								AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0),

		CurrentYear =  	ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0),

		LastDay =  		ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1		
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =  	ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0),

		LastYear =		ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0)
								
WHERE Code = 47 


---48.Early Departure Persons - Number of Adults and Children for checked out rooms with an original departure date greater than the current Business Date.
UPDATE RptManagerReport SET 
		CurrentDay = 	ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND a.MainGuest = 1
								AND c.IsPseudo <> 1								
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0								
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK) 
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND a.MainGuest=1 
								AND c.IsPseudo<>1									
								AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0),

		CurrentYear =  	ISNULL((SELECT  SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0),

		LastDay =  		ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1							
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =  	ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0),
								
		LastYear =		ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1		
								AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)>=0
								AND DATEDIFF(day,a.OriginalDepartureDate, a.DepartureDate)< 0),0)
WHERE Code = 48

--49.Individual Departure Rooms - Number of Rooms with a Departure Date equal to today and there is not a Block code attached to the room.  Includes Day Use Rooms.
UPDATE RptManagerReport SET 
		CurrentDay =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate)=0),0),

		CurrentMonth =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1		
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),


		CurrentYear =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1		
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),

		LastDay =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1		
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0),

		LastYear =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1		
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 49 
--50.Individual Departure Persons - Number of Adults and Children with a Departure Date equal to today and there is not a Block code attached to the reservation.  Includes Adults and Children in Day Use Rooms.
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								--AND e.GroupType NOT IN (1,2,3)--individual
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),


		CurrentYear =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),

		LastDay =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0),

		LastYear =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 50 


--51.Individual Member Departure Rooms - Number of Rooms with a Departure Date equal to today that have a Membership number attached to the reservation and there is not a block code attached to the Reservation.  Includes Day Use Rooms.
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),


		CurrentYear =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),

		LastDay =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0),

		LastYear =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1		
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 51 
--52.Individual Member Departure Persons - Number of Adults and Children with a Departure Date equal to today that have a Membership number attached to the reservation and there is no block code attached to the Reservation.  Includes Adults and Children on Day Use Reservations
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),


		CurrentYear =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),

		LastDay =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0),

		LastYear =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1	
								AND a.ProfileAgentID = 0 AND a.ProfileCompanyID =0
								AND	DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 52 


--53.% Individual Member Departure - Number of Rooms with a Membership number attached to the reservation (and no block code on the reservation) that have a Departure Date equal to today, divided by the Total Number of Rooms with a  Departure Date equal to today. Multiplied by 100.
UPDATE RptManagerReport set 
	    CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=49),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=51),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=49),1))*100 
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=49),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=51),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=49),1))*100 
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=49),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=51),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=49),1))*100 
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=49),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=51),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=49),1))*100 
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=49),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=51),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=49),1))*100 
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=49),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=51),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=49),1))*100 
						END
					
WHERE Code = 53
--54.Member Departure Rooms - Number of Rooms with a Departure Date equal to today and a Membership number attached to the reservation.  Includes Day Use Rooms
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1										
								AND	DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),


		CurrentYear =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),

		LastDay =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1								
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0),

		LastYear =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)

WHERE Code = 54 
--55.Member Departure Persons - Number of Adults and Children with a Departure Date equal to today and a Membership number attached to the reservation.  Includes Adults and Children in Day Use Reservations.
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0),0),

		CurrentMonth =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),


		CurrentYear =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0), 0),

		LastDay =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0),

		LastYear =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), Roomtype c  WITH (NOLOCK), Market e WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID AND a.MarketID=e.ID
								AND c.IsPseudo<>1  
								AND a.MemberType <> '''' AND a.MemberNo <> ''''
								AND a.MainGuest=1 
								AND a.Status NOT IN (3,4,7) 
								AND b.Deduct=1 
								AND c.IsPseudo<>1									
								AND	DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0 
								AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 55 
--56.% Member Departure - Number of Rooms with a Membership number attached to the reservation that have a Departure Date equal to today, divided by total Number of Rooms with a Departure Date equal to today multiplied by 100
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=54),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=45),1))*100 
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=54),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=45),1))*100 
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=54),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=45),1))*100 
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=54),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=45),1))*100 
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=54),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=45),1))*100 
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=54),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=45),1))*100 
						END
WHERE Code = 56 
--57.No Show Rooms - Number of Rooms with a Reservation Status of No Show.
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE   a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1						
								AND DATEDIFF(MONTH,a.ArrivalDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1) >=0),0),

		CurrentYear =   ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1						
								AND DATEDIFF(YEAR,a.ArrivalDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1) >=0),0),

		LastDay =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE   a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1						
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate-1)=0),0),

		LastMonth =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(MONTH,a.ArrivalDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate-1) >=0),0),

		LastYear =		ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.ArrivalDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate-1) >=0),0)
WHERE Code = 57 

--58 No Show Persons -  Number of Adults and Children with a Reservation Status of No Show.
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE   a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1						
								AND DATEDIFF(MONTH,a.ArrivalDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1) >=0),0),

		CurrentYear =   ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1						
								AND DATEDIFF(YEAR,a.ArrivalDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1) >=0),0),

		LastDay =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE   a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate-1)=0),0),

		LastMonth =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(MONTH,a.ArrivalDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate-1) >=0),0),

		LastYear =		ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.ArrivalDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate-1) >=0),0)
WHERE Code = 58 


--59.Cancel Reservation for today - Number of Reservations that were cancelled on current Business Date, that had an arrival date equal to today.
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(day,d.CancellationDate,@CurrentBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,d.CancellationDate,@CurrentBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)>=0),0),

		CurrentYear =   ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,d.CancellationDate,@CurrentBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)>=0),0),

		LastDay =		ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(day,d.CancellationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(MONTH,d.CancellationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate)>=0),0),

		LastYear =		ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,d.CancellationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate)>=0),0)
WHERE Code = 59


--60.Late Cancellations for Today - Number of Reservations that were cancelled today, with an arrival date equal to today
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(day,d.CancellationDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(MONTH,d.CancellationDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)>=0),0),

		CurrentYear =   ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,d.CancellationDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.ArrivalDate,@BusinessDate-1)>=0),0),

		LastDay =		ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(day,d.CancellationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,d.CancellationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate)>=0),0),

		LastYear =		ISNULL((SELECT COUNT(DISTINCT a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK), dbo.ReservationCancellation d  WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID AND a.ID =d.ReservationID
								AND a.Status = 3
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,d.CancellationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ArrivalDate,@LastBusinessDate)>=0),0)
WHERE Code = 60


--61 Reservation Made Today -  Number of Reservations that were created today for any date

UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID								
								AND b.Deduct=1				
								AND c.IsPseudo<>1
								AND DATEDIFF(day,a.ReservationDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID								
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(MONTH,a.ReservationDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.ReservationDate,@BusinessDate-1)>=0),0),

		CurrentYear =   ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID								
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.ReservationDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.ReservationDate,@BusinessDate-1)>=0),0),

		LastDay =		ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 								
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1				
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,a.ReservationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate)>=0),0),

		LastYear =		ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.ReservationDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate)>=0),0)
WHERE Code = 61


--62.Cancellations made Today - Number of Reservations that were cancelled on current Business Date, for any date

UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID								
								AND b.Deduct=1		
								AND a.Status = 3		
								AND c.IsPseudo<>1								
								AND DATEDIFF(day,a.UpdateDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID								
								AND b.Deduct=1	
								AND a.Status = 3			
								AND c.IsPseudo<>1	
								AND DATEDIFF(MONTH,a.UpdateDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.UpdateDate,@BusinessDate-1)>=0),0),

		CurrentYear =   ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID								
								AND b.Deduct=1	
								AND a.Status = 3				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.UpdateDate,@BusinessDate-1)=0	
								AND DATEDIFF(day,a.UpdateDate,@BusinessDate-1)>=0),0),

		LastDay =		ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 								
								AND b.Deduct=1	
								AND a.Status = 3				
								AND c.IsPseudo<>1	
								AND DATEDIFF(day,a.UpdateDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.UpdateDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1	
								AND a.Status = 3				
								AND c.IsPseudo<>1	
								AND DATEDIFF(MONTH,a.UpdateDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.UpdateDate,@LastBusinessDate)>=0),0),

		LastYear =		ISNULL((SELECT COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1	
								AND a.Status = 3				
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.UpdateDate,@LastBusinessDate)=0	
								AND DATEDIFF(day,a.UpdateDate,@LastBusinessDate)>=0),0)
WHERE Code = 62
--63.Room Nights Reserved Today - Total number of nights from all Reservations Made Today
UPDATE RptManagerReport SET 
		CurrentDay =	ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), 
									 ReservationType as b WITH (NOLOCK), 
									 RoomType c WITH (NOLOCK)
								WHERE  a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID
									AND b.Deduct=1 
									AND a.MainGuest=1															
									AND c.IsPseudo<>1						
									AND DATEDIFF(day,a.ReservationDate,@BusinessDate-1)=0),0),

		CurrentMonth =  ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1								
								AND c.IsPseudo<>1							
								AND DATEDIFF(MONTH,a.ReservationDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.ReservationDate,@BusinessDate-1) >=0),0),

		CurrentYear =   ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1								
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.ReservationDate,@BusinessDate-1)=0
								AND DATEDIFF(day,a.ReservationDate,@BusinessDate-1) >=0),0),

		LastDay =		ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE   a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1								
								AND c.IsPseudo<>1							
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate)=0),0),

		LastMonth =		ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1
								AND a.Status =7
								AND c.IsPseudo<>1							
								AND DATEDIFF(MONTH,a.ReservationDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate) >=0),0),

		LastYear =		ISNULL((SELECT SUM(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID = c.ID AND a.ReservationTypeID = b.ID 
								AND b.Deduct=1 
								AND a.MainGuest=1								
								AND c.IsPseudo<>1						
								AND DATEDIFF(YEAR,a.ReservationDate,@LastBusinessDate)=0
								AND DATEDIFF(day,a.ReservationDate,@LastBusinessDate) >=0),0)
WHERE Code = 63



----64.Today’s Demand - Number of room Turnaways for todays date plus Number of Rooms Occupied In-House today.

UPDATE RptManagerReport set 
		CurrentDay = 0,

		CurrentMonth = 0,

		CurrentYear = 0,

		LastDay =  0,

		LastMonth =  0,

		LastYear =  0

WHERE Code = 64 


--65.Clean Rooms - Number of Rooms that have a Housekeeping Status of CL
UPDATE RptManagerReport SET 
		CurrentDay =	ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID
								AND c.IsPseudo <> 1 							
								AND (b.NewValue = ''4'')						
								AND DATEDIFF(DAY,b.ChangeDate,@BusinessDate-1) = 0),0),

		CurrentMonth =  ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID							
								AND (b.NewValue = ''4'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(MONTH,b.ChangeDate,@BusinessDate-1)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@BusinessDate-1) >= 0),0),

		CurrentYear =   ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID								
								AND (b.NewValue = ''4'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(YEAR,b.ChangeDate,@BusinessDate-1)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@BusinessDate-1) >= 0),0),

		LastDay =		ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID								
								AND (b.NewValue = ''4'')
								AND c.IsPseudo <> 1 					
								AND DATEDIFF(DAY,b.ChangeDate,@LastBusinessDate) = 0),0),

		LastMonth =		ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo	AND a.RoomTypeID = c.ID							
								AND (b.NewValue = ''4'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(MONTH,b.ChangeDate,@LastBusinessDate)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@LastBusinessDate) >= 0),0),

		LastYear =		ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID								
								AND (b.NewValue = ''4'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(YEAR,b.ChangeDate,@LastBusinessDate)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@LastBusinessDate) >= 0),0)
WHERE Code = 65


---66.Dirty Rooms - Number of Rooms that have a Housekeeping Status of DI.
UPDATE RptManagerReport SET 
		CurrentDay =	ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID
								AND c.IsPseudo <> 1 								
								AND (b.NewValue = ''2'')						
								AND DATEDIFF(DAY,b.ChangeDate,@BusinessDate-1) = 0),0),

		CurrentMonth =  ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID							
								AND (b.NewValue = ''2'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(MONTH,b.ChangeDate,@BusinessDate-1)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@BusinessDate-1) >= 0),0),

		CurrentYear =   ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID								
								AND (b.NewValue = ''2'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(YEAR,b.ChangeDate,@BusinessDate-1)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@BusinessDate-1) >= 0),0),

		LastDay =		ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID								
								AND (b.NewValue = ''2'')
								AND c.IsPseudo <> 1 					
								AND DATEDIFF(DAY,b.ChangeDate,@LastBusinessDate) = 0),0),

		LastMonth =		ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo	AND a.RoomTypeID = c.ID							
								AND (b.NewValue = ''2'')
								AND c.IsPseudo <> 1
								AND DATEDIFF(MONTH,b.ChangeDate,@LastBusinessDate)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@LastBusinessDate) >= 0),0),

		LastYear =		ISNULL((SELECT COUNT(b.ID) 
								FROM dbo.Room a WITH (NOLOCK), 
									dbo.RoomStatusHistory b WITH (NOLOCK), 
									dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomNo = b.RoomNo AND a.RoomTypeID = c.ID								
								AND (b.NewValue = ''2'')
								AND c.IsPseudo <> 1 
								AND DATEDIFF(YEAR,b.ChangeDate,@LastBusinessDate)=0						
								AND DATEDIFF(DAY,b.ChangeDate,@LastBusinessDate) >= 0),0)
WHERE Code = 66


--67.Double As Single - Number of Rooms where the room has ''Occupancy Max'' configured as greater than 1, and Number of Persons In House for that Room is 1.  The ''Occupancy Max'' value is configured on each Room in System Configuration>Reservations>Rooms>Occupancy Max field.  The ''Rooms Occupied'' does not include Day Use Reservations.

--declare @DoubleAsSingle int
--set @DoubleAsSingle =(SELECT count(a.ID) FROM Room as a, RoomTYpe as b 
--					  WHERE a.OccupancyMax>1 AND a.RoomTypeID=b.ID AND b.IsPseudo<>1 AND a.HKPersons=1) 
--
--UPDATE RptManagerReport set 
--		CurrentDay = @DoubleAsSingle,        
--
--		CurrentMonth =  @DoubleAsSingle,
--
--		CurrentYear =  @DoubleAsSingle,
--
--		LastDay =  0,
--
--		LastMonth =  0,
--
--		LastYear =  0
--WHERE Code = 67

UPDATE RptManagerReport  
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), dbo.Room d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID AND c.RoomID = d.ID
							  AND a.MainGuest = 1
							  AND a.ReservationNo > 0
							  AND a.status IN (1,2,6)							 
							  AND b.IsPseudo =0
							  AND (c.NoOfAdult + c.NoOfChild + c.NoOfChild1 + c.NoOfChild2) = 1 AND d.OccupancyMax > 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Room c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.RoomID = c.ID
							  AND a.MainGuest = 1
							  AND a.ReservationNo > 0
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo =0
							  AND (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) = 1 AND c.OccupancyMax > 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0 
							  OR DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) <= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Room c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.RoomID = c.ID
							  AND a.MainGuest = 1
							  AND a.ReservationNo > 0
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo =0
							  AND (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) = 1 AND c.OccupancyMax > 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0 -- Not Day-Use Room
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0 
							  OR DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 AND DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) <= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK), dbo.Room d WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID AND c.RoomID = d.ID
							  AND a.MainGuest = 1
							  AND a.ReservationNo > 0
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo =0
							  AND (c.NoOfAdult + c.NoOfChild + c.NoOfChild1 + c.NoOfChild2) = 1 AND d.OccupancyMax > 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Room c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.RoomID = c.ID
							  AND a.MainGuest = 1
							  AND a.ReservationNo > 0
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo =0
							  AND (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) = 1 AND c.OccupancyMax > 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0 
							  OR DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) <= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfRoom) FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), dbo.Room c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND a.RoomID = c.ID
							  AND a.MainGuest = 1
							  AND a.ReservationNo > 0
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo =0
						      AND (a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) = 1 AND c.OccupancyMax > 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0 
							  OR DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 AND DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) <= 0)), 0)
WHERE Code = 67
--68.Cribs - Number of Cribs for Rooms In House
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,6)
										AND r.IsPseudo<>1
										AND b.Code = ''CRIB''), 0),

			CurrentMonth =	ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
									--	AND r.Code <> ''H8''
										AND b.Code = ''CRIB''
										AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0
										AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''CRIB''
										AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
										AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''CRIB''  												    
										AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
										AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate) =0), 0),
										
			LastMonth =		ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''CRIB''
										AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate)=0
										AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''CRIB''
										AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
										AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 68


--69.Extra bed - Number of Extra Beds for Rooms In House

UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,6)
										AND r.IsPseudo<>1
										AND b.Code = ''EB''), 0),

			CurrentMonth =	ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''EB''
										AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0
										AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''EB''
										AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
										AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''EB''  												    
										AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
										AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate) =0), 0),
										
			LastMonth =		ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''EB''
										AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate)=0
										AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT  sum(b.Quantity) 
									FROM Reservation as a WITH (NOLOCK), 
										ReservationItemInventory as b WITH (NOLOCK), 
										ReservationType as c WITH (NOLOCK), 
										RoomType r WITH (NOLOCK)
									WHERE  a.ID = b.ReservationID AND a.ReservationTypeID= c.ID AND a.RoomTypeID=r.ID
										AND c.Deduct=1 
										AND a.MainGuest=1 
										AND a.Status IN (1,2,6)
										AND r.IsPseudo<>1
										AND b.Code = ''EB''
										AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate)=0
										AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate) >=0), 0)			
WHERE Code = 69
--70.%Bed Occupied - Total of ''Occupancy Max'' for Rooms Occupied, divided by Total Adults & Children In-House, multiplied by 100.
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),0)-@CurrentDayOOO) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),1))*100 
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0) -@CurrentMonthOOO)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),1))*100 
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0)-@CurrentYearOOO) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),1))*100 
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0) -@LastDayOOO)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),1))*100 
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0)-@LastMonthOOO) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),1))*100 
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 ((ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0) -@LastYearOOO)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),1))*100 
						END
WHERE Code = 70

--79. Room Revenue - Total amount of all postings today where the Transaction Code is marked as Revenue and the Transaction Type is Lodging
UPDATE RptManagerReport set 
		CurrentDay =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 1 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND  DATEDIFF(day,c.TransactionDate, @BusinessDate -1) = 0 ),0),
		CurrentMonth =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 1 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND DATEDIFF(MONTH,c.TransactionDate,@BusinessDate-1)=0
						AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0), 0),
			CurrentYear =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 1 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND DATEDIFF(YEAR,c.TransactionDate,@BusinessDate-1)=0
						AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0), 0),																	
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 79

--80. Food And Beverage Revenue - Total amount of all postings made today where the Transaction Code is marked as Revenue and the attached Transaction Type is Food and Beverage.
UPDATE RptManagerReport set 

			CurrentDay =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 2 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND  DATEDIFF(day,c.TransactionDate, @BusinessDate -1) = 0 ),0),										

			CurrentMonth =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 2 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND DATEDIFF(MONTH,c.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 2 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND DATEDIFF(YEAR,c.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0), 0),
											
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 2
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 2
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 2
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 80

--81. Other Revenue - Total amount of all postings today where the Transaction Code is marked as Revenue and the Transaction Code Type is  not Lodging, Food and Beverage, Tax, or Non Hotel Supplies
UPDATE RptManagerReport set 

			CurrentDay =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 4 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND  DATEDIFF(day,c.TransactionDate, @BusinessDate -1) = 0 ),0),										

			CurrentMonth =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 4 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND DATEDIFF(MONTH,c.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT SUM(c.Amount)			   
						FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
						dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
						dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
						dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
						WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID = 4 And --c.IsSplit = 0
						((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
						And c.Amount<>0 AND DATEDIFF(YEAR,c.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0), 0),
									
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 													
											
											AND b.TransactionGroupID =4
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 										
											AND b.TransactionGroupID =4
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 												
											
											AND b.TransactionGroupID =4
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 81


-- 82. Total Revenue - Total amount of Room Revenue, Food and Beverage Revenue and Other Revenue.  Includes postings to Day Use Rooms.
UPDATE RptManagerReport set 
--		CurrentDay	=	ISNULL((SELECT SUM(CurrentDay) FROM RptManagerReport WHERE Code IN (79,80,81)),0),

CurrentDay	= ISNULL((SELECT SUM(c.Amount)			   
	FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
               dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
               dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
               dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
	WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID <> 8 And --c.IsSplit = 0
			   ((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
			   And c.Amount<>0 AND  DATEDIFF(day,c.TransactionDate, @BusinessDate -1) = 0 ),0),

--		CurrentMonth=	ISNULL((SELECT SUM(CurrentMonth) FROM RptManagerReport WHERE Code IN (79,80,81)),0),	
			
 CurrentMonth = ISNULL((SELECT SUM(c.Amount)			   
	FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
               dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
               dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
               dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
	WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID <> 8 And --c.IsSplit = 0
			   ((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
			   And c.Amount<>0 AND DATEDIFF(MONTH,c.TransactionDate,@BusinessDate-1)=0 
			   AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0),0) ,
			    
CurrentYear  = ISNULL((SELECT SUM(c.Amount)			   
	FROM       dbo.FolioDetail AS c WITH (NOLOCK) INNER JOIN
               dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code INNER JOIN
               dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID LEFT OUTER JOIN
               dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
	WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID <> 8 And --c.IsSplit = 0
			   ((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
			   And c.Amount<>0 AND DATEDIFF(YEAR,c.TransactionDate,@BusinessDate-1)=0 
			   AND DATEDIFF(day,c.TransactionDate,@BusinessDate-1) >=0),0)  
--		CurrentYear =	ISNULL((SELECT SUM(CurrentYear) FROM RptManagerReport WHERE Code IN (79,80,81)),0),							

--		LastDay		=	ISNULL((SELECT SUM(LastDay) FROM RptManagerReport WHERE Code IN (79,80,81)),0),					

--		LastMonth	=	ISNULL((SELECT SUM(LastMonth) FROM RptManagerReport WHERE Code IN (79,80,81)),0),					

--		LastYear	=	ISNULL((SELECT SUM(LastYear) FROM RptManagerReport WHERE Code IN (79,80,81)),0)
		
WHERE Code = 82


--83. Block Revenue -  Total amount of postings for current Business Date for all Reservations that have a Block Code attached.  Considers all postings where the Transaction Code is marked as Revenue.
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)											
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)													
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK) 
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)												
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK) 
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)														
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID 	AND b.TransactionGroupID = c.ID
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)												
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)											
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 83

--84. Block Room Revenue - Total amount of postings for current Business Date for all Reservations that have a block code attached.  Considers all posting where the Transaction Code is marked as Revenue  and the Transaction Code Type is Lodging.
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 	
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)											
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)												
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 	
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)												
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
											AND (a.AllotmentID > 0 OR a.ProfileAgentID <> 0 OR a.ProfileCompanyID <> 0)												
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
WHERE Code = 84
											

--71.ADR - ''Room Revenue''  divided by ''Rooms Occupied''.

UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),0)- @CurrentDayOOO = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=2),1)- @CurrentDayOOO)) 
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),0) - @CurrentMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=2),1) - @CurrentMonthOOO))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),0)-@CurrentYearOOO = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=2),1)-@CurrentYearOOO))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),0) -@LastDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=2),1)-@LastDayOOO))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),0) -@LastMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=2),1)-@LastMonthOOO)) 
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),0) -@LastYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=2),1)-@LastYearOOO))
						END
WHERE Code = 71


--72.ADR minus Comp - ''Room Revenue'', divided by ''Rooms Occupied'' minus Complimentary Reservations.  Complimentary Reservations are determined by the Rate Code on the Reservation.  The Rate Code must have been configured as "Complimentary" by selecting the checkbox on the Rate Header.

UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=10),0) -@CurrentDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=10),1)-@CurrentDayOOO))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=10),0) -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=10),1)-@CurrentMonthOOO)) 
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=10),0) -@CurrentYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=10),1)-@CurrentYearOOO))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=10),0) -@LastDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=10),1)-@LastDayOOO))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=10),0) -@LastMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=10),1)-@LastMonthOOO))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=10),0) -@LastYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=10),1)-@LastYearOOO))
						END
WHERE Code = 72


--73.ADR minus House use - ''Room Revenue'', divided by ''Rooms Occupied'' minus House Use Reservations.  House Use Reservations are determined by the Rate Code on the Reservation.  The Rate code must have been configured as  "House Use" by selecting the checkbox on the Rate Header.
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=9),0) -@CurrentDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=9),1)-@CurrentDayOOO))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=9),0) -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=9),1)-@CurrentMonthOOO))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=9),0) -@CurrentYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=9),1)-@CurrentYearOOO))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=9),0) -@LastDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=9),1)-@LastDayOOO))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=9),0) -@LastMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=9),1)-@LastMonthOOO))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=9),0)-@LastYearOOO = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=9),1)-@LastYearOOO))
						END
WHERE Code = 73


--74.ADR minus Comp AND House -  ''Room Revenue'', divided by  ''Rooms Occupied'' minus Complimenatry and House Use Reservations.  C83.
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=8),0) -@CurrentDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=8),1)-@CurrentDayOOO))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=8),0) -@CurrentMonthOOO = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=8),1)-@CurrentMonthOOO))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=8),0) -@CurrentYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=8),1)-@CurrentYearOOO))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=8),0) -@LastDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=79),0) 
							/(ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=8),1)-@LastDayOOO))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=8),0) -@LastMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=8),1)-@LastMonthOOO))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=8),0) -@LastYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=79),0) 
							/ (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=8),1)-@LastYearOOO))
						END
WHERE Code = 74


--75.Average Person Rate - ''Room Revenue'', divided by number of Adults and Children In House.  Adults and children does not include persons staying in Day Use Rooms.
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=79),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),1))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=79),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),1))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=79),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),1))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=79),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),1))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=79),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),1))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=79),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),1))
						END
WHERE Code = 75


--76. Average Persons per Block Rooms - ''Rooms Occupied'' that have a Block Code attached, divided by Total number of Adults and Children In House attached to the reservation and with a Reservation status of Checked In.

UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=18),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=22),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=18),1))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=18),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=22),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=18),1))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=18),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=22),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=18),1))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=18),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=22),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=18),1))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=18),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=22),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=18),1))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=18),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=22),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=18),1))
						END
WHERE Code = 76


--77. Average Revenue per Block Rooms - ''Block Revenue'', divided by Number of rooms that have a block code attached to the reservation and with a reservation status of Checked In.

UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=83),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=22),1))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=83),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=22),1))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=83),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=22),1))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=83),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=22),1))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=83),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=22),1))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=83),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=22),1))
						END
WHERE Code = 77


--78. Average Room Revenue per Block Rooms - ''Block Room Revenue'', divided by Number of rooms that have a block code attached  and with a reservation status of Checked In.

UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=84),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=22),1))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=84),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=22),1))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=84),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=22),1))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=84),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=22),1))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=84),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=22),1))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=22),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=84),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=22),1))
						END
WHERE Code = 78


----------------------------------Revenue------------------------------------
-------------------------------------------------------------------------


--85.Individual Revenue - Total amount of revenue postings for the current Business Date for Reservations that do not have a Block Code attached.  This is for all Transaction Codes marked as Revenue.  Calculated by:  fit_revenue (GROSS) = fit_revenue + total_tax - group_Tax
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0											
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0														
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK) 
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0													
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK) 
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0													
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID 	AND b.TransactionGroupID = c.ID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0												
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0													
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
WHERE Code = 85


--86.Individual Room Revenue - Total amount of Room postings for the current Business Date for Reservations that do not have a Block Code attached. This is where the Transaction Code is marked as Revenue and has a Transaction Code Type of Lodging.  Calculated by:  fit_room_revenue (GROSS) = fit_room_revenue + total_room_tax – group_room_tax
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0														
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
									 		AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0											
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.BusinessBlockID =0 AND a.ProfileAgentID =0 AND a.ProfileCompanyID =0 											
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 86


--87.Member Revenue - Total amount of postings today where the Transaction Code is marked as Revenue and for reservations that have a Membership Number attached to the reservation
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''										
--											AND a.RoomType <> ''H8''
											AND c.Type = 0  AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''														
--											AND a.RoomType <> ''H8''
											AND c.Type = 0  AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK) 
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''														
--											AND a.RoomType <> ''H8''
											AND c.Type = 0  AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK) 
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''													
--											AND a.RoomType <> ''H8''
											AND c.Type = 0  AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID 	AND b.TransactionGroupID = c.ID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''														
--											AND a.RoomType <> ''H8''
											AND c.Type = 0  AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK), dbo.TransactionGroup c WITH (NOLOCK)
									WHERE	a.ID = b.OriginReservationID AND b.TransactionGroupID = c.ID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''												
--											AND a.RoomType <> ''H8''
											AND c.Type = 0 AND c.ID IN (1,2,6)
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
WHERE Code = 87


-- 88.Member Room Revenue - Total amount of postings for the current Business Date and for reservations that have a Membership Number attached to the reservation, where the Transaction Code is marked as Revenue and a Transcation Code Type is Lodging
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
											AND a.MemberType <> '''' AND a.MemberNo <> ''''														
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.MemberType <> '''' AND a.MemberNo <> '''' 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.MemberType <> '''' AND a.MemberNo <> '''' 													
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''												
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
									 		AND a.MemberType <> '''' AND a.MemberNo <> ''''										
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
											AND a.MemberType <> '''' AND a.MemberNo <> ''''										
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 1
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 88
--89. Total Revenue per Person - Total amount of Room Revenue,  Food and Beverage Revenue and Other Revenue, divided by Total Adults and Children In-House.  The Revenues includes postings to Day Use Rooms BUT the Adults and Children figure does not include the Adults and Children in Day Use Rooms.

UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=82),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),1)) 
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=82),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),1)) 
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=82),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),1)) 
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=82),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),1)) 
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=82),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),1)) 
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=82),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),1)) 
						END
WHERE Code = 89

--90. Payments - Total amount of postings today that have a Transaction Code linked to a Transaction Group of Payment.  Configured in System Configuration>Cashiering>Codes>Transaction Groups.
UPDATE RptManagerReport set 
			CurrentDay =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID 
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 3
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @BusinessDate-1) = 0 ), 0),

			CurrentMonth =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 3
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			CurrentYear =	ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 3
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@BusinessDate-1)=0
											AND DATEDIFF(day,b.TransactionDate,@BusinessDate-1) >=0), 0),
										
			LastDay =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 3
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(day,b.TransactionDate, @LastBusinessDate) = 0 ), 0),
										
			LastMonth =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 3
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(MONTH,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0),
										
			LastYear =		ISNULL((SELECT	SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
									FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b  WITH (NOLOCK)  
									WHERE	a.ID = b.OriginReservationID
--											AND a.RoomType <> ''H8''
											AND b.TransactionGroupID = 3
											AND b.Status =0 
											AND b.IsSplit = 0
											AND DATEDIFF(YEAR,b.TransactionDate,@LastBusinessDate)=0
											AND DATEDIFF(day,b.TransactionDate,@LastBusinessDate) >=0), 0)
										
WHERE Code = 90



--91. Maximum Revenue - Total amount of Brochure Rate on each configured room.  Brochure Rate is configured in System Configuration>Reservations>Rooms>Brochure Rate field


--92. Maximum Revenue for Rooms Occupied - Amount of Brochure Rate on each room that has a Front Office status of OCC.   Brochure Rate is configured in System Configuration>Reservations>Rooms>Brochure Rate field.


--93. Maximum Revenue % - Total amount of actual Room Revenue, divided by Brochure Rate on each room, multiplied by 100.   Brochure Rate is configured in System Configuration>Reservations>Rooms>Brochure Rate field.


--94. Maximum Revenue % per Rooms Occupiced -  Total amount of actual Room Revenue, divided by Brochure Rate on each room listed as a Front Office status of OCC, multiplied by 100.  Brochure Rate is configured in System Configuration>Reservations>Rooms>Brochure Rate field.


--95. Arrival Rooms for Tomorrow - Number of Rooms with an Arrival Date equal to tomorrow. Includes Day Use Reservations.
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow) =0), 0),	

		CurrentMonth= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1						  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@Tomorrow) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.ArrivalDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@Tomorrow) >=0 ), 0),

		LastDay		= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN (3,4,7)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @TomorrowLastYear) =0), 0),	

		LastMonth	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1						  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@TomorrowLastYear) >=0 ), 0),

		LastYear	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.ArrivalDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@TomorrowLastYear) >=0 ), 0)
WHERE	Code = 95

--96. Arrival Persons for Tomorrow - Number of Adults and Children with an Arrival Date equal to tomorrow.  Includes Persons from Day Use Reservations.
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow) =0), 0),	

		CurrentMonth= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)  
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@Tomorrow) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)  
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.ArrivalDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@Tomorrow) >=0 ), 0),

		LastDay		= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)  
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN (3,4,7)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @TomorrowLastYear) =0), 0),	

		LastMonth	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@TomorrowLastYear) >=0 ), 0),

		LastYear	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.ArrivalDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@TomorrowLastYear) >=0 ), 0)
WHERE	Code = 96
--97.Departure Rooms for Tomorrow - Number of Rooms with a Departure Date equal to tomorrow
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN  (3,4,7)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.DepartureDate, @Tomorrow) =0), 0),	

		CurrentMonth= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1						  
							  AND DATEDIFF(MONTH,a.DepartureDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@Tomorrow) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.DepartureDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@Tomorrow) >=0 ), 0),

		LastDay		= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN (3,4,7)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.DepartureDate, @TomorrowLastYear) =0), 0),	

		LastMonth	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1						  
							  AND DATEDIFF(MONTH,a.DepartureDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@TomorrowLastYear) >=0 ), 0),

		LastYear	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.DepartureDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@TomorrowLastYear) >=0 ), 0)
WHERE	Code = 97
--98. Departure Persons for Tomorrow - Number of Adults and Children with a Departure Date equal to tomorrow.  Includes Adults and Children in Day Use Rooms.
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN (3,4,7)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.DepartureDate, @Tomorrow) =0), 0),	

		CurrentMonth= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)  
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1							  
							  AND DATEDIFF(MONTH,a.DepartureDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@Tomorrow) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)  
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.DepartureDate, @Tomorrow) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@Tomorrow) >=0 ), 0),

		LastDay		= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)  
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN (3,4,7)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.DepartureDate, @TomorrowLastYear) =0), 0),	

		LastMonth	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1							  
							  AND DATEDIFF(MONTH,a.DepartureDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@TomorrowLastYear) >=0 ), 0),

		LastYear	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(YEAR,a.DepartureDate, @TomorrowLastYear) = 0  
							  AND DATEDIFF(DAY,a.DepartureDate,@TomorrowLastYear) >=0 ), 0)
WHERE	Code = 98
--99. % Room Occ for Tomorrow - Number of ''Rooms Occupied'' tomorrow, divided by ''Total Rooms in Hotel'', multiplied by 100.
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=95),0)
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=95),0)
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=1),1))*100 
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=95),0)
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=1),1))*100 
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=95),0)
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=1),1))*100 
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=95),0)
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=1),1))*100 
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=95),0)
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=1),1)) *100 
						END
WHERE Code = 99
--100.% Multiple Occupancy. - Number of Rooms Occupied with total persons greater than 1, multiplied by 100.
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0) *100,		

		CurrentMonth= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1						  
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0) *100,

		CurrentYear =  ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0) *100,

		LastDay		= ISNULL((SELECT  COUNT(a.id) 
							  FROM	  Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE	  a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0) *100,

		LastMonth	= ISNULL((SELECT COUNT(a.id) 
							  FROM	Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE	a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0) *100,

		LastYear	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a  WITH (NOLOCK), Roomtype b  WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND (a.NoOfAdult+a.NoOfChild+a.NoOfChild1+a.NoOfChild2) > 1
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0) *100
WHERE	Code = 100


--101.% Occupancy Nex 7 Day - Total number of rooms reserved starting tomorrow for 6 days, divided by ''Total Rooms in Hotel'' starting tomorrow for 6 days, multiplied by 100.
UPDATE  RptManagerReport SET     
		CurrentDay	= (ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow) <=0
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow+6) >= 0), 0)
							  /ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100,	
		CurrentMonth= 0,	
		CurrentYear =  0,	
		LastDay		= 0,
		LastMonth	= 0,
		LastYear	= 0		
WHERE	Code = 101

UPDATE RptManagerReport SET CurrentMonth =CurrentDay,CurrentYear =CurrentDay WHERE code =101

--102.% Occupancy for the Month - Total number of rooms reserved, starting tomorrow for 1 calendar month, divided by ''Total Rooms in Hotel'' starting tomorrow for 1 calendar month, multiplied by 100.
UPDATE  RptManagerReport SET     
		CurrentDay	= (ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow) <=0
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow+30) >= 0), 0)
							  /ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100,	

		CurrentMonth= 0,	

		CurrentYear =  0,	

		LastDay		= 0,

		LastMonth	= 0,

		LastYear	= 0		
WHERE	Code = 102

UPDATE RptManagerReport SET CurrentMonth =CurrentDay,CurrentYear =CurrentDay WHERE code =102

--103.% Occupancy for the Year - Total number of rooms reserved starting tomorrow for 1 calendar year, divided by ''Total Rooms in Hotel'' starting tomorrow for 1 calendar year, multiplied by 100.
UPDATE  RptManagerReport SET     
		CurrentDay	= (ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (0,5)
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow) <=0
							  AND DATEDIFF(DAY,a.ArrivalDate, @Tomorrow+365) >= 0), 0)
							  /ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=1),1))*100,	

		CurrentMonth= 0,	

		CurrentYear =  0,	

		LastDay		= 0,

		LastMonth	= 0,

		LastYear	= 0
		
WHERE	Code = 103

UPDATE RptManagerReport SET CurrentMonth =CurrentDay,CurrentYear =CurrentDay WHERE code =103
--104.Revenue per Available Room - Total Revenue / Available Rooms (Trong Opera ko co dien giai cho phan nay)
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=4),0) -@CurrentDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=4),1)-@CurrentDayOOO))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=4),0) -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=4),1)-@CurrentMonthOOO))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=4),0)-@CurrentYearOOO = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=4),1)-@CurrentYearOOO))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=4),0) -@LastDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=4),1)-@LastDayOOO))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=4),0) -@LastMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=4),1)-@LastMonthOOO))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=4),0)-@LastYearOOO = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=4),1)-@LastYearOOO)) 
						END
WHERE Code = 104


--105.Revenue per Available Room Minus OOO 
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=5),0) -@CurrentDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=5),1)-@CurrentDayOOO))
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=5),0) -@CurrentMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=5),1)-@CurrentMonthOOO))
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=5),0) -@CurrentYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=5),1)-@CurrentYearOOO))
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=5),0) -@LastDayOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=5),1)-@LastDayOOO))
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=5),0) -@LastMonthOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=5),1)-@LastMonthOOO))
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=5),0) -@LastYearOOO= 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=82),0)
							/ (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=5),1)-@LastYearOOO))
						END
WHERE Code = 105
--106. No Show Extend Rooms------------------------------------
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 
							  AND DATEDIFF(day,a.ArrivalDate-1,@BusinessDate-1) =0 ), 0),	

		CurrentMonth= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1							  
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 	
							  AND DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		LastDay		= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							   AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 
							  AND DATEDIFF(DAY,a.ArrivalDate-1, @LastBusinessDate) =0), 0),	

		LastMonth	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1							 
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 ), 0),

		LastYear	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1							  
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0		
							  AND DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 ), 0)
WHERE	Code = 106
--107. No Show Extend Persons - 
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 
							  AND DATEDIFF(day,a.ArrivalDate-1,@BusinessDate-1) =0 ), 0),	

		CurrentMonth= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1							  
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 	
							  AND DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		LastDay		= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND a.MainGuest = 1
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							   AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 
							  AND DATEDIFF(DAY,a.ArrivalDate-1, @LastBusinessDate) =0), 0),	

		LastMonth	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1							 
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 ), 0),

		LastYear	= ISNULL((SELECT SUM((a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)*a.NoOfRoom)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.MainGuest = 1							  
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0		
							  AND DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 ), 0)
WHERE	Code = 107
--108. No Show Extend Reservations - 
UPDATE  RptManagerReport SET     
		CurrentDay	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 						  
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 
							  AND DATEDIFF(day,a.ArrivalDate-1,@BusinessDate-1) =0 ), 0),	

		CurrentMonth= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		CurrentYear =  ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status NOT IN (3,4,7)
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 	
							  AND DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 ), 0),

		LastDay		= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 							  
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							   AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0 
							  AND DATEDIFF(DAY,a.ArrivalDate-1, @LastBusinessDate) =0), 0),	

		LastMonth	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0							  
							  AND DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 ), 0),

		LastYear	= ISNULL((SELECT COUNT(a.id) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND b.IsPseudo <> 1
							  AND a.ReservationNo > 0
							  AND (a.NoShowStatus = 1)
							  AND DATEDIFF(day,a.ArrivalDate,a.OriginalArrivalDate) < 0		
							  AND DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0  
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 ), 0)
WHERE	Code = 108


-- 109. Children from 4-12 In House - Số lượng trẻ em loại 1 trong khách sạn
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfChild1) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfChild1) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfChild1) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfChild1)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfChild1) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND b.Name <> ''H8''
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),
		LastYear	= ISNULL((SELECT SUM(a.NoOfChild1)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 109
-- 110. Children under 4 In House - Số lượng trẻ em loại 2 trong khách sạn
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY, c.RateDate, @BusinessDate-1) =0), 0),					

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT SUM(a.NoOfChild2)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfChild2)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND DATEDIFF(DAY,a.ArrivalDate, a.DepartureDate) <> 0
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE Code = 110
--111. Wedding In-House - Số phòng In house sử dụng gói package Wedding
--112. Honeymoon In house - Số phòng in house sử dụng gói Honeymoon
--113. Late Check Out Rooms - Số phòng check out muộn
UPDATE RptManagerReport SET 
		CurrentDay = 	ISNULL((SELECT sum(a.NoOfRoom) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND a.MainGuest = 1
								AND c.IsPseudo <> 1						
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12),0),

		CurrentMonth =	ISNULL((SELECT ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK) 
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND a.MainGuest=1 
								AND c.IsPseudo<>1								
								AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@BusinessDate-1) >= 0),0),

		CurrentYear =  	ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 
								AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@BusinessDate-1) >= 0),0),
		LastDay =  		ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1								
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12),0),
		LastMonth =  	ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@LastBusinessDate-1) >= 0),0),

		LastYear =		ISNULL((SELECT  ISNULL(sum(a.NoOfRoom),0) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.MainGuest=1 AND a.RoomID>0
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@LastBusinessDate-1) >= 0),0)
								
WHERE Code = 113 
--114. Late Check Out Rooms - Số phòng check out muộn
UPDATE RptManagerReport SET 
		CurrentDay = 	ISNULL((SELECT COUNT(a.ID) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND c.IsPseudo <> 1						
								AND DATEDIFF(day,a.DepartureDate,@BusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12),0),

		CurrentMonth =	ISNULL((SELECT COUNT(a.ID) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK) 
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1								
								AND DATEDIFF(MONTH,a.DepartureDate,@BusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@BusinessDate-1) >= 0),0),

		CurrentYear =  	ISNULL((SELECT  COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.RoomID>0
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1							
								AND DATEDIFF(YEAR,a.DepartureDate,@BusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@BusinessDate-1) >= 0),0),

		LastDay =  		ISNULL((SELECT  COUNT(a.ID)
								FROM Reservation as a WITH (NOLOCK), ReservationType as b WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1							
								AND DATEDIFF(day,a.DepartureDate,@LastBusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12),0),
		LastMonth =  	ISNULL((SELECT  COUNT(a.ID) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND a.Status IN (1,2,6)
								AND c.IsPseudo<>1
								AND DATEDIFF(MONTH,a.DepartureDate,@LastBusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@LastBusinessDate-1) >= 0),0),

		LastYear =		ISNULL((SELECT  COUNT(a.ID) 
								FROM Reservation as a WITH (NOLOCK), ReservationType as b  WITH (NOLOCK), dbo.RoomType c WITH (NOLOCK)
								WHERE a.RoomTypeID=c.ID AND a.ReservationTypeID = b.ID
								AND b.Deduct=1 
								AND (a.Status =1 or a.Status = 2 or a.Status = 6)
								AND c.IsPseudo<>1	
								AND DATEDIFF(YEAR,a.DepartureDate,@LastBusinessDate-1)=0
								AND datepart(hour,CheckOutDate) > 12
								AND DATEDIFF(day, a.DepartureDate,@LastBusinessDate-1) >= 0),0)
								
WHERE Code = 114
--115. % Late Check Out Rooms 
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=113),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=45),1))*100
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=113),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=45),1))*100
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=113),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=45),1))*100
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=113),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=45),1))*100
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=113),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=45),1))*100
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=45),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=113),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=45),1)) *100
						END
WHERE Code = 115
--116. % Late Check Out Persons 
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=46),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=114),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=46),1))*100
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=46),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=114),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=46),1))*100
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=46),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=114),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=46),1))*100
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=46),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=114),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=46),1))*100
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=46),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=114),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=46),1))*100
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=46),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=114),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=46),1)) *100
						END
WHERE Code = 116
--117. Numbers of Vietnamese Guests
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.Country = ''VNM''
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate-1) =0), 0),		

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country = ''VNM''							  
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							   AND a.Country = ''VNM''
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate-1) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate-1) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT  SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM	  Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE	  a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country = ''VNM''
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
							  FROM	Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE	a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country = ''VNM''
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a  WITH (NOLOCK), Roomtype b  WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country = ''VNM''
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE	Code = 117
--118. Numbers of Foreigner Guests
UPDATE  RptManagerReport
SET     CurrentDay	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6)
							  AND b.IsPseudo <> 1
							  AND a.Country <> ''VNM''
							  AND DATEDIFF(DAY,c.RateDate, @BusinessDate) =0), 0),		

		CurrentMonth= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country <> ''VNM''						  
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @BusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		CurrentYear =  ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2)
							  FROM Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country <> ''VNM''
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @BusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @BusinessDate-1) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@BusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@BusinessDate-1) >= 0)), 0),

		LastDay		= ISNULL((SELECT  SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM	  Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK), ReservationRate c WITH (NOLOCK)
							  WHERE	  a.RoomTypeID = b.ID AND c.ReservationID = a.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country <> ''VNM''
							  AND DATEDIFF(DAY,c.RateDate, @LastBusinessDate) =0), 0),

		LastMonth	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM	Reservation a WITH (NOLOCK), Roomtype b WITH (NOLOCK)
							  WHERE	a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country <> ''VNM''
							  AND (DATEDIFF(MONTH,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(MONTH,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND (DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0)), 0),

		LastYear	= ISNULL((SELECT SUM(a.NoOfAdult + a.NoOfChild + a.NoOfChild1 + a.NoOfChild2) 
							  FROM Reservation a  WITH (NOLOCK), Roomtype b  WITH (NOLOCK) 
							  WHERE a.RoomTypeID = b.ID 
							  AND a.status IN (1,2,6) 
							  AND b.IsPseudo <> 1
							  AND a.Country <> ''VNM''
							  AND (DATEDIFF(YEAR,a.ArrivalDate, @LastBusinessDate) = 0 OR DATEDIFF(YEAR,a.DepartureDate, @LastBusinessDate) = 0) 
							  AND DATEDIFF(DAY,a.ArrivalDate,@LastBusinessDate) >=0 OR DATEDIFF(DAY,a.DepartureDate,@LastBusinessDate) >= 0), 0)
WHERE	Code = 118

--119. % of Vietnamese Guests
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=117),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),1))*100
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=117),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),1))*100
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=117),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),1))*100
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=117),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),1))*100
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=117),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),1))*100
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=117),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),1)) *100
						END
WHERE Code = 119
--120. % of Foreigner Guests
UPDATE RptManagerReport set 
		CurrentDay	= CASE 
						WHEN ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=118),0) 
							/ ISNULL((SELECT CurrentDay FROM RptManagerReport WHERE Code=16),1))*100
						END,				

		CurrentMonth= CASE 
						WHEN ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=118),0) 
							/ ISNULL((SELECT CurrentMonth FROM RptManagerReport WHERE Code=16),1))*100
						END,					

		CurrentYear = CASE 
						WHEN ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=118),0) 
							/ ISNULL((SELECT CurrentYear FROM RptManagerReport WHERE Code=16),1))*100
						END,					

		LastDay		=CASE 
						WHEN ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=118),0) 
							/ ISNULL((SELECT LastDay FROM RptManagerReport WHERE Code=16),1))*100
						END,				

		LastMonth	= CASE 
						WHEN ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=118),0) 
							/ ISNULL((SELECT LastMonth FROM RptManagerReport WHERE Code=16),1))*100
						END,			

		LastYear	= CASE 
						WHEN ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),0) = 0 THEN 0 ELSE
							 (ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=118),0) 
							/ ISNULL((SELECT LastYear FROM RptManagerReport WHERE Code=16),1)) *100
						END
WHERE Code = 120
-- Get info
SELECT	ID, Code, ItemName, 
		CONVERT(VARCHAR,CurrentDay) CurrentDay, 
		CONVERT(VARCHAR,CurrentMonth) CurrentMonth, 
		CONVERT(VARCHAR,CurrentYear) CurrentYear, 
		CONVERT(VARCHAR,LastDay) LastDay, 
		CONVERT(VARCHAR,LastMonth) LastMonth, 
		CONVERT(VARCHAR,LastYear) LastYear, 
		Sequence, GroupBy 
FROM	RptManagerReport 
WHERE	code NOT IN (64,111,112)
 update RptManagerReport set CurrentDay = 0, CurrentMonth = 0, CurrentYear = 0, 
        LastDay = 0, LastMonth = 0, LastYear = 0 
        where CurrentDay is null and  CurrentMonth is null and CurrentYear is null and 
        LastDay is null and LastMonth is null and LastYear is null
END


')
GO
IF OBJECT_ID(N'dbo.[spRptMarketReportFolio]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author	  :	datdp
-- Create date: 28/10/10
-- Description:	Guest Market Report
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptMarketReportFolio] ''09/01/2018'',''09/30/2018'',''09/30/2018'',''VND'',''1''
--==============================================
ALTER PROCEDURE [dbo].[spRptMarketReportFolio]
	@FromDate datetime=''2018-09-01'',
	@ToDate datetime= ''2018-09-03'',
	@FirstDate datetime= ''2018-01-01'',
	@Currency varchar(3) = ''VND'',
	@RoomTypeID VARCHAR(MAX) =''1,2,3,4,5,9,12''
AS
BEGIN
		DECLARE @D_Occ decimal
		DECLARE @M_Occ decimal
		DECLARE @Y_Occ decimal
		DECLARE @Day int
		DECLARE @Day_Y int
		DECLARE @Total_D_Occ int
		DECLARE @Total_M_Occ int
		DECLARE @Total_Y_Occ int
		--DECLARE @BusinessDate datetime

		--thinhj them
		declare @TotalRoom int
		set @TotalRoom=isnull((Select count(a.ID) from Room a with (nolock), RoomType b with (nolock) 
								where a.RoomTypeID=b.ID and b.IsPseudo<>1 ),0)
		print @TotalRoom

		--declare @TotalRoomOOO int
		--set @TotalRoomOOO = isnull(
		--					(select count(x.RoomID) NoOfRoom from
		--					(	select a.RoomID, b.Date from RoomInventory b with (nolock) left join  BusinessBlock a with (nolock) on
		--						datediff(day,b.Date, a.FromDateOOO)<=0 and  datediff(day,b.Date, a.ToDateOOO)>0, Room c, RoomType d
		--						where a.RoomID=c.ID and c.RoomTypeID=d.ID and
		--						datediff(day,a.FromDateOOO, @ToDate)>=0 
		--						and datediff(day,a.ToDateOOO, @FromDate)<0

								--thinh rao (OLD)
								--and datediff(day,b.Date, @ToDate)>=0 
								--and  datediff(day,b.Date,@FromDate)<=0

								--thinh sua
							--	and datediff(day,b.Date, @ToDate)=0 
							--	and  datediff(day,b.Date,@ToDate)=0

							--	and a.IsBB=0 and a.OOOStatus=1
							--	group by a.RoomID,b.Date
							--) x	)	
		--,0)
		--print @TotalRoomOOO

		DECLARE @TotalRoomInv Decimal
		--SET @TotalRoomInv = dbo.getTotalRoomInv(0,0) --OLD thinh rao
		SET @TotalRoomInv = @TotalRoom  --thinh them
		print @TotalRoomInv

		--SET @BusinessDate = dbo.getBusinessDate()
		DECLARE @tblRT TABLE (ID INT) INSERT INTO @tblRT(ID) SELECT * FROM dbo.function_string_to_table(@RoomTypeID,'','')
	-- Day of month
	SET @Day = DATEDIFF(day,@FromDate,@ToDate)
	SET @Day = @Day + 1 
	-- Day of Year
	SET @Day_Y = DATEDIFF(day,@FirstDate,@ToDate)			
	SET @Day_Y = @Day_Y + 1
	-- Total room by day
	SET @D_Occ = IsNull((SELECT	sum(a.NoOfRoom) AS D_Room
						FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
						WHERE	a.ID = b.ReservationID
								AND a.Status NOT IN (3,4,7)
								AND a.ReservationNo > 0
								--AND a.RoomType <> ''H8'' AND a.RoomType <> ''XXX''
								AND a.RoomTypeID IN (SELECT * FROM @tblRT) AND a.RoomType <> ''XXX''
								AND DATEDIFF(day, b.RateDate,@ToDate) = 0
								AND DATEDIFF(day, a.ArrivalDate, a.DepartureDate) <> 0),0)
	-- Total room by month
	SET @M_Occ = IsNull((SELECT	sum(a.NoOfRoom) AS M_Room
						FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
						WHERE	a.ID = b.ReservationID
								AND a.Status NOT IN (3,4,7)
								AND a.ReservationNo > 0
								AND a.MainGuest = 1
								--AND a.RoomType <> ''H8'' AND a.RoomType <> ''XXX''
								AND a.RoomTypeID IN (SELECT * FROM @tblRT) AND a.RoomType <> ''XXX''
								AND DATEDIFF(day, b.RateDate, @FromDate) <= 0
								AND DATEDIFF(day, b.RateDate, @ToDate) >= 0
								AND DATEDIFF(day, a.ArrivalDate, a.DepartureDate) <> 0),0)
	-- Total room by year
--	SET @Y_Occ = IsNull((SELECT	SUM(a.NoOfRoom) AS Y_Room
--						FROM	Reservation a WITH (NOLOCK) , ReservationRate b WITH (NOLOCK)
--						WHERE	a.ID = b.ReservationID
--								AND a.Status NOT IN (3,4,7)
--								AND a.ReservationNo > 0
--								--AND a.RoomType <> ''H8'' AND a.RoomType <> ''XXX''
--								AND a.RoomTypeID IN (SELECT * FROM @tblRT) AND a.RoomType <> ''XXX''
--								AND DATEDIFF(YEAR, b.RateDate,@ToDate) = 0
--								AND DATEDIFF(day, b.RateDate,@ToDate) >= 0
--								AND DATEDIFF(day, a.ArrivalDate, a.DepartureDate) <> 0),0)
	-- Xac dinh total Day * RoomSale
	SET	@Total_D_Occ = @TotalRoomInv
	SET	@Total_M_Occ= @Day*@TotalRoomInv
	SET	@Total_Y_Occ= @Day_Y*@TotalRoomInv
	
	SELECT	_a0.MarketType,
			_a0.Code AS Code,
			_a0.Description,
			IsNull(_aD.D_Persons, 0) AS D_Persons,
			IsNull(_aD.D_Room, 0) AS D_Room,
			CASE WHEN @D_Occ = 0 THEN 0 ELSE Convert(decimal(18,2),(IsNull(_aD.D_Room,0) /@D_Occ)*100) END AS D_Occ,

			CASE WHEN @Day = 0 THEN Convert(decimal(18,2),(IsNull(_aD.D_Room,0) /@TotalRoomInv)*100) ELSE Convert(decimal(18,2),(IsNull(_aD.D_Room,0) /(@TotalRoomInv))*100) END AS _D_Occ,
			
			CASE WHEN _aD.D_Room = 0 THEN 0 ELSE Convert(decimal(18,2),IsNull(_a.D_Accom,0)/IsNull(_aD.D_Room,1)) END AS D_Accom ,
		    CASE WHEN _aD.D_Room = 0 THEN 0 ELSE IsNull(_aD.D_Room, 0)*Convert(decimal(18,2),IsNull(_a.D_Accom,0)/IsNull(_aD.D_Room,1)) END AS _D_Accom,
			Convert(decimal(18,2),IsNull(_a.D_Accom,0)) AS D_TotalAccom,
			IsNull(_aM.M_Persons,0) AS M_Persons,
			IsNull(_aM.M_Room,0) AS M_Room,
			CASE WHEN @M_Occ = 0 THEN 0 ELSE Convert(decimal(18,2),(_aM.M_Room /@M_Occ)*100) END AS M_Occ,

			CASE WHEN @Day = 0 THEN Convert(decimal(18,2),(IsNull(_aM.M_Room ,0)/@TotalRoomInv)*100) ELSE Convert(decimal(18,2),(_aM.M_Room /(@Day*@TotalRoomInv))*100) END AS _M_Occ,

			CASE WHEN _aM.M_Room = 0 THEN  0 ELSE Convert(decimal(18,2),IsNull(_b.M_Accom,0)/IsNull(_aM.M_Room, 1)) END AS M_Accom,
			CASE WHEN _aM.M_Room = 0 THEN  0 ELSE IsNull(_aM.M_Room,0) * Convert(decimal(18,2),IsNull(_b.M_Accom,0)/IsNull(_aM.M_Room, 1)) END AS _M_Accom,
			Convert(decimal(18,2),IsNull(_b.M_Accom,0)) AS M_TotalAccom,
			0 AS Y_Persons,0 AS Y_Room, 0 AS Y_Occ, 0 AS _Y_Occ, 0 AS Y_Accom, 0 AS _Y_Accom, 0 AS Y_TotalAccom,
--			IsNull(_aY.Y_Persons, 0) AS Y_Persons,
--			IsNull(_aY.Y_Room, 0) AS Y_Room,
--			CASE WHEN @Y_Occ = 0 THEN 0 ELSE Convert(decimal(18,2),(_aY.Y_Room /@Y_Occ)*100) END AS Y_Occ,
--			CASE WHEN @Day = 0 THEN Convert(decimal(18,2),(_aY.Y_Room /@TotalRoomInv)*100) ELSE Convert(decimal(18,2),(_aY.Y_Room /(@Day_Y*@TotalRoomInv))*100) END AS _Y_Occ,
--			CASE WHEN _aY.Y_Room = 0 THEN 0 ELSE Convert(decimal(18,2),IsNull(_c.Y_Accom,0)/IsNull(_aY.Y_Room, 1)) END AS Y_Accom,
--			CASE WHEN _aY.Y_Room = 0 THEN 0 ELSE IsNull(_aY.Y_Room, 0) * Convert(decimal(18,2),IsNull(_c.Y_Accom,0)/IsNull(_aY.Y_Room, 1)) END AS _Y_Accom,
--			Convert(decimal(18,2),IsNull(_c.Y_Accom,0)) AS Y_TotalAccom,
			@Total_D_Occ AS Total_D_Occ,
			@Total_M_Occ AS Total_M_Occ,
			@Total_Y_Occ AS Total_Y_Occ,
			@Currency AS CurrencyID
	FROM
-- Load market default
	(SELECT a.ID,
			 b.Name AS MarketType,
			 a.Code,
			 a.Name AS Description
	 FROM Market a WITH (NOLOCK), MarketType b WITH (NOLOCK)
	 WHERE a.MarketTypeID = b.ID ) AS _a0
LEFT JOIN
---- Lũy kế năm - 1
--	(SELECT b.MarketID,
--			SUM((b.NoOfAdult+ b.NoOfchild+ b.NoOfchild1+ b.NoOfchild2)*a.NoOfRoom) AS Y_Persons,
--			SUM(a.NoOfRoom) AS Y_Room
--	FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
--	WHERE	a.ID = b.ReservationID
--			AND (a.Status = 1 OR a.Status = 6 OR a.Status = 2)
--			AND a.ReservationNo > 0
--			--AND a.RoomType <> ''H8'' AND a.RoomType <> ''XXX''
--			AND a.RoomTypeID IN (SELECT * FROM @tblRT) AND a.RoomType <> ''XXX''
--			AND DATEDIFF(YEAR,b.RateDate, @ToDate) = 0
--			AND DATEDIFF(day,b.RateDate, @ToDate) >= 0
--			AND DATEDIFF(day,a.ArrivalDate,a.DepartureDate) <> 0
--	GROUP BY b.MarketID) AS _aY
--ON _a0.ID = _aY.MarketID LEFT JOIN	
---- Lũy kế năm - 2
--		(SELECT	a.MarketID,
--				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS Y_Accom
--		FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK)
--		WHERE	a.ID = b.OriginReservationID
--				AND (a.Status = 1 OR a.Status = 6 OR a.Status = 2)
--				--AND a.RoomType <> ''H8''
--				AND (a.RoomTypeID IN (SELECT * FROM @tblRT) OR a.RoomType = ''XXX'')
--				AND b.TransactionGroupID = 6
--				AND b.Status =0
--				AND b.IsSplit = 0
--				AND DATEDIFF(YEAR,b.TransactionDate, @ToDate) = 0
--				AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0
--		GROUP BY a.MarketID) _c	
--ON _a0.ID = _c.MarketID LEFT JOIN
-- Lũy kế tháng - 1
		(SELECT	b.MarketID,
				sum(((a.NoOfAdult)+(a.NoOfChild)+(a.NoOfChild1)*(a.noofnight))*(a.Noofroom))  AS M_Persons,
				sum(a.NoOfRoom) AS M_Room
		FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
		WHERE	a.ID = b.ReservationID
				AND a.Status NOT IN (3,4,7)
				AND a.ReservationNo > 0
				AND a.MainGuest = 1
				--AND a.RoomType <> ''H8'' AND a.RoomType <> ''XXX''
				AND a.RoomTypeID IN (SELECT * FROM @tblRT) AND a.RoomType <> ''XXX''
				AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
				AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
				--AND DATEDIFF(day, a.ArrivalDate, a.DepartureDate) <> 0
		GROUP BY b.MarketID) AS _aM		
ON _a0.ID = _aM.MarketID LEFT JOIN
-- Lũy kế tháng - 2
		(SELECT	a.MarketID,
				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS M_Accom				
		FROM	dbo.Reservation a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK)
		WHERE	a.ID = b.OriginReservationID
				AND a.Status NOT IN (3,4,7)
				--AND a.RoomType <> ''H8''
				AND (a.RoomTypeID IN (SELECT * FROM @tblRT) OR a.RoomType = ''XXX'')
				AND b.TransactionGroupID = 6
				AND b.Status =0
				AND b.IsSplit = 0
				AND a.MainGuest = 1
				AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0
				AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0
		GROUP BY a.MarketID) AS _b

ON _a0.ID = _b.MarketID LEFT JOIN
-- Theo fromdate - Todate - 1
		(SELECT	b.MarketID,
				sum(((a.NoOfAdult)+(a.NoOfChild)+(a.NoOfChild1)*(a.noofnight))*(a.Noofroom))  AS D_Persons,
				sum(a.NoOfRoom) AS D_Room
		FROM	Reservation a WITH (NOLOCK) ,ReservationRate b WITH (NOLOCK)
		WHERE	a.ID = b.ReservationID
				AND a.Status NOT IN (3,4,7)
				AND a.ReservationNo > 0
				--AND a.RoomType <> ''H8'' AND a.RoomType <> ''XXX''
				AND a.RoomTypeID IN (SELECT * FROM @tblRT) AND a.RoomType <> ''XXX''
				AND a.MainGuest = 1
				AND DATEDIFF(day,b.RateDate,@ToDate) = 0
				--AND DATEDIFF(day, a.ArrivalDate, a.DepartureDate) <> 0
		GROUP BY b.MarketID) _aD
ON _a0.ID = _aD.MarketID LEFT JOIN
-- Theo fromdate - Todate - 2
		(SELECT	a.MarketID,
				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate, b.CurrencyID, @Currency, b.Amount)) AS D_Accom			
		FROM	dbo.Reservation a WITH (NOLOCK) , dbo.FolioDetail b  WITH (NOLOCK)  
		WHERE	a.ID = b.OriginReservationID
				AND a.Status NOT IN (3,4,7)
				--AND a.RoomType <> ''H8''
				AND (a.RoomTypeID IN (SELECT * FROM @tblRT) OR a.RoomType = ''XXX'')
				AND b.TransactionGroupID = 6
				AND a.MainGuest = 1
				AND b.Status =0
				AND b.IsSplit = 0
				AND DATEDIFF(day,b.TransactionDate, @ToDate) = 0
		GROUP BY a.MarketID) AS _a
ON _a0.ID = _a.MarketID
ORDER BY _a0.MarketType, _a0.Code

END



















')
GO
IF OBJECT_ID(N'dbo.[spRptNational]') IS NOT NULL
EXEC(N'


-- =============================================
-- Author:		<Duongna>
-- Create date: <04.05.10>
-- Description:	<Bảng thống kê khách theo quốc tịch>

-- exec [spRptNational] ''2016/2/8'',  ''2017/2/8'',''187,188,189,190,191,199,201,202,203,204,205,206,207,208,209,210,211,212,213,214,215'',0
-- =============================================
ALTER PROCEDURE [dbo].[spRptNational]
	@dtpFromDate datetime = ''2014/1/14'',
	@dtpToDate datetime = ''2014/1/14'',
	@RoomType varchar(255),
	@Type int	
AS
	Declare @FromMonth int
	Declare @ToMonth int
	Declare @FromYear int
	Declare @ToYear int
	
	Set @FromMonth = Month(@dtpFromDate)
	Set @ToMonth = Month(@dtpToDate)
	Set @FromYear = Year(@dtpFromDate)
	Set @ToYear = Year(@dtpToDate)

BEGIN
--Stayover by person
IF(@Type = 0)
	begin
		Select * from 
		(
			select [National], MonthArrival, YearArrival,
			isnull([1],0) as [1], isnull([2],0) as [2],  isnull([3],0) as [3],
			isnull([4],0) as [4], isnull([5],0) as [5],  isnull([6],0) as [6],
			isnull([7],0) as [7], isnull([16],0) as [16],  isnull([24],0) as [24],
			isnull([8],0) as [8], isnull([17],0) as [17],  isnull([25],0) as [25],
			isnull([9],0) as [9], isnull([18],0) as [18],  isnull([26],0) as [26],
			isnull([10],0) as [10], isnull([19],0) as [19],  isnull([27],0) as [27],
			isnull([11],0) as [11], isnull([20],0) as [20],  isnull([28],0) as [28],
			isnull([12],0) as [12], isnull([21],0) as [21],  isnull([29],0) as [29],
			isnull([13],0) as [13], isnull([22],0) as [22],  isnull([30],0) as [30],
			isnull([14],0) as [14], isnull([23],0) as [23],  isnull([31],0) as [31],
			isnull([15],0) as [15],
			isnull([1],0)  + isnull([2],0) +  isnull([3],0) +
			isnull([4],0)+ isnull([5],0) +  isnull([6],0) +
			isnull([7],0)+ isnull([16],0) +  isnull([24],0) +
			isnull([8],0) + isnull([17],0)+  isnull([25],0) +
			isnull([9],0) + isnull([18],0) +  isnull([26],0) +
			isnull([10],0) + isnull([19],0)+  isnull([27],0) +
			isnull([11],0) + isnull([20],0) +  isnull([28],0) +
			isnull([12],0) + isnull([21],0)+  isnull([29],0) +
			isnull([13],0) + isnull([22],0) +  isnull([30],0) +
			isnull([14],0)+ isnull([23],0) +  isnull([31],0) +
			isnull([15],0)  as Sum1

		from
		(
			select [National],DayArrival,MonthArrival,YearArrival,SUM(TotalPerson) TotalPerson
			FROM
			(
				Select 	b.Code + '' - '' + b.Name as [National], 
						Day(c.RateDate) as DayArrival, 
						month(c.RateDate) as MonthArrival, 
						Year(c.RateDate) as YearArrival,
						case when a.NoOfRoom > 1 then sum((isnull(c.NoOfAdult,0)+isnull(c.NoOfChild,0) + isnull(c.NoOfChild1,0) +isnull(c.NoOfChild2,0))*isnull(a.NoOfRoom,0))
							else Count(b.ID) end as TotalPerson
				From	dbo.Reservation a WITH (NOLOCK),
						dbo.Nationality b WITH (NOLOCK),
						dbo.ReservationRate c WITH (NOLOCK)
				Where	a.Country = b.code and c.ReservationID=a.ID
						and a.Status in (0,1,2,5,6,8)
						And month(c.RateDate)>= @FromMonth and month(c.RateDate)<= @ToMonth
						And Year(c.RateDate)>= @FromYear and Year(c.RateDate)<= @ToYear
						AND c.RoomTypeID in (SELECT * FROM dbo.function_string_to_table(@RoomType,'',''))
				group by b.Code + '' - '' + b.Name, Day(c.RateDate), month(c.RateDate), Year(c.RateDate),a.NoOfRoom

			) AS a 			
			Group by [National],DayArrival,MonthArrival,YearArrival
--			Select	b.Code + '' - '' + b.Name as [National], 
--					Day(c.RateDate) as DayArrival, 
--					month(c.RateDate) as MonthArrival, 
--					Year(c.RateDate) as YearArrival,
--					sum((isnull(c.NoOfAdult,0)+isnull(c.NoOfChild,0) + isnull(c.NoOfChild1,0) +isnull(c.NoOfChild2,0))*isnull(a.NoOfRoom,0)) as TotalPerson
--			From	dbo.Reservation a WITH (NOLOCK),
--					dbo.Nationality b WITH (NOLOCK),
--					dbo.ReservationRate c WITH (NOLOCK)
--			Where	a.Country = b.code and c.ReservationID=a.ID
--					and a.Status in (0,1,2,5,6,8)
--					And month(c.RateDate)>= @FromMonth and month(c.RateDate)<= @ToMonth
--					And Year(c.RateDate)>= @FromYear and Year(c.RateDate)<= @ToYear
--					AND c.RoomTypeID in (SELECT * FROM dbo.function_string_to_table(@RoomType,'',''))
--			group by b.Code + '' - '' + b.Name, Day(c.RateDate), month(c.RateDate), Year(c.RateDate)
		) x

		pivot
		(
		   sum(TotalPerson) for DayArrival in ([1],[2],[3],[4],[5],[6],[7],[8],[9],[10],[11],[12],[13],[14],[15],[16],[17],[18],[19],[20],[21],[22],[23],[24],[25],[26],[27],[28],[29],[30],[31])
		) as RptNational


		)RptNational 
		where [1]+[2]+[3]+[4]+[5]+[6]+[7]+[8]+[9]+[10]+[11]+[12]+[13]+[14]+[15]+[16]+[17]+[18]+[19]+[20]+[21]+[22]+[23]+[24]+[25]+[26]+[27]+[28]+[29]+[30]+[31] > 0
		Order by  YearArrival, MonthArrival, [National]
	end
	
--Stayover by room
IF(@Type = 1)
	begin
		Select * from 
		(
			select [National], MonthArrival, YearArrival,
			isnull([1],0) as [1], isnull([2],0) as [2],  isnull([3],0) as [3],
			isnull([4],0) as [4], isnull([5],0) as [5],  isnull([6],0) as [6],
			isnull([7],0) as [7], isnull([16],0) as [16],  isnull([24],0) as [24],
			isnull([8],0) as [8], isnull([17],0) as [17],  isnull([25],0) as [25],
			isnull([9],0) as [9], isnull([18],0) as [18],  isnull([26],0) as [26],
			isnull([10],0) as [10], isnull([19],0) as [19],  isnull([27],0) as [27],
			isnull([11],0) as [11], isnull([20],0) as [20],  isnull([28],0) as [28],
			isnull([12],0) as [12], isnull([21],0) as [21],  isnull([29],0) as [29],
			isnull([13],0) as [13], isnull([22],0) as [22],  isnull([30],0) as [30],
			isnull([14],0) as [14], isnull([23],0) as [23],  isnull([31],0) as [31],
			isnull([15],0) as [15],
						isnull([1],0)  + isnull([2],0) +  isnull([3],0) +
			isnull([4],0)+ isnull([5],0) +  isnull([6],0) +
			isnull([7],0)+ isnull([16],0) +  isnull([24],0) +
			isnull([8],0) + isnull([17],0)+  isnull([25],0) +
			isnull([9],0) + isnull([18],0) +  isnull([26],0) +
			isnull([10],0) + isnull([19],0)+  isnull([27],0) +
			isnull([11],0) + isnull([20],0) +  isnull([28],0) +
			isnull([12],0) + isnull([21],0)+  isnull([29],0) +
			isnull([13],0) + isnull([22],0) +  isnull([30],0) +
			isnull([14],0)+ isnull([23],0) +  isnull([31],0) +
			isnull([15],0)  as Sum1
		from
		(
			Select	b.Code + '' - '' + b.Name as [National],
					Day(c.RateDate) as DayArrival,
					month(c.RateDate) as MonthArrival,
					Year(c.RateDate) as YearArrival,
					sum(a.NoOfRoom) as TotalPerson
			From	dbo.Reservation a WITH (NOLOCK),
					dbo.Nationality b WITH (NOLOCK),
					dbo.ReservationRate c WITH (NOLOCK)
			Where	a.Country = b.code and c.ReservationID=a.ID
					and a.Status in (0,1,2,5,6,8)
					And month(c.RateDate)>= @FromMonth and month(c.RateDate)<= @ToMonth
					And Year(c.RateDate)>= @FromYear and Year(c.RateDate)<= @ToYear
					AND c.RoomTypeID in (SELECT * FROM dbo.function_string_to_table(@RoomType,'',''))
			group by b.Code + '' - '' + b.Name, Day(c.RateDate), month(c.RateDate), Year(c.RateDate)
		) x
		pivot
		(
		   sum(TotalPerson) for DayArrival in ([1],[2],[3],[4],[5],[6],[7],[8],[9],[10],[11],[12],[13],[14],[15],[16],[17],[18],[19],[20],[21],[22],[23],[24],[25],[26],[27],[28],[29],[30],[31])
		) as RptNational

		)RptNational
		where [1]+[2]+[3]+[4]+[5]+[6]+[7]+[8]+[9]+[10]+[11]+[12]+[13]+[14]+[15]+[16]+[17]+[18]+[19]+[20]+[21]+[22]+[23]+[24]+[25]+[26]+[27]+[28]+[29]+[30]+[31] > 0
		Order by  YearArrival, MonthArrival, [National]
	end
-- Arrival by room
IF(@Type = 2)
	begin
		Select * from 
		(
			select [National], MonthArrival, YearArrival,
			isnull([1],0) as [1], isnull([2],0) as [2],  isnull([3],0) as [3],
			isnull([4],0) as [4], isnull([5],0) as [5],  isnull([6],0) as [6],
			isnull([7],0) as [7], isnull([16],0) as [16],  isnull([24],0) as [24],
			isnull([8],0) as [8], isnull([17],0) as [17],  isnull([25],0) as [25],
			isnull([9],0) as [9], isnull([18],0) as [18],  isnull([26],0) as [26],
			isnull([10],0) as [10], isnull([19],0) as [19],  isnull([27],0) as [27],
			isnull([11],0) as [11], isnull([20],0) as [20],  isnull([28],0) as [28],
			isnull([12],0) as [12], isnull([21],0) as [21],  isnull([29],0) as [29],
			isnull([13],0) as [13], isnull([22],0) as [22],  isnull([30],0) as [30],
			isnull([14],0) as [14], isnull([23],0) as [23],  isnull([31],0) as [31],
			isnull([15],0) as [15],
						isnull([1],0)  + isnull([2],0) +  isnull([3],0) +
			isnull([4],0)+ isnull([5],0) +  isnull([6],0) +
			isnull([7],0)+ isnull([16],0) +  isnull([24],0) +
			isnull([8],0) + isnull([17],0)+  isnull([25],0) +
			isnull([9],0) + isnull([18],0) +  isnull([26],0) +
			isnull([10],0) + isnull([19],0)+  isnull([27],0) +
			isnull([11],0) + isnull([20],0) +  isnull([28],0) +
			isnull([12],0) + isnull([21],0)+  isnull([29],0) +
			isnull([13],0) + isnull([22],0) +  isnull([30],0) +
			isnull([14],0)+ isnull([23],0) +  isnull([31],0) +
			isnull([15],0)  as Sum1
		from
		(
			Select	b.Code + '' - '' + b.Name as [National],
					Day(a.ArrivalDate) as DayArrival,
					month(a.ArrivalDate) as MonthArrival,
					Year(a.ArrivalDate) as YearArrival,
					sum(a.NoOfRoom) as TotalPerson
			From	dbo.Reservation a WITH (NOLOCK),
					dbo.Nationality b WITH (NOLOCK)
			Where	a.Country = b.code
					and a.Status in (0,1,2,5,6,8)
					And month(a.ArrivalDate)>= @FromMonth and month(a.ArrivalDate)<= @ToMonth
					And Year(a.ArrivalDate)>= @FromYear and Year(a.ArrivalDate)<= @ToYear
					AND a.RoomTypeID in (SELECT * FROM dbo.function_string_to_table(@RoomType,'',''))
			group by b.Code + '' - '' + b.Name, Day(a.ArrivalDate), month(a.ArrivalDate), Year(a.ArrivalDate)
		) x
		pivot
		(
		   sum(TotalPerson) for DayArrival in ([1],[2],[3],[4],[5],[6],[7],[8],[9],[10],[11],[12],[13],[14],[15],[16],[17],[18],[19],[20],[21],[22],[23],[24],[25],[26],[27],[28],[29],[30],[31])
		) as RptNational

		)RptNational
		where [1]+[2]+[3]+[4]+[5]+[6]+[7]+[8]+[9]+[10]+[11]+[12]+[13]+[14]+[15]+[16]+[17]+[18]+[19]+[20]+[21]+[22]+[23]+[24]+[25]+[26]+[27]+[28]+[29]+[30]+[31] > 0
		Order by  YearArrival, MonthArrival, [National]
	end

-- Arrival by Person
IF(@Type = 3)
	begin
		Select * from 
		(
			select [National], MonthArrival, YearArrival,
			isnull([1],0) as [1], isnull([2],0) as [2],  isnull([3],0) as [3],
			isnull([4],0) as [4], isnull([5],0) as [5],  isnull([6],0) as [6],
			isnull([7],0) as [7], isnull([16],0) as [16],  isnull([24],0) as [24],
			isnull([8],0) as [8], isnull([17],0) as [17],  isnull([25],0) as [25],
			isnull([9],0) as [9], isnull([18],0) as [18],  isnull([26],0) as [26],
			isnull([10],0) as [10], isnull([19],0) as [19],  isnull([27],0) as [27],
			isnull([11],0) as [11], isnull([20],0) as [20],  isnull([28],0) as [28],
			isnull([12],0) as [12], isnull([21],0) as [21],  isnull([29],0) as [29],
			isnull([13],0) as [13], isnull([22],0) as [22],  isnull([30],0) as [30],
			isnull([14],0) as [14], isnull([23],0) as [23],  isnull([31],0) as [31],
			isnull([15],0) as [15],
						isnull([1],0)  + isnull([2],0) +  isnull([3],0) +
			isnull([4],0)+ isnull([5],0) +  isnull([6],0) +
			isnull([7],0)+ isnull([16],0) +  isnull([24],0) +
			isnull([8],0) + isnull([17],0)+  isnull([25],0) +
			isnull([9],0) + isnull([18],0) +  isnull([26],0) +
			isnull([10],0) + isnull([19],0)+  isnull([27],0) +
			isnull([11],0) + isnull([20],0) +  isnull([28],0) +
			isnull([12],0) + isnull([21],0)+  isnull([29],0) +
			isnull([13],0) + isnull([22],0) +  isnull([30],0) +
			isnull([14],0)+ isnull([23],0) +  isnull([31],0) +
			isnull([15],0)  as Sum1
		from
		(
			select [National],DayArrival,MonthArrival,YearArrival,SUM(TotalPerson) TotalPerson
			FROM
			(
				Select 	b.Code + '' - '' + b.Name as [National], 
						Day(a.ArrivalDate) as DayArrival,
						month(a.ArrivalDate) as MonthArrival,
						Year(a.ArrivalDate) as YearArrival,
						case when a.NoOfRoom > 1 then sum((isnull(a.NoOfAdult,0)+isnull(a.NoOfChild,0) + isnull(a.NoOfChild1,0) +isnull(a.NoOfChild2,0))*isnull(a.NoOfRoom,0))
						else Count(b.ID) end as TotalPerson
				From	dbo.Reservation a WITH (NOLOCK),
						dbo.Nationality b WITH (NOLOCK)
				Where	a.Country = b.code				
						and a.Status in (0,1,2,5,6,8)
						And month(a.ArrivalDate)>= @FromMonth and month(a.ArrivalDate)<= @ToMonth
						And Year(a.ArrivalDate)>= @FromYear and Year(a.ArrivalDate)<= @ToYear
						AND a.RoomTypeID in (SELECT * FROM dbo.function_string_to_table(@RoomType,'',''))
				group by b.Code + '' - '' + b.Name, Day(a.ArrivalDate), month(a.ArrivalDate), Year(a.ArrivalDate),a.NoOfRoom

			) AS a Group by [National],DayArrival,MonthArrival,YearArrival

--			Select	b.Code + '' - '' + b.Name as [National],
--					Day(a.ArrivalDate) as DayArrival,
--					month(a.ArrivalDate) as MonthArrival,
--					Year(a.ArrivalDate) as YearArrival,
--					sum((isnull(a.NoOfAdult,0)+isnull(a.NoOfChild,0) + isnull(a.NoOfChild1,0) +isnull(a.NoOfChild2,0))*isnull(a.NoOfRoom,0)) as TotalPerson
--			From	dbo.Reservation a WITH (NOLOCK),
--					dbo.Nationality b WITH (NOLOCK)
--			Where	a.Country = b.code
--					and a.Status in (0,1,2,5,6,8)
--					And month(a.ArrivalDate)>= @FromMonth and month(a.ArrivalDate)<= @ToMonth
--					And Year(a.ArrivalDate)>= @FromYear and Year(a.ArrivalDate)<= @ToYear
--					AND a.RoomTypeID in (SELECT * FROM dbo.function_string_to_table(@RoomType,'',''))
--			group by b.Code + '' - '' + b.Name, Day(a.ArrivalDate), month(a.ArrivalDate), Year(a.ArrivalDate)
		) x
		pivot
		(
		   sum(TotalPerson) for DayArrival in ([1],[2],[3],[4],[5],[6],[7],[8],[9],[10],[11],[12],[13],[14],[15],[16],[17],[18],[19],[20],[21],[22],[23],[24],[25],[26],[27],[28],[29],[30],[31])
		) as RptNational

		)RptNational
		where [1]+[2]+[3]+[4]+[5]+[6]+[7]+[8]+[9]+[10]+[11]+[12]+[13]+[14]+[15]+[16]+[17]+[18]+[19]+[20]+[21]+[22]+[23]+[24]+[25]+[26]+[27]+[28]+[29]+[30]+[31] > 0
		Order by  YearArrival, MonthArrival, [National]
	end
	
	
END





')
GO
IF OBJECT_ID(N'dbo.[spRptNationalCompareStatistics]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spRptNationalCompareStatistics]
	@FromMonth datetime = ''2018-11-01'',
	@ToMonth datetime = ''2018-12-31'',
	@Status nvarchar(25) = ''0'''',''''1'''',''''2'',
	@SortOder int = ''4'',
	@PrevFromMonth datetime = ''2018-11-01'',
	@PrevToMonth datetime = ''2018-12-31'',
	  @Zone nvarchar(MAX) = NULL 

AS
BEGIN 				
		DECLARE @sql varchar(MAX)
		DECLARE @sql1 varchar(MAX)
		DECLARE @sql2 varchar(MAX)
		DECLARE @sql3 varchar(MAX)
		DECLARE @Condition varchar(MAX)

   
    
--Profile a WITH (NOLOCK) , Nationality b WITH (NOLOCK) ,
  SET @sql1 = ''
        DECLARE @TotalArr Decimal
        DECLARE @TotalNight Decimal
        DECLARE @TotalArrPreYear Decimal
        DECLARE @TotalNightPreYear Decimal
        DECLARE @TotalRoomNight Decimal
        DECLARE @TotalRoomNightPreYear Decimal

        -- Total Person
        SET @TotalArr = ISNULL((
            SELECT SUM(c.NoOfAdult + c.NoOfChild + c.NoOfChild1 + c.NoOfChild2)
            FROM Profile a WITH (NOLOCK)
            JOIN Nationality b WITH (NOLOCK) ON a.NationalityID = b.ID
            JOIN Reservation c WITH (NOLOCK) ON a.ID = c.ProfileIndividualID
            JOIN ReservationRate r WITH (NOLOCK) ON c.ID = r.ReservationID
          left  JOIN RoomType rm WITH (NOLOCK) ON rm.Code = c.RoomType
            WHERE c.ReservationNo > 0
                AND c.RoomType <> ''''XXX''''
                AND c.Status NOT IN (3, 4, 7)
                AND DATEDIFF(DAY, r.RateDate, '''''' + CONVERT(VARCHAR, @FromMonth) + '''''') <= 0
                AND DATEDIFF(DAY, r.RateDate, '''''' + CONVERT(VARCHAR, @ToMonth) + '''''') >= 0
            '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

        ), 0)

        -- Total Bed Night
        SET @TotalNight = ISNULL((
            SELECT SUM((c.NoOfAdult + c.NoOfChild + c.NoOfChild1 + c.NoOfChild2) * NoOfNight)
            FROM Reservation c WITH (NOLOCK)
            JOIN ReservationRate r WITH (NOLOCK) ON c.ID = r.ReservationID
           left  JOIN RoomType rm WITH (NOLOCK) ON rm.Code = c.RoomType
            WHERE c.ReservationNo > 0
                AND c.RoomType <> ''''XXX''''
                AND c.Status IN ('''''' + @Status + '''''')
                AND DATEDIFF(DAY, r.RateDate, '''''' + CONVERT(VARCHAR, @FromMonth) + '''''') <= 0
                AND DATEDIFF(DAY, r.RateDate, '''''' + CONVERT(VARCHAR, @ToMonth) + '''''') >= 0
              '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

        ), 0)

        -- Total Room Night
        SET @TotalRoomNight = ISNULL((
            SELECT SUM(NoOfRoom * NoOfNight)
            FROM Reservation c WITH (NOLOCK)
            JOIN ReservationRate r WITH (NOLOCK) ON c.ID = r.ReservationID
    left  JOIN RoomType rm WITH (NOLOCK) ON rm.Code = c.RoomType
            WHERE c.ReservationNo > 0
                AND c.RoomType <> ''''XXX''''
                AND c.Status IN ('''''' + @Status + '''''')
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @FromMonth) + '''''') <= 0
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @ToMonth) + '''''') >= 0
            '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN'' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

        ), 0)

        -- Total Arr Prev Year
        SET @TotalArrPreYear = ISNULL((
            SELECT SUM((c.NoOfAdult + c.NoOfChild + c.NoOfChild1 + c.NoOfChild2) * NoOfRoom)
            FROM Profile a WITH (NOLOCK)
            JOIN Nationality b WITH (NOLOCK) ON a.NationalityID = b.ID
            JOIN Reservation c WITH (NOLOCK) ON a.ID = c.ProfileIndividualID
     left  JOIN RoomType rm WITH (NOLOCK) ON rm.Code = c.RoomType
            WHERE c.ReservationNo > 0
                AND c.RoomType <> ''''XXX''''
                AND c.Status IN ('''''' + @Status + '''''')
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @PrevFromMonth) + '''''') <= 0
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @PrevToMonth) + '''''') >= 0
           '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

        ), 0)

        -- Total BedNight Prev Year
        SET @TotalNightPreYear = ISNULL((
            SELECT SUM((c.NoOfAdult + c.NoOfChild + c.NoOfChild1 + c.NoOfChild2) * NoOfRoom * NoOfNight)
            FROM Profile a WITH (NOLOCK)
            JOIN Nationality b WITH (NOLOCK) ON a.NationalityID = b.ID
            JOIN Reservation c WITH (NOLOCK) ON a.ID = c.ProfileIndividualID
    left  JOIN RoomType rm WITH (NOLOCK) ON rm.Code = c.RoomType
            WHERE c.ReservationNo > 0
                AND c.RoomType <> ''''XXX''''
                AND c.Status IN ('''''' + @Status + '''''')
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @PrevFromMonth) + '''''') <= 0
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @PrevToMonth) + '''''') >= 0
            '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

        ), 0)

        -- Total RoomNight Prev Year
        SET @TotalRoomNightPreYear = ISNULL((
            SELECT SUM(NoOfRoom * NoOfNight)
            FROM Profile a WITH (NOLOCK)
            JOIN Nationality b WITH (NOLOCK) ON a.NationalityID = b.ID
            JOIN Reservation c WITH (NOLOCK) ON a.ID = c.ProfileIndividualID
    left  JOIN RoomType rm WITH (NOLOCK) ON rm.Code = c.RoomType
            WHERE c.ReservationNo > 0
                AND c.RoomType <> ''''XXX''''
                AND c.Status IN ('''''' + @Status + '''''')
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @PrevFromMonth) + '''''') <= 0
                AND DATEDIFF(DAY, c.ArrivalDate, '''''' + CONVERT(VARCHAR, @PrevToMonth) + '''''') >= 0
        '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

        ), 0)
    ''

SET @sql =''SELECT _a0.Nationality,
				_a0.Description,
				a.ArrAdult,
				a.ArrChild,
				a.ArrChild1,
				a.ArrChild2,
				IsNull(a.ArrTotal,0) AS ArrTotal,					  	 		
				CASE WHEN @TotalArr =0 THEN 0.00 ELSE Convert(decimal(18,2),((a.ArrTotal/@TotalArr)*100)) END AS ArrPercen,
				a.NightAdult,
				a.NightChild,
				a.NightChild1,
				a.NightChild2,
				a.RoomNight,
				IsNull(a.NightTotal,0) AS NightTotal,
				CASE WHEN @TotalNight=0 THEN 0 ELSE Convert(decimal(18,2),((a.NightTotal/@TotalNight)*100)) END AS BedNightPercen,
				CASE WHEN @TotalRoomNight=0 THEN 0 ELSE Convert(decimal(18,2),((a.RoomNight/@TotalRoomNight)*100)) END AS RoomNightPercen,

				IsNull(b.ArrPreYear,0) AS ArrPreYear,
				CASE WHEN @TotalArrPreYear=0 THEN 0 ELSE Convert(decimal(18,2),((b.ArrPreYear/@TotalArrPreYear)*100)) END AS ArrPrevYPercen,
				IsNull(b.NightPreYear,0) AS NightPreYear,
				CASE WHEN @TotalNightPreYear=0 THEN 0 ELSE Convert(decimal(18,2),((b.NightPreYear/@TotalNightPreYear)*100)) END AS NightPreYPercen,
				CASE WHEN @TotalRoomNightPreYear=0 THEN 0 ELSE Convert(decimal(18,2),((b.RoomNightPreYear/@TotalRoomNightPreYear)*100)) END AS RoomNightPreYPercen,
				(a.NightTotal - IsNull(b.NightPreYear,0)) AS ProfitLoss,
				CASE WHEN b.NightPreYear = 0 THEN 100.00 ELSE Convert(decimal(18,2),((Convert(decimal(18,2),a.NightTotal) - Convert(decimal(18,2),IsNull(b.NightPreYear,0)))/b.NightPreYear)*100) END AS ProfitLossPercen,

				(a.RoomNight - IsNull(b.RoomNightPreYear,0)) AS RoomNightProfitLoss,
				CASE WHEN b.RoomNightPreYear = 0 THEN 100.00 ELSE Convert(decimal(18,2),((Convert(decimal(18,2),a.RoomNight) - Convert(decimal(18,2),IsNull(b.RoomNightPreYear,0)))/b.RoomNightPreYear)*100) END AS RoomNightProfitLossPercen,
				
				CASE WHEN IsNull(a.ArrTotal,0) = 0 THEN 0.0 ELSE Convert(decimal(18,2),Convert(decimal(18,2),a.NightTotal)/Convert(decimal(18,2),a.ArrTotal)) END AS StayDur,
				CASE WHEN IsNull(b.ArrPreYear,0) = 0 THEN 0.0 ELSE Convert(decimal(18,2),Convert(decimal(18,2),b.NightPreYear)/Convert(decimal(18,2),b.ArrPreYear)) END AS PYStayDur,
				
				b.RoomNightPreYear
		FROM
	
		(SELECT	DISTINCT 
				b.Code AS Nationality, 				
				b.Name AS Description
		FROM	Profile a WITH (NOLOCK) , Nationality b WITH (NOLOCK) , Reservation c WITH (NOLOCK) 
		WHERE	a.NationalityID = b.ID 
				AND a.ID = c.ProfileIndividualID
				AND ReservationNo > 0
				AND RoomType <> ''+char(39)+''XXX''+char(39)+'' 
				AND c.Status IN (''+ char(39)+@Status+ char(39) +'') ) AS _a0

	LEFT JOIN

		(SELECT	DISTINCT 
				b.Code AS Nationality, 				
				SUM(c.NoOfAdult) AS ArrAdult,
				SUM(c.NoOfChild) AS ArrChild,
				SUM(c.NoOfChild1) AS ArrChild1,
				SUM(c.NoOfChild2) AS ArrChild2,
				(SUM(c.NoOfAdult) + SUM(c.NoOfChild) + SUM(c.NoOfChild1) + SUM(c.NoOfChild2)) AS ArrTotal,
				--+ Count(c.NoOfChild) + Count(c.NoOfChild1) +Count(c.NoOfChild2)) AS ArrTotal,
				SUM(c.NoOfAdult*NoOfNight) AS NightAdult,
				SUM(c.NoOfChild*NoOfNight) AS NightChild,
				SUM(c.NoOfChild1*NoOfNight) AS NightChild1,
				SUM(c.NoOfChild2*NoOfNight) AS NightChild2,
				(SUM(c.NoOfAdult*NoOfNight) + SUM(c.NoOfChild*NoOfNight) + SUM(c.NoOfChild1*NoOfNight) +SUM(c.NoOfChild2*NoOfNight)) AS NightTotal,
				SUM(NoOfRoom) AS RoomNight,
				b.Name AS Description

		FROM	
		Profile a WITH (NOLOCK) , Nationality b WITH (NOLOCK) , 
		Reservation c WITH (NOLOCK) , ReservationRate r WITH (NOLOCK)    , RoomType rm WITH (NOLOCK)      
		WHERE	a.NationalityID = b.ID And 
				c.ID = r.ReservationID
				AND a.ID = c.ProfileIndividualID
				AND c.ReservationNo > 0
				--AND c.ArrivalDate <> c.DepartureDate
				AND c.RoomType <> ''+char(39)+''XXX''+char(39)+''
				AND c.Status IN (''+ char(39)+@Status+ char(39) +'')
				AND DATEDIFF(month, r.RateDate, '''''' + Convert(varchar,@FromMonth) + '''''') <= 0 
				AND DATEDIFF(month, r.RateDate, '''''' + Convert(varchar,@ToMonth) + '''''') >= 0      '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

		GROUP BY b.Code, b.Name ) 	AS a
	
	''
SET @sql2 =	''
	ON _a0.Nationality = a.Nationality	LEFT JOIN
		
		(SELECT DISTINCT b.Code AS Nationality,
				(SUM(c.NoOfAdult) + SUM(c.NoOfChild) + SUM(c.NoOfChild1) +SUM(c.NoOfChild2)) AS ArrPreYear,
				(SUM(c.NoOfAdult*NoOfNight) + SUM(c.NoOfChild*NoOfNight) + SUM(c.NoOfChild1*NoOfNight) +SUM(c.NoOfChild2*NoOfNight)) AS NightPreYear,
				SUM(NoOfRoom*NoOfNight) AS RoomNightPreYear
		FROM	Profile a WITH (NOLOCK) , Nationality b WITH (NOLOCK) , Reservation c WITH (NOLOCK)      , RoomType rm WITH (NOLOCK)  
		WHERE	a.NationalityID = b.ID 
			AND a.ID = c.ProfileIndividualID
			AND ReservationNo > 0
			AND c.RoomType <> ''+char(39)+''XXX''+char(39)+''
			AND c.Status IN (''+ char(39)+@Status+ char(39) +'')
			AND DATEDIFF(day, c.ArrivalDate,'''''' + Convert(varchar,@PrevFromMonth) + '''''') <= 0 
			AND DATEDIFF(day, c.ArrivalDate, '''''' + Convert(varchar,@PrevToMonth) + '''''') >= 0  '' + CASE WHEN ISNULL(@Zone,'''') <> '''' THEN '' AND rm.ZoneCode IN ('''''' + REPLACE(@Zone, '','', '''''','''''') + '''''') '' ELSE '''' END + ''

		GROUP BY b.Code, b.Name ) AS b	

	ON _a0.Nationality = b.Nationality 

	WHERE (ArrTotal > 0 OR NightTotal > 0 OR ArrPreYear > 0 OR NightPreYear > 0) 
		''
/*		
		SET @sql3 = ''	
	ON _a0.Nationality = a.Nationality	LEFT JOIN	
		(SELECT n.Code AS Nationality, n.Name AS Description,  SUM(c.Amount)AS Revenue		   
						FROM  dbo.FolioDetail AS c, 
						dbo.Folio AS f, 
						dbo.Transactions AS b  ,
						dbo.TransactionSubGroup AS e, 
						dbo.TransactionGroup AS d,
						Profile a WITH (NOLOCK) , Nationality n WITH (NOLOCK) , Reservation r WITH (NOLOCK) 
						WHERE  a.NationalityID = n.ID 
						AND a.ID = r.ProfileIndividualID AND 
						f.ID = c.FolioID AND
						f.ReservationID = r.ID AND
						c.TransactionCode = b.Code AND
						b.TransactionSubGroupID = e.ID AND
						c.TransactionGroupID = d.ID 
						GROUP BY n.Code, n.Name ) AS c
		ON _a0.Nationality = c.Nationality 

		''
*/
		
SET @Condition = '''';
	IF(@SortOder = 0)
		SET @Condition = @Condition + ''ORDER BY ProfitLoss DESC''
	IF(@SortOder = 1)
		SET @Condition = @Condition + ''ORDER BY NightTotal DESC''
	IF(@SortOder = 2)
		SET @Condition = @Condition + ''ORDER BY ArrTotal DESC''
	IF(@SortOder = 3)
		SET @Condition = @Condition + ''ORDER BY StayDur DESC''
	IF(@SortOder = 4)
		SET @Condition = @Condition + ''ORDER BY Nationality ASC''

exec (@sql1 + @sql +@sql2+ @sql3+ @Condition)

END

')
GO
IF OBJECT_ID(N'dbo.[spRptNoShow]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spRptNoShow]
	@dtpFromDate AS datetime,
	@dtpToDate AS datetime,
	@RoomClassID As nvarchar(50) ,
		@Zone AS nvarchar(100) 
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	DECLARE @ZoneList NVARCHAR(200)

	SET @ZoneList = '','' + ISNULL(@Zone, '''') + '',''
SET @sql =''
    SELECT DISTINCT 
                 a.RoomNo, a.LastName, a.ArrivalDate, a.DepartureDate, a.RoomType, a.MarketCode, a.ReservationTypeCode, a.RateCode, a.NoOfRoom, a.NoOfNight, 
                 a.TotalAmount, c.AmountMaster AS DepositPaid, a.ConfirmationNo, a.BusinessBlockCode, a.PaymentMethod, a.CreditCardNo, a.ExpirationDate, 
                 b.Rate AS RateAmount, AgentName AS Agent, CompanyName AS Company, SourceName AS Source
	FROM         dbo.Reservation AS a WITH (NOLOCK) LEFT JOIN
                 dbo.DepositPayment AS c WITH (NOLOCK) ON a.ID = c.ReservationID LEFT OUTER JOIN
                 dbo.ReservationRate AS b WITH (NOLOCK) ON a.ID = b.ReservationID LEFT OUTER JOIN
                 dbo.RoomType AS d WITH (NOLOCK) ON a.RoomTypeID = d.ID
	WHERE   DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@dtpFromDate) + '''''') <= 0 
		    AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@dtpToDate) + '''''') >= 0 
		    AND a.Status= 7 And a.RoomType <>''''XXX''''''

SET @Condition = '''';

IF(@RoomClassID <> 0)
	SET @Condition = @Condition + '' AND d.RoomClassID = ''+ char(39)+@RoomClassID+ char(39)

	IF(@Zone IS NOT NULL AND @Zone <> '''')
		SET @Condition += '' AND ('''''' + @ZoneList + '''''' LIKE ''''%,'''' + CAST(d.ZoneCode AS NVARCHAR) + '''',%'''')''

exec(@sql + @Condition)

END

--Select * from reservation where Status =7 And RoomType <>''XXX''
')
GO
IF OBJECT_ID(N'dbo.[spRptProfileProductivity]') IS NOT NULL
EXEC(N'

-- =============================================
-- Author:		DUCNT
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
-- exec [spRptProfileProductivity] ''02/06/09'',''12/18/10'',''''
ALTER PROCEDURE [dbo].[spRptProfileProductivity]
	@FromDate datetime,
	@ToDate datetime,
	@Name nvarchar(200)
AS
BEGIN
IF  EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N''[dbo].[rmgtmpProfileProductivity]'') AND type in (N''U''))
DROP TABLE [dbo].[rmgtmpProfileProductivity]

CREATE TABLE [dbo].[rmgtmpProfileProductivity](
	[ReservationID] [int],
	[RoomClass] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[RoomNo] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[RoomType] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[GuestName] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[ResvStatus] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[ArrDate] [Datetime],
	[DepDate] [Datetime],
	[NoOfNight] [int],
	[RoomRevenue] [decimal],--(8,3),
	[F&BRevenue] [decimal],--(8,3),
	[OtherRevenue] [decimal],--(8,3),
	[TotalRevenue] [decimal],--(8,3),
	[NonRevenue] [decimal],--(8,3),
	[IsPayment] [bit],
) ON [PRIMARY]

declare @sql nvarchar(3000)
set @sql = '' insert into [rmgtmpProfileProductivity] ([ReservationID],[RoomClass],[RoomNo],[RoomType],[GuestName],[ResvStatus],[ArrDate],[DepDate],[NoOfNight],[RoomRevenue]
										 	,[F&BRevenue],[OtherRevenue],[TotalRevenue],[NonRevenue])
	select distinct a.ID,d.Code as ''''Room Class'''', b.RoomNo as ''''Room No'''', c.Code as ''''Room Type'''', f.Account as ''''Guest Name''''
			, dbo.fnGetRsvStatus(a.Status) as ''''Resv Status'''', a.ArrivalDate as ''''Arr Date'''', a.DepartureDate as ''''Dep Date'''',a.NoOfNight as ''''Resv Nights''''
			, 0,0,0,0,0

	from Reservation as a WITH (NOLOCK) , Room as b WITH (NOLOCK) , RoomType as c WITH (NOLOCK) , RoomClass as d WITH (NOLOCK) , ReservationRate as e WITH (NOLOCK) , [Profile] as f WITH (NOLOCK) , ReservationType as g WITH (NOLOCK) 
		
	where a.ID = e.ReservationID and b.ID = e.RoomID and b.RoomTypeID = c.ID and c.RoomClassID = d.ID and a.ProfileIndividualID = f.ID 
		and a.MainGuest = 1 and a.ReservationNo>0 and a.ReservationTypeID = g.ID and g.Deduct=1 and c.IsPseudo<>1
		and (a.Status = 1 or a.Status=6 or a.Status = 2)
		and datediff(day,a.ArrivalDate,''''''+convert(nvarchar,@FromDate)+'''''')<=0 and datediff(day,a.ArrivalDate,''''''+convert(nvarchar,@ToDate)+'''''')>=0 
	
		''
if(@Name='''') -- neu ko chon Name
exec(@sql)
else -- neu chon Name
exec(@sql+'' and f.Account = ''''''+@Name+'''''''')


update [rmgtmpProfileProductivity] set [F&BRevenue] = isnull((select sum([dbo].[fnGetRoomRevenueInHouse](a.ID,a.ArrivalDate,a.DepartureDate,1,1)) from Reservation as a where
	   (a.Status = 1 or a.Status=6 or a.Status = 2) and a.ReservationNo>0 and a.MainGuest=1
	   and [rmgtmpProfileProductivity].ReservationID = a.ID ),0)
update [rmgtmpProfileProductivity] set [OtherRevenue] = isnull((select sum([dbo].[fnGetRoomRevenueInHouse](a.ID,a.ArrivalDate,a.DepartureDate,1,5)) from Reservation as a where
	   (a.Status = 1 or a.Status=6 or a.Status = 2) and a.ReservationNo>0 and a.MainGuest=1
	   and [rmgtmpProfileProductivity].ReservationID = a.ID ),0)
update [rmgtmpProfileProductivity] set [NonRevenue] = isnull((select sum([dbo].[fnGetRoomRevenueInHouse](a.ID,a.ArrivalDate,a.DepartureDate,1,4)) from Reservation as a where
	   (a.Status = 1 or a.Status=6 or a.Status = 2) and a.ReservationNo>0 and a.MainGuest=1
	   and [rmgtmpProfileProductivity].ReservationID = a.ID ),0)


--update [rmgtmpProfileProductivity] set [IsPayment] = case when (select a.IsPasserBy from Reservation as a
--																where a.ID = [rmgtmpProfileProductivity].ReservationID)=1 and 
--														  (select count(b.ARNo) from Reservation as a, Folio as b
--																where a.ID = [rmgtmpProfileProductivity].ReservationID
--																and a.ID = b.ReservationID) is not null  then 1
--														when 
--																(select a.IsPasserBy from Reservation as a
--																where a.ID = [rmgtmpProfileProductivity].ReservationID)=0 or 
--														  (select top 1 b.ARNo from Reservation as a, Folio as b
--																where a.ID = [rmgtmpProfileProductivity].ReservationID
--																and a.ID = b.ReservationID order by b.ARNo desc) is null  then 0
--													end

update [rmgtmpProfileProductivity] set [RoomRevenue] = 
isnull((select sum([dbo].[fnGetRoomRevenueInHouse](a.ID,a.ArrivalDate,a.DepartureDate,1,0)) from Reservation as a where
	   (a.Status = 1 or a.Status=6 or a.Status = 2) and a.ReservationNo>0 and a.MainGuest=1
	   and [rmgtmpProfileProductivity].ReservationID = a.ID ),0)

--case 
--														   when [IsPayment]=0 then isnull((select sum(b.AmountMaster) from Reservation as a, FolioDetail as b where a.ID = b.ReservationID
--																and b.GroupCode = ''ROOM'' and a.ID = [rmgtmpProfileProductivity].ReservationID and b.Status=0 and b.IsSplit=0
--															),0)
--															when [IsPayment]=1 then null
--															end

update [rmgtmpProfileProductivity] set [TotalRevenue] = [F&BRevenue]+[OtherRevenue]+[RoomRevenue]

select * from [rmgtmpProfileProductivity] order by RoomNo
END











')
GO
IF OBJECT_ID(N'dbo.[spRptReservationByCompany]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spRptReservationByCompany]
	@FromDate Datetime,
	@ToDate Datetime,
	@RoomClass nvarchar(50),
	@RoomType nvarchar(100),
	@Company nvarchar(100),
	@Agent nvarchar(100),
	@Source nvarchar(100),
	@Group nvarchar(100),
	@RateCode nvarchar(100),
	@ReservationType nvarchar(100),
	@NoOfRoom nvarchar(5),
	@SearchCrip nvarchar(10),
	@SortOrder nvarchar(10),
	@Zone nvarchar(100) = NULL
AS
BEGIN
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)
	
SET @sql =''SELECT a.RoomNo, 
				  b.Account, 
				  a.CompanyName AS Company, 
				  a.AgentName AS Agent, 
				  a.SourceName AS Source,
				  a.GroupName AS [Group],
                  a.ArrivalDate, 
				  a.DepartureDate, 
				  a.NoOfAdult, 
				  a.NoOfChild, 
			      a.NoOfChild1, 
                  a.NoOfRoom, 
				  a.NoOfNight, 
				  a.ReservationTypeCode ,
				  a.RoomType, 
                  a.MarketCode, 
				  a.NoPost, 
				  a.SourceCode, 
			      d.LoginName, 
			      a.CreateDate, 
                  a.RateCode, 
				  a.Rate, 
				  (((a.RateAfterTax - ((a.DiscountRate * a.RateAfterTax)/100)- a.DiscountAmount))* a.NoOfNight) AS RateFinal,
				  a.Packages,
				  c.RoomClassID, 
				  a.CurrencyID,
				  c.RoomClassCode AS RoomClass

FROM			  dbo.Reservation a WITH (NOLOCK) INNER JOIN
				  dbo.Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID INNER JOIN
				  dbo.RoomType c WITH (NOLOCK) ON a.RoomTypeID = c.ID LEFT OUTER JOIN				  
				  dbo.Users d WITH (NOLOCK) ON a.UserInsertID = d.ID LEFT OUTER JOIN
				  dbo.RoomType rt WITH (NOLOCK) ON a.RoomType = rt.Code LEFT OUTER JOIN		 
				  dbo.ReservationType n WITH (NOLOCK) ON a.ReservationTypeID = n.ID

WHERE		      c.IsPseudo = 0 
				  AND n.Deduct = 1
				  AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 
				  AND DATEDIFF(day,a.ArrivalDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 
				  AND a.ReservationNo > 0 
				  AND a.PostingMaster = 0
				  and a.MainGuest = 1 ''

SET @Condition = '''';
--Filter-------------
IF(@RoomClass <> '''')
	SET @Condition = @Condition + '' AND c.RoomClassCode IN (''+ char(39)+@RoomClass+ char(39)+'')''

IF(@RoomType <> '''')
	SET @Condition = @Condition + '' AND a.RoomType IN (''+ char(39)+@RoomType+ char(39)+'')''

IF (@Zone IS NOT NULL AND @Zone <> '''')
	SET @Condition += '' AND rt.ZoneID IN ('' + @Zone + '')''

--Search Criterie
--@Company
if(@SearchCrip <> '''')
begin
	IF (@SearchCrip = 0)
	begin
		IF(@Company <> 0)
			SET @Condition = @Condition + '' AND a.ProfileCompanyID = ''+ char(39)+@Company+ char(39)

		IF(@Company = '''')
			SET @Condition = @Condition + '' AND a.ProfileCompanyID <> 0''
	end
--@Agent
IF(@SearchCrip = 1)
	begin
		IF(@Agent <> 0)
			SET @Condition = @Condition + '' AND a.ProfileAgentID = ''+ char(39)+@Agent+ char(39)

		IF(@Agent = '''')
			SET @Condition = @Condition + '' AND a.ProfileAgentID <> 0''
	end
--@Source
IF(@SearchCrip = 2)
	begin
		IF(@Source <> 0)
			SET @Condition = @Condition + '' AND a.ProfileSourceID = ''+ char(39)+@Source+ char(39)

		IF(@Source = '''')
			SET @Condition = @Condition + '' AND a.ProfileSourceID <> 0''
	end
--@Group
IF(@SearchCrip = 3)
	begin
		IF(@Group <> 0)
			SET @Condition = @Condition + '' AND a.ProfileGroupID = ''+ char(39)+@Group+ char(39)

		IF(@Group = '''')
			SET @Condition = @Condition + '' AND a.ProfileGroupID <> 0''
	end
--@RateCode
IF(@SearchCrip = 4)
	begin
		IF(@RateCode IS NOT NULL AND @RateCode <> '''')
			SET @Condition = @Condition + '' AND a.RateCode = ''+ char(39)+@RateCode+ char(39)

		IF(@RateCode = '''')
			SET @Condition = @Condition + '' AND a.RateCode <> ''+ char(39)+ '''' + char(39)
	end

--@ReservationType
IF(@SearchCrip = 5)
	begin
		IF(@ReservationType IS NOT NULL AND @ReservationType <> '''')
			SET @Condition = @Condition + '' AND a.ReservationTypeCode = ''+ char(39)+@ReservationType+ char(39)

		IF(@ReservationType = '''')
			SET @Condition = @Condition + '' AND a.ReservationTypeCode <> ''+ char(39)+ '''' + char(39)
	end
end
IF(@NoOfRoom IS NOT NULL AND @NoOfRoom <> '''')
	SET @Condition = @Condition + '' AND a.ConfirmationNo IN (SELECT ConfirmationNo FROM Reservation 
									WHERE ReservationNo > 0 
									AND PostingMaster = 0
								    AND DATEDIFF(day,ArrivalDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 
									AND DATEDIFF(day,ArrivalDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 
									GROUP BY ConfirmationNo HAVING SUM(NoOfRoom) >= ''+ char(39)+ @NoOfRoom + char(39)+'' )''


--Sort Order-----

IF(@SortOrder = 0)
	SET @Condition = @Condition + '' ORDER BY b.Account''

IF(@SortOrder = 1)
	SET @Condition = @Condition + '' ORDER BY a.ArrivalDate''

IF(@SortOrder = 2)
	SET @Condition = @Condition + '' ORDER BY a.MarketCode''

IF(@SortOrder = 3)
	SET @Condition = @Condition + '' ORDER BY a.RoomNo''


exec(@sql + @Condition)


END













































')
GO
IF OBJECT_ID(N'dbo.[spRptReservationStatistic]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spRptReservationStatistic]	
	@Month datetime = ''09/02/2018'',
    @zone nvarchar(MAX) = NULL
AS
BEGIN
    -- thinh them: lay ra tong so ngay trong 1 thang
    declare @TotalDays int;
    set @TotalDays = (SELECT DATEPART(dd, DATEADD(dd, DATEPART(dd, DATEADD(mm, 1, @Month)) * -1, DATEADD(mm, 1, @Month))));
    declare @RoomInventory int = (isnull((select Count(a.ID) from Room as a, RoomType as b where a.RoomTypeCode = b.Code and b.IsPseudo <> 1 AND (b.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ) * @TotalDays, 1));

    IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N''[dbo].[rmgtmpReservationStatistic]'') AND type in (N''U''))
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
    set @sql = ''insert into [rmgtmpReservationStatistic]([MarketID],[MarketCode],[NoOfRoom],[RoomRevenue],[FBRevenue],[MISCRevenue],[ADR],[OCCPercent],[NoOfGuest],[PecentMultiOcc],[MultiOcc],[SingleOcc], [DaysOfMonth]) select ID, Code, 0,0,0,0,0,0,0,0,0,0,0 from Market'';
    exec(@sql + '' order by Code'');
    declare @MasterCur nvarchar(3);
    set @MasterCur = dbo.getMasterCurrency();

    update [rmgtmpReservationStatistic] 
    set [DaysOfMonth] = (isnull((select Count(a.ID) from Room as a, RoomType as b where a.RoomTypeCode = b.Code and b.IsPseudo <> 1 AND (b.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ) * @TotalDays, 1));

    update [rmgtmpReservationStatistic] 
    set [NoOfRoom] = isnull((select sum(a.noofroom) from Reservation as a
    join RoomType as r on a.RoomType = r.Code
    join reservationrate as b WITH (NOLOCK) on a.ID = b.ReservationID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month) 
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.ReservationNo > 0 and a.MainGuest = 1 and a.RoomType <> ''XXX'' and a.Status <> 7
    and ( @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [MultiOcc] = isnull((select sum(a.noofroom) from Reservation as a
     join RoomType as r on a.RoomType = r.Code
    join reservationrate as b WITH (NOLOCK) on a.ID = b.ReservationID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month) 
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.ReservationNo > 0 and a.MainGuest = 1 AND a.NoOfAdult + a.NoOfChild + a.NoOfChild1 > 1 and a.RoomType <> ''XXX'' and a.Status <> 7
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [SingleOcc] = isnull((select sum(a.noofroom) from Reservation as a
      join RoomType as r on a.RoomType = r.Code
    join reservationrate as b WITH (NOLOCK) on a.ID = b.ReservationID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month) 
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.ReservationNo > 0 and a.MainGuest = 1 AND a.NoOfAdult + a.NoOfChild + a.NoOfChild1 = 1 and a.RoomType <> ''XXX'' and a.Status <> 7
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [NoOfGuest] = isnull((select sum(((a.NoOfAdult) + (a.NoOfChild) + (a.NoOfChild1) * (a.noofnight)) * (a.Noofroom)) from Reservation as a
      join RoomType as r on a.RoomType = r.Code
    join reservationrate b on a.ID = b.ReservationID
    join ReservationType as c on a.ReservationTypeID = c.ID
    where a.MarketID = [rmgtmpReservationStatistic].MarketID
    and datepart(month,b.rateDate) = datepart(month,@Month)
    and datepart(YEAR,b.rateDate) = datepart(YEAR,@Month)
    and a.Status <> 3 and a.Status <> 4 and a.MainGuest = 1 and a.RoomType <> ''XXX'' and a.Status <> 7
    and c.Deduct = 1 and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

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
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR b.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) 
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
    and b.GroupCode = ''ROOM''
    and ((b.IsSplit = 1 and b.RowState = 1) or (b.IsSplit = 1 and b.RowState = 2))
    and b.Status = 0
    and d.RoomType <> ''XXX''
    and d.Status not in (3, 4, 7)
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [FBRevenue] = isnull((select sum(b.AmountBeforeTax) from FolioDetail as b WITH (NOLOCK)
    join Transactions as c WITH (NOLOCK) on b.TransactionCode = c.Code
    join Reservation as d WITH (NOLOCK) on d.ID = b.ReservationID
     join RoomType as r on d.RoomType = r.Code
    where d.MarketID = [rmgtmpReservationStatistic].MarketID
    and datediff(month, @Month, b.TransactionDate) = 0 
    and b.GroupCode = ''F&B''
    and ((b.IsSplit = 1 and b.RowState = 1) or (b.IsSplit = 1 and b.RowState = 2))
    and b.Status = 0
    and d.RoomType <> ''XXX''
    and d.Status not in (3, 4, 7)
    and (  @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [MISCRevenue] = isnull((select sum(b.AmountBeforeTax) from FolioDetail as b WITH (NOLOCK)
    join Transactions as c WITH (NOLOCK) on b.TransactionCode = c.Code
    join Reservation as d WITH (NOLOCK) on d.ID = b.ReservationID
        join RoomType as r on d.RoomType = r.Code
    where d.MarketID = [rmgtmpReservationStatistic].MarketID
    and datediff(month, @Month, b.TransactionDate) = 0 
    and b.GroupCode = ''MIS''
    and ((b.IsSplit = 1 and b.RowState = 1) or (b.IsSplit = 1 and b.RowState = 2))
    and b.Status = 0
    and d.RoomType <> ''XXX''
    and d.Status not in (3, 4, 7)
    and ( @zone IS NULL 
    OR LTRIM(RTRIM(@zone)) = '''' 
    OR r.ZoneCode IN (SELECT value FROM STRING_SPLIT(@zone, '',''))) ), 0);

    update [rmgtmpReservationStatistic] 
    set [ADR] = case when NoOfRoom <> 0 then [RoomRevenue] / NoOfRoom else [RoomRevenue] end;

    select MarketCode as ''Market Code'', NoOfRoom as ''No. Of Rooms'', RoomRevenue as ''Room Revenue'', FBRevenue as ''F&B Revenue'', 
        MISCRevenue as ''MISC Revenue'', ADR, convert(decimal(18, 2), OCCPercent) as ''% Occ'', NoOfGuest as ''No. of Guest'', 
        convert(decimal(18, 2), PecentMultiOcc) as ''% Multi Occ'', MultiOcc as ''Multi Occ'', SingleOcc as ''Single Occ''
    from [rmgtmpReservationStatistic];
END;')
GO
IF OBJECT_ID(N'dbo.[spRptReturnGuest]') IS NOT NULL
EXEC(N'


-- =============================================
-- Author	  :	datdp
-- Create date: 21/03/2011
-- Description:	Tìm kiếm thông tin khách Return
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptReturnGuest] '''',''1'',''''
--==============================================

ALTER PROCEDURE [dbo].[spRptReturnGuest]
	@Name nvarchar(65),	
	@Return nvarchar(15),
	@ReturnTo nvarchar(15)
	
AS
BEGIN
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)

SET @sql ='' SELECT DISTINCT
			a.ID,
			a.ReturnGuest AS [Return],
		    a.StayNo AS [StayNo],
			a.Code,	
			d.Code AS VIP,		
			a.Account AS GuestName ,
			CASE  WHEN Convert(varchar,DateOfBirth,101) = ''''01/01/1900'''' THEN ''''''''
			ELSE Convert(varchar,DateOfBirth,104) END AS [DateOfBirth],
			a.PassPort AS [Passport],
			a.IdentityCard AS [IdentityCard],
			a.Address,			
			a.City,
			c.Code AS Nat,			
			a.HandPhone,
			a.Telephone , 
			a.Fax,			
			a.Email, 
			a.Website,			
			a.Keyword,
			a.PostalCode,
			a.MemberType,
			a.MemberNo,
			a.LastRoom,
			CASE  WHEN Convert(varchar,Lastvisit,101) = ''''01/01/1900'''' THEN ''''''''
			ELSE Convert(varchar,Lastvisit,104) END AS [Lastvisit],			
			a.Type,			
			Case when a.IsBlackList=0 then N''''False'''' else N''''True'''' end IsBlackList,
			a.BlackListReason		
	FROM    dbo.Profile a WITH (NOLOCK) INNER JOIN
			dbo.Reservation e  WITH (NOLOCK) ON a.ID = e.ProfileIndividualID LEFT OUTER JOIN
			dbo.Title b ON a.TitleID = b.ID LEFT OUTER JOIN
			dbo.Nationality c ON a.NationalityID = c.ID LEFT OUTER JOIN
			dbo.VIP d ON a.VIPID = d.ID
	WHERE   a.Type = 0 AND ReservationNo > 0 AND e.RoomType <> ''''xxx'''' ''
			
SET @Condition = ''''

IF(@Name IS NOT NULL AND @Name <> '''')
	SET @Condition =@Condition +  ''AND a.Account like N''+char(39)+ ''%''+@Name+''%'' +char(39)+'' '' 

IF(@Return IS NOT NULL AND @Return <> '''')
	SET @Condition =@Condition +  ''AND a.StayNo >= ''+char(39)+ @Return +char(39)+'' '' 

IF(@ReturnTo IS NOT NULL AND @ReturnTo <> '''')
	SET @Condition =@Condition +  ''AND a.StayNo <= ''+char(39)+ @ReturnTo +char(39)+'' '' 


exec(@sql + @Condition + ''ORDER BY a.ID DESC'')


END


')
GO
IF OBJECT_ID(N'dbo.[spRptRevenue_MonthlyByHolderReport]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
ALTER PROCEDURE [dbo].[spRptRevenue_MonthlyByHolderReport] 
	-- Add the parameters for the stored procedure here
	@FromDate DATETIME =''2017/09/1'',
	@ToDate DATETIME = ''2017/12/31'',
	@ProfileID INT =0,
	@Type INT = 2,
	@CurrencyID VARCHAR(3) = ''VND''
	, @Number int = 0
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
    -- Insert statements for procedure here
	
	--==============================================================================
--C1.Product Activity by Confirmation
--==============================================================================

-- Agent
IF(@Type = 1)
	begin
	select * from (
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,				
				@CurrencyID AS CurrencyID,
				SUM(ISNULL(b.RR_Jan,0)) RR_Jan,
				SUM(ISNULL(b.RR_Feb,0)) RR_Feb,
				SUM(ISNULL(b.RR_Mar,0)) RR_Mar,
				SUM(ISNULL(b.RR_Apr,0)) RR_Apr,
				SUM(ISNULL(b.RR_May,0)) RR_May,
				SUM(ISNULL(b.RR_Jun,0)) RR_Jun,
				SUM(ISNULL(b.RR_Jul,0)) RR_Jul,
				SUM(ISNULL(b.RR_Aug,0)) RR_Aug,
				SUM(ISNULL(b.RR_Sep,0)) RR_Sep,
				SUM(ISNULL(b.RR_Oct,0)) RR_Oct,
				SUM(ISNULL(b.RR_Nov,0)) AS RR_Nov,
				SUM(ISNULL(b.RR_Dec,0)) AS RR_Dec,
				SUM(ISNULL(c.T1,0)) AS RN_Jan,
				SUM(ISNULL(c.T2,0)) AS RN_Feb,
				SUM(ISNULL(c.T3,0)) AS RN_Mar,
				SUM(ISNULL(c.T4,0)) AS RN_Apr,
				SUM(ISNULL(c.T5,0)) AS RN_May,
				SUM(ISNULL(c.T6,0)) AS RN_Jun,
				SUM(ISNULL(c.T7,0)) AS RN_Jul,
				SUM(ISNULL(c.T8,0)) AS RN_Aug,
				SUM(ISNULL(c.T9,0)) AS RN_Sep,
				SUM(ISNULL(c.T10,0)) AS RN_Oct,
				SUM(ISNULL(c.T11,0)) AS RN_Nov,
				SUM(ISNULL(c.T12,0)) AS RN_Dec
		FROM

		-- List Profile
			(SELECT DISTINCT 
				  a.ConfirmationNo,
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,				  
				  b.Account AS GuestName,
				  b.City
			FROM  Reservation a WITH (NOLOCK), Profile b WITH (NOLOCK)
			WHERE a.ProfileAgentID = b.ID
				  AND Status NOT IN (3,4,7) 
				  AND a.RoomType <> ''XXX'') AS a
			LEFT JOIN
		-- Amount FolioDetail
		   (SELECT a.ConfirmationNo,
  					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),1)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Jan,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),2)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Feb,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),3)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Mar,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),4)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Apr,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),5)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_May,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),6)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Jun,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),7)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Jul,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),8)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Aug,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),9)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Sep,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),10)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Oct,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),11)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Nov,
					 SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),12)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Dec					 
			FROM  Folio a WITH (NOLOCK), 
				  FolioDetail b WITH (NOLOCK)
			WHERE a.ID = b.FolioID    
				  AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0
				  AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0     
			GROUP BY a.ConfirmationNo) b ON a.ConfirmationNo = b.ConfirmationNo 
			LEFT JOIN
		-- Person, Bednight
			(SELECT ConfirmationNo,
					SUM(T1) T1,SUM(T2) T2,SUM(T3) T3,SUM(T4) T4,SUM(T5) T5,SUM(T6) T6,SUM(T7) T7,SUM(T8) T8,
					SUM(T9) T9,SUM(T10) T10,SUM(T11) T11,SUM(T12) T12
				FROM (
						SELECT	a.ConfirmationNo,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),1)=0 THEN COUNT(b.ID) ELSE 0 END AS T1,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),2)=0 THEN COUNT(b.ID) ELSE 0 END AS T2,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),3)=0 THEN COUNT(b.ID) ELSE 0 END AS T3,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),4)=0 THEN COUNT(b.ID) ELSE 0 END AS T4,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),5)=0 THEN COUNT(b.ID) ELSE 0 END AS T5,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),6)=0 THEN COUNT(b.ID) ELSE 0 END AS T6,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),7)=0 THEN COUNT(b.ID) ELSE 0 END AS T7,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),8)=0 THEN COUNT(b.ID) ELSE 0 END AS T8,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),9)=0 THEN COUNT(b.ID) ELSE 0 END AS T9,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),10)=0 THEN COUNT(b.ID) ELSE 0 END AS T10,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),11)=0 THEN COUNT(b.ID) ELSE 0 END AS T11,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),12)=0 THEN COUNT(b.ID) ELSE 0 END AS T12					
						FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
						WHERE	a.ID = b.ReservationID
								AND a.MainGuest = 1
								AND a.[Status] NOT IN (3,4,7) AND a.RoomType <> ''XXX''
								AND a.ReservationNo > 0				
								AND a.ProfileAgentID > 0	
								AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
								AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
						GROUP BY a.ConfirmationNo,b.RateDate
					) AS c1 GROUP BY [ConfirmationNo]
				) AS c

		ON a.ConfirmationNo = c.ConfirmationNo

		--WHERE IsNull(RoomSales,0) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City		
	)a
	where @Number = 0 or (@Number > 0 and   
		CASE WHEN Month(@FromDate)=1 THEN a.RN_Jan 
			 WHEN Month(@FromDate)=2 THEN a.RN_Feb
			 WHEN Month(@FromDate)=3 THEN a.RN_Mar
			 WHEN Month(@FromDate)=4 THEN a.RN_Apr
			 WHEN Month(@FromDate)=5 THEN a.RN_May
			 WHEN Month(@FromDate)=6 THEN a.RN_Jun
			 WHEN Month(@FromDate)=7 THEN a.RN_Jul
			 WHEN Month(@FromDate)=8 THEN a.RN_Aug
			 WHEN Month(@FromDate)=9 THEN a.RN_Sep
			 WHEN Month(@FromDate)=10 THEN a.RN_Oct
			 WHEN Month(@FromDate)=11 THEN a.RN_Nov
			 WHEN Month(@FromDate)=12 THEN a.RN_Dec
		end >= @Number )		 
	ORDER BY a.GuestName
	END
	
END

--Company
IF(@Type = 2)
	begin
	select * from (
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,		
				
				--max(c.RateDate) as RateDate,
						
				@CurrencyID AS CurrencyID,
				SUM(ISNULL(b.RR_Jan,0)) RR_Jan,
				SUM(ISNULL(b.RR_Feb,0)) RR_Feb,
				SUM(ISNULL(b.RR_Mar,0)) RR_Mar,
				SUM(ISNULL(b.RR_Apr,0)) RR_Apr,
				SUM(ISNULL(b.RR_May,0)) RR_May,
				SUM(ISNULL(b.RR_Jun,0)) RR_Jun,
				SUM(ISNULL(b.RR_Jul,0)) RR_Jul,
				SUM(ISNULL(b.RR_Aug,0)) RR_Aug,
				SUM(ISNULL(b.RR_Sep,0)) RR_Sep,
				SUM(ISNULL(b.RR_Oct,0)) RR_Oct,
				SUM(ISNULL(b.RR_Nov,0)) AS RR_Nov,
				SUM(ISNULL(b.RR_Dec,0)) AS RR_Dec,
				SUM(ISNULL(c.T1,0)) AS RN_Jan,
				SUM(ISNULL(c.T2,0)) AS RN_Feb,
				SUM(ISNULL(c.T3,0)) AS RN_Mar,
				SUM(ISNULL(c.T4,0)) AS RN_Apr,
				SUM(ISNULL(c.T5,0)) AS RN_May,
				SUM(ISNULL(c.T6,0)) AS RN_Jun,
				SUM(ISNULL(c.T7,0)) AS RN_Jul,
				SUM(ISNULL(c.T8,0)) AS RN_Aug,
				SUM(ISNULL(c.T9,0)) AS RN_Sep,
				SUM(ISNULL(c.T10,0)) AS RN_Oct,
				SUM(ISNULL(c.T11,0)) AS RN_Nov,
				SUM(ISNULL(c.T12,0)) AS RN_Dec

		FROM

		-- List Profile
			(SELECT DISTINCT
				  a.ConfirmationNo, 
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City
			FROM  Reservation a WITH (NOLOCK), 
				  Profile b WITH (NOLOCK)
			WHERE a.ProfileCompanyID = b.ID  
				  AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX'' ) AS a
			LEFT JOIN

		-- Amount FolioDetail
		   (SELECT a.ConfirmationNo,
  					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),1)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Jan,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),2)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Feb,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),3)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Mar,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),4)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Apr,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),5)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_May,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),6)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Jun,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),7)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Jul,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),8)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Aug,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),9)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Sep,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),10)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Oct,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),11)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Nov,
					 SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6 AND DATEDIFF(day,DATEPART(Month,b.TransactionDate),12)=0) 
						THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)
					 ELSE 0 END) AS RR_Dec					 
			FROM  Folio a WITH (NOLOCK), 
				  FolioDetail b WITH (NOLOCK)
			WHERE a.ID = b.FolioID    
				  AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0
				  AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0     
			GROUP BY a.ConfirmationNo) b ON a.ConfirmationNo = b.ConfirmationNo
			LEFT JOIN
		-- Person, Bednight
			(SELECT ConfirmationNo, max(RateDate) as RateDate,
					SUM(T1) T1,SUM(T2) T2,SUM(T3) T3,SUM(T4) T4,SUM(T5) T5,SUM(T6) T6,SUM(T7) T7,SUM(T8) T8,
					SUM(T9) T9,SUM(T10) T10,SUM(T11) T11,SUM(T12) T12
				FROM (
						SELECT	a.ConfirmationNo, DATEPART(Month,b.RateDate) as RateDate,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),1)=0 THEN COUNT(b.ID) ELSE 0 END AS T1,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),2)=0 THEN COUNT(b.ID) ELSE 0 END AS T2,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),3)=0 THEN COUNT(b.ID) ELSE 0 END AS T3,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),4)=0 THEN COUNT(b.ID) ELSE 0 END AS T4,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),5)=0 THEN COUNT(b.ID) ELSE 0 END AS T5,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),6)=0 THEN COUNT(b.ID) ELSE 0 END AS T6,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),7)=0 THEN COUNT(b.ID) ELSE 0 END AS T7,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),8)=0 THEN COUNT(b.ID) ELSE 0 END AS T8,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),9)=0 THEN COUNT(b.ID) ELSE 0 END AS T9,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),10)=0 THEN COUNT(b.ID) ELSE 0 END AS T10,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),11)=0 THEN COUNT(b.ID) ELSE 0 END AS T11,
							CASE WHEN DATEDIFF(day,DATEPART(Month,b.RateDate),12)=0 THEN COUNT(b.ID) ELSE 0 END AS T12					
						FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
						WHERE	a.ID = b.ReservationID
								AND a.MainGuest = 1
								AND a.[Status] NOT IN (3,4,7) AND a.RoomType <> ''XXX''
								AND a.ReservationNo > 0				
								AND a.ProfileCompanyID > 0	
								AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
								AND DATEDIFF(day,b.RateDate,@ToDate) >= 0		

						GROUP BY a.ConfirmationNo,b.RateDate
					) AS c1 
					
					where c1.RateDate>0

					GROUP BY [ConfirmationNo]
				) AS c

		ON a.ConfirmationNo = c.ConfirmationNo
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City		
	)a
	where @Number = 0 or (@Number > 0 and   
		CASE WHEN Month(@FromDate)=1 THEN a.RN_Jan 
			 WHEN Month(@FromDate)=2 THEN a.RN_Feb
			 WHEN Month(@FromDate)=3 THEN a.RN_Mar
			 WHEN Month(@FromDate)=4 THEN a.RN_Apr
			 WHEN Month(@FromDate)=5 THEN a.RN_May
			 WHEN Month(@FromDate)=6 THEN a.RN_Jun
			 WHEN Month(@FromDate)=7 THEN a.RN_Jul
			 WHEN Month(@FromDate)=8 THEN a.RN_Aug
			 WHEN Month(@FromDate)=9 THEN a.RN_Sep
			 WHEN Month(@FromDate)=10 THEN a.RN_Oct
			 WHEN Month(@FromDate)=11 THEN a.RN_Nov
			 WHEN Month(@FromDate)=12 THEN a.RN_Dec
		end >= @Number )

	ORDER BY a.GuestName
	END
	


')
GO
IF OBJECT_ID(N'dbo.[spRptRevenueBy]') IS NOT NULL
EXEC(N'








-- =============================================
-- Author	  :	datdp
-- Create date: 25/02/2010
-- Description:	Danh sách khách đặt phòng theo từng tiêu chí đã chọn
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec [spRptRevenueBy] ''9/1/11'',''9/1/11'','''','''',''0'',''VND'',''0'',''0''
--==============================================

ALTER PROCEDURE [dbo].[spRptRevenueBy]
	--Date Range
	@FromDate Datetime,
	@ToDate Datetime,
	--Filter
	@RoomType nvarchar(50),
	@Zone VARCHAR(50),	
	--InClude
	@Searchby INT,
	--View by
	@ViewBy VARCHAR(3),
	@ViewRate INT,
	--Sort Order
	@SortOrder INT
	

AS
BEGIN
	
	DECLARE @sql nvarchar(4000)


	SET @sql = ''( SELECT a.RoomNo, 				   
					  c.FolioID AS FolioID,
					  a.ConfirmationNo,
					  a.LastName AS GuestName,				  
					  (isnull((a.CompanyName),''+char(39)+''''+char(39)+'') 
					  + isnull((a.AgentName),''+char(39)+''''+char(39)+'')) AS [ReservationHolder], 
					  dbo.fnGetRsvStatus(a.Status) AS Status,		 
					  a.ArrivalDate, 
					  a.DepartureDate, 
					  ''''''+@ViewBy+'''''' as Currency,
					  SUM(CASE 
						WHEN (c.TransactionGroupID = 1 AND c.Status =0 AND c.IsSplit = 0)
						THEN dbo.calExchangeCurrency_Market(c.TransactionDate, c.CurrencyID, ''''''+@ViewBy+'''''', c.Amount) 
						ELSE 0
					  END) AS RoomRevenue,
					  SUM(CASE 
						WHEN (c.TransactionGroupID = 2 AND c.Status =0 AND c.IsSplit = 0)
						THEN dbo.calExchangeCurrency_Market(c.TransactionDate, c.CurrencyID, ''''''+@ViewBy+'''''', c.Amount)
						ELSE 0
					  END) AS FBRevenue,
					  SUM(CASE 
						WHEN (c.TransactionGroupID = 4 AND c.Status =0 AND c.IsSplit = 0)
						THEN dbo.calExchangeCurrency_Market(c.TransactionDate, c.CurrencyID, ''''''+@ViewBy+'''''', c.Amount) 
						ELSE 0
					  END) AS OtherRevenue
					  --SUM(dbo.calExchangeCurrency_Market(c.TransactionDate, c.CurrencyID, ''''''+@ViewBy+'''''', c.Amount)) AS TotalRevenue				  			  
				FROM  dbo.Reservation a WITH (NOLOCK), 
					  dbo.RoomType b WITH (NOLOCK), 
					  dbo.FolioDetail c WITH (NOLOCK),
					  dbo.Zone d WITH (NOLOCK)
				WHERE a.RoomTypeID = b.ID
					  AND a.ID = c.ReservationID AND b.ZoneID = d.ID ''

-- Date range
SET @sql= @sql+'' AND DATEDIFF(day,c.TransactionDate,'''''' + Convert(varchar,@FromDate) + '''''') <= 0 AND DATEDIFF(day,c.TransactionDate,'''''' + Convert(varchar,@ToDate) + '''''') >= 0 ''

--Filter------------
IF(@RoomType <> '''')
	SET @sql = @sql + '' AND b.Code IN (''+char(39)+@RoomType+ char(39)+'') ''	
IF(@Zone <> '''')
	SET @sql = @sql + '' AND d.Code IN (''+ char(39)+@Zone+ char(39)+'') ''
	
--Search Scip
--Block
IF(@Searchby = 1)
	SET @sql = @sql + '' AND (a.ProfileAgentID > 0 OR a.ProfileCompanyID > 0) ''
--Agent
IF(@Searchby = 2)
	SET @sql = @sql + '' AND a.ProfileAgentID > 0 ''
--Company
IF(@Searchby = 3)
	SET @sql = @sql + ''AND a.ProfileCompanyID > 0 ''
--Individual
IF(@Searchby = 4)
	SET @sql = @sql + '' AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0 ''
--Menber
IF(@Searchby = 5)
	SET @sql = @sql + '' AND a.MemberType <> ''+char(39)+''''+char(39)+'' AND a.MemberNo <> ''+char(39)+''''+char(39)+'' ''
--VIP
IF(@Searchby = 6)
	SET @sql = @sql + '' AND a.VIP <> ''+char(39)+''''+char(39)+'' ''
--Group by
SET @sql = @sql + '' GROUP BY a.RoomNo, c.FolioID , a.ConfirmationNo, a.LastName, a.CompanyName, a.AgentName, a.Status, a.ArrivalDate, a.DepartureDate ) AS a ''

Set @sql='' Select *, (a.RoomRevenue + a.FBRevenue + OtherRevenue) AS TotalRevenue from ''+@sql+'' where (a.RoomRevenue + a.FBRevenue + OtherRevenue) <> 0 ''

--@Condition--------
IF(@SortOrder = 0)
	SET @sql = @sql + '' ORDER BY a.GuestName''
IF(@SortOrder = 1)
	SET @sql = @sql + '' ORDER BY a.FolioID''
IF(@SortOrder = 2)
	SET @sql = @sql + '' ORDER BY a.ArrivalDate''
IF(@SortOrder = 3)
	SET @sql = @sql + '' ORDER BY a.DepartureDate''

EXEC(@sql)



END
 
































































')
GO
IF OBJECT_ID(N'dbo.[spRptRevenueSummary]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		<Nguyen Anh Duong>
-- Create date: <09.09.09>
-- Description:	<Lấy danh sách các chức năng khi chạy Night Audit>
-- spRptRevenueSummary ''12/27/10'',''12/27/10''
-- =============================================


ALTER PROCEDURE [dbo].[spRptRevenueSummary]
	@dtpFromDate AS datetime,
	@dtpToDate AS datetime 
AS
BEGIN 
	SELECT     c.ProfitCenterCode AS ProfitCode, '''' AS ProfitName,d.Seq, d.Code AS GroupCode, d.Description AS GroupDescription, 
			   c.SubgroupCode, 
			   SUM(c.AmountMaster) AS Amount, 
			   c.CurrencyID, 
			   SUM(c.AmountMaster) AS AmountMater, 
			   c.CurrencyMaster,
			   SUM(CASE WHEN (c.CurrencyID = ''USD'') THEN c.Amount END) AS TotalUSD, 
			   SUM(CASE WHEN (c.CurrencyID = ''VND'') THEN c.Amount END) AS TotalVND, 
			   b.Code, b.Description, d.ID, e.Description AS SubGroupDescription
	FROM       dbo.FolioDetail AS c WITH (NOLOCK) JOIN
               dbo.Transactions AS b WITH (NOLOCK) ON c.TransactionCode = b.Code  JOIN
               dbo.TransactionSubGroup AS e WITH (NOLOCK) ON b.TransactionSubGroupID = e.ID JOIN
               dbo.TransactionGroup AS d WITH (NOLOCK) ON c.TransactionGroupID = d.ID
	WHERE      c.Status =0 And d.Type <>1  And c.TransactionGroupID <> 8
			   AND ((c.PostType=3 and c.RowState=2) or (c.PostType=2 and c.RowState=1) or (c.PostType=1 and c.RowState=1)) 
			   And c.Amount<>0 
			   And DATEDIFF(day, c.TransactionDate,@dtpFromDate) <= 0 
			   AND DATEDIFF(day, c.TransactionDate,@dtpToDate) >= 0 
	GROUP BY   d.Seq, c.ProfitCenterCode, d.Code, d.Description, c.SubgroupCode, c.CurrencyID, c.CurrencyMaster, c.Status, b.Code, b.Description, d.ID, e.Description
	ORDER BY   d.Seq

END



')
GO
IF OBJECT_ID(N'dbo.[spRptRoomAttendantDailyWorkSheet]') IS NOT NULL
EXEC(N'


-- =============================================
-- Author:		Vinh Luan
-- Create date: 24/11/2011
-- Description:	Lay du lieu cho bao cao Room Attendant Daily Worksheet
-- =============================================
ALTER PROCEDURE [dbo].[spRptRoomAttendantDailyWorkSheet] 
	-- Add the parameters for the stored procedure here
	@FromDate datetime = ''2023/01/02'',
	@ToDate datetime = ''2023/01/02'',
	@AttendantID varchar(50) = '''',
	@FacilityTask nvarchar(255) = '''',
	@DueOutOnly varchar(1) = '''',
	@TaskSheetNo varchar(255) = 1
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    -- Insert statements for procedure here
    -- spRptRoomAttendantDailyWorkSheet
    DECLARE @sql varchar(max)
	DECLARE @key AS int
	DECLARE @value AS nvarchar(10)
    
	CREATE TABLE #keys(ID int NOT NULL PRIMARY KEY, keyvalue nvarchar(10))

	DECLARE @keyssql AS varchar(255)
	SET @keyssql =
		''INSERT INTO #keys 
		SELECT DISTINCT ID, CAST(Code AS nvarchar(10))
		FROM hkpFacilityCode''

	EXEC (@keyssql)
    
    SET @sql = ''
	SELECT
			CASE r.CurrResvStatus
			WHEN 0 THEN 
			''''-> ''''+ tsd.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + tsd.RoomNo
				--WHEN 1 THEN ''''-> '''' + tsd.RoomNo + '''' EB'''' END
			WHEN 7 THEN
			''''% ''''+ tsd.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + tsd.RoomNo
				--WHEN 1 THEN ''''-> '''' + tsd.RoomNo + '''' EB'''' END
			ELSE
			''''  ''''+ tsd.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''  '''' + tsd.RoomNo
				--WHEN 1 THEN ''''  '''' + tsd.RoomNo + '''' EB'''' END
			END AS [Room No.]
			,tsd.RoomType AS [Room Type]
			,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''VC'''' THEN ''''X'''' WHEN ''''VCN'''' THEN ''''X'''' ELSE '''''''' END AS [VC]
			,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''OD'''' THEN ''''X'''' ELSE '''''''' END AS [OD]
			,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''DO'''' THEN ''''X'''' ELSE '''''''' END AS [DO]
			,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''VD'''' THEN ''''X'''' ELSE '''''''' END AS [VD]
			,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''OOO'''' THEN ''''X'''' ELSE '''''''' END AS [OOO]
			,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''OOS'''' THEN ''''X'''' ELSE '''''''' END AS [OOS]
			,tsd.TimeIn AS [IN]
			,tsd.TimeOut AS [OUT]
			,case r.CurrResvStatus
			WHEN 2 THEN ''''SO''''
			WHEN 0 THEN ''''ARR'''' 
			WHEN 4 THEN ''''DO''''
			WHEN 7 THEN ''''BTB'''' 
			ELSE ''''  '''' END
			 AS [Status]
			''
	SELECT @key = MIN(ID) FROM #keys
	WHILE @key IS NOT NULL
	BEGIN
			SELECT @value = keyvalue FROM #keys WHERE ID = @key
			SET @sql = @sql + '',
			SUM(
				CASE tsf.FacilityCodeID
				WHEN '' + convert(varchar, @key) + '' THEN tsf.Quantity ELSE 0 END
			) AS ['' + @value + '']''
		
		SELECT @key = MIN(ID) FROM #keys
		WHERE ID > @key
	END
	
	SET @sql = @sql + ''
			,convert(varchar,c.ArrivalDate, 105) +'''' / ''''+ convert(varchar,c.DepartureDate, 105) AS [Note]
			,ts.TaskSheetDate
			,r.Surcharge as AttendantID	--,ts.AttendantID
			,ts.TaskSheetNo
			,ts.EmployeeName
			,r.MainGuestNationality
			,b.Specials  as Special
			,b.ItemInventory
	FROM
		hkpTaskSheetDetail tsd WITH(NOLOCK)
		LEFT JOIN hkpTaskSheet ts WITH(NOLOCK) ON tsd.TaskSheetID = ts.ID
		LEFT JOIN Room r WITH(NOLOCK) ON tsd.RoomNo = r.RoomNo
		LEFT JOIN hkpTaskSheetFacility tsf WITH(NOLOCK) ON tsf.TaskSheetDetailID = tsd.ID
		left join Reservation b WITH(NOLOCK) on r.RoomNo=b.RoomNo and b.MainGuest = 1 and b.status not in (3) AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate+'' 00:00'') + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate+'' 23:59'') + '''''') >= 0
		left join Reservation c WITH(NOLOCK) on r.RoomNo=c.RoomNo and c.MainGuest = 1 and c.status in (1) AND datediff(day,c.ArrivalDate, '''''' + convert(varchar, @FromDate+'' 00:00'') + '''''') >= 0 AND datediff(day,c.DepartureDate, '''''' + convert(varchar, @ToDate+'' 23:59'') + '''''') <= 0
	WHERE
		datediff(day, ts.TaskSheetDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0
		AND datediff(day, ts.TaskSheetDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0
		 ''

		
	IF (@AttendantID <> '''')
		SET @sql = @sql + ''
		AND ts.AttendantID IN ('' + @AttendantID + '')''
	IF (@FacilityTask <> '''')
		SET @sql = @sql + ''
		AND tsd.FacilityTask IN ('' + @FacilityTask + '')''
	IF (@DueOutOnly <> '''')
		SET @sql = @sql + ''
		AND r.HKStatusID = 7''
	IF (@TaskSheetNo <> '''')
		SET @sql = @sql + ''
		AND ts.TaskSheetNo IN ('' + @TaskSheetNo + '')''
	
	SET @sql = @sql + ''
	GROUP BY
		tsd.RoomNo
		,r.CurrResvStatus
		,tsd.RoomType
		,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''VC'''' THEN ''''X'''' ELSE '''''''' END
		,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''OD'''' THEN ''''X'''' ELSE '''''''' END
		,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''DO'''' THEN ''''X'''' ELSE '''''''' END
		,CASE dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) WHEN ''''OOO'''' THEN ''''X'''' ELSE '''''''' END
		,tsd.TimeIn
		,tsd.TimeOut
		,dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID)
		,tsd.TaskNote
		,ts.TaskSheetDate
		,r.Surcharge --,ts.AttendantID
		,ts.TaskSheetNo
		,ts.EmployeeName
		,r.MainGuestNationality
		,r.HasExtraBed,
		r.CurrResvStatus
		,b.Specials
		,b.ItemInventory
		,c.DepartureDate
		,c.ArrivalDate
		''
		
	PRINT(@sql)
	EXEC(@sql)
	-- spRptRoomAttendantDailyWorkSheet
END



')
GO
IF OBJECT_ID(N'dbo.[spRptRoomOccupancy]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		ducnt
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
--  exec spRptRoomOccupancy  ''2024/06/04'',''2024/06/04'',''HT''
ALTER PROCEDURE [dbo].[spRptRoomOccupancy]
	@dtpFromDate datetime = ''2015/8/1'',
	@dtpToDate datetime = ''2015/8/31'',
	@Zone varchar(30) = ''KS''	
AS
BEGIN

declare @sql varchar(Max)
set @sql=
''
declare @TotalRoom int
set @TotalRoom=isnull((Select count(a.ID) from Room a with (nolock), RoomType b with (nolock) 
				where a.RoomTypeID=b.ID and b.IsPseudo<>1 and b.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')),0)
select t.Description ''''Fair'''', t.Date 
,''''Vac Ro''''=@TotalRoom-isnull(Res.NoOfRoom,0)-isnull(OOO.NoOfRoom,0),''''Res Ro''''=isnull(Res.NoOfRoom,0)
,''''Non Deduct Ro''''=isnull(NonDeduct.NoOfRoom,0)
,''''Alt Ro''''=isnull(Alt.NoOfRoom,0)
,''''Tota Ro1''''=isnull(Res.NoOfRoom,0)+isnull(OOO.NoOfRoom,0)
,''''A Ro''''=isnull(Arr.NoOfRoom,0)
,''''Dep Ro''''=isnull(Dep.NoOfRoom,0),''''OOO''''=isnull(OOO.NoOfRoom,0)
,''''Tota Ro2''''=isnull(Res.NoOfRoom,0)+isnull(NonDeduct.NoOfRoom,0)+isnull(Alt.NoOfRoom,0)
,''''%''''= convert(decimal(18,2),convert(decimal(18,2),isnull(Res.NoOfRoom,0))*100/(Convert(decimal(18,2),@TotalRoom-isnull(OOO.NoOfRoom,0))))
,''''MonthDisplay''''=convert(varchar,DateName(Month,t.Date))+'''' / ''''+convert(varchar,year(t.Date))
,''''MonthGroup''''= convert(int,convert(varchar,month(t.Date))+convert(varchar,year(t.Date)))
,''''DOW''''=datename(dw,t.Date)
from
(
	select b.Description,a.Date 
	from RoomInventory a with (nolock) left join 
		RoomAvailibilityColor b with (nolock) on datediff(day,a.Date,b.Date)=0
	where datediff(day,''''''+convert(varchar,@dtpFromDate)+'''''',a.Date)>=0 and datediff(day,''''''+convert(varchar,@dtpToDate)+'''''',a.Date)<=0
) t
left join
(
	select sum(c.NoOfRoom) NoOfRoom,CONVERT(VARCHAR,d.RateDate,111) AS RateDate 
	from Reservation c with (nolock),ReservationRate d with (nolock),RoomType e with (nolock)
	where c.ID=d.ReservationID and c.Status not in (3,4,7)and c.RoomTypeID = e.ID and e.IsPseudo<>1	 
	and c.MainGuest=1 and datediff(day,''''''+convert(varchar,@dtpFromDate)+'''''',d.RateDate)>=0 and datediff(day,''''''+convert(varchar,@dtpToDate)+'''''',d.RateDate)<=0
	and e.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')
	group by CONVERT(VARCHAR,d.RateDate,111)
) Res on datediff(day,Res.RateDate,t.Date)=0
left join
(
	select sum(c.NoOfRoom) NoOfRoom, CONVERT(VARCHAR,d.RateDate,111) AS RateDate
	from Reservation c with (nolock),ReservationRate d with (nolock),RoomType e with (nolock),ReservationType f with (nolock)
	where c.ID=d.ReservationID and c.Status not in (3,4,7)and c.RoomTypeID=e.ID and e.IsPseudo<>1	 
	and c.MainGuest=1 and datediff(day,''''''+convert(varchar,@dtpFromDate)+'''''',d.RateDate)>=0 and datediff(day,''''''+convert(varchar,@dtpToDate)+'''''',d.RateDate)<=0
	and c.ReservationTypeID=f.ID and f.Deduct=0 and e.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')
	group by CONVERT(VARCHAR,d.RateDate,111)
) NonDeduct on datediff(day,NonDeduct.RateDate,t.Date)=0
left join
(
	select sum(a.NoOfRoom) NoOfRoom, convert(date,a.ArrivalDate ) as ArrivalDate
	from Reservation a with (nolock), RoomType b with (nolock) 
	where a.ROomTypeID=b.ID and a.Status not in (3,4,7) and b.IsPseudo<>1 and a.MainGuest=1
	and b.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')
	group by convert(date,a.ArrivalDate )	
) Arr on datediff(day,Arr.ArrivalDate,t.Date)=0
left join
(
	select sum(a.NoOfRoom) NoOfRoom, (a.DepartureDate) [day] 
	from Reservation a with (nolock), RoomType b with (nolock)
	where a.ROomTypeID=b.ID and a.Status not in (3,4,7) and b.IsPseudo<>1 and a.MainGuest=1
	and datediff(day,''''''+convert(varchar,@dtpToDate)+'''''',a.DepartureDate)<=0 and datediff(day,''''''+convert(varchar,@dtpFromDate)+'''''',a.DepartureDate)>=0
	and b.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')
	group by (a.DepartureDate)	
) Dep on datediff(day,Dep.[day],t.Date)=0 --Dep.[day]=day(t.Date)
left join
(
	select sum(b.Quantity) NoOfRoom,b.Date 
	from BusinessBlock a with (nolock), BusinessBlockDetail b with (nolock), BBStatus c with (nolock), RoomType d with (nolock)
	where a.ID=b.BusinessBlockID and a.Status=c.ID and c.[Action]=1 and b.RoomTypeID=d.ID
	and datediff(day,''''''+convert(varchar,@dtpFromDate)+'''''', b.Date)>=0 and  datediff(day,''''''+convert(varchar,@dtpToDate)+'''''', b.Date)<=0
	and d.ZoneCode in (''+Char(39)+@Zone+Char(39)+'')
	group by b.Date
) Alt on datediff(day,Alt.Date,t.Date)=0
left join
(
	select count(x.RoomID) NoOfRoom,x.Date from
	(	select a.RoomID, b.Date from RoomInventory b with (nolock) left join  BusinessBlock a with (nolock) on
		datediff(day,b.Date, a.FromDateOOO)<=0 and  datediff(day,b.Date, a.ToDateOOO)>0, Room c, RoomType d
		where a.RoomID=c.ID and c.RoomTypeID=d.ID and d.ZoneCode in (''+Char(39)+@Zone+Char(39)+'') and
		datediff(day,a.FromDateOOO, ''''''+convert(varchar,@dtpToDate)+'''''')>=0 
		and datediff(day,a.ToDateOOO, ''''''+convert(varchar,@dtpFromDate)+'''''')<0
		and datediff(day,b.Date, ''''''+convert(varchar,@dtpToDate)+'''''')>=0 and  datediff(day,b.Date,''''''+convert(varchar,@dtpFromDate)+'''''')<=0
		and a.IsBB=0 and a.OOOStatus=1
		group by a.RoomID,b.Date
	) x	group by x.Date				
) OOO on datediff(day,OOO.Date,t.Date)=0 
group by t.Description, t.Date,Res.NoOfRoom,NonDeduct.NoOfRoom,Alt.NoOfRoom,OOO.NoOfRoom,Arr.NoOfRoom, Dep.NoOfRoom
order by t.Date
''
print @sql
Exec(@sql)

END





')
GO
IF OBJECT_ID(N'dbo.[spRptSalesInChargeActivity]') IS NOT NULL
EXEC(N'

ALTER PROCEDURE [dbo].[spRptSalesInChargeActivity]
	@FromDate datetime,
	@ToDate datetime,
	@ProfileID int,
	@Type INT,
	@CurrencyID VARCHAR(3)	

AS
BEGIN 

 DECLARE @BusDate DATETIME
 SET @BusDate = dbo.getBusinessDate()

IF(@Type = 1)
	begin
		SELECT	a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge,@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,SUM(c.C) AS TotalChild,SUM(c.C1)AS TotalChild1,SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,SUM(c.BedNight2) AS BedNightAll,SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- List Profile
			(SELECT DISTINCT a.ConfirmationNo,b.ID AS ProfileID,b.Code AS GuestNo,b.Account AS GuestName,b.City,c.Name AS [SaleInCharge]
			FROM	Reservation a WITH (NOLOCK), Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK), reservationrate d
			WHERE	a.ProfileAgentID = b.ID AND a.PersonInChargeID = c.ID AND a.ID = d.ReservationID
					AND Status NOT IN (3,4,7)
					AND a.Mainguest = 1
					and a.ReservationNo>0
					AND a.RoomType <> ''XXX'') AS a
			LEFT JOIN
		-- Amount FolioDetail
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0 AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0
			GROUP BY a.ConfirmationNo) b
			ON a.ConfirmationNo = b.ConfirmationNo LEFT JOIN			
		-- Person, Bednight
			(SELECT	DISTINCT a.ConfirmationNo,COUNT(b.ID) AS RoomNight,SUM(b.NoOfAdult) AS A,SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,SUM(b.NoOfChild2) AS C2,SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	dbo.Reservation a WITH (NOLOCK), dbo.ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1 AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0	AND a.ProfileAgentID > 0
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ConfirmationNo) c
			ON a.ConfirmationNo = c.ConfirmationNo LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ConfirmationNo) d
			ON a.ConfirmationNo = d.ConfirmationNo
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge 
		ORDER BY a.GuestName
	end


--Company
IF(@Type = 2)
	begin
		SELECT	a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge,
				@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- List Profile
			(SELECT DISTINCT
					a.ConfirmationNo,
					b.ID AS ProfileID,
					b.Code AS GuestNo,
					b.Account AS GuestName,
					b.City,c.Name AS SaleInCharge
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ProfileCompanyID = b.ID AND a.PersonInChargeID = c.ID
					AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX'' ) AS a
			LEFT JOIN
		-- Amount FolioDetail
			(SELECT a.ConfirmationNo,					   
					SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate, @FromDate) <= 0 AND DATEDIFF(day,b.TransactionDate, @ToDate) >= 0     
			GROUP BY  a.ConfirmationNo) b
			ON a.ConfirmationNo = b.ConfirmationNo LEFT JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1 AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0	AND a.ProfileCompanyID > 0
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0	AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
			GROUP BY a.ConfirmationNo) c
			ON a.ConfirmationNo = c.ConfirmationNo LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ConfirmationNo) d
			ON a.ConfirmationNo = d.ConfirmationNo
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge
		ORDER BY a.GuestName
	end

--Profile Individual
IF(@Type = 3)
	begin
		SELECT	a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge,
				@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- List Profile
			(SELECT DISTINCT 
				  a.ProfileIndividualID AS ProfileID,			  
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS SaleInCharge
			FROM  dbo.Reservation a WITH (NOLOCK),dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE a.ProfileIndividualID = b.ID AND a.PersonInChargeID = c.ID
				  AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
				  AND a.ReservationNo > 0
			) AS a
			LEFT JOIN
		-- Amount FolioDetail
			(SELECT a.ProfileID,
					SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate, @FromDate) <= 0
					AND DATEDIFF(day,b.TransactionDate, @ToDate) >= 0     
			GROUP BY a.ProfileID) b
			ON a.ProfileID = b.ProfileID LEFT JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,		
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	dbo.Reservation a WITH (NOLOCK), 
					dbo.ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1	AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''	AND a.ReservationNo > 0
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0	AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
			GROUP BY a.ProfileIndividualID) c
			ON a.ProfileID = c.ProfileID LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ProfileIndividualID AS ProfileID,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ProfileIndividualID) d
			ON a.ProfileID = d.ProfileID
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge		 
		ORDER BY a.GuestName
	end


--Individual
IF(@Type = 0)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				a.SaleInCharge,
				@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- List Profile
			(SELECT DISTINCT 
					a.ProfileIndividualID AS ProfileID, b.Code AS GuestNo, b.Account AS GuestName,b.City,c.Name AS SaleInCharge
			FROM	dbo.Reservation a WITH (NOLOCK), dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ProfileIndividualID = b.ID AND a.PersonInChargeID = c.ID
					AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0	AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0
			) AS a
			LEFT JOIN
		-- Amount FolioDetail
			(SELECT a.ProfileID,					    
					SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate, @FromDate) <= 0
					AND DATEDIFF(day,b.TransactionDate, @ToDate) >= 0     
			GROUP BY  a.ProfileID) b
			ON a.ProfileID = b.ProfileID LEFT JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,		
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0	
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
					AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
			GROUP BY a.ProfileIndividualID) c
			ON a.ProfileID = c.ProfileID LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ProfileIndividualID AS ProfileID,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ProfileIndividualID) d
			ON a.ProfileID = d.ProfileID
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge
		ORDER BY a.GuestName
	end

--------------------------------------------------------------------------
--C1.Sales in Charge Detail ========================================================
--------------------------------------------------------------------------

-- (by Conf.No)
IF(@Type = 11)
	begin
		SELECT	a.ConfirmationNo,
				a.FirstArr,
				a.LastDep,				
				a.GroupCode,
				@CurrencyID AS CurrencyID,
				(ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) AS [TotalTurnover],
				(ISNULL(b.RoomSales,0) +ISNULL(d.R_RoomSales,0)) AS RoomSales,
				((ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) - (ISNULL(b.RoomSales,0) +ISNULL(d.R_RoomSales,0))) AS TaxService,
				c.A AS TotalAdult,
				c.C AS TotalChild,
				c.C1 AS TotalChild1,
				c.C2 AS TotalChild2,
				c.BedNight1 AS BedNightAC,
				c.BedNight2 AS BedNightAll,
				c.RoomNight AS RoomNight 
		FROM
		-- List Profile
			(SELECT DISTINCT a.ConfirmationNo, 
					MIN(a.ArrivalDate) FirstArr, 
					MAX(a.DepartureDate) LastDep, 
					MAX(a.GroupCode) GroupCode		   
			FROM  Reservation a WITH (NOLOCK)
			WHERE (a.ProfileAgentID = @ProfileID OR a.ProfileCompanyID = @ProfileID)
				  AND Status NOT IN (3,4,7) 
				  AND a.RoomType <> ''XXX'' 
			GROUP BY a.ConfirmationNo) AS a
			LEFT JOIN
		-- Amount FolioDetail
		   (SELECT	a.ConfirmationNo,				   
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	Folio a WITH (NOLOCK), FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0
					AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0     
			GROUP BY a.ConfirmationNo) b
		    ON a.ConfirmationNo = b.ConfirmationNo LEFT JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0				
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
					AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ConfirmationNo) c			
			ON a.ConfirmationNo = c.ConfirmationNo LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ConfirmationNo) d
			ON a.ConfirmationNo = d.ConfirmationNo
		WHERE (ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) <> 0
		ORDER BY a.ConfirmationNo
	end



-- (by Room No)
IF(@Type = 12)
	begin
		SELECT	a.ID,
				a.ProfileID, 
				a.RoomNo,
				a.GuestName,				
				a.ConfirmationNo,
				a.ArrivalDate,
				a.DepartureDate,
				a.RoomType,
				a.Packages,
				a.RateCode,
				a.Rate,
				a.Market,
				a.Source,
				@CurrencyID AS CurrencyID,
				(ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) AS [TotalTurnover],
				(ISNULL(b.RoomSales,0) +ISNULL(d.R_RoomSales,0)) AS RoomSales,
				((ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) - (ISNULL(b.RoomSales,0) +ISNULL(d.R_RoomSales,0))) AS TaxService,
				c.A AS TotalAdult,
				c.C AS TotalChild,
				c.C1 AS TotalChild1,
				c.C2 AS TotalChild2,
				c.BedNight1 AS BedNightAC,
				c.BedNight2 AS BedNightAll,
				c.RoomNight AS RoomNight
		FROM
		-- List Profile
			(SELECT a.ID,
					a.RoomNo,
					a.ProfileIndividualID AS ProfileID,
					CASE WHEN a.ReservationNo <> 0 THEN a.LastName ELSE ''FOLIO MASTER'' END AS GuestName,					
					a.ConfirmationNo,
					a.ArrivalDate,
					a.DepartureDate,
					a.RoomType,
					a.Packages,
					a.RateCode,
					a.Rate,
					a.MarketID AS Market,
					a.SourceID as Source	   
			FROM  Reservation a WITH (NOLOCK)
			WHERE a.ConfirmationNo = @ProfileID
				  AND Status NOT IN (3,4,7) ) AS a
			LEFT JOIN
		-- Amount FolioDetail
		   (SELECT	a.ReservationID, 				   
					SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	Folio a WITH (NOLOCK), FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0
					AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0     
			GROUP BY a.ReservationID, b.CurrencyID) b
			ON a.ID = b.ReservationID LEFT JOIN
		-- Person, Bednight
			(SELECT	a.ID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a, ReservationRate b
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0				
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
					AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ID) c
			ON a.ID = c.ID LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ID,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ID) d
			ON a.ID = d.ID
		WHERE (ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) <> 0 		
		ORDER BY a.RoomNo --Convert(int,a.ConfirmationNo)
	end


--==============================================================================
--C2.Sales in charge Activity by Profile
--==============================================================================


-- Agent
IF(@Type = 101)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				a.SaleInCharge,
				@CurrencyID AS CurrencyID,				
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- Amount FolioDetail
		   (SELECT	a.ConfirmationNo, 				   
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK), 
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID = d.ID
					AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0 AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0
					AND a.IsMasterFolio = 1
			GROUP BY a.ConfirmationNo) b
		LEFT JOIN
		-- List Profile
			(SELECT DISTINCT 
					a.ConfirmationNo,
					b.ID AS ProfileID,
					b.Code AS GuestNo,
					b.Account AS GuestName,
					b.City,c.Name AS [SaleInCharge]
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ProfileAgentID = b.ID AND a.PersonInChargeID =c.ID
					AND Status NOT IN (3,4,7)) AS a
			ON b.ConfirmationNo = a.ConfirmationNo INNER JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
				    ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID > 0	
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
					AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ConfirmationNo) c
			ON b.ConfirmationNo = c.ConfirmationNo LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ConfirmationNo) d
			ON a.ConfirmationNo = d.ConfirmationNo
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge
		ORDER BY a.GuestName
	end


--Company
IF(@Type = 102)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				a.SaleInCharge,
				@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- Amount FolioDetail
			(SELECT a.ConfirmationNo,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK),dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID = d.ID
					AND DATEDIFF(day,b.TransactionDate, @FromDate) <= 0 AND DATEDIFF(day,b.TransactionDate, @ToDate) >= 0
					AND a.IsMasterFolio =1
			GROUP BY  a.ConfirmationNo) b
		INNER JOIN
		-- List Profile
			(SELECT DISTINCT
				  a.ConfirmationNo,
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,c.Name AS SaleInCharge
			FROM  dbo.Reservation a WITH (NOLOCK),dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE a.ProfileCompanyID = b.ID  AND a.PersonInChargeID = c.ID
				  AND Status NOT IN (3,4,7)) AS a
			ON b.ConfirmationNo = a.ConfirmationNo LEFT JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1	AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0	AND a.ProfileCompanyID > 0	
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
			GROUP BY a.ConfirmationNo) c
			ON b.ConfirmationNo = c.ConfirmationNo LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ConfirmationNo) d
			ON a.ConfirmationNo = d.ConfirmationNo
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge
		ORDER BY a.GuestName
	end


--Profile Individual
IF(@Type = 103)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				a.SaleInCharge,
				@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- Amount FolioDetail
			(SELECT a.ProfileID,					  
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK),dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate, @FromDate) <= 0	AND DATEDIFF(day,b.TransactionDate, @ToDate) >= 0 
					AND a.IsMasterFolio = 0
			GROUP BY  a.ProfileID) b
			INNER JOIN
		-- List Profile
			(SELECT DISTINCT 
				  a.ProfileIndividualID AS ProfileID,
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,c.Name AS SaleInCharge 
			FROM  dbo.Reservation a WITH (NOLOCK),dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE a.ProfileIndividualID = b.ID AND a.PersonInChargeID = c.ID
				  AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX'' AND a.ReservationNo > 0
			) AS a
			ON b.ProfileID = a.ProfileID INNER JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	dbo.Reservation a WITH (NOLOCK), 
					dbo.ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1	AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''	AND a.ReservationNo > 0				
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0	AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ProfileIndividualID) c
			ON b.ProfileID = c.ProfileID LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ProfileIndividualID AS ProfileID,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ProfileIndividualID) d
			ON a.ProfileID = d.ProfileID
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0 		
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge
		ORDER BY a.GuestName
	end


--Individual - Direct Booking
IF(@Type = 100)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				a.SaleInCharge,
				@CurrencyID AS CurrencyID,
				(SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) AS [TotalTurnover],
				(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0))) RoomSales,
				((SUM(ISNULL(b.RoomAfterTax,0))+ SUM(ISNULL(d.R_RoomAfterTax,0))) - (SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),(SUM(ISNULL(b.RoomSales,0)) + SUM(ISNULL(d.R_RoomSales,0)))/SUM(c.RoomNight)) END AS AmountAvg
		FROM
		-- Amount FolioDetail
			(SELECT a.ProfileID,					  
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK),dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate, @FromDate) <= 0 AND DATEDIFF(day,b.TransactionDate, @ToDate) >= 0 
					AND a.IsMasterFolio = 0    
			GROUP BY  a.ProfileID) b
			INNER JOIN
		-- List Profile
			(SELECT DISTINCT 
					a.ProfileIndividualID AS ProfileID,
					b.Code AS GuestNo,
					b.Account AS GuestName,
					b.City,c.Name AS SaleInCharge
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.Profile b WITH (NOLOCK), dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ProfileIndividualID = b.ID AND a.PersonInChargeID =c.ID
					AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX'' AND a.ReservationNo > 0
					AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0
			) AS a
			ON b.ProfileID = a.ProfileID INNER JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0	
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0
					AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ProfileIndividualID) c
			ON b.ProfileID = c.ProfileID LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ProfileIndividualID AS ProfileID,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ProfileIndividualID) d
			ON a.ProfileID = d.ProfileID
		WHERE (ISNULL(b.RoomAfterTax,0)+ ISNULL(d.R_RoomAfterTax,0)) <> 0	
		GROUP BY a.ProfileID,a.GuestNo,a.GuestName,a.City,a.SaleInCharge
		ORDER BY a.GuestName
	END	
		

--------------------------------------------------------------------------
--C2.Product Detail ========================================================
--------------------------------------------------------------------------

-- (by Conf.No)
IF(@Type = 111)
	begin
		SELECT	b.ConfirmationNo,
				a.FirstArr,
				a.LastDep,
				a.GroupCode,
				@CurrencyID AS CurrencyID,
			    b.ID,
				(ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) AS [TotalTurnover],
				(ISNULL(b.RoomSales,0) +ISNULL(d.R_RoomSales,0)) AS RoomSales,
				((ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) - (ISNULL(b.RoomSales,0) +ISNULL(d.R_RoomSales,0))) AS TaxService,
				c.A AS TotalAdult,
				c.C AS TotalChild,
				c.C1 AS TotalChild1,
				c.C2 AS TotalChild2,
				c.BedNight1 AS BedNightAC,
				c.BedNight2 AS BedNightAll,
				c.RoomNight AS RoomNight
		FROM
		-- Amount FolioDetail
		   (SELECT	a.ConfirmationNo,a.ReservationID AS ID,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
					SUM(CASE WHEN (b.Status = 0 AND b.IsSplit = 1 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomAfterTax
			FROM	dbo.Folio a WITH (NOLOCK), dbo.FolioDetail b WITH (NOLOCK),
					dbo.Reservation c WITH (NOLOCK), dbo.PersonInCharge d WITH (NOLOCK)
			WHERE	a.ID = b.FolioID AND b.ReservationID = c.ID AND c.PersonInChargeID =d.ID
					AND DATEDIFF(day,b.TransactionDate,@FromDate) <= 0 AND DATEDIFF(day,b.TransactionDate,@ToDate) >= 0    
					AND a.ProfileID = @ProfileID AND a.IsMasterFolio = 1  
			GROUP BY a.ConfirmationNo,a.ReservationID ) b
			INNER JOIN
			-- List Profile
			(SELECT DISTINCT a.ConfirmationNo, 
					MIN(a.ArrivalDate) FirstArr, 
					MAX(a.DepartureDate) LastDep, 
					MAX(a.GroupCode) GroupCode		   
			FROM    dbo.Reservation a WITH (NOLOCK)
			WHERE  (a.ProfileAgentID = @ProfileID OR a.ProfileCompanyID = @ProfileID)
				    AND Status NOT IN (3,4,7) AND a.RoomType <> ''XXX'' 
			GROUP BY a.ConfirmationNo) AS a
			ON b.ConfirmationNo = a.ConfirmationNo INNER JOIN
		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1	AND a.Status NOT IN (3,4,7) AND a.RoomType <> ''XXX''
					AND a.ReservationNo > 0
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0	AND DATEDIFF(day,b.RateDate,@ToDate) >= 0	
			GROUP BY a.ConfirmationNo) c
			ON b.ConfirmationNo = c.ConfirmationNo LEFT JOIN
		-- Amount ReservationRate
		   (SELECT	a.ConfirmationNo,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueBeforeTax)  ELSE 0 END) AS R_RoomSales,
					SUM(CASE WHEN (DATEDIFF(DAY,b.RateDate,@BusDate) <=0) THEN dbo.calExchangeCurrency_Market(b.RateDate,b.CurrencyID,@CurrencyID,b.RoomRevenueAfterTax)  ELSE 0 END) AS R_RoomAfterTax
			FROM	dbo.Reservation a WITH (NOLOCK),dbo.ReservationRate b WITH (NOLOCK),dbo.PersonInCharge c WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID AND a.PersonInChargeID =c.ID AND a.Status NOT IN (3,4,7)
					AND DATEDIFF(day,b.RateDate,@FromDate) <= 0 AND DATEDIFF(day,b.RateDate,@ToDate) >= 0
					AND DATEDIFF(DAY,b.RateDate,@BusDate) <=0
			GROUP BY a.ConfirmationNo) d
			ON a.ConfirmationNo = d.ConfirmationNo
		WHERE (ISNULL(b.RoomAfterTax,0) + ISNULL(d.R_RoomAfterTax,0)) <> 0
		ORDER BY b.ConfirmationNo
	end

END







































')
GO
IF OBJECT_ID(N'dbo.[spRptStatisticRoomType]') IS NOT NULL
EXEC(N'



-- =============================================
-- Author:		ducnt
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
--  exec [spRptStatisticRoomType] ''2017/05/01'',''2017/05/31'',''''
ALTER PROCEDURE [dbo].[spRptStatisticRoomType]	
	@FromDate datetime,
	@ToDate datetime,
	@RoomType nvarchar(100)
	
AS
DECLARE @BusinessDate datetime
set @BusinessDate = (select top 1 BusinessDate from BusinessDate)
BEGIN
IF  EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N''[dbo].[rmgtmpStatisticRoomType]'') AND type in (N''U''))
DROP TABLE [dbo].[rmgtmpStatisticRoomType]

CREATE TABLE [dbo].[rmgtmpStatisticRoomType](
	[RoomTypeID] [int],
	[Date] [datetime],
	[RoomType] [nvarchar](50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[Description] [nvarchar](200) COLLATE SQL_Latin1_General_CP1_CI_AS NULL ,
	[PotentialRms] [int],	
	[RmsOcc] [int],
	[Prs] [int],
	[Children] [int],
	[RoomRevenue] [decimal](38),
		

) ON [PRIMARY]
insert into [rmgtmpStatisticRoomType]([RoomTypeID],[Date],[RoomType],[Description],[PotentialRms],[RmsOcc],[Prs],[Children],[RoomRevenue])
select distinct b.ID,a.Date, b.Code, b.Description,0,0,0,0,0 from RoomInventory as a WITH (NOLOCK) , RoomType as b WITH (NOLOCK) 
where datediff(day,a.Date,@FromDate)<=0 and datediff(day,a.Date,@ToDate)>=0
 --and b.IsPseudo=0 
 and b.Code<>''H4''
 and (@RoomType='''' or(@RoomType<>'''' and b.ID in (select ID from [dbo].function_string_to_table(@RoomType,'',''))))
 order by a.Date, b.Code
  

update [rmgtmpStatisticRoomType] set [PotentialRms] = 
isnull((select sum(a.NoOfRoom) from Reservation as a WITH (NOLOCK) , ReservationRate as b WITH (NOLOCK) , ReservationType as c WITH (NOLOCK) 
where a.ID = b.ReservationID and b.RoomTypeID = [rmgtmpStatisticRoomType].[RoomTypeID]
 and datediff(day,b.RateDate,[Date])=0 and (a.Status = 0 or a.Status=5 and datediff(day,@BusinessDate,b.RateDate)>=0) and a.MainGuest=1
and a.ReservationNo>0 and a.ReservationTypeID = c.ID and c.Deduct=1),0)

update [rmgtmpStatisticRoomType] set [RmsOcc] = 
isnull((select sum(a.NoOfRoom) from Reservation as a WITH (NOLOCK) , ReservationRate as b WITH (NOLOCK) , ReservationType as c WITH (NOLOCK) 
where a.ID = b.ReservationID and b.RoomTypeID = [rmgtmpStatisticRoomType].[RoomTypeID]
 and datediff(day,b.RateDate,[Date])=0 and (a.Status = 1 or a.Status=6 or a.Status = 2) and a.MainGuest=1
 and a.ArrivalDate <> a.DepartureDate
and a.ReservationNo>0 and a.ReservationTypeID = c.ID and c.Deduct=1),0)

update [rmgtmpStatisticRoomType] set [Prs] = 
isnull((select	SUM(CASE WHEN c.NoOfRoom = 0 then d.NoOfAdult ELSE (d.NoOfAdult*c.NoOfRoom) END) AS Adult		
	from	dbo.Reservation c with (nolock),dbo.ReservationRate d with (nolock),dbo.RoomType e with (nolock),dbo.ReservationType f with (nolock)			
	where	c.ID=d.ReservationID  and c.Status not in (3,4,7)and d.RoomTypeID=e.ID and e.IsPseudo<>1 and datediff(day,[rmgtmpStatisticRoomType].Date,d.RateDate)=0 
			 and c.ReservationTypeID=f.ID AND DATEDIFF(day, c.ArrivalDate, c.DepartureDate) <> 0 and d.RoomTypeID = [rmgtmpStatisticRoomType].[RoomTypeID]),0) ,  
[Children]=
isnull((select	(SUM(CASE WHEN c.NoOfRoom = 0 then d.NoOfChild ELSE (d.NoOfChild*c.NoOfRoom) END)
+SUM(CASE WHEN c.NoOfRoom = 0 then d.NoOfChild1 ELSE (d.NoOfChild1*c.NoOfRoom) END) 
+SUM(CASE WHEN c.NoOfRoom = 0 then d.NoOfChild2 ELSE (d.NoOfChild2*c.NoOfRoom) END))  AS Adult			
from	dbo.Reservation c with (nolock),dbo.ReservationRate d with (nolock),dbo.RoomType e with (nolock),dbo.ReservationType f with (nolock)			
where	c.ID=d.ReservationID  and c.Status not in (3,4,7)and d.RoomTypeID=e.ID and e.IsPseudo<>1 and datediff(day,[rmgtmpStatisticRoomType].Date,d.RateDate)=0 
 and c.ReservationTypeID=f.ID AND DATEDIFF(day, c.ArrivalDate, c.DepartureDate) <> 0 and d.RoomTypeID = [rmgtmpStatisticRoomType].[RoomTypeID]),0)

update [rmgtmpStatisticRoomType] set [RoomRevenue] = 
	isnull((Select Sum(a.amount) from 
	(select sum(c.Amount) as amount FROM Reservation AS a WITH (NOLOCK) , ReservationType AS b WITH (NOLOCK) , FolioDetail AS c WITH (NOLOCK),RoomType as d
	WHERE a.ReservationTypeID = b.ID AND a.ID = c.OriginReservationID  and a.RoomTypeID = d.ID
	AND a.Status NOT IN (3,4,7) AND b.Deduct=1 
	AND c.TransactionGroupID = 6 AND c.Status =0 AND c.IsSplit = 0	
			and a.RoomTypeID = [rmgtmpStatisticRoomType].RoomTypeID
	AND DATEDIFF(DAY,c.TransactionDate,  [rmgtmpStatisticRoomType].Date)=0 
	AND DATEDIFF(DAY,@BusinessDate,c.TransactionDate)<0
	union all 
	SELECT SUM(c.RoomRevenueBeforeTax) AS amount
	FROM Reservation AS a WITH (NOLOCK) , ReservationType AS b WITH (NOLOCK) , ReservationRate AS c WITH (NOLOCK) , RoomType AS d WITH (NOLOCK) 
	WHERE a.ReservationTypeID = b.ID AND a.ID = c.ReservationID AND c.RoomTypeID = d.ID  AND d.Code <> (''XXX'') and a.RoomTypeID = [rmgtmpStatisticRoomType].RoomTypeID
	AND a.Status NOT IN (3,4,7) AND a.MainGuest=1 AND a.ReservationNo>0 AND b.Deduct=1 AND d.IsPseudo<>1	
	AND DATEDIFF(DAY,  [rmgtmpStatisticRoomType].Date,c.RateDate)=0 	
	AND DATEDIFF(DAY,@BusinessDate,c.RateDate)>=0	
	 )a),0)

--isnull((select sum(d.AmountMaster) from Reservation as a, FolioDetail as d
-- , ReservationRate as b, ReservationType as c
--where a.ID = b.ReservationID and b.RoomTypeID = [rmgtmpStatisticRoomType].[RoomTypeID] and datediff(day,b.RateDate,[Date])=0 
--and (a.Status = 1 or a.Status=6 or a.Status = 2) and a.MainGuest=1 and a.ID = d.ReservationID
--and a.ReservationNo>0 and a.ReservationTypeID = c.ID and c.Deduct=1 and d.GroupCode = ''ROM'' and d.Status=0 and d.IsSplit=0 ),0)

select [Date] as Date,[RoomType] as ''Room Type'' ,[Description],[PotentialRms] as ''Potential Rms''
,[RmsOcc] as ''Rms Occ'' ,[Prs],[Children],[RoomRevenue] as ''Room Revenue'' from [rmgtmpStatisticRoomType]


END


















')
GO
IF OBJECT_ID(N'dbo.[spRptSupChecklistFloor]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author:		Vinh Luan
-- Create date: 14/02/2012
-- Description:	Lay du lieu cho worksheet Supervisor Checklist
-- [dbo].[spRptSupChecklistFloor] ''2023/02/06'',''2023/02/06''
-- =============================================
ALTER PROCEDURE [dbo].[spRptSupChecklistFloor] 
	-- Add the parameters for the stored procedure here
	@FromDate datetime = ''2011/10/12'',
	@ToDate datetime = ''2011/10/12'',
	@AttendantID varchar(50) = '''',
	@FacilityTask nvarchar(255) = '''',
	@DueOutOnly varchar(1) = '''',
	@TaskSheetNo varchar(255) = ''''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;

    -- Insert statements for procedure here
    -- spRptSupChecklistFloor
    DECLARE @sql varchar(max)
    
	SET @sql = ''
	with tmpbase as (select * from Reservation with (nolock)
where datediff(day, ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') >= 0 
AND datediff(day, DepartureDate, '''''' + convert(varchar, @ToDate) + '''''') <= 0
AND status not in (3))

	SELECT
			Distinct
			CASE 
			WHEN r.CurrResvStatus=4 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN
				''''* '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''* '''' + r.RoomNo
				--WHEN 1 THEN ''''* '''' + r.RoomNo + '''' EB'''' END
			WHEN r.CurrResvStatus=0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN 
				 ''''-> '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + r.RoomNo
				--WHEN 1 THEN ''''-> '''' + r.RoomNo + '''' EB'''' END
			WHEN r.CurrResvStatus=7 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN
				''''% '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + r.RoomNo
				--WHEN 1 THEN ''''-> '''' + r.RoomNo + '''' EB'''' END
			WHEN r.CurrResvStatus=1 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN
				''''-> '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + r.RoomNo
				--WHEN 1 THEN ''''-> '''' + r.RoomNo + '''' EB'''' END
			WHEN r.CurrResvStatus=2 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN
				''''-> '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + r.RoomNo
				--WHEN 1 THEN ''''-> '''' + r.RoomNo + '''' EB'''' END
			WHEN r.CurrResvStatus=6 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN
				''''-> '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + r.RoomNo
				--WHEN 1 THEN ''''-> '''' + r.RoomNo + '''' EB'''' END
			WHEN r.CurrResvStatus=5 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0 and b.status not in (3) THEN
				''''-> '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''-> '''' + r.RoomNo
				--WHEN 1 THEN ''''-> '''' + r.RoomNo + '''' EB'''' END
			ELSE 
			''''  '''' + r.RoomNo
				--CASE r.HasExtraBed
				--WHEN 0 THEN ''''  '''' + r.RoomNo
				--WHEN 1 THEN ''''  '''' + r.RoomNo + '''' EB'''' END
			END AS [Room No.]
			,dbo.fnGetRoomtatus(r.FOStatus, r.HKStatusID) AS [Room Status]
			,'''''''' AS [TimeIn]
			,'''''''' AS [TimeOut]
			,'''''''' AS [Status Change]
			,'''''''' AS [Note]
			,r.Floor
			,b.Country
			,Case when b.Specials<>'''''''' or b.Specials is not null then b.Specials else c.Specials end Specials
			,b.RoomType
			,Case when b.ItemInventory<>'''''''' or b.ItemInventory is not null then b.ItemInventory else c.ItemInventory end ItemInventory 
	FROM
		Room r WITH(NOLOCK)
		left join Reservation b WITH(NOLOCK) on r.RoomNo=b.RoomNo and b.status not in (3) and b.MainGuest = 1 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @FromDate) + '''''') <= 0 AND datediff(day, b.ArrivalDate, '''''' + convert(varchar, @ToDate) + '''''') >= 0
	left join tmpbase c on c.RoomNo = r.RoomNo and c.MainGuest = 1
	WHERE
		r.RoomNo > 0 ''
		
		
	IF (@DueOutOnly <> '''')
		SET @sql = @sql + ''
		AND r.HKStatusID = 7''
		
	PRINT(@sql)
	EXEC(@sql)
		
END
')
GO
IF OBJECT_ID(N'dbo.[spSearchFolio]') IS NOT NULL
EXEC(N'

-- =============================================
-- Author:		Nguyễn Trung Kiên
-- Create date: 10/12/2009
-- Description:	Tìm kiếm Folio History
-- Select top 1 ID from FolioDetail where FolioID=92
-- dbo.CheckTransactionInFolio(b.ID)
-- EXEC spSearchFolio 1,1,2,'''','''','''','''',''''
-- =============================================
ALTER PROCEDURE [dbo].[spSearchFolio]
	@GuestStatus int,   
	@FolioStatus int,          
	@Foliotype int,
	@Room nvarchar(20),
	@Name nvarchar(150),
	@ConfirmationNo nvarchar(50),
	@FolioNo nvarchar(15),
	@Date nvarchar(30)
AS
BEGIN
	------ Khai báo biến
	declare @command nvarchar(max)
	------ Gán thông tin truy vấn 
	SET @command=''select a.ID as ReservationID,b.ConfirmationNo,a.ArrivalDate,a.DepartureDate,b.ID as FolioNo,b.FolioDate,b.AccountName as FolioName,''+
					''Case when b.FolioNo>0 then Convert(nvarchar,b.FolioNo) else ''''M''''+Convert(nvarchar,-1*Convert(int,b.FolioNo)) End  as WinNo,''+
					''b.BalanceVND,b.BalanceUSD,a.IsPasserBy,b.ArNo,'''''''' as InvoiceNo,sum(IsNull(c.quantity,0)) as CountTransaction,''+
					''a.RoomNo,Case b.Status when 0 then ''''open'''' else ''''closed'''' End as Status
					,case when sum(c.AmountBeforeTax) <> sum(AmountGross) then Round(sum(c.AmountBeforeTax)+(sum(c.AmountBeforeTax)*0.05),0) else sum(c.AmountBeforeTax)  end as AmountBeforeTax
					,case when sum(c.AmountBeforeTax) <> sum(AmountGross) then sum(c.AmountGross) - Round(sum(c.AmountBeforeTax)+(sum(c.AmountBeforeTax)*0.05),0) else 0 end as Tax
					,sum(c.AmountGross)  as AmountAfterTax ''+
				 ''from Reservation as a WITH (NOLOCK), Folio as b WITH (NOLOCK) 
				 left join FolioDetail as c WITH (NOLOCK) on b.ID=c.FolioID and c.RowState=1 and c.GroupCode <> ''''PAY'''' AND c.TransactionCode<>''''8508'''' and c.status=0''+
				 ''Where a.ID=b.ReservationID ''
	------ Set điều kiện
	if(@ConfirmationNo!='''')
		SET @command=@command+'' AND a.ConfirmationNo =''''''+@ConfirmationNo+''''''''
	if(@Room!='''')
		SET @command=@command+'' AND a.RoomNo =''''''+@Room+''''''''
	if(@Name!='''')
		SET @command=@command+'' AND b.AccountName like N''''''+''%''+@Name+''%''''''
	if(@FolioNo!='''')
		SET @command=@command+'' AND b.ID=''+@FolioNo
	if(@Date!='''')
		SET @command=@command+'' AND DateDiff(DAY,a.CheckOutDate,''''''+@Date+'''''')=0''
	----- Guest Type
	if(@GuestStatus=1)
		SET @command=@command+'' AND a.Status=1''
	if(@GuestStatus=2)
		SET @command=@command+'' AND a.Status=6''
	----- Folio Status
	if(@FolioStatus=1)
		SET @command=@command+'' AND b.Status=0''
	if(@FolioStatus=2)
		SET @command=@command+'' AND b.Status=1''
	----- Folio Type
	if(@FolioType=1)
		SET @command=@command+'' AND b.FolioNo>0''
	if(@FolioType=2)
		SET @command=@command+'' AND b.FolioNo<0''
	----- Exec câu lệnh
	SET @Command=@Command+'' Group by a.ID,b.ConfirmationNo,a.ArrivalDate,a.DepartureDate,b.ID,b.FolioDate,b.AccountName,b.FolioNo,b.BalanceVND,b.BalanceUSD,a.IsPasserBy,b.ArNo,b.Status,a.RoomNo''
	SET @Command=@Command+'' order by b.ID asc''
	--print @command
	exec (@command)
END


















')
GO
IF OBJECT_ID(N'dbo.[spSearchPostingHistoryGeneral]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author:		Mr.KIEN
-- Create date: 22/11/2010
-- Description:	Tìm kiếm thông tin của posting history của FOlio
-- Exec spSearchPostingHistoryGeneral '''','''','''','''',''2016/1/1'',''2018/12/12'','''',''''
-- =============================================
ALTER PROCEDURE [dbo].[spSearchPostingHistoryGeneral]
	@FromFolioID nvarchar(200),
	@ToFolioID nvarchar(200),
	@FromRoom nvarchar(200),
	@ToRoom nvarchar(200),
	@FromDate nvarchar(15),
	@ToDate nvarchar(15),
	@ActionType nvarchar(50),
	@User nvarchar(500)
AS
BEGIN
	-- Khai báo biến
	Declare @Command nvarchar(max)
	-- Gán thông tin của command
	SET @Command=''Select a.Property,a.ActionText,a.TransactionDate,a.ActionDate,a.ActionUser, a.Amount as AmountIncTax,''+
					''Case when (a.ActionType=7 and e.RoomNo!='''''''') then a.ReasonText+'''' >>> R[''''+e.RoomNo+'''']-F[''''+Convert(nvarchar,c.ID)+''''] ''''+c.AccountName''+
					''     when (a.ActionType=7 and e.RoomNo='''''''') then a.ReasonText+'''' >>> R[M]-F[''''+Convert(nvarchar,c.ID)+''''] ''''+c.AccountName''+
					''     else a.ReasonText ''+
					''End as MoreInformation,''+
					''a.Machine,a.InvoiceNo,a.ActionType,a.Action_FolioID as FromFolioID,b.AccountName as FromName,Case when d.RoomNo='''''''' then ''''M'''' else d.RoomNo END as FromRoom,''+
					''a.AfterAction_FolioID as ToFolioID,c.AccountName as ToName,Case when e.RoomNo='''''''' then ''''M'''' else e.RoomNo END as ToRoom ''+
				 ''from PostingHistory as a WITH (NOLOCK) ,Folio as b WITH (NOLOCK)  ,Folio as c WITH (NOLOCK)  ,Reservation as d WITH (NOLOCK)  ,Reservation as e WITH (NOLOCK) ''+
				 ''Where a.Action_FolioID=b.ID AND b.ReservationID=d.ID AND a.AfterAction_FolioID=c.ID and c.ReservationID=e.ID ''
	-- Expression Date
	SET @Command=@Command+''AND DateDiff(DAY,a.ActionDate,''''''+@FromDate+'''''')<=0 ''	
	SET @Command=@Command+''AND DateDiff(DAY,a.ActionDate,''''''+@ToDate+'''''')>=0 ''	
	-- Expression Type
	if(@ActionType!='''')
		SET @Command=@Command+''AND a.ActionType in(''+@ActionType+'') ''
	-- Express From-To
	if(@FromFolioID!='''')
		SET @Command=@Command+''AND b.ID in(''+@FromFolioID+'') ''
	if(@FromRoom!='''')
		SET @Command=@Command+''AND d.RoomNo in(''''''+@FromRoom+'''''') ''
	if(@ToFolioID!='''')
		SET @Command=@Command+''AND c.ID in(''+@ToFolioID+'') ''
	if(@ToRoom!='''')
		SET @Command=@Command+''AND e.RoomNo in(''''''+@ToRoom+'''''') ''	
	-- Expression User
	if(@User!='''')
		SET @Command=@Command+''AND a.ActionUser in(''''''+@User+'''''') ''
	-- Thực thi phương thức
	SET @Command=@Command+''Order by a.Action_FolioID,a.ActionDate''
	Exec(@Command)				 
	--print @Command
END


')
GO
IF OBJECT_ID(N'dbo.[spSearchTransactionByVATForGuest]') IS NOT NULL
EXEC(N'-- =============================================
-- Author:		Nguyễn Trung Kiên
-- Create date: 13/3/2011
-- Description:	Tìm kiếm các Transaction trong Folio-Folio History dành cho khách.
-- =============================================
-- Updated By:   Vinh Luan
-- Updated Date: 16/06/2012
-- exec [spSearchTransactionByVATForGuest] ''51255'', '''', 0
-- =============================================
ALTER PROCEDURE [dbo].[spSearchTransactionByVATForGuest]
	@FolioID nvarchar(200) = ''66756'',
	@InvoiceCode nvarchar(600) = ''8302'''',''''8304'',
	@GetTotalRows BIT = 0
AS
BEGIN
	-- spSearchTransactionByVATForGuest
	With y as (
	SELECT
		InvoiceNo
		,TransactionCode as Code
		,Description as Name
	FROM FolioDetail WITH(NOLOCK) 
	WHERE FolioID = @FolioID
	AND TransactionCode in ('''''''' + @InvoiceCode + '''''''') 
	
	union all
	SELECT '''' InvoiceNo, '''' Code , '''' Name)
	
	SELECT
		z.TypeSelect
		,z.ID
		,z.Date
		,z.Code
		,z.Text

		--thinh them
		,z.Quantity
		,z.Price

		,z.Amount
		,z.CurrencyID
		,z.TransactionNo
		,z.TypeCode
		,z.TypeName
	FROM (
		SELECT
			1 as TypeSelect
			,a.ID
			,a.TransactionDate AS Date
			,a.TransactionCode as Code
			, a.Description AS Text
			,a.Amount
			,a.CurrencyID
			,a.TransactionNo
			,dbo.VatType.Code TypeCode
			,dbo.VatType.Name TypeName

			, a.Price, a.Quantity --thinh them

		FROM
			dbo.Transactions WITH (NOLOCK)
			,dbo.VatType WITH (NOLOCK)
			,dbo.FolioDetail AS a WITH (NOLOCK) left join y on a.InvoiceNo = y.InvoiceNo
		WHERE
			a.TransactionCode = dbo.Transactions.Code AND
			dbo.Transactions.VatTypeID = dbo.VatType.ID AND
			a.Status = 0 AND
			a.Rowstate = 1 AND
			a.GroupType != 1 AND
			a.FolioID = @FolioID AND
			y.InvoiceNo IS NULL
			AND a.TransactionGroupID <> 10
		GROUP BY a.ID,a.TransactionDate,a.TransactionCode,a.Description,a.Amount,a.CurrencyID, a.TransactionNo,dbo.VatType.Code,dbo.VatType.Name
				, a.Price, a.Quantity --thinh them
		
		UNION ALL
		
		SELECT
			2 as TypeSelect
			,a.ID
			,a.TransactionDate AS Date
			,a.TransactionCode as Code
			,a.Description AS Text
			,a.Amount
			,a.CurrencyID
			,a.InvoiceNo as TransactionNo
			,y.Code TypeCode
			,y.Name TypeName

			, a.Price, a.Quantity --thinh them

		FROM
			dbo.FolioDetail AS a WITH (NOLOCK)
			,y
		WHERE
			a.InvoiceNo = y.InvoiceNo AND
			a.Status = 0 AND
			a.Rowstate = 1 AND
			a.GroupType != 1
			AND a.TransactionGroupID <> 10
	) as z
	ORDER BY TransactionNo,ID--''
	
	-- spSearchTransactionByVATForGuest

END


')
GO
IF OBJECT_ID(N'dbo.[spSearchUsers]') IS NOT NULL
EXEC(N'
ALTER PROCEDURE [dbo].[spSearchUsers]
	@LastName nvarchar(150),
	@FirstName nvarchar(150),
	@LoginName nvarchar(50),
	@JobTitle nvarchar(50),
	@Department nvarchar(150),
	@Cashier int,
	@Status int
AS
BEGIN
	DECLARE @Command nvarchar(max)
	SET @Command = N''select a.Status, Case when a.Status=-1 then ''''Terminated'''' when a.Status=0 then ''''Inactive'''' else ''''Active'''' end [StatusText],'' +
		N''a.ID, a.FirstName+'''' ''''+a.MiddleName+'''' ''''+a.LastName [FullName],'' +
		N''a.LoginName, f.Name [JobTitle], Case When(a.Sex=1) then ''''Male'''' else ''''Female'''' end [Sex], a.BirthOfDate,'' +
		N''a.Telephone, a.HandPhone, a.HomeAddress, a.Resident, a.PostalCode, a.IsCashier, b.Name [Department],'' +
		N''a.CreateDate, ISNULL(c.LoginName, N'''''''') [CreateBy], a.UpdateDate, ISNULL(d.LoginName, N'''''''') [UpdateBy] '' +
		N''from Users a with (nolock) '' +
		N''inner join UserGroup b with (nolock) on a.UserGroupID = b.ID '' +
		N''left join Users c with (nolock) on a.UserInsertID = c.ID '' +
		N''left join Users d with (nolock) on a.UserUpdateID = d.ID '' +
		N''left join JobTitle f with (nolock) on a.JobTitleID = f.ID '' +
		N''Where 1=1 ''

	IF (@LastName != N'''')
		SET @Command = @Command + N'' and a.LastName like N''''%'' + @LastName + N''%''''''
	IF (@FirstName != N'''')
		SET @Command = @Command + N'' and a.FirstName like N''''%'' + @FirstName + N''%''''''
	IF (@LoginName != N'''')
		SET @Command = @Command + N'' and a.LoginName like N''''%'' + @LoginName + N''%''''''
	IF (@JobTitle != N'''')
		SET @Command = @Command + N'' and f.Name like N''''%'' + @JobTitle + N''%''''''
	IF (@Department != N'''')
		SET @Command = @Command + N'' and b.Name like N''''%'' + @Department + N''%''''''

	IF (@Cashier = 0)
		SET @Command = @Command + N'' and a.IsCashier = 1''
	ELSE IF (@Cashier = 1)
		SET @Command = @Command + N'' and a.IsCashier = 0''

	IF (@Status = 0)
		SET @Command = @Command + N'' and a.Status = 1''
	ELSE IF (@Status = 1)
		SET @Command = @Command + N'' and a.Status = 0''
	ELSE IF (@Status = 2)
		SET @Command = @Command + N'' and a.Status = -1''

	EXEC (@Command + N'' order by a.ID DESC'')
END
')
GO
IF OBJECT_ID(N'dbo.[spTaskAssignmentSearch]') IS NOT NULL
EXEC(N'

-- =============================================
-- Author	  :	oneS
-- Create date: 21/11/2011
-- Description:	...
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec[spTaskAssignmentSearch] ''2022/10/22'',''4'','''',''A2''
--==============================================

ALTER PROCEDURE [dbo].[spTaskAssignmentSearch]
	@TaskDate DATETIME,
	@TasksheetNo VARCHAR(100),
	@Status VARCHAR(100),
	@Zone VARCHAR(50)
	

AS
BEGIN
	
	DECLARE @sql NVARCHAR(4000)

	
	SET @sql = ''SELECT  TaskDate, TaskSheetNo, Section,
						SUM(Credits) AS Credits, COUNT(DISTINCT Rooms) AS Rooms,
						CompletedOn,Status, TaskInstructions,ID,FacilityTaskID,
						Attendant,Employee,
						IsNull((SELECT DISTINCT CAST(FacilityTask + '''','''' AS VARCHAR(MAX)) FROM hkpTaskSheetDetail WITH (NOLOCK) WHERE (TasksheetID = a.ID)  FOR XML PATH ('''''''') ),'''''''') AS TaskCode
				FROM
				(	
					SELECT	a.TasksheetDate AS TaskDate,
							a.TaskSheetNo, 
							--d.Code AS Section, 
							a.SessionName AS Section,			
							IsNull(b.Credit,0) AS Credits, 
							b.RoomNo AS Rooms,
							CASE WHEN a.Status= 0 THEN '''''''' ELSE Convert(varchar,a.TaskSheetDate,104) END AS CompletedOn,
							CASE WHEN a.Status = 0 THEN ''''Pending'''' ELSE ''''Completed'''' END AS Status,							
							a.TaskSheetNote AS TaskInstructions,
							a.ID,
							a.FacilityTaskID,
							c.Name AS Attendant,
							a.EmployeeName AS Employee							
					FROM	dbo.hkpTaskSheet a WITH (NOLOCK) LEFT JOIN
							dbo.hkpTaskSheetDetail b WITH (NOLOCK) ON a.ID = b.TaskSheetID LEFT JOIN
							dbo.hkpAttendant c WITH (NOLOCK) ON a.AttendantID = c.ID LEFT JOIN
							dbo.hkpSection d WITH (NOLOCK) ON c.SectionID = d.ID 
							LEFT JOIN dbo.Room e WITH (NOLOCK) ON b.RoomNo = e.RoomNo LEFT JOIN
							dbo.RoomType f WITH (NOLOCK) ON e.RoomTypeID = f.ID
					WHERE	DATEDIFF(DAY, a.TaskSheetDate, '''''' + Convert(varchar,@TaskDate) + '''''') = 0	AND 
							(f.ZoneCode IN (''+ char(39)+@Zone+ char(39)+'') OR b.RoomNo IS NULL) ''


IF(@TasksheetNo <> '''')
	SET @sql =@sql + ''AND a.TaskSheetNo IN (''+ char(39)+@TasksheetNo+ char(39) +'')''
	
IF(@Status <> '''')
	SET @sql =@sql + ''AND a.Status = ''+ char(39)+@Status+ char(39) +'' ''

SET @sql =@sql + '' ) AS a GROUP BY TaskDate, TaskSheetNo,Section,CompletedOn,Status,TaskInstructions,ID,FacilityTaskID,Attendant,Employee ''
	
EXEC(@sql + '' ORDER BY TaskSheetNo'')
PRINT(@sql)


END





')
GO
IF OBJECT_ID(N'dbo.[spTasksheetAutomatically]') IS NOT NULL
EXEC(N'
-- =============================================
-- Author	  :	oneS
-- Create date: 21/11/2011
-- Description:	...
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
-- exec[spTasksheetAutomatically] '' AND( (a.HKStatusID = 4 AND a.FOStatus = 1) OR (a.HKStatusID = 2 AND a.FOStatus = 1))'','''','''',''1'','''','''','''',''1'','''','''',''6''
--==============================================

ALTER PROCEDURE [dbo].[spTasksheetAutomatically]
	@HKStatusID VARCHAR(MAX),
	@FOStatus VARCHAR(30),
	@RoomType VARCHAR(255),
	@IncludeAss VARCHAR(5),
	@SectionID VARCHAR(150),
	@IsDueOut VARCHAR(5),
	@ArrivalOnly VARCHAR(5),
	@DueOut VARCHAR(5),
	@Zone VARCHAR(50),
	@RoomNotAssign VARCHAR(MAX),
	@Floor VarChar(50),
	--Chuongbv them bien nay de check them dieu kien SubZone
	@subZone nvarchar(50)
AS
BEGIN
	
	DECLARE @sql nvarchar(Max)
	DECLARE @Condition NVARCHAR(4000)
	DECLARE @BusDate DATETIME
	SET @BusDate= dbo.getBusinessDate()
	
SET @sql =''SELECT	a.ID,
					a.RoomNo,
					a.RoomTypeCode,
					a.HKStatusID,
					a.FOStatus,
					a.Floor,
					a.ZoneID,
					a.DaySectionID AS SectionID,
					0 AS AttendantID,
					0 AS flag,
					c.Code AS Section
			FROM	dbo.Room a WITH (NOLOCK) JOIN
					dbo.RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID LEFT JOIN
					dbo.hkpSection c WITH (NOLOCK) ON a.DaySectionID = c.ID			
			WHERE	b.IsPseudo = 0 ''				
SET @Condition = ''''  

IF(@HKStatusID <> '''')
	--SET @sql =@sql + ''AND a.HKStatusID IN (''+ char(39)+@HKStatusID+ char(39) +'')''
	SET @Condition = @Condition + @HKStatusID

IF(@FOStatus <> '''')
	SET @Condition =@Condition + ''AND a.FOStatus IN (''+ char(39)+@FOStatus+ char(39) +'') ''

IF(@RoomType <> '''')
	SET @Condition =@Condition + ''AND a.RoomTypeCode IN (''+ char(39)+@RoomType+ char(39) +'') ''

IF(@Zone <> '''')
	SET @Condition =@Condition + ''AND b.ZoneCode IN (''+ char(39)+@Zone+ char(39) +'') ''
	
IF (@Floor <> '''')
	SET @Condition =@Condition + ''AND a.Floor IN (''+ char(39)+@Floor+ char(39) +'') ''
	
IF(@SectionID <> '''')
	SET @Condition =@Condition + ''AND a.DaySectionID IN (''+ char(39)+@SectionID+ char(39) +'') ''

IF(@ArrivalOnly <> '''')
	SET @Condition =@Condition + ''AND a.RoomNo IN (SELECT RoomNo FROM Reservation WITH (NOLOCK) 
								   WHERE DATEDIFF(DAY,ArrivalDate,'''''' + Convert(varchar,@BusDate) + '''''') = 0 
								   AND RoomID > 0 AND MainGuest = 1 AND ReservationNo > 0)''

IF(@DueOut <> '''')
	SET @Condition =@Condition + ''AND a.RoomNo IN (SELECT RoomNo FROM Reservation WITH (NOLOCK) 
								   WHERE DATEDIFF(DAY,DepartureDate,'''''' + Convert(varchar,@BusDate) + '''''') = 0 
								   AND RoomID > 0  AND MainGuest = 1 AND ReservationNo > 0 AND Status =6) ''

IF(@IncludeAss = '''')
		SET @Condition =@Condition + ''AND a.RoomNo NOT IN (SELECT DISTINCT RoomNo 
											   FROM dbo.hkpTaskSheet a WITH (NOLOCK), 
													dbo.hkpTasksheetDetail b
											   WHERE a.ID = b.TasksheetID 
													AND DATEDIFF(DAY, a.TasksheetDate,'''''' + Convert(varchar,@BusDate) + '''''') = 0) ''

IF(@IncludeAss <> '''')	
	SET @Condition =@Condition + ''AND a.RoomNo NOT IN (''+ char(39)+@RoomNotAssign+ char(39) +'') ''
--		SET @sql =@sql + ''AND a.RoomNo NOT IN (SELECT DISTINCT RoomNo 
--											   FROM	  dbo.hkpTaskSheet a WITH (NOLOCK), 
--													  dbo.hkpTasksheetDetail b
--											   WHERE  a.ID = b.TasksheetID 
--													  AND DATEDIFF(DAY, a.TasksheetDate,'''''' + Convert(varchar,@BusDate) + '''''') = 0
--													  AND a.Status = 0) ''

--Chuongbv them doan nay
if(@subZone<>'''')
set @Condition =@Condition +''AND a.RoomNo IN (Select RoomNo from SubzoneDetail a with(nolock) join SubZone b on a.SubZoneID =b.ID where b.Code in ('' +  char(39)+@subZone+ char(39) +''))'';


EXEC(@sql + @Condition + '' ORDER BY a.DaySectionID'')
print '''' +@sql  + @Condition
END


















')
GO
IF OBJECT_ID(N'dbo.[spTasksheetDetailSearch]') IS NOT NULL
EXEC(N'-- =====================================================================
-- spTasksheetDetailSearch
-- Mục đích : Lấy chi tiết tasksheet theo phòng (nút Resv, màn Room Attendant Daily Worksheet)
-- Sửa ngày : 17/11/2026 -> Việt Anh
-- Nội dung sửa:
--   Lỗi cũ : "Invalid column name ''Description''" vì bảng dbo.hkpTaskSheetFacility
--            (bí danh e) KHÔNG có cột Description.
--   Đã sửa : đổi e.Description  ->  d.Description (lấy từ dbo.hkpFacilityCode).
--            Cột Facility và Description đều lấy từ d.Description.
--   Giữ nguyên: các JOIN, điều kiện ngày business date, thứ tự cột trả về.
-- =====================================================================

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
-- exec[spTasksheetDetailSearch] ''''
--==============================================
ALTER PROCEDURE [dbo].[spTasksheetDetailSearch]
	@RoomNo VARCHAR(255)
AS
BEGIN
	DECLARE @sql NVARCHAR(4000)
	DECLARE @BusinessDate DATETIME
	SET @BusinessDate = dbo.getBusinessDate()

	SET @sql = ''SELECT	a.TasksheetDate AS TaskDate,
						c.RoomNo,
						c.RoomType,
						c.Credit AS Credits,
						a.FacilityTask,
						a.TasksheetNo,
						CASE WHEN a.AttendantID = 0 THEN ''''Unknow Name'''' ELSE (CONVERT(VARCHAR,b.ID) + '''' - '''' + b.Name) END AS Attendant,
						d.Description AS Facility,
						e.Quantity,
						d.Description AS Description,
						e.CreatedBy,
						e.CreatedDate,
						e.UpdatedBy,
						e.UpdatedDate,
						e.ID,
						a.AttendantID,
						a.ID AS TasksheetID,
						c.TimeIn,
						c.TimeOut
				FROM	dbo.hkpTaskSheet a WITH (NOLOCK) LEFT JOIN
						dbo.hkpAttendant b WITH (NOLOCK) ON a.AttendantID = b.ID JOIN
						dbo.hkpTaskSheetDetail c WITH (NOLOCK) ON a.ID = c.TaskSheetID JOIN
						dbo.hkpTaskSheetFacility e WITH (NOLOCK) ON c.ID = e.TaskSheetDetailID LEFT JOIN
						dbo.hkpFacilityCode d WITH (NOLOCK) ON e.FacilityCodeID = d.ID
				WHERE	DATEDIFF(DAY, a.TasksheetDate, '''''' + Convert(varchar,@BusinessDate) + '''''') = 0  ''

	IF(@RoomNo <> '''')
		SET @sql = @sql + ''AND c.RoomNo IN ('' + char(39) + @RoomNo + char(39) + '') ''

	EXEC(@sql + ''ORDER BY c.RoomNo'')
END
')
GO
IF OBJECT_ID(N'dbo.[spTasksheetStatusScreenSearch]') IS NOT NULL
EXEC(N'ALTER PROCEDURE [dbo].[spTasksheetStatusScreenSearch]
	@FromDate DATETIME,
	@ToDate DATETIME,
	@RoomNo VARCHAR(100),
	@AttendantID VARCHAR(100),
	@Zone VARCHAR(100) = ''''
AS
BEGIN
	DECLARE @sql nvarchar(4000)

	SET @sql =''
	SELECT	colIndex, RoomNo, RoomType, HKStatusID, FOStatus,
			(Attendant + '''' ('''' + ''''Rooms: '''' + CONVERT(VARCHAR,Rooms) + '''' - Credits: '''' + CONVERT(VARCHAR,Credits) + '''')'''') AS Attendant,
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
				CASE WHEN a.AttendantID = 0 THEN  ''''Unknow Name'''' ELSE (CONVERT(VARCHAR,b.ID) + '''' - '''' + b.Name) END AS Attendant,
				a.TasksheetDate AS TaskDate,
				d.TimeIn,
				d.TimeOut,
				a.ID AS TasksheetID,
				a.AttendantID,
				CASE WHEN a.Status = 1 THEN ''''Completed'''' ELSE ''''Pending'''' END AS Complete,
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
		WHERE	DATEDIFF(day,a.TasksheetDate,'''''' + CONVERT(varchar,@FromDate) + '''''') <= 0
				AND DATEDIFF(day,a.TasksheetDate,'''''' + CONVERT(varchar,@ToDate) + '''''') >= 0 ''

	IF(ISNULL(@Zone,'''') <> '''')
		SET @sql = @sql + '' AND rt.ZoneCode IN (SELECT value FROM STRING_SPLIT('''''' + @Zone + '''''', '''','''')) ''

	SET @sql = @sql + '') AS a WHERE a.TasksheetID > 0''				  

	IF(@RoomNo <> '''')
		SET @sql = @sql + '' AND a.RoomNo IN ('''''' + @RoomNo + '''''')''
	
	IF(@AttendantID <> '''')
		SET @sql = @sql + '' AND a.AttendantID IN ('''''' + @AttendantID + '''''')''

	EXEC(@sql + '' ORDER BY a.TaskDate '')
	PRINT(@sql + '' ORDER BY a.TaskDate '')
END')
GO
IF OBJECT_ID(N'dbo.[spTelephoneSwitchSearch]') IS NOT NULL
EXEC(N'
ALTER PROCEDURE [dbo].[spTelephoneSwitchSearch]
	@RoomNo NVARCHAR(100),
	@FOStatus INT
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @sql NVARCHAR(MAX),
			@sql1 NVARCHAR(MAX),
			@Condition NVARCHAR(1000);

	-- Trường hợp phòng trống
	SET @sql = ''
	SELECT 
		a.ID,
		a.RoomNo, 
		''''Vacant'''' AS FOStatus, 
		b.Code, 
		'''''''' AS GuestName, 
		'''''''' AS CheckInDate, 
		'''''''' AS CheckOutDate,
		ISNULL(rsh.NewValue, '''''''') AS NewValue
	FROM Room a WITH (NOLOCK)
	JOIN RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID
	LEFT JOIN (
		SELECT RoomNo, MAX(NewValue) AS NewValue
		FROM RoomStatusHistory WITH (NOLOCK)
		WHERE Action = ''''Telephone switch''''
		GROUP BY RoomNo
	) rsh ON a.RoomNo = rsh.RoomNo
	WHERE a.FOStatus = 0 
	  AND b.IsPseudo <> 1
	'';

	-- Trường hợp phòng có khách
	SET @sql1 = ''
	SELECT 
		a.ID,
		a.RoomNo, 
		''''Occuppied'''' AS FOStatus, 
		b.Code, 
		d.Account AS GuestName, 
		CONVERT(NVARCHAR, c.CheckInDate, 120) AS CheckInDate,  
		CONVERT(NVARCHAR, c.DepartureDate, 120) AS CheckOutDate,
		ISNULL(rsh.NewValue, '''''''') AS NewValue
	FROM Room a WITH (NOLOCK)
	JOIN RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID
	JOIN Reservation c WITH (NOLOCK) ON a.ID = c.RoomID
	JOIN [Profile] d WITH (NOLOCK) ON c.ProfileIndividualID = d.ID
	LEFT JOIN (
		SELECT RoomNo, MAX(NewValue) AS NewValue
		FROM RoomStatusHistory WITH (NOLOCK)
		WHERE Action = ''''Telephone switch''''
		GROUP BY RoomNo
	) rsh ON a.RoomNo = rsh.RoomNo
	WHERE a.FOStatus = 1 
	  AND b.IsPseudo <> 1 
	  AND c.MainGuest = 1 
	  AND c.Status IN (1,6)
	'';

	SET @Condition = N'''';
	IF (@RoomNo <> '''')
		SET @Condition = @Condition + '' AND a.RoomNo IN ('''''' + @RoomNo + '''''')'';

	IF (@FOStatus = 0)
		EXEC (@sql + @Condition + '' ORDER BY a.RoomNo'');
	ELSE IF (@FOStatus = 1)
		EXEC (@sql1 + @Condition + '' ORDER BY a.RoomNo'');
	ELSE IF (@FOStatus = 2)
		EXEC (@sql + @Condition + '' UNION ALL '' + @sql1 + @Condition + '' ORDER BY RoomNo'');
END
')
GO
PRINT N'Script 2 hoàn tất.'
