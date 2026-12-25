using BaseBusiness.util;
using System.Data;

namespace Billing.Services.Implements
{
    /// <summary>Show zero-priced included benefits without creating or changing accounting entries.</summary>
    internal static class IncludedPackageDetailInfo
    {
        internal static bool IsDue(int rhythm, DateTime begin, DateTime end, DateTime postingDate, string postingDays,
            DateTime date, DateTime arrival, DateTime departure)
        {
            date = date.Date;
            if (date < begin.Date || date >= end.Date) return false;
            return rhythm switch
            {
                1 => true,
                2 => date == postingDate.Date,
                3 => (postingDays ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries)
                    .Any(day => int.TryParse(day.Trim(), out int offset) && offset > 0 && begin.Date.AddDays(offset - 1) == date),
                4 => date == arrival.Date,
                5 => date == departure.Date.AddDays(-1),
                _ => false
            };
        }

        internal static void Append(DataTable detail, int invoiceNo)
        {
            if (!detail.Columns.Contains("IsPackageInfo")) detail.Columns.Add("IsPackageInfo", typeof(bool));
            var packages = TextUtils.Select($@"SELECT rp.ID, rp.TransactionCode, rp.Description, rp.CurrencyID, p.Code PackageCode,
rp.PostingRhythmID, rp.BeginDate, rp.EndDate, rp.PostingDate, rp.PostingDay,
root.TransactionDate, root.InvoiceNo, r.ArrivalDate, r.DepartureDate, t.GroupCode, t.SubgroupCode
FROM dbo.FolioDetail root
JOIN dbo.ConfigSystem config ON config.KeyName='RoomCharge_P' AND config.KeyValue=root.TransactionCode
JOIN dbo.Reservation r ON r.ID=CASE WHEN root.OriginReservationID>0 THEN root.OriginReservationID ELSE root.ReservationID END
JOIN dbo.ReservationPackage rp ON rp.ReservationID=r.ID
JOIN dbo.Package p ON p.ID=rp.PackageID AND p.IncludedInRate=1
JOIN dbo.Transactions t ON t.Code=rp.TransactionCode
WHERE root.InvoiceNo='{invoiceNo}' AND root.RowState=1 AND root.PostType=3
AND rp.Price=0 AND rp.PriceAfterTax=0 AND rp.CreateDate<=root.CreateDate
AND NOT EXISTS(SELECT 1 FROM dbo.FolioDetail posted WHERE posted.InvoiceNo=root.InvoiceNo
               AND posted.TransactionCode=rp.TransactionCode AND posted.RowState>1)
ORDER BY rp.ID");
            long nextIndex = detail.Rows.Count == 0 ? 1 : detail.AsEnumerable().Max(row => Convert.ToInt64(row["Index"])) + 1;
            foreach (DataRow package in packages.Rows)
            {
                DateTime date = Convert.ToDateTime(package["TransactionDate"]);
                if (!IsDue(Convert.ToInt32(package["PostingRhythmID"]), Convert.ToDateTime(package["BeginDate"]),
                    Convert.ToDateTime(package["EndDate"]), package["PostingDate"] == DBNull.Value ? DateTime.MinValue : Convert.ToDateTime(package["PostingDate"]), package["PostingDay"].ToString() ?? "",
                    date, Convert.ToDateTime(package["ArrivalDate"]), Convert.ToDateTime(package["DepartureDate"]))) continue;
                var info = detail.NewRow();
                info["Index"] = nextIndex++;
                info["GroupCode"] = package["GroupCode"];
                info["SubgroupCode"] = package["SubgroupCode"];
                info["PostType"] = 3; info["RowState"] = 2; info["IsSplit"] = false;
                info["InvoiceNo"] = invoiceNo.ToString();
                info["TransactionNo"] = "pkg:" + package["ID"];
                info["Date"] = date; info["Time"] = date; info["IsVisible"] = 1;
                info["Code"] = package["TransactionCode"]; info["VirtualCode"] = package["TransactionCode"];
                string description = package["Description"] + " [" + package["PackageCode"] + "] (Included in rate)";
                int maxDescription = detail.Columns["Description"]!.MaxLength;
                info["Description"] = maxDescription > 0 && description.Length > maxDescription ? description.Substring(0, maxDescription) : description;
                info["Amount"] = 0m; info["Currency"] = package["CurrencyID"];
                info["Supplement"] = "Included in rate; no additional charge.";
                info["Reference"] = ""; info["UserName"] = ""; info["ShiftID"] = 0;
                info["IsPackageInfo"] = true;
                detail.Rows.Add(info);
            }
        }
    }
}
