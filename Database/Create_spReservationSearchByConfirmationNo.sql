
CREATE PROCEDURE [dbo].[spReservationSearchByConfirmationNo] --spReservationSearchByConfirmationNo '23137'
	@ConfirmationNo nvarchar(50)	
AS
BEGIN
	
	DECLARE @sql nvarchar(max)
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
					  , a.Title --thinh them
--  FROM			  dbo.Reservation a, dbo.RoomType b
--  WHERE			  a.RoomTypeID = b.ID
--					  AND (a.ReservationNo > 0
			  
	FROM			  dbo.Reservation a WITH (NOLOCK) INNER JOIN
                      dbo.RoomType b WITH (NOLOCK) ON a.RoomTypeID = b.ID LEFT OUTER JOIN
					  dbo.Room c WITH (NOLOCK) ON a.RoomID = c.ID LEFT JOIN 
					  dbo.Profile d with (nolock) on a.ProfileAgentID = d.ID LEFT JOIN
					  dbo.Profile d1 with (nolock) on a.ProfileCompanyID = d1.ID
					  left join Voucher v on v.ID=a.VoucherID --thinh  them
	WHERE			  a.ReservationNo >= 0 '

SET @Condition = '';

IF(@ConfirmationNo <> '')
	SET @Condition = @Condition + N' AND a.ConfirmationNo = @ConfirmationNo '


	SET @sql=@sql+@Condition+N' ORDER BY Convert(int,[ConfirmationNo]) DESC, ShareRoom, ID ASC, [MG] DESC';
EXEC sys.sp_executesql @sql,N'@ConfirmationNo nvarchar(50)',@ConfirmationNo=@ConfirmationNo;



END

