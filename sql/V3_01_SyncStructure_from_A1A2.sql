/*
    Người sửa : Việt Anh
    Ngày sửa  : 02/12/2026
    DB đích   : [OneSPMS_DHC_0805_V3]
    Nguồn     : [oneSPMSh_Tach_A1A2]  (chỉ đọc, không bị thay đổi)
    Nội dung  : Script 1/2 - đồng bộ CẤU TRÚC cho V3 giống A1A2 (thêm bảng, cột, hàm/view/proc còn thiếu, FormAndFunction).
                Chỉ THÊM cái chưa có (có kiểm tra tồn tại), không ghi đè object đang có, không đụng dữ liệu nghiệp vụ.
                Chạy lại nhiều lần không lỗi. BACKUP DB TRƯỚC KHI CHẠY. Chạy script này TRƯỚC script 2.
*/
USE [OneSPMS_DHC_0805_V3]
GO

-- ============ 1. TẠO BẢNG CÒN THIẾU (0 bảng) ============

-- ============ 2. THÊM CỘT CÒN THIẾU (0 cột) ============
-- Cột NOT NULL không có default ở A1A2 được thêm dạng NULL để không lỗi khi bảng đã có dữ liệu.

-- ============ 3. TẠO HÀM / VIEW / STORED PROC CÒN THIẾU ( object) ============
-- Trigger (5 cái: tg_PrinVAT, tg_FolioDetail_HDDT, tg_DepartmentT, tg_Article, tg_Profile) KHÔNG tự tạo vì làm thay đổi hành vi ghi dữ liệu; xem file báo cáo.
IF OBJECT_ID(N'dbo.[spRptGuestsInHouseByRoom_]') IS NULL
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
-- exec [spRptGuestsInHouseByRoom] '''','''','''','''','''',''3'','''','''','''',''1'',''1''
--==============================================

CREATE PROCEDURE dbo.[spRptGuestsInHouseByRoom_]	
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
	
SET @sql =''SELECT a.RoomNo, 
				  c.Account AS Name, 
				  a.VIP, 				 
                  a.BusinessBlockCode AS BusinessBlock, 
				  (isnull((a.CompanyName),''+char(39)+''''+char(39)+'') 
				  + isnull((a.AgentName),''+char(39)+''''+char(39)+'') 
				  + isnull((a.SourceName),''+char(39)+''''+char(39)+'')) AS [ReservationHolder]	,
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
				  AND a.PostingMaster = 0 ''

SET @Condition = '''';

IF(@RoomClass <> '''')
	SET @Condition = @Condition + '' AND b.RoomClassCode IN (''+ char(39)+@RoomClass+ char(39)+'')''

IF(@RoomType <> '''')
	SET @Condition = @Condition + '' AND b.Code IN (''+ char(39)+@RoomType+ char(39)+'')''

IF(@Payment IS NOT NULL AND @Payment <> '''')
	SET @Condition = @Condition + '' AND a.PaymentMethod = ''+ char(39)+@Payment+ char(39)

IF(@Pseudo <> '''')
	SET @Condition = @Condition + '' AND b.IsPseudo = 1''
IF(@Pseudo = '''')
	SET @Condition = @Condition + '' AND b.IsPseudo = 0''
	
--Neu ma chon VIP
IF(@ChkVIPOnly = 0)
begin
	IF(@VIP <> '''')
		SET @Condition = @Condition + ''AND a.VIP IN (''+ char(39)+@VIP+ char(39)+'')''

	IF(@VIP = '''')
		SET @Condition = @Condition + ''AND a.VIP <> ''+ char(39)+''''+ char(39)
end

IF(@Individual <> '''')
	SET @Condition = @Condition + '' AND a.ProfileGroupID = 0 AND a.ProfileCompanyID = 0 AND a.ProfileAgentID = 0 AND a.ProfileSourceID = 0''

IF(@BlockCode IS NOT NULL AND @BlockCode <> '''')
	SET @Condition = @Condition + '' AND a.BusinessBlockCode = ''+ char(39)+@BlockCode+ char(39)

--0: Chỉ hiển thị MG; Nếu <> 0 hiển thị cả RoomSharer
IF(@DisRoomSharer = 0)
	SET @Condition = @Condition + '' AND a.MainGuest = 1''

IF(@NoPost <> '''')
	SET @Condition = @Condition + '' AND a.NoPost = 1''

IF(@SortOrder = 0)
	SET @Condition = @Condition + '' ORDER BY c.Account''

IF(@SortOrder = 1)
	SET @Condition = @Condition + '' ORDER BY a.RoomNo''

IF(@SortOrder = 2)
	SET @Condition = @Condition + '' ORDER BY a.VIP''

IF(@SortOrder = 3)
	SET @Condition = @Condition + '' ORDER BY a.ETD''


exec(@sql + @Condition)


END

























































')
GO

-- ============ 4. FORMANDFUNCTION: THÊM MÃ CHỨC NĂNG CÒN THIẾU (0 mã) ============
-- Không chỉ định ID (để identity tự sinh); nhóm chức năng map theo FormAndFunctionGroup.Code.
-- LƯU Ý: mã mới chưa được cấp quyền cho nhóm user nào; cần cấp quyền trong màn phân quyền để menu hiện ra.

-- ============ 5. FORMANDFUNCTION.MAPPINGLINKWEB (link màn web của từng mã) - 110 mã ============
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ProfileExport' WHERE Code = N'prf_ProfileExport' AND ISNULL(MappingLinkWeb, N'') <> N'ProfileExport'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ProfileExport' WHERE Code = N'Profile_Exp' AND ISNULL(MappingLinkWeb, N'') <> N'ProfileExport'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'MapTransactionCode' WHERE Code = N'tool_MapTransactionCode' AND ISNULL(MappingLinkWeb, N'') <> N'MapTransactionCode'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'SearchGroupReservation' WHERE Code = N'resv_ReservationNewGroupReservation' AND ISNULL(MappingLinkWeb, N'') <> N'SearchGroupReservation'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'SearchReservation' WHERE Code = N'resv_ReservationSearch' AND ISNULL(MappingLinkWeb, N'') <> N'SearchReservation'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'NewReservation' WHERE Code = N'resv_ReservationNew' AND ISNULL(MappingLinkWeb, N'') <> N'NewReservation'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'WakeUpCall' WHERE Code = N'fo_WakeUpCall' AND ISNULL(MappingLinkWeb, N'') <> N'WakeUpCall'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TelephoneBook' WHERE Code = N'fo_TelephoneBook' AND ISNULL(MappingLinkWeb, N'') <> N'TelephoneBook'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'FolioHistoryView' WHERE Code = N'cash_Functions_FolioHistory' AND ISNULL(MappingLinkWeb, N'') <> N'FolioHistoryView'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PostingJournal' WHERE Code = N'cash_Functions_PostingJournal' AND ISNULL(MappingLinkWeb, N'') <> N'PostingJournal'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'CashierAudit' WHERE Code = N'cash_Functions_CashierAudit' AND ISNULL(MappingLinkWeb, N'') <> N'CashierAudit'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomAvailibility' WHERE Code = N'rmg_RoomAvailibility' AND ISNULL(MappingLinkWeb, N'') <> N'RoomAvailibility'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'HouseStatus' WHERE Code = N'rmg_HouseStatus' AND ISNULL(MappingLinkWeb, N'') <> N'HouseStatus'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomControlPanel' WHERE Code = N'rmg_RoomControlPanel' AND ISNULL(MappingLinkWeb, N'') <> N'RoomControlPanel'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomFacilityForecast' WHERE Code = N'rmg_RoomFacilityForecast' AND ISNULL(MappingLinkWeb, N'') <> N'RoomFacilityForecast'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomPlan' WHERE Code = N'rmg_RoomPlan' AND ISNULL(MappingLinkWeb, N'') <> N'RoomPlan'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'FloorPlan' WHERE Code = N'rmg_FloorPlan' AND ISNULL(MappingLinkWeb, N'') <> N'FloorPlan'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomStatus' WHERE Code = N'rmg_RoomStatusGirdView' AND ISNULL(MappingLinkWeb, N'') <> N'RoomStatus'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Discrepancy' WHERE Code = N'rmg_Discrepancy' AND ISNULL(MappingLinkWeb, N'') <> N'Discrepancy'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TaskAssignment' WHERE Code = N'hkp_TaskAssignment' AND ISNULL(MappingLinkWeb, N'') <> N'TaskAssignment'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'a' WHERE Code = N'hkp_TaskAssignment_Expanded' AND ISNULL(MappingLinkWeb, N'') <> N'a'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'CardManagement' WHERE Code = N'misc_CardManagement' AND ISNULL(MappingLinkWeb, N'') <> N'CardManagement'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'MealManagement' WHERE Code = N'misc_MealChangeManager' AND ISNULL(MappingLinkWeb, N'') <> N'MealManagement'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PostingToRoom' WHERE Code = N'tool_PostingRoom' AND ISNULL(MappingLinkWeb, N'') <> N'PostingToRoom'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomRate' WHERE Code = N'tool_RoomRate' AND ISNULL(MappingLinkWeb, N'') <> N'RoomRate'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RunNightAudit' WHERE Code = N'tool_RunNightAudit' AND ISNULL(MappingLinkWeb, N'') <> N'RunNightAudit'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'SearchProfile' WHERE Code = N'prf_ProfileSearch' AND ISNULL(MappingLinkWeb, N'') <> N'SearchProfile'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomAssignment' WHERE Code = N'resv_ReservationAsignRoom' AND ISNULL(MappingLinkWeb, N'') <> N'RoomAssignment'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'OverBooking' WHERE Code = N'resv_ReservationOverbooking' AND ISNULL(MappingLinkWeb, N'') <> N'OverBooking'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AllotmentType' WHERE Code = N'resv_ReservationAllotmentType' AND ISNULL(MappingLinkWeb, N'') <> N'AllotmentType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AllotmentSearch' WHERE Code = N'resv_ReservationAllotmentSearch' AND ISNULL(MappingLinkWeb, N'') <> N'AllotmentSearch'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AllotmentStage' WHERE Code = N'resv_ReservationAllotmentStage' AND ISNULL(MappingLinkWeb, N'') <> N'AllotmentStage'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AllotmentReport' WHERE Code = N'resv_ReservationAllotmentReport' AND ISNULL(MappingLinkWeb, N'') <> N'AllotmentReport'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ProcessFOStatus' WHERE Code = N'admin_ProcessFOStatus' AND ISNULL(MappingLinkWeb, N'') <> N'ProcessFOStatus'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'DialingInformation' WHERE Code = N'fo_DialingInformation' AND ISNULL(MappingLinkWeb, N'') <> N'DialingInformation'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ARType' WHERE Code = N'cash_AR_AccountType' AND ISNULL(MappingLinkWeb, N'') <> N'ARType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AROpening' WHERE Code = N'cash_AR_Opening' AND ISNULL(MappingLinkWeb, N'') <> N'AROpening'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ARTraces' WHERE Code = N'cash_AR_Trace' AND ISNULL(MappingLinkWeb, N'') <> N'ARTraces'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AccountingSearch' WHERE Code = N'cash_AR_Manager' AND ISNULL(MappingLinkWeb, N'') <> N'AccountingSearch'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ExchangeCurrency' WHERE Code = N'cash_ExchangeCurrency' AND ISNULL(MappingLinkWeb, N'') <> N'ExchangeCurrency'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ExchangeCurrencyReport' WHERE Code = N'cash_ExchangeCurrencyReport' AND ISNULL(MappingLinkWeb, N'') <> N'ExchangeCurrencyReport'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'CashieringManager' WHERE Code = N'cash_Manager' AND ISNULL(MappingLinkWeb, N'') <> N'CashieringManager'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'OOOSload' WHERE Code = N'rmg_OOOS_View' AND ISNULL(MappingLinkWeb, N'') <> N'OOOSload'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoomAttendentDailyWorksheet' WHERE Code = N'hkp_RoomAttendentDailyWorksheet' AND ISNULL(MappingLinkWeb, N'') <> N'RoomAttendentDailyWorksheet'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TaskSheetStatus' WHERE Code = N'hkp_TaskSheetStatus' AND ISNULL(MappingLinkWeb, N'') <> N'TaskSheetStatus'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'GuestServiceStatus' WHERE Code = N'hkp_GuestServiceStatus' AND ISNULL(MappingLinkWeb, N'') <> N'GuestServiceStatus'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AttendantPoint' WHERE Code = N'hkp_AttendantPoint' AND ISNULL(MappingLinkWeb, N'') <> N'AttendantPoint'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'LostAndFound' WHERE Code = N'hkp_LostAndFound' AND ISNULL(MappingLinkWeb, N'') <> N'LostAndFound'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'IssuingCardToGuests' WHERE Code = N'misc_LoadCardsforGuests' AND ISNULL(MappingLinkWeb, N'') <> N'IssuingCardToGuests'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'MealReport' WHERE Code = N'misc_ReportMeal' AND ISNULL(MappingLinkWeb, N'') <> N'MealReport'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RateClass' WHERE Code = N'admin_RC_RateClass' AND ISNULL(MappingLinkWeb, N'') <> N'RateClass'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RateCategory' WHERE Code = N'admin_RC_RateCatagory' AND ISNULL(MappingLinkWeb, N'') <> N'RateCategory'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RateCode' WHERE Code = N'admin_RC_RateCode' AND ISNULL(MappingLinkWeb, N'') <> N'RateCode'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RateCodeDetail' WHERE Code = N'admin_RC_RateCodeDetail' AND ISNULL(MappingLinkWeb, N'') <> N'RateCodeDetail'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RateCodeUserRight' WHERE Code = N'admin_RC_UserRight' AND ISNULL(MappingLinkWeb, N'') <> N'RateCodeUserRight'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Package' WHERE Code = N'admin_RC_Packages' AND ISNULL(MappingLinkWeb, N'') <> N'Package'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Article' WHERE Code = N'admin_Trans_Article' AND ISNULL(MappingLinkWeb, N'') <> N'Article'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Transaction' WHERE Code = N'admin_Trans_Transaction' AND ISNULL(MappingLinkWeb, N'') <> N'Transaction'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TransSubGroup' WHERE Code = N'admin_Trans_Subgroup' AND ISNULL(MappingLinkWeb, N'') <> N'TransSubGroup'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TransGroup' WHERE Code = N'admin_Trans_Group' AND ISNULL(MappingLinkWeb, N'') <> N'TransGroup'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TransactionArticleLink' WHERE Code = N'admin_Trans_TransactionArticleLink' AND ISNULL(MappingLinkWeb, N'') <> N'TransactionArticleLink'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'RoutingCode' WHERE Code = N'admin_RoutingCode' AND ISNULL(MappingLinkWeb, N'') <> N'RoutingCode'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'DepositRule' WHERE Code = N'admin_DCR_DepositRule' AND ISNULL(MappingLinkWeb, N'') <> N'DepositRule'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'CancellationRule' WHERE Code = N'admin_DCR_CancellationRule' AND ISNULL(MappingLinkWeb, N'') <> N'CancellationRule'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PersonInCharge' WHERE Code = N'admin_PersonInCharge' AND ISNULL(MappingLinkWeb, N'') <> N'PersonInCharge'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PersonInChargeGroup' WHERE Code = N'admin_PersonInChargeGroup' AND ISNULL(MappingLinkWeb, N'') <> N'PersonInChargeGroup'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PersonInChargeZone' WHERE Code = N'admin_PersonInChargeZone' AND ISNULL(MappingLinkWeb, N'') <> N'PersonInChargeZone'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ApproveBy' WHERE Code = N'admin_ApproveList' AND ISNULL(MappingLinkWeb, N'') <> N'ApproveBy'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Currency' WHERE Code = N'admin_Currency' AND ISNULL(MappingLinkWeb, N'') <> N'Currency'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ConfigStatusColor' WHERE Code = N'admin_ConfigStatusColor' AND ISNULL(MappingLinkWeb, N'') <> N'ConfigStatusColor'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Attendants' WHERE Code = N'admin_Hkp_Attendants' AND ISNULL(MappingLinkWeb, N'') <> N'Attendants'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'FacilityCode' WHERE Code = N'admin_Hkp_FacilityCode' AND ISNULL(MappingLinkWeb, N'') <> N'FacilityCode'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'FacilityCategory' WHERE Code = N'admin_Hkp_FacilityCategory' AND ISNULL(MappingLinkWeb, N'') <> N'FacilityCategory'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Section' WHERE Code = N'admin_Hkp_Section' AND ISNULL(MappingLinkWeb, N'') <> N'Section'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'HouseKeepingEmployee' WHERE Code = N'admin_Hkp_Employee' AND ISNULL(MappingLinkWeb, N'') <> N'HouseKeepingEmployee'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'LostAndFoundZone' WHERE Code = N'admin_Hkp_LostAndFoundZone' AND ISNULL(MappingLinkWeb, N'') <> N'LostAndFoundZone'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'LostAndFoundStatus' WHERE Code = N'admin_Hkp_LostAndFoundStatus' AND ISNULL(MappingLinkWeb, N'') <> N'LostAndFoundStatus'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'LostAndFoundQuality' WHERE Code = N'admin_Hkp_LostAndFoundQuality' AND ISNULL(MappingLinkWeb, N'') <> N'LostAndFoundQuality'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'City' WHERE Code = N'frm_City_View' AND ISNULL(MappingLinkWeb, N'') <> N'City'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Country' WHERE Code = N'frm_Country_View' AND ISNULL(MappingLinkWeb, N'') <> N'Country'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Language' WHERE Code = N'frm_Language_View' AND ISNULL(MappingLinkWeb, N'') <> N'Language'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Nationality' WHERE Code = N'admin_ICP_Nationality' AND ISNULL(MappingLinkWeb, N'') <> N'Nationality'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Title' WHERE Code = N'frm_Title_View' AND ISNULL(MappingLinkWeb, N'') <> N'Title'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Territory' WHERE Code = N'frm_Territory_View' AND ISNULL(MappingLinkWeb, N'') <> N'Territory'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'State' WHERE Code = N'admin_ICP_State' AND ISNULL(MappingLinkWeb, N'') <> N'State'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'VIP' WHERE Code = N'admin_ICP_VIP' AND ISNULL(MappingLinkWeb, N'') <> N'VIP'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Market' WHERE Code = N'admin_ICR_Market' AND ISNULL(MappingLinkWeb, N'') <> N'Market'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'MarketType' WHERE Code = N'frm_MarketType_View' AND ISNULL(MappingLinkWeb, N'') <> N'MarketType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PickupDropPlace' WHERE Code = N'admin_ICR_PickupAndDrop' AND ISNULL(MappingLinkWeb, N'') <> N'PickupDropPlace'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'TransportType' WHERE Code = N'frm_TransportType_View' AND ISNULL(MappingLinkWeb, N'') <> N'TransportType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ReservationType' WHERE Code = N'admin_ICR_ReservationType' AND ISNULL(MappingLinkWeb, N'') <> N'ReservationType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Reason' WHERE Code = N'admin_ICR_Reason' AND ISNULL(MappingLinkWeb, N'') <> N'Reason'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Origin' WHERE Code = N'admin_ICR_Origin' AND ISNULL(MappingLinkWeb, N'') <> N'Origin'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Source' WHERE Code = N'frm_Source_View' AND ISNULL(MappingLinkWeb, N'') <> N'Source'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'AlertsSetup' WHERE Code = N'admin_ICO_Alerts' AND ISNULL(MappingLinkWeb, N'') <> N'AlertsSetup'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Comment' WHERE Code = N'admin_ICO_Comment' AND ISNULL(MappingLinkWeb, N'') <> N'Comment'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'CommentType' WHERE Code = N'admin_ICO_CommentType' AND ISNULL(MappingLinkWeb, N'') <> N'CommentType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Department' WHERE Code = N'admin_ICO_Department' AND ISNULL(MappingLinkWeb, N'') <> N'Department'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Season' WHERE Code = N'admin_ICO_Season' AND ISNULL(MappingLinkWeb, N'') <> N'Season'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Zone' WHERE Code = N'admin_ICO_Zone' AND ISNULL(MappingLinkWeb, N'') <> N'Zone'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PackageForecastGroup' WHERE Code = N'frm_PackageForecastGroup_View' AND ISNULL(MappingLinkWeb, N'') <> N'PackageForecastGroup'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PreferenceGroup' WHERE Code = N'frm_PreferenceGroup_View' AND ISNULL(MappingLinkWeb, N'') <> N'PreferenceGroup'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Priority' WHERE Code = N'frm_Priority_View' AND ISNULL(MappingLinkWeb, N'') <> N'Priority'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Promotion' WHERE Code = N'frm_Promotion_View' AND ISNULL(MappingLinkWeb, N'') <> N'Promotion'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Occupancy' WHERE Code = N'admin_ICC_OccupancyConfig' AND ISNULL(MappingLinkWeb, N'') <> N'Occupancy'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ConfirmationConfig' WHERE Code = N'admin_ICC_ConfirmationConfig' AND ISNULL(MappingLinkWeb, N'') <> N'ConfirmationConfig'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ConfirmationTemp' WHERE Code = N'admin_ICC_ConfirmationTemp' AND ISNULL(MappingLinkWeb, N'') <> N'ConfirmationTemp'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'ConfigRoomForRental' WHERE Code = N'admin_ICC_ConfigRoomForRental' AND ISNULL(MappingLinkWeb, N'') <> N'ConfigRoomForRental'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PropertyType' WHERE Code = N'admin_ICP_PropertyType' AND ISNULL(MappingLinkWeb, N'') <> N'PropertyType'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'Property' WHERE Code = N'admin_ICP_Property' AND ISNULL(MappingLinkWeb, N'') <> N'Property'
UPDATE dbo.FormAndFunction SET MappingLinkWeb = N'PropertyPermission' WHERE Code = N'admin_ICP_PropertyPermission' AND ISNULL(MappingLinkWeb, N'') <> N'PropertyPermission'
GO
PRINT N'Script 1 hoàn tất.'
