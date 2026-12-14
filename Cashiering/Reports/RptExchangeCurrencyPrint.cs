using DevExpress.XtraReports.UI;
using System;
using System.Collections;
using System.ComponentModel;
using System.Drawing;

namespace Cashiering.Reports
{
    public partial class RptExchangeCurrencyPrint : DevExpress.XtraReports.UI.XtraReport
    {
        public RptExchangeCurrencyPrint()
        {
            InitializeComponent();
            // The shared Property header supplies the issuer identity on the web.
            xrLabel1.Visible = false;
            xrLabel10.ExpressionBindings.Add(new ExpressionBinding("BeforePrint", "Text", "?Bunisessdate"));
        }
    }
}
