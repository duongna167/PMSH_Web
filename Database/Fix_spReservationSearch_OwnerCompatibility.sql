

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
-- exec[spReservationSearch] '0','','','','','','','','','','2019/07/22','2019/07/22','44','','','','','','','','','','','','','','','',''
--==============================================

ALTER PROCEDURE [dbo].[spReservationSearch]
	@SearchType int,
	@Name nvarchar(50),
	@FirstName nvarchar(50),
	@ReservationHolder nvarchar(150),			
	@ConfirmationNo nvarchar(50),	
	@CRSNo nvarchar(20),	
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

	, @IsTransfer varchar(50)='' --thinh them
	, @VoucherNo varchar(50)='' --thinh them

, @Owner nvarchar(100) = N''
AS
BEGIN
    IF NULLIF(LTRIM(RTRIM(@Owner)), N'') IS NOT NULL
    BEGIN
        RAISERROR('Owner filtering is not configured in this database. Please select All.', 16, 1);
        RETURN;
    END;
	
	DECLARE @sql nvarchar(4000)
	DECLARE @Condition nvarchar(4000)

SET @sql ='SELECT     a.ConfirmationNo,
					  a.CRSNo,
					  Case when a.MainGuest = 1 then '+char(39)+ 'X' +char(39)+' ELSE '+char(39)+ '' +char(39)+' END AS [MG],
					  Case when a.PostingMaster = 1 then '+char(39)+ 'X' +char(39)+' ELSE '+char(39)+ '' +char(39)+' END AS [PM],	   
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
					  (isnull((a.CompanyName),'+char(39)+''+char(39)+')
					  + isnull((a.AgentName),'+char(39)+''+char(39)+')
					  + isnull((a.SourceName),'+char(39)+''+char(39)+')) AS [ReservationHolder],
				      a.VIP,
					  a.MemberType,
					  a.MemberNo,
					  a.MarketCode,
					  a.SourceCode,
					  a.OriginCode,
					  a.BookerName,
					  Case when a.PrintRate = 1 then '+char(39)+ 'Yes' +char(39)+' ELSE '+char(39)+ '' +char(39)+' END AS [PrintRate],
					  Case when a.PickupReqdID = 1 then '+char(39)+ 'Yes' +char(39)+' ELSE '+char(39)+ '' +char(39)+' END AS [PickupReqdID],
					  Case when a.DropOffReqdID = 1 then '+char(39)+ 'Yes' +char(39)+' ELSE '+char(39)+ '' +char(39)+' END AS [DropOffReqdID],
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
--  FROM			  dbo.Reservation a, dbo.RoomType b
--  WHERE			  a.RoomTypeID = b.ID
--					  AND (a.ReservationNo > 0
			  
	FROM			  dbo.Reservation a WITH (NOLOCK) INNER JOIN
                      dbo.RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID LEFT OUTER JOIN
					  dbo.Room c WITH (NOLOCK) ON a.RoomID = c.ID LEFT JOIN 
					  dbo.Profile d with (nolock) on a.ProfileAgentID = d.ID LEFT JOIN
					  dbo.Profile d1 with (nolock) on a.ProfileCompanyID = d1.ID
					  left join Voucher v on v.VoucherNo=a.VoucherID --thinh  them
	WHERE			  a.ReservationNo >= 0 '

SET @Condition = '';

--thinh them tim kiem theo VoucherNo
IF(@VoucherNo <>'')
	SET @Condition = @Condition + 'AND v.VoucherNo = '''+@VoucherNo+''''

--General
IF(@SearchType = 0)
	SET @Condition = @Condition + ' AND a.Status <> 3 AND a.Status <> 4 AND a.Status <> 7'

--GIH
IF(@SearchType = 1 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND (a.Status = 1 OR a.Status = 6)'
--Rsv
IF(@SearchType = 2 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND (a.Status = 0 OR a.Status = 5)'
--DI
IF(@SearchType = 3 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 5'
--CI
IF(@SearchType = 4 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 1'
--DO
IF(@SearchType = 5 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 6'
--CO
IF(@SearchType = 6 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 2'
--CL
IF(@SearchType = 7 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 3'
--NS
IF(@SearchType = 8 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 7'
--WL
IF(@SearchType = 9 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.Status = 4'
--DAY U
IF(@SearchType = 10 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.ArrivalDate,a.DepartureDate) = 0 '
--Complementary
IF(@SearchType = 11 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND a.NoPost = 1'

--Arr && CI today
IF(@SearchType = 12 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND (a.Status = 5 
									OR (a.Status = 1 AND DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,dbo.getBusinessDate()) + ''') = 0) )'
--CO today
IF(@SearchType = 13 AND @SearchType <> 0)
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.DepartureDate,''' + Convert(varchar,dbo.getBusinessDate()) + ''') = 0 
									AND (a.Status = 1 OR a.Status = 6 OR a.Status = 2) '


IF(@Name IS NOT NULL AND @Name <> '')
	SET @Condition =@Condition + ' AND a.LastName like N'+char(39)+ '%' + @Name + '%' +char(39)+' ' -- LIKE N''%'+@Name+'%''' --

IF(@FirstName IS NOT NULL AND @FirstName <> ' ')
	SET @Condition = @Condition + ' AND a.Firstname like N'+char(39)+  ''+@FirstName+'%' +char(39)+' '

IF(@ReservationHolder IS NOT NULL AND @ReservationHolder <> '')
	SET @Condition =@Condition + ' AND (a.AgentName like N'+char(39)+  '%'+@ReservationHolder+'%' +char(39)+' 
								   OR a.CompanyName like N'+char(39)+  '%'+@ReservationHolder+'%' +char(39)+'
								   OR a.SourceName like N'+char(39)+  '%'+@ReservationHolder+'%' +char(39)+'
								   OR a.GroupName like N'+char(39)+  '%'+@ReservationHolder+'%' +char(39)+') '

IF(@ConfirmationNo <> '')
	SET @Condition = @Condition + ' AND a.ConfirmationNo IN ('+ char(39)+@ConfirmationNo+ char(39)+') '

IF(@CRSNo <> '')
	SET @Condition = @Condition + ' AND (a.CRSNo IN ('+ char(39)+@CRSNo+ char(39) +') OR a.GroupCode IN ('+ char(39)+@CRSNo+ char(39) +')) '

IF(@RoomNo <> '')
	SET @Condition = @Condition + ' AND a.RoomNo IN ('+ char(39)+@RoomNo+ char(39) +') '

IF(@RoomType <> '')
	SET @Condition = @Condition + ' AND b.Code = '+ char(39)+@RoomType+ char(39) 

IF(@Package IS NOT NULL AND @Package <> '')
	SET @Condition = @Condition + ' AND a.Packages like N'+char(39)+ ''+@Package+'%' +char(39)+' ' 

IF(@Zone <> '')
	SET @Condition = @Condition + ' AND b.ZoneCode IN ('+ char(39)+@Zone+ char(39)+') '

IF(@ArrivalFrom <> '' AND @SearchType <> 3 AND @SearchType <> 5)
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,@ArrivalFrom) + ''') <= 0 '

IF(@ArrivalTo <> '' AND @SearchType <> 3 AND @SearchType <> 5)
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,@ArrivalTo) + ''') >= 0 '

IF(@RoomSharer = '')
	SET @Condition = @Condition + ' AND a.MainGuest = 1'

--Create On
IF(@CreateDate <> '')
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.CreateDate,''' + Convert(varchar,@CreateDate) + ''') = 0 ' --OR DATEDIFF(day,a.SpecialUpdateDate,''' + Convert(varchar,@CreateDate) + ''') = 0)'

IF(@CreateBy <> '')
	SET @Condition = @Condition + ' AND a.CreateBy = '+ char(39)+@CreateBy+ char(39) 

--DepartureDate
IF(@Departure <> '')
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.DepartureDate,''' + Convert(varchar,@Departure) + ''') = 0
									AND a.Status <> 3 AND a.Status <> 4'
--Special Updated Date
IF(@SpecialUpdatedDate <> '')
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.SpecialUpdateDate,''' + Convert(varchar,@SpecialUpdatedDate) + ''') = 0 '


--Stay On
IF(@StayOn <> '')
	SET @Condition = @Condition + ' AND DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,@StayOn) + ''') >= 0
									AND DATEDIFF(day,a.DepartureDate,''' + Convert(varchar,@StayOn) + ''') < 0	
									AND b.IsPseudo = 0'
-- Tinh ca day use
--	SET @Condition = @Condition + ' AND DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,@StayOn) + ''') >= 0
--									AND (DATEDIFF(day,a.DepartureDate,''' + Convert(varchar,@StayOn) + ''') < 0	
--										OR DATEDIFF(day,a.DepartureDate,a.ArrivalDate) = 0
--										AND DATEDIFF(day,a.ArrivalDate,''' + Convert(varchar,@StayOn) + ''') = 0)									    								
--									AND a.Status NOT IN (3,4,7)
--									AND b.IsPseudo = 0'

IF(@Market IS NOT NULL AND @Market <> '')
	SET @Condition = @Condition + ' AND a.MarketCode = '+ char(39)+@Market+ char(39) 

IF(@Source IS NOT NULL AND @Source <> '')
	SET @Condition = @Condition + ' AND a.SourceCode = '+ char(39)+@Source+ char(39)

IF(@ReservationType IS NOT NULL AND @ReservationType <> '')
	SET @Condition = @Condition + ' AND a.ReservationTypeCode like N'+char(39)+ '%'+@ReservationType+'%' +char(39)+' ' 

IF(@MemberType IS NOT NULL AND @MemberType <> '')
	SET @Condition = @Condition + ' AND a.MemberType = '+ char(39)+@MemberType+ char(39)

IF(@ARNo IS NOT NULL AND @ARNo <> '')
	SET @Condition = @Condition + ' AND a.ARNo = '+ char(39)+@ARNo+ char(39)

IF(@BusinessBlock IS NOT NULL AND @BusinessBlock <> '')
	SET @Condition = @Condition + ' AND a.BusinessBlockCode = '+ char(39)+@BusinessBlock+ char(39)

IF(@RateCode <> '')
	SET @Condition = @Condition + ' AND a.RateCode IN ('+ char(39)+@RateCode+ char(39)+') '

--Neu ma chon VIP
IF(@ChkVIPOnly = 1)
begin
	IF(@VIP <> '')
		SET @Condition = @Condition + 'AND a.VIP = '+ char(39)+@VIP+ char(39)

	IF(@VIP = '')
		SET @Condition = @Condition + 'AND a.VIP <> '+ char(39)+''+ char(39)
end

IF(@MasterFolio = '')
	SET @Condition = @Condition + ' AND a.ReservationNo > 0 '

IF(@SaleInChagre <> '')
	SET @Condition = @Condition + ' AND a.PersonInChargeID IN ('+ char(39)+@SaleInChagre+ char(39)+') '


---------------------------------------------------------------------------------------------------
-- GIH + DI + CI + DO + CO
IF(@SearchType = 1 OR @SearchType = 3 OR @SearchType = 4 OR @SearchType = 5 OR @SearchType = 6)
	exec(@sql + @Condition +
	' ORDER BY a.RoomNo ASC,[MG] DESC,ShareRoom,ID ASC')
ELSE
	exec(@sql + @Condition +
--	' ORDER BY ShareRoom, [ConfirmationNo], Arrival, RoomNo, [RoomType], ID ASC, NoOfRoom DESC ')
	' ORDER BY Convert(int,[ConfirmationNo]) DESC, ShareRoom, ID ASC, [MG] DESC')


END

