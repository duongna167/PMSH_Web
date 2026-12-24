namespace Reservation.Services.Implements
{
    internal static class RoomMoveRoomStatus
    {
        // Run after moving every sharer, on the same transaction as the reservations/rates.
        internal static string BuildUpdateSql(int fromRoomId, int toRoomId, int userId)
        {
            return FormattableString.Invariant($@"
UPDATE room
SET FOStatus = CASE WHEN occupancy.HasGuest = 1 THEN 1 ELSE 0 END,
    HKFOStatus = CASE WHEN occupancy.HasGuest = 1 THEN 1 ELSE 0 END,
    HKStatusID = CASE WHEN room.ID = {fromRoomId} AND occupancy.HasGuest = 0
                      THEN 2 ELSE room.HKStatusID END,
    UserUpdateID = {userId},
    UpdateDate = GETDATE()
FROM dbo.Room AS room
CROSS APPLY (
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM dbo.Reservation WITH (UPDLOCK, HOLDLOCK)
        WHERE RoomID = room.ID AND Status IN (1, 6)
    ) THEN 1 ELSE 0 END AS HasGuest
) AS occupancy
WHERE room.ID IN ({fromRoomId}, {toRoomId});");
        }
    }
}
