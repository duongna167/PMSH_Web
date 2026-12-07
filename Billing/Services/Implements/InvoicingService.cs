using BaseBusiness.Model;
using BaseBusiness.util;
using Billing.Services.Interfaces;
using Microsoft.Data.SqlClient;
using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace Billing.Services.Implements
{
    public class InvoicingService : IInvoicingService
    {
        public DataTable SearchFolio(int guestStatus, int folioStatus, int folioType, string name, string room, string folioNo, string confirmationNo, string date)
        {
            try
            {
                // spSearchFolio ghép thẳng tham số vào câu SQL động → chặn SQL injection ở đây:
                // Folio No chỉ nhận số, chữ thì nhân đôi dấu nháy, ngày đưa về yyyy/MM/dd
                static string Q(string v) => (v ?? "").Trim().Replace("'", "''");
                string folio = (folioNo ?? "").Trim();
                if (folio != "" && !long.TryParse(folio, out _)) throw new ArgumentException("Folio No must be a number.");
                string dateText = "";
                if (!string.IsNullOrWhiteSpace(date) && DateTime.TryParse(date, out DateTime d)) dateText = d.ToString("yyyy/MM/dd");
                SqlParameter[] param = new SqlParameter[]
                {
                    new SqlParameter("@GuestStatus", guestStatus),

                     new SqlParameter("@FolioStatus", folioStatus),
                     new SqlParameter("@FolioType", folioType),
                     new SqlParameter("@Name", Q(name)),
                     new SqlParameter("@Room", Q(room)),
                     new SqlParameter("@FolioNo", folio),
                     new SqlParameter("@ConfirmationNo", Q(confirmationNo)),
                     new SqlParameter("@Date", dateText),


                };

                DataTable myTable = DataTableHelper.getTableData("spSearchFolio", param);
                return myTable;
            }
            catch (SqlException ex)
            {

                throw new Exception($"ERROR: {ex.Message}", ex);
            }
        }

        public DataTable GetPreviewBillingAmount(int confirmationNo, int folioID)
        {
            SqlParameter[] param = new SqlParameter[]
                {
                    new SqlParameter("@ConfirmationNo",confirmationNo),
                    new SqlParameter("@FolioNo",folioID),
                };

            DataTable myTable = DataTableHelper.getTableData("Get_PreviewBilling_Amount", param);
            return myTable;
        }
    }
}
