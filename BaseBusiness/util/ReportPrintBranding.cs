using DevExpress.Drawing;
using DevExpress.XtraPrinting;
using DevExpress.XtraReports.UI;
using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Configuration;
using System.Drawing;

namespace BaseBusiness.util;

/// <summary>Shared identity for server-generated reports; guest/account fields are left intact.</summary>
public static class ReportPrintBranding
{
    public static void Apply(XtraReport report, IConfiguration configuration, IServiceProvider services)
    {
        var environment = (IWebHostEnvironment?)services.GetService(typeof(IWebHostEnvironment))
            ?? throw new InvalidOperationException("Web environment is unavailable.");
        Apply(report, PrintBranding.Load(configuration), PrintBranding.LogoPath(environment.WebRootPath));
    }

    public static void Apply(XtraReport report, PrintBranding branding, string logoPath)
    {
        // The top margin precedes both ReportHeader and PageHeader in every legacy layout.
        var header = report.Bands.OfType<TopMarginBand>().FirstOrDefault();
        if (header == null) { header = new TopMarginBand { HeightF = 0 }; report.Bands.Add(header); }
        if (header.Controls.OfType<XRPanel>().Any(panel => panel.Name == "pmshPrintBranding")) return;
        const float height = 125;
        bool hasExistingContent = header.Controls.Count > 0;
        foreach (XRControl control in header.Controls) control.TopF += height;
        header.HeightF = hasExistingContent ? Math.Max(header.HeightF, report.Margins.Top) + height : Math.Max(height, report.Margins.Top);
        report.Margins = new DXMargins(report.Margins.Left, report.Margins.Right, (int)Math.Ceiling(header.HeightF), report.Margins.Bottom);
        var width = report.PageWidth - report.Margins.Left - report.Margins.Right;
        var panel = new XRPanel { Name = "pmshPrintBranding", LocationF = new PointF(0, 0), SizeF = new SizeF(width, height), Borders = BorderSide.None, CanGrow = true };
        float textLeft = 0;
        if (File.Exists(logoPath))
        {
            using var stream = new MemoryStream(File.ReadAllBytes(logoPath));
            panel.Controls.Add(new XRPictureBox {
                LocationF = new PointF(0, 0), SizeF = new SizeF(105, 105), Sizing = ImageSizeMode.ZoomImage,
                ImageSource = new DevExpress.XtraPrinting.Drawing.ImageSource(DXImage.FromStream(stream))
            });
            textLeft = 120;
        }
        var table = new XRTable { LocationF = new PointF(textLeft, 0), SizeF = new SizeF(width - textLeft, 110) };
        var name = new XRTableRow { HeightF = 25 };
        name.Cells.Add(new XRTableCell { Text = branding.Name, Font = new DXFont("Arial", 12, DXFontStyle.Bold), Multiline = true, CanGrow = true });
        var contacts = new XRTableRow { HeightF = 85 };
        contacts.Cells.Add(new XRTableCell { Text = string.Join("\r\n", branding.ContactLines()), Font = new DXFont("Arial", 9), Multiline = true, WordWrap = true, CanGrow = true });
        table.Rows.AddRange(new[] { name, contacts });
        panel.Controls.Add(table);
        header.Controls.Add(panel);
    }
}
