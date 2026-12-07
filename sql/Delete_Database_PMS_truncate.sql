---------- CŨ ----------
--Delete from Profile where ID>50

Truncate table Profile
Truncate table reservation
Truncate table ReservationPackage
Truncate table ReservationRate
Truncate table ReservationAlerts
Truncate table ReservationSpecial
Truncate table ReservationTraces
Truncate table ReservationOptions
Truncate table ReservationPromotion
Truncate table ReservationGroupAmountByCurrency
Truncate table ReservationItemInventory
Truncate table ReservationFixedCharge
Truncate table ReservationComment
Truncate table ReservationCancellation
Truncate table ReservationCreditCard
Truncate table ReservationGroup
Truncate table ReservationConfirmationForm
Truncate table ReservationMemberCard
Truncate table Folio
Truncate table FolioDetail
Truncate table History
Truncate table Routing
Truncate table ReservationAmountByCurrency
Update Room set FOStatus = 0

---------- MỚI ----------
Truncate table ProfileLamp
Truncate table ProfileMemberCard
Truncate table RateCodeNegotiated
Truncate table ContactEmailHistory
Truncate table SurveyEmails
Truncate table ReservationAccompany
Truncate table ReservationCommission
Truncate table ReservationUserActivityLogTemp
Truncate table WaitList
Truncate table RoomMove
Truncate table RoutingPM
Truncate table Allotment
Truncate table AllotmentDetail
Truncate table AllotmentTransfer
Truncate table BlockTrace
Truncate table FolioVAT
Truncate table FolioVATDetail
Truncate table POS_VAT_Detail
Truncate table PrintVAT
Truncate table PrintVATModifyLog
Truncate table EInvoiceProviderExecutionLog
Truncate table tblUploadHDDTLog
Truncate table tblUploadInvoiceLog
Truncate table tblAdjustInvoiceLog
Truncate table tblInvoiceChangeLog
Truncate table tblPulishInvoiceLog
Truncate table tblChungTu
Truncate table AccountingOutPut
Truncate table TranferToAcc
Truncate table TranferToAcc1
Truncate table AdvanceBill
Truncate table PostingHistory
Truncate table DetailArticleFromPOS
Truncate table Inv_FolioNotMapCode
Truncate table Inv_POSNotMapCode
Truncate table Inv_MapCodeArticle_Folio
Truncate table DepositRsq
Truncate table DepositPayment
Truncate table DepositTransfer
Truncate table CancellationRsq
Truncate table CancellationCharge
Truncate table ARAccountReceivable
Truncate table ARAccountReceivableTrans
Truncate table ARAccountReceivableOldBalances
Truncate table ARPayment
Truncate table ARTrace
Truncate table AccountReceivable
Truncate table AccountReceivableTrans
Truncate table AccOldBalance
Truncate table Shift
Truncate table Shifts
Truncate table CashierShift
Truncate table ExchangeCurrency
Truncate table ExchangeHistory
Truncate table TransationsOwner
Truncate table TransactionsOwnerDetail
Truncate table BusinessBlock
Truncate table BusinessBlockDetail
Truncate table RoomOOO
Truncate table RoomStatusHistory
Truncate table hkpTaskSheetFacility
Delete from hkpTaskSheetDetail
IF EXISTS (select 1 from sys.identity_columns where object_id = OBJECT_ID('hkpTaskSheetDetail') and last_value is not null)
    DBCC CHECKIDENT ('hkpTaskSheetDetail', RESEED, 0)
Truncate table hkpTaskSheet
Truncate table TaskSheetDetail
Truncate table TaskSheet
Truncate table hkpAttendantDetail
Truncate table hkpAttendantPoint
Truncate table lafLostAndFound
Truncate table DialInformation
Truncate table TelephoneSwitch
Truncate table WakeUpCall
Truncate table WakeUpCallLog
Truncate table Message
Truncate table FOInternalMessage
Truncate table FOInternalMessageReceived
Truncate table MealDailyUsing
Truncate table MealChangeHistory
Truncate table AccessControl
Truncate table Interface_SmartCard
Truncate table VincardCutKey
Truncate table RequestForKitchen
Truncate table Inv_VoucherDetail
Delete from Inv_Voucher
IF EXISTS (select 1 from sys.identity_columns where object_id = OBJECT_ID('Inv_Voucher') and last_value is not null)
    DBCC CHECKIDENT ('Inv_Voucher', RESEED, 0)
Truncate table Inv_Inventory
Truncate table InvCloseDate
Truncate table OpeningBalance
Truncate table RestaurantDraftBill
Truncate table RestaurantShift
Truncate table RestaurantTrans
Truncate table RestaurantTransDetail
Truncate table RestaurantTransPost
Truncate table RestaurantTransReceipt
Truncate table ActivityLog
Truncate table EventsLog
Truncate table EventsLogError
Truncate table LogInOut
Truncate table UserDetail
Truncate table NightAuditHistory
Truncate table NightAuditLog
Truncate table OccupancyLog
Truncate table CaracasLog
Truncate table Interface
Truncate table LogSiteMinder
Truncate table BuildReservationsDetail
Truncate table BuildReservations
Truncate table RptDailyRevenue
Truncate table RptTrialBalance
Truncate table tmpGuestLedgerDetail
Truncate table tmpGuestTrialBalance
Truncate table tmpJournal
Truncate table tmpReservationSummary
Truncate table tmpRevenueRoom
Truncate table tmpRmgHouseAssignment
Truncate table rmgtmpRoomPlan
IF OBJECT_ID('Bak_StaleCO_20261202_Folio') is not null            Truncate table Bak_StaleCO_20261202_Folio
IF OBJECT_ID('Bak_StaleCO_20261202_Reservation') is not null      Truncate table Bak_StaleCO_20261202_Reservation
IF OBJECT_ID('Bak_StaleCO_20261202_Room') is not null             Truncate table Bak_StaleCO_20261202_Room
IF OBJECT_ID('Bak_StaleCO_20261202_Full_Folio') is not null       Truncate table Bak_StaleCO_20261202_Full_Folio
IF OBJECT_ID('Bak_StaleCO_20261202_Full_Reservation') is not null Truncate table Bak_StaleCO_20261202_Full_Reservation
IF OBJECT_ID('Bak_StaleCO_20261202_Full_Room') is not null        Truncate table Bak_StaleCO_20261202_Full_Room
IF OBJECT_ID('Reservation_NameBackup_20261119') is not null       Truncate table Reservation_NameBackup_20261119

Update Room set HKFOStatus = 0, HKStatusID = 1, RoomStatus = 2, CurrResvStatus = 6, FOPerson = 0, HKPersons = 0,
    TurndownStatus = 0, GuestServiceStatus = 0, HasExtraBed = 0, MainGuestNationality = N'', Surcharge = 0
