using BaseBusiness.BO;
using BaseBusiness.Model;
using System.Data;

namespace BaseBusiness.util
{
    public static class ReservationPackageSharing
    {
        // Room sharers inherit the room's packages; keep one set of chargeable rows on the main guest.
        // Independently assigned packages on a sharer remain owned by that sharer.
        public static int ResolveOwnerID(int reservationID, ProcessTransactions? transaction = null)
        {
            string sql = $@"SELECT TOP (1) main.ID
FROM dbo.Reservation guest
JOIN dbo.Reservation main ON main.ShareRoom = guest.ShareRoom AND main.ConfirmationNo = guest.ConfirmationNo
WHERE guest.ID = {reservationID} AND guest.MainGuest = 0 AND guest.NoOfRoom = 0 AND guest.PostingMaster = 0
  AND main.MainGuest = 1 AND main.NoOfRoom > 0
  AND NOT EXISTS (SELECT 1 FROM dbo.ReservationPackage ownPackage WHERE ownPackage.ReservationID = guest.ID)
  AND EXISTS (SELECT 1 FROM dbo.ReservationPackage mainPackage WHERE mainPackage.ReservationID = main.ID)
ORDER BY main.ID";
            var rows = transaction == null ? TextUtils.Select(sql) : transaction.Select(sql);
            return rows.Rows.Count == 0 ? reservationID : Convert.ToInt32(rows.Rows[0][0]);
        }

        public static void SyncFromMain(int mainID, ProcessTransactions? transaction = null)
        {
            bool ownsTransaction = transaction == null;
            var pt = transaction ?? new ProcessTransactions();
            try
            {
                if (ownsTransaction) { pt.OpenConnection(); pt.BeginTransaction(); }
                var main = pt.FindByPK("Reservation", mainID) as ReservationModel;
                if (main == null || !main.MainGuest) return;
                var packages = pt.Select($@"SELECT DISTINCT p.Code FROM dbo.ReservationPackage rp
JOIN dbo.Package p ON p.ID=rp.PackageID WHERE rp.ReservationID={mainID} ORDER BY p.Code");
                string codes = string.Join(",", packages.AsEnumerable().Select(row => row["Code"].ToString()));
                if (codes.Length > 80) codes = codes.Substring(0, 80);
                var sharers = pt.Select($@"SELECT guest.ID FROM dbo.Reservation guest
JOIN dbo.Reservation main ON main.ID={mainID} AND main.ShareRoom=guest.ShareRoom AND main.ConfirmationNo=guest.ConfirmationNo
WHERE guest.MainGuest=0 AND guest.NoOfRoom=0 AND guest.PostingMaster=0
AND NOT EXISTS(SELECT 1 FROM dbo.ReservationPackage ownPackage WHERE ownPackage.ReservationID=guest.ID)");
                foreach (DataRow row in sharers.Rows)
                {
                    int guestID = Convert.ToInt32(row["ID"]);
                    pt.UpdateCommand($"UPDATE dbo.Reservation SET Packages=N'{codes.Replace("'", "''")}', PackageID={main.PackageId} WHERE ID={guestID}");
                    int optionID = ReservationBO.GetReservationOptionID(guestID, pt);
                    if (optionID == 0 && codes.Length > 0)
                        pt.Insert(new ReservationOptionsModel { ReservationID = guestID, PackageOption = true });
                    else if (optionID > 0)
                        pt.UpdateCommand($"UPDATE dbo.ReservationOptions SET PackageOption={(codes.Length > 0 ? 1 : 0)} WHERE ID={optionID}");
                }
                if (ownsTransaction) pt.CommitTransaction();
            }
            catch
            {
                if (ownsTransaction) { try { pt.RollBack(); } catch { } }
                throw;
            }
            finally { if (ownsTransaction) pt.CloseConnection(); }
        }
    }
}
