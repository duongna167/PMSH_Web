IF OBJECT_ID(N'dbo.spRptGuestInhouseByConfWeb', N'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptGuestInhouseByConfWeb;
GO
CREATE PROCEDURE dbo.spRptGuestInhouseByConfWeb
    @FromDate DATETIME,
    @ToDate DATETIME
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT
        a.ConfirmationNo,
        a.RoomNo,
        b.Account AS Name,
        a.CompanyName AS Company,
        a.AgentName AS Agent,
        a.SourceName AS Source,
        a.BusinessBlockCode,
        a.ArrivalDate,
        a.DepartureDate,
        a.ETA,
        rc.Code AS RoomClassID,
        a.RoomType,
        a.PickupCarrierCode,
        a.PickupTransportType,
        (a.NoOfAdult * a.NoOfRoom) AS NoOfAdult,
        (a.NoOfChild * a.NoOfRoom) AS NoOfChild,
        (a.NoOfChild1 * a.NoOfRoom) AS NoOfChild1,
        (a.NoOfChild2 * a.NoOfRoom) AS NoOfChild2,
        a.NoOfRoom,
        a.MarketCode,
        a.SourceCode,
        a.ReservationTypeCode,
        CASE a.Status
            WHEN 0 THEN N'RESVED'
            WHEN 1 THEN N'CHECKED IN'
            WHEN 2 THEN N'CHECKED OUT'
            WHEN 3 THEN N'CANCEL'
            WHEN 4 THEN N'WAIT LIST'
            WHEN 5 THEN N'DUE IN'
            WHEN 6 THEN N'DUE OUT'
            WHEN 7 THEN N'NO SHOW'
            WHEN 8 THEN N'DAY USE'
            ELSE CONVERT(NVARCHAR(30), a.Status)
        END AS Status,
        a.RateCode,
        a.Rate,
        a.CurrencyID,
        a.PaymentMethod,
        a.CreditCardNo,
        a.ExpirationDate,
        ISNULL(d.AmountMaster, 0) AS AmountMaster,
        d.CurrencyMaster,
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
        CONVERT(INT, a.PrintRate) AS PrintRate,
        a.MemberType,
        a.MemberNo,
        CASE WHEN b.StayNo = -1 THEN 0 ELSE b.StayNo END AS PrevStays,
        ISNULL(lr.RoomNo, N'') AS LastRoom,
        (ISNULL(a.CompanyName, '') + ISNULL(a.AgentName, '') + ISNULL(a.SourceName, '')) AS ReservationHolder,
        a.GroupCode
    FROM dbo.Reservation a
    INNER JOIN dbo.Profile b ON a.ProfileIndividualID = b.ID
    INNER JOIN dbo.RoomType c ON a.RoomTypeID = c.ID
    LEFT JOIN dbo.RoomClass rc ON c.RoomClassID = rc.ID
    LEFT JOIN (
        SELECT ReservationID,
               SUM(AmountMaster) AS AmountMaster,
               MAX(CurrencyMaster) AS CurrencyMaster
        FROM dbo.DepositPayment
        GROUP BY ReservationID
    ) d ON d.ReservationID = a.ID
    OUTER APPLY (
        SELECT TOP (1) x.RoomNo
        FROM dbo.Reservation x
        WHERE x.ProfileIndividualID = a.ProfileIndividualID
          AND x.Status = 2
        ORDER BY x.DepartureDate DESC
    ) lr
    WHERE c.IsPseudo = 0
      AND a.Status IN (1, 6)
      AND a.ReservationNo > 0
      AND a.PostingMaster = 0
    ORDER BY a.ConfirmationNo, a.RoomNo;
END
GO
