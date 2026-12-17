using System.Data;
using BaseBusiness.util;
using Microsoft.Data.SqlClient;

namespace Reservation.Services.Implements;

/// <summary>Pending guests, including room sharers, within one confirmation.</summary>
public static class GroupCheckInCandidates
{
    public static DataTable Load(string confirmationNo, int filterType = 3)
    {
        if (!int.TryParse(confirmationNo, out int number) || number <= 0)
            throw new ArgumentException("Confirmation number must be numeric.");
        if (filterType < 1 || filterType > 4)
            throw new ArgumentException("Invalid room filter.");
        string hkFilter = filterType switch
        {
            1 => " AND rm.HKStatusID = 4",
            2 => " AND rm.HKStatusID = 1",
            4 => " AND rm.HKStatusID IN (1,4)",
            _ => ""
        };
        // number is an integer parsed above. No user text is interpolated into this query.
        string sql = $@"SELECT r.ID, r.RoomID, r.RoomNo, r.RoomType,
            r.LastName AS GuestName, r.ArrivalDate AS Arrival, r.DepartureDate AS Departure,
            r.NoOfRoom AS Nbr, r.ShareRoom AS SR,
            CASE WHEN r.MainGuest = 1 THEN 'X' ELSE '' END AS MG,
            ISNULL(rm.HKStatusID,0) AS HKStatusID,
            CASE rm.HKStatusID WHEN 1 THEN 'VCN' WHEN 4 THEN 'VC'
                 ELSE CONVERT(varchar(10),rm.HKStatusID) END AS RoomStatus,
            dbo.fnGetRsvStatus(r.Status) AS Status
        FROM Reservation r
        INNER JOIN Room rm ON rm.ID = r.RoomID
        WHERE r.ConfirmationNo = '{number}'
          AND r.ReservationNo > 0 AND r.Status IN (0,5)
          AND r.RoomID > 0
          AND NOT EXISTS (
              SELECT 1 FROM Reservation occupied
              WHERE occupied.RoomID = r.RoomID AND occupied.Status IN (1,6)
                AND (ISNULL(r.ShareRoom,0) <= 0
                     OR ISNULL(occupied.ShareRoom,0) <> ISNULL(r.ShareRoom,0)
                     OR occupied.ConfirmationNo <> r.ConfirmationNo)
          ){hkFilter}
        ORDER BY r.ShareRoom, r.MainGuest DESC, r.RoomNo, r.ID";
        return DataTableHelper.getTableData("spSearchAllForTrans", new[] { new SqlParameter("@sqlCommand", sql) });
    }
}
