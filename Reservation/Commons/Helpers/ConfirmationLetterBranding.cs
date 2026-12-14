using BaseBusiness.util;
using DocumentFormat.OpenXml;
using DocumentFormat.OpenXml.Packaging;
using DocumentFormat.OpenXml.Wordprocessing;
using System.Text.RegularExpressions;
using System.Buffers.Binary;
using A = DocumentFormat.OpenXml.Drawing;
using DW = DocumentFormat.OpenXml.Drawing.Wordprocessing;

namespace Reservation.Commons.Helpers;

/// <summary>Applies the current property to the legacy confirmation layout without changing its booking table.</summary>
public static class ConfirmationLetterBranding
{
    public static void Apply(string path, PrintBranding branding, string logoPath)
    {
        using var document = WordprocessingDocument.Open(path, true);
        var main = document.MainDocumentPart!;
        var body = main.Document.Body!;
        var oldHeader = body.Elements<Table>().FirstOrDefault();
        if (oldHeader == null || !oldHeader.InnerText.Contains("Address:") || !oldHeader.InnerText.Contains("Telephone:"))
            throw new InvalidOperationException("The confirmation template is missing its hotel contact header.");

        var logoCell = new TableCell(new TableCellProperties(new TableCellWidth { Width = "2000", Type = TableWidthUnitValues.Dxa }));
        var logoParagraph = new Paragraph();
        var drawing = oldHeader.Descendants<Drawing>().FirstOrDefault()?.CloneNode(true) as Drawing;
        if (File.Exists(logoPath) && drawing != null)
        {
            var image = main.AddImagePart(ImagePartType.Png);
            var png = File.ReadAllBytes(logoPath);
            using (var input = new MemoryStream(png)) image.FeedData(input);
            drawing.Descendants<A.Blip>().First().Embed = main.GetIdOfPart(image);
            if (png.Length < 24 || !png.AsSpan(0, 8).SequenceEqual(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }))
                throw new InvalidOperationException("The shared print logo must be a PNG image.");
            int imageWidth = BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(16, 4));
            int imageHeight = BinaryPrimitives.ReadInt32BigEndian(png.AsSpan(20, 4));
            if (imageWidth <= 0 || imageHeight <= 0) throw new InvalidOperationException("Invalid print logo dimensions.");
            double scale = Math.Min(1_100_000d / imageWidth, 1_000_000d / imageHeight);
            long width = (long)(imageWidth * scale), height = (long)(imageHeight * scale);
            foreach (var extent in drawing.Descendants<DW.Extent>()) { extent.Cx = width; extent.Cy = height; }
            foreach (var extent in drawing.Descendants<A.Extents>()) { extent.Cx = width; extent.Cy = height; }
            logoParagraph.Append(new Run(drawing));
        }
        logoCell.Append(logoParagraph);
        var contacts = new TableCell(new TableCellProperties(new TableCellWidth { Width = "7720", Type = TableWidthUnitValues.Dxa }));
        contacts.Append(Line(branding.Name, true));
        foreach (var line in branding.ContactLines()) contacts.Append(Line(line));
        var header = new Table(
            new TableProperties(new TableWidth { Width = "9720", Type = TableWidthUnitValues.Dxa },
                new TableBorders(new TopBorder { Val = BorderValues.Nil }, new LeftBorder { Val = BorderValues.Nil },
                    new BottomBorder { Val = BorderValues.Nil }, new RightBorder { Val = BorderValues.Nil },
                    new InsideHorizontalBorder { Val = BorderValues.Nil }, new InsideVerticalBorder { Val = BorderValues.Nil })),
            new TableGrid(new GridColumn { Width = "2000" }, new GridColumn { Width = "7720" }),
            new TableRow(logoCell, contacts));
        oldHeader.InsertBeforeSelf(header);
        oldHeader.Remove();

        // The shipped legacy template also names the hotel in its greeting and closing.
        // Change only that hotel name; bank instructions and reservation details stay intact.
        foreach (var paragraph in body.Descendants<Paragraph>())
            ReplaceText(paragraph, @"MerPerle\s+Da\s*Lat\s+Hotel|«Hotel.Name»", branding.Name);
        main.Document.Save();
    }

    private static Paragraph Line(string value, bool bold = false) => new(
        new ParagraphProperties(new SpacingBetweenLines { After = "40", Line = "240", LineRule = LineSpacingRuleValues.Auto }),
        new Run(new RunProperties(new RunFonts { Ascii = "Times New Roman", HighAnsi = "Times New Roman" },
            new Bold { Val = bold }, new FontSize { Val = "20" }), new Text(value) { Space = SpaceProcessingModeValues.Preserve }));

    private static void ReplaceText(Paragraph paragraph, string pattern, string replacement)
    {
        var nodes = paragraph.Descendants<Text>().ToArray();
        var text = string.Concat(nodes.Select(n => n.Text));
        foreach (Match match in Regex.Matches(text, pattern, RegexOptions.IgnoreCase).Cast<Match>().Reverse())
        {
            int position = 0;
            bool inserted = false;
            foreach (var node in nodes)
            {
                int end = position + node.Text.Length;
                if (end > match.Index && position < match.Index + match.Length)
                {
                    int startInNode = Math.Max(0, match.Index - position);
                    int endInNode = Math.Min(node.Text.Length, match.Index + match.Length - position);
                    node.Text = node.Text[..startInNode] + (inserted ? "" : replacement) + node.Text[endInNode..];
                    node.Space = SpaceProcessingModeValues.Preserve;
                    inserted = true;
                }
                position = end;
            }
        }
    }
}
