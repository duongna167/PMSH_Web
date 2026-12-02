using BaseBusiness.bc;
using BaseBusiness.Model;

namespace BaseBusiness.Facade
{
    public class RptDailyRevenueConfigFacade : BaseFacadeDB
    {
        protected static RptDailyRevenueConfigFacade instance = new RptDailyRevenueConfigFacade(new RptDailyRevenueConfigModel());
        protected RptDailyRevenueConfigFacade(RptDailyRevenueConfigModel model) : base(model)
        {
        }
        public static RptDailyRevenueConfigFacade Instance
        {
            get { return instance; }
        }
        protected RptDailyRevenueConfigFacade() : base()
        {
        }
    }
}
