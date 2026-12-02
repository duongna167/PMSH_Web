using BaseBusiness.bc;

namespace BaseBusiness.Model
{
    public class RptDailyRevenueConfigModel : BaseModel
    {
        public int ID { get; set; }
        public int TransactionID { get; set; }
        public string TransactionsCode { get; set; }
        public int TransactionSubGroupID { get; set; }
        public int FBType { get; set; }
        public int GroupID { get; set; }
        public int Status { get; set; }

        public override long GetID()
        {
            return ID;
        }
    }
}
