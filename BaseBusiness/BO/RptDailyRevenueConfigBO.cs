using BaseBusiness.bc;
using BaseBusiness.Facade;

namespace BaseBusiness.BO
{
    public class RptDailyRevenueConfigBO : BaseBO
    {
        private RptDailyRevenueConfigFacade facade = RptDailyRevenueConfigFacade.Instance;
        protected static RptDailyRevenueConfigBO instance = new RptDailyRevenueConfigBO();

        protected RptDailyRevenueConfigBO()
        {
            this.baseFacade = facade;
        }

        public static RptDailyRevenueConfigBO Instance
        {
            get { return instance; }
        }
    }
}
