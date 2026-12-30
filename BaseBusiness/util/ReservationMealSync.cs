using System;
using System.Globalization;

namespace BaseBusiness.util;

// Recompute from committed or transaction-local package rows, never from bit.ToString().
public static class ReservationMealSync
{
    public static string BuildSql(int reservationId, DateTime businessDate)
    {
        if (reservationId <= 0) throw new ArgumentOutOfRangeException(nameof(reservationId));
        string day = businessDate.ToString("yyyyMMdd", CultureInfo.InvariantCulture);
        return $@"
DECLARE @mealGuests TABLE(ID int PRIMARY KEY, OwnerID int, ArrivalDate date, DepartureDate date);
INSERT @mealGuests
SELECT guest.ID, COALESCE(owner.ID,guest.ID), CONVERT(date,guest.ArrivalDate), CONVERT(date,guest.DepartureDate)
FROM dbo.Reservation guest
JOIN dbo.Reservation selected ON selected.ID={reservationId}
OUTER APPLY(SELECT TOP(1) main.ID FROM dbo.Reservation main
 WHERE guest.MainGuest=0 AND guest.NoOfRoom=0 AND guest.PostingMaster=0
 AND main.ShareRoom=guest.ShareRoom AND main.ConfirmationNo=guest.ConfirmationNo
 AND main.MainGuest=1 AND main.NoOfRoom>0
 AND NOT EXISTS(SELECT 1 FROM dbo.ReservationPackage ownPackage WHERE ownPackage.ReservationID=guest.ID)
 ORDER BY main.ID) owner
WHERE guest.ID=selected.ID OR (selected.ShareRoom>0 AND guest.ShareRoom=selected.ShareRoom AND guest.ConfirmationNo=selected.ConfirmationNo);

UPDATE rate SET
 Breakfast=CASE WHEN CONVERT(date,rate.RateDate)=guest.ArrivalDate THEN 0 ELSE ISNULL(meals.Breakfast,0) END,
 Lunch=CASE WHEN CONVERT(date,rate.RateDate)=guest.ArrivalDate THEN 0 ELSE ISNULL(meals.Lunch,0) END,
 Dinner=ISNULL(meals.Dinner,0)
FROM dbo.ReservationRate rate JOIN @mealGuests guest ON guest.ID=rate.ReservationID
OUTER APPLY(SELECT MAX(CONVERT(int,p.Breakfast)) Breakfast,MAX(CONVERT(int,p.Lunch)) Lunch,MAX(CONVERT(int,p.Dinner)) Dinner
 FROM dbo.ReservationPackage rp JOIN dbo.Package p ON p.ID=rp.PackageID
 WHERE rp.ReservationID=guest.OwnerID
 AND CONVERT(date,rate.RateDate)>=CONVERT(date,rp.BeginDate)
 AND CONVERT(date,rate.RateDate)<CONVERT(date,rp.EndDate)) meals
WHERE ISNULL(rate.FixedMeal,0)=0 AND rate.RateDate>='{day}';

-- Departure defaults to breakfast only. Meal management can explicitly transfer an
-- unused arrival dinner to departure lunch; FixedMeal protects that manual override.
UPDATE r SET Breakfast=ISNULL(meals.Breakfast,0),Lunch=0,Dinner=0
FROM dbo.Reservation r JOIN @mealGuests guest ON guest.ID=r.ID
OUTER APPLY(SELECT MAX(CONVERT(int,p.Breakfast)) Breakfast
 FROM dbo.ReservationPackage rp JOIN dbo.Package p ON p.ID=rp.PackageID
 WHERE rp.ReservationID=guest.OwnerID AND guest.DepartureDate>CONVERT(date,rp.BeginDate)
 AND guest.DepartureDate<=CONVERT(date,rp.EndDate)) meals
WHERE ISNULL(r.FixedMeal,0)=0 AND guest.DepartureDate>='{day}';";
    }
}
