-- Supporting indexes for spRptRevenue_HolderProductionReport_Web.
-- The procedure is filtered by transaction/rate dates and joins by FolioID/ReservationID.
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.FolioDetail')
      AND name = N'IX_FolioDetail_TAProduction_DateFolio'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_FolioDetail_TAProduction_DateFolio
        ON dbo.FolioDetail (TransactionDate, FolioID)
        INCLUDE (GroupType, TransactionGroupID, TransactionCode, IsSplit, CurrencyID, Amount)
        WHERE Status = 0;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.ReservationRate')
      AND name = N'IX_ReservationRate_TAProduction_RateDate'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_ReservationRate_TAProduction_RateDate
        ON dbo.ReservationRate (RateDate, ReservationID)
        INCLUDE (ID, NoOfAdult, NoOfChild, NoOfChild1, NoOfChild2);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.Reservation')
      AND name = N'IX_Reservation_TAProduction_ProfileAgent'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_Reservation_TAProduction_ProfileAgent
        ON dbo.Reservation (ProfileAgentID, ConfirmationNo, PersonInChargeID)
        INCLUDE (ID, Status, MainGuest, RoomType, ReservationNo);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.Profile')
      AND name = N'IX_Profile_TAProduction_Lookup'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_Profile_TAProduction_Lookup
        ON dbo.Profile (ID)
        INCLUDE (Code, Account, City);
END;
GO
