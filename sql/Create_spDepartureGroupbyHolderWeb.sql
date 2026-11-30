IF OBJECT_ID(N'dbo.spDepartureGroupbyHolderWeb', N'P') IS NOT NULL
    DROP PROCEDURE dbo.spDepartureGroupbyHolderWeb;
GO
CREATE PROCEDURE dbo.spDepartureGroupbyHolderWeb
    @Fromdate DATETIME,
    @Todate DATETIME
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        a.ConfirmationNo,
        a.RoomNo,
        b.Account AS Name,
        a.CompanyName AS Company,
        a.AgentName AS Agent,
        a.SourceName AS Source,
        a.BusinessBlockCode,
        a.ArrivalDate,
        rc.Code AS RoomClassID,
        a.DepartureDate,
        a.ETA,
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
        dbo.fnGetRsvStatus(a.Status) AS Status,
        a.RateCode,
        a.Rate,
        a.CurrencyID,
        a.PaymentMethod,
        a.CreditCardNo,
        a.ExpirationDate,
        SUM(ISNULL(d.AmountMaster, 0)) AS AmountMaster,
        MAX(d.CurrencyMaster) AS CurrencyMaster,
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
        dbo.fnGetLastRoomByProfile(a.ProfileIndividualID) AS LastRoom,
        (ISNULL(a.CompanyName, '') + ISNULL(a.AgentName, '') + ISNULL(a.SourceName, '')) AS ReservationHolder,
        a.GroupCode
    FROM dbo.Reservation a WITH (NOLOCK)
    INNER JOIN dbo.Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID
    INNER JOIN dbo.RoomType c WITH (NOLOCK) ON a.RoomTypeID = c.ID
    LEFT JOIN dbo.RoomClass rc WITH (NOLOCK) ON c.RoomClassID = rc.ID
    LEFT JOIN dbo.DepositPayment d WITH (NOLOCK) ON a.ID = d.ReservationID
    WHERE c.IsPseudo = 0
      AND a.Status NOT IN (3, 4, 7)
      AND a.ReservationNo > 0
      AND a.PostingMaster = 0
      AND DATEDIFF(DAY, a.DepartureDate, @Fromdate) <= 0
      AND DATEDIFF(DAY, a.DepartureDate, @Todate) >= 0
    GROUP BY
        a.ConfirmationNo, a.RoomNo, b.Account, a.CompanyName, a.AgentName, a.SourceName,
        a.BusinessBlockCode, a.ArrivalDate, rc.Code, a.DepartureDate, a.ETA, a.RoomType,
        a.PickupCarrierCode, a.PickupTransportType, a.NoOfAdult, a.NoOfChild, a.NoOfChild1, a.NoOfChild2,
        a.NoOfRoom, a.MarketCode, a.SourceCode, a.ReservationTypeCode, a.Status, a.RateCode, a.Rate,
        a.CurrencyID, a.PaymentMethod, a.CreditCardNo, a.ExpirationDate, a.NoPost, c.IsPseudo,
        a.ShareRoomName, a.AccompanyName, a.ItemInventory, a.FixedCharge, a.Specials, a.Packages,
        a.VIP, a.ID, a.RoutingTransaction, a.RoutingToProfile, b.Description, a.Comment, a.PrintRate,
        a.MemberType, a.MemberNo, b.StayNo, a.ProfileIndividualID, a.GroupCode
    ORDER BY a.ConfirmationNo, a.RoomNo;
END
GO
