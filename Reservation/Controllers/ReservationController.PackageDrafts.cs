using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Mvc;
using Reservation.Dto;
using System.Data;

namespace Reservation.Controllers
{
    public partial class ReservationController
    {
        private static void ValidateDraftPackage(ReservationPackageDraftRequest draft, DateTime arrival, DateTime departure, DateTime businessDate)
        {
            if (draft.PackageId <= 0) throw new ArgumentException("Please select a package.");
            if (draft.Quantity <= 0) throw new ArgumentException("Package quantity must be greater than zero.");
            if (draft.BeginDate.Date < businessDate.Date || draft.BeginDate.Date < arrival.Date
                || draft.EndDate.Date < draft.BeginDate.Date || draft.EndDate.Date > departure.Date)
                throw new ArgumentException("Package dates must be within the stay and not before the business date.");
        }

        private static void ValidateActivePackage(int packageID, ProcessTransactions? pt = null)
        {
            string sql = "SELECT ID FROM dbo.Package WHERE Active = 1 AND ID = " + packageID;
            var active = pt == null ? TextUtils.Select(sql) : pt.Select(sql);
            if (active.Rows.Count == 0) throw new ArgumentException("The selected package is no longer active.");
        }

        private static void ValidatePackageCurrency(DataTable rows, string currency)
        {
            if (rows.Rows.Count == 0) throw new ArgumentException("The package is out of date.");
            if (rows.AsEnumerable().Any(row => !string.Equals(row["CurrencyID"]?.ToString()?.Trim(), currency, StringComparison.OrdinalIgnoreCase)))
                throw new ArgumentException("Please choose a package in " + currency + ".");
        }

        // Read-only preview: a new reservation does not need a database ID to choose a package.
        [HttpGet]
        public IActionResult PreviewReservationPackage(int packageID, DateTime beginDate, DateTime endDate, string currencyID = "VND")
        {
            try
            {
                if (!ModelState.IsValid) throw new ArgumentException("Invalid package dates.");
                ValidateDraftPackage(new ReservationPackageDraftRequest { PackageId = packageID, Quantity = 1, BeginDate = beginDate, EndDate = endDate }, beginDate, endDate, PkgBusinessDate());
                ValidateActivePackage(packageID);
                var rows = PkgScreen(beginDate.Date, endDate.Date, packageID);
                ValidatePackageCurrency(rows, currencyID);
                var first = rows.Rows[0];
                var package = (PackageModel)PackageBO.Instance.FindByPrimaryKey(packageID);
                return Json(new
                {
                    code = 0, packageID, packageCode = first["Code"].ToString(),
                    description = package.Description, postingRhythm = first["Name"].ToString(),
                    currencyID,
                    totalPrice = rows.AsEnumerable().Sum(row => row["Price"] == DBNull.Value ? 0 : Convert.ToDecimal(row["Price"])),
                    totalPriceAfterTax = rows.AsEnumerable().Sum(row => row["PriceAfterTax"] == DBNull.Value ? 0 : Convert.ToDecimal(row["PriceAfterTax"]))
                });
            }
            catch (Exception ex) { return Json(new { code = 1, msg = ex.Message }); }
        }

        private static void SaveDraftReservationPackages(ReservationModel reservation, List<ReservationPackageDraftRequest> drafts, int userID, string userName, ProcessTransactions pt)
        {
            if (drafts == null || drafts.Count == 0) return;
            DateTime businessDate = PkgBusinessDate();
            string currency = string.IsNullOrWhiteSpace(reservation.CurrencyId) ? "VND" : reservation.CurrencyId;
            foreach (var draft in drafts)
            {
                ValidateDraftPackage(draft, reservation.ArrivalDate, reservation.DepartureDate, businessDate);
                ValidateActivePackage(draft.PackageId, pt);
                var rows = PkgScreen(draft.BeginDate.Date, draft.EndDate.Date, draft.PackageId, pt);
                ValidatePackageCurrency(rows, currency);
                string code = PkgInsertPackageRows(reservation.ID, draft.PackageId, draft.Quantity, draft.BeginDate.Date, draft.EndDate.Date, userID, pt, rows);
                pt.Insert(new ActivityLogModel
                {
                    TableName = "Reservation", ObjectID = reservation.ID, UserID = userID, UserName = userName,
                    ChangeDate = DateTime.Now, Change = "New", OldValue = "", Description = "Package",
                    NewValue = $"Pck:{code}; Qty: {draft.Quantity}; From:{draft.BeginDate:dd/MM/yyyy}; To:{draft.EndDate:dd/MM/yyyy}"
                });
            }
            int optionID = ReservationBO.GetReservationOptionID(reservation.ID, pt);
            if (optionID == 0) pt.Insert(new ReservationOptionsModel { ReservationID = reservation.ID, PackageOption = true });
            else pt.UpdateCommand("UPDATE dbo.ReservationOptions SET PackageOption = 1 WHERE ID = " + optionID);

            // All PMS rows are written before the outer SaveReservation commits.
            pt.DeleteByAttribute("ReservationAmountByCurrency", "ReservationID", reservation.ID.ToString());
            ReservationBO.GetAmountByCurrency(reservation.ID, userID, pt);
            ReservationUtil.CreateReservationGroup(reservation.ID, reservation.ConfirmationNo, userID, "", pt);
            PkgUpdatePackagesColumn(reservation.ID, pt);
            ReservationUtil.ProcessMeal(pt, reservation, false);
            ReservationBO.GetRoomRevenue(reservation.ID, pt);
        }

        private static string PkgInsertPackageRows(int reservationID, int packageID, int qty, DateTime begin, DateTime end, int userID, ProcessTransactions pt, DataTable? preparedRows = null)
        {
            DateTime now = DateTime.Now;
            bool ok = false;
            DataTable dtRPC = preparedRows ?? PkgScreen(begin, end, packageID, pt);
            string pkgCode = "";
            foreach (DataRow r in dtRPC.Rows)
            {
                pkgCode = r["Code"].ToString();
                string trans = r["TransCode"].ToString();
                bool taxInclude = r["IsTaxInclude"] != DBNull.Value && Convert.ToBoolean(r["IsTaxInclude"]);
                decimal price = r["Price"] == DBNull.Value ? 0 : Convert.ToDecimal(r["Price"]);
                decimal priceAfterTax = r["PriceAfterTax"] == DBNull.Value ? 0 : Convert.ToDecimal(r["PriceAfterTax"]);
                decimal d1 = 0, d2 = 0;
                ReservationBO.GetAmountSource(trans, taxInclude ? priceAfterTax : price, taxInclude, ref d1, ref d2);
                string desc = "";
                DataTable dtT = pt.Select("SELECT TOP 1 Description FROM dbo.Transactions WITH (NOLOCK) WHERE Code = '" + trans.Replace("'", "''") + "'");
                if (dtT.Rows.Count > 0) desc = dtT.Rows[0]["Description"].ToString();
                var mRP = new ReservationPackageModel
                {
                    ReservationID = reservationID,
                    PackageID = Convert.ToInt32(r["PackageID"]),
                    PackageDetailID = r["PackageDetailID"] == DBNull.Value ? 0 : Convert.ToInt32(r["PackageDetailID"]),
                    RateCodeID = 0,
                    TransactionCode = trans,
                    ArticlesCode = r["ArticlesCode"].ToString(),
                    Description = desc,
                    Quantity = qty,
                    Price = d1,
                    PriceAfterTax = d2,
                    IsTaxInclude = taxInclude,
                    Excluded = 0,
                    CurrencyID = r["CurrencyID"].ToString(),
                    BeginDate = begin,
                    EndDate = end,
                    PostingRhythmID = r["PostingRhythmID"] == DBNull.Value ? 0 : Convert.ToInt32(r["PostingRhythmID"]),
                    PostingDate = r["PostingDate"] == DBNull.Value ? now : Convert.ToDateTime(r["PostingDate"]),
                    PostingDay = r["PostingDay"].ToString(),
                    CalculationRuleID = r["CalculationRuleID"] == DBNull.Value ? 0 : Convert.ToInt32(r["CalculationRuleID"]),
                    UserInsertID = userID,
                    UserUpdateID = userID,
                    CreateDate = now,
                    UpdateDate = now
                };
                pt.Insert(mRP);
                ok = true;
            }
            if (!ok) throw new ArgumentException("The package is out of date.");
            return pkgCode;
        }
    }
}
