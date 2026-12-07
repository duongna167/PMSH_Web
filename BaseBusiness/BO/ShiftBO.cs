using BaseBusiness.bc;
using BaseBusiness.Facade;
using BaseBusiness.util;
using Microsoft.Data.SqlClient;
using System.Data;
using BaseBusiness.Model;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace BaseBusiness.BO
{
    public class ShiftBO : BaseBO
    {
        private ShiftFacade facade = ShiftFacade.Instance;
        protected static ShiftBO instance = new ShiftBO();

        protected ShiftBO()
        {
            this.baseFacade = facade;
        }

        public static ShiftBO Instance
        {
            get { return instance; }
        }
        public static int GetShift(int userID)
        {
            string query = "select max(cast(InvoiceNo as int)) as InvoiceNo from FolioDetail";
            return instance.GetFirst<int>(query);
        }

        public static ShiftModel GetOrCreateForUser(DateTime businessDate, int userID, string loginName)
        {
            if (userID <= 0 || string.IsNullOrWhiteSpace(loginName))
                throw new ArgumentException("A signed-in user is required.");
            var pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                // Serialize lookup and insert, including simultaneous requests from different tabs.
                using var command = new SqlCommand(@"
                    SELECT TOP (1) * FROM Shift WITH (UPDLOCK, HOLDLOCK)
                    WHERE UserID = @UserID AND Status = 0 AND LoginTime >= @FromDate AND LoginTime < @ToDate
                    ORDER BY ID DESC", pt.Connection, pt.Transaction);
                command.Parameters.Add("@UserID", SqlDbType.Int).Value = userID;
                command.Parameters.Add("@FromDate", SqlDbType.DateTime).Value = businessDate.Date;
                command.Parameters.Add("@ToDate", SqlDbType.DateTime).Value = businessDate.Date.AddDays(1);
                var table = new DataTable();
                using (var adapter = new SqlDataAdapter(command)) adapter.Fill(table);
                var shift = table.Rows.Count > 0 ? (ShiftModel)ProcessTransactions.PopulateModel(table.Rows[0], nameof(ShiftModel)) : null;
                if (shift == null)
                {
                    var now = DateTime.Now;
                    shift = new ShiftModel
                    {
                        LoginTime = businessDate.Date + now.TimeOfDay,
                        LogoutTime = businessDate.Date + now.TimeOfDay,
                        UserID = userID, UserName = loginName,
                        UserInsertID = userID, UserUpdateID = userID,
                        CreateDate = now, UpdateDate = now, Status = false
                    };
                    shift.ID = checked((int)pt.Insert(shift));
                }
                pt.CommitTransaction();
                return shift;
            }
            catch
            {
                if (pt.Transaction?.Connection != null) pt.RollBack();
                throw;
            }
            finally { pt.CloseConnection(); }
        }

        public static List<ShiftModel> GetShiftByUser(DateTime date, int userID)
        {
            string query = "SELECT * FROM Shift WHERE CAST(LoginTime AS DATE) = @Date AND Status = 0 AND UserID = @UserID";

            var parameters = new
            {
                Date = date.Date, // Ensures only the date part is used
                UserID = userID
            };

            return instance.GetList<ShiftModel>(query, parameters);
        }
    }
}
