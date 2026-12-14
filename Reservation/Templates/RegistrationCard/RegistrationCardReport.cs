using DevExpress.Drawing;
using BaseBusiness.util;
using DevExpress.XtraPrinting;
using DevExpress.XtraReports.UI;
using System;
using System.Data;
using System.Drawing;
using System.Globalization;
using System.Linq;

namespace WebApp.Templates.RegistrationCard
{
    /// <summary>
    /// Phiếu đăng ký tạm trú / Guest Registration Form — dựng theo mẫu WinForm
    /// (V_sample_registration_card.rpt / E_sample_registration_card.rpt), dữ liệu từ spRegistrationCardPrint (@Type = 0).
    /// Toạ độ lấy theo bản in WinForm (đơn vị gốc = pixel ảnh mẫu, nhân hệ số S).
    /// </summary>
    public class RegistrationCardReport : XtraReport
    {
        private const float S = 740f / 889f;   // độ rộng bảng trên mẫu = 889px → 7.40 inch
        private readonly DetailBand _band = new DetailBand();
        private readonly bool _en;

        public RegistrationCardReport(DataRow row, bool english, string logoPath, PrintBranding branding = null)
        {
            _en = english;
            PageWidth = 827; PageHeight = 1169;
            Margins = new DXMargins(43, 43, 30, 30);
            Bands.Add(_band);

            string T(string vi, string en) => _en ? en : vi;
            string V(string col) => row != null && row.Table.Columns.Contains(col) && row[col] != DBNull.Value ? row[col].ToString().Trim() : "";
            string D(string col)
            {
                if (row == null || !row.Table.Columns.Contains(col) || row[col] == DBNull.Value) return "";
                return row[col] is DateTime dt ? (dt.Year <= 1900 ? "" : dt.ToString("dd/MM/yyyy")) : row[col].ToString();
            }
            string Money(string col)
            {
                if (row == null || !row.Table.Columns.Contains(col) || row[col] == DBNull.Value) return "";
                decimal v = Convert.ToDecimal(row[col]);
                return v == 0 ? "" : v.ToString("#,##0.##", CultureInfo.GetCultureInfo("vi-VN"));
            }

            // The report header grows independently so contact details cannot overlap guest fields.
            var header = new ReportHeaderBand { HeightF = 110 };
            Bands.Add(header);
            if (!string.IsNullOrEmpty(logoPath) && System.IO.File.Exists(logoPath))
            {
                var pic = new XRPictureBox
                {
                    ImageSource = new DevExpress.XtraPrinting.Drawing.ImageSource(DXImage.FromStream(new System.IO.MemoryStream(System.IO.File.ReadAllBytes(logoPath)))),
                    Sizing = ImageSizeMode.ZoomImage,
                    LocationF = new PointF(0, 0),
                    SizeF = new SizeF(150 * S, 128 * S)
                };
                header.Controls.Add(pic);
            }
            if (branding != null)
            {
                var contacts = new XRTable { LocationF = new PointF(160 * S, 0), SizeF = new SizeF(729 * S, 103) };
                var nameRow = new XRTableRow { HeightF = 25 };
                nameRow.Cells.Add(new XRTableCell { Text = branding.Name, Font = new DXFont("Arial", 11, DXFontStyle.Bold), Multiline = true, CanGrow = true });
                var contactRow = new XRTableRow { HeightF = 78 };
                contactRow.Cells.Add(new XRTableCell {
                    Text = string.Join("\r\n", branding.ContactLines()), Font = new DXFont("Arial", 9),
                    Multiline = true, WordWrap = true, CanGrow = true
                });
                contacts.Rows.AddRange(new[] { nameRow, contactRow });
                header.Controls.Add(contacts);
            }
            Text(0, 0, 889, 50, T("PHIẾU ĐĂNG KÝ TẠM TRÚ", "GUEST REGISTRATION FORM"), 20, true, TextAlignment.MiddleCenter, BorderSide.None, "Times New Roman");

            const float y0 = 60;
            float Y(float shotY) => y0 + (shotY - 309);

            // Khung ngoài đậm
            Frame(0, Y(309), 889, Y(1105) - Y(309));

            // ===== Hàng 1: thông tin đặt phòng =====
            float[] c = { 0, 179, 280, 358, 467, 548, 728, 889 };
            string[] h1 = { T("Số đặt phòng", "Confirmation No."), T("Ngày đến", "Arrival"), T("Giờ", "ETA"), T("Ngày đi", "Departure"), T("Giờ", "ETD"), T("Loại phòng", "Room Type"), T("Số phòng", "Room No.") };
            string[] v1 = { V("ConfirmationNo"), D("ArrivalDate"), V("CI"), D("DepartureDate"), V("CO"), V("RoomType"), V("RoomNo") };
            for (int i = 0; i < 7; i++)
            {
                Cell(c[i], Y(309), c[i + 1] - c[i], 39, h1[i], true);
                Cell(c[i], Y(348), c[i + 1] - c[i], 29, v1[i], i == 0, 8.5f);
            }

            // ===== Số lượng khách / Thanh toán trước / Giá phòng =====
            Cell(0, Y(377), 548, 31, T("Số lượng khách", "No. of Guest"), true);
            Cell(548, Y(377), 180, 31, T("Thanh toán trước", "Advanced deposit"), true);
            Cell(728, Y(377), 161, 31, T("Giá phòng/đêm", "Room rate/night"), true);
            Cell(0, Y(408), 179, 30, T("Người lớn", "Adult"), true);
            Cell(179, Y(408), 369, 30, T("Trẻ em", "Child"), true);
            Cell(0, Y(438), 179, 30, V("NoOfAdult"), false, 8.5f);
            Cell(179, Y(438), 101, 30, T("Tuổi >= 12", "Ages >= 12"), false, 9, TextAlignment.MiddleLeft);
            Cell(280, Y(438), 78, 30, V("NoOfChild"), false, 8.5f);
            Cell(358, Y(438), 109, 30, T("Tuổi >= 6", "Ages >= 6"), false, 9, TextAlignment.MiddleLeft);
            Cell(467, Y(438), 81, 30, V("NoOfChild1"), false, 8.5f);
            string deposit = Money("AmountMaster");
            Cell(548, Y(408), 180, 60, (deposit == "" ? "" : deposit + "\r\n") + V("CurrencyMaster"), false, 8.5f);
            bool printRate = V("PrintRate") == "1";
            string rate = printRate ? Money("Rate") : "-";
            Cell(728, Y(408), 161, 60, (rate == "" ? "-" : rate) + "\r\n" + V("CurrencyID"), false, 8.5f);

            // ===== Thông tin khách =====
            Cell(0, Y(468), 889, 50, T("Xin quý khách vui lòng điền đầy đủ các thông tin dưới đây:", "Kindly provide us the required information as below"), false, 9, TextAlignment.MiddleCenter, italic: true);
            float[] g = { 0, 278, 418, 548, 728, 889 };
            string[] h2 = { T("Họ và tên", "Full name"), T("Quốc tịch", "Nationality"), T("Ngày sinh", "Date of birth"), T("Nghề nghiệp", "Occupation"), T("Số CMND/ Hộ chiếu", "ID/Passport No.") };
            string idNo = V("IdentityCard") != "" ? V("IdentityCard") : V("PassPort");
            string[] v2 = { V("GuestName"), V("Nationality"), V("DateOfBirth").Replace('.', '/'), V("Position"), idNo };
            for (int i = 0; i < 5; i++)
            {
                Cell(g[i], Y(518), g[i + 1] - g[i], 40, h2[i], true);
                Cell(g[i], Y(558), g[i + 1] - g[i], 40, v2[i], false, i == 0 ? 10 : 8.5f);
            }

            // ===== Địa chỉ / Liên hệ =====
            Cell(0, Y(598), 418, 32, T("Điện thoại - Email - Địa chỉ", "Address (home) or e-mail address"), true);
            Cell(418, Y(598), 471, 32, T("Người liên hệ", "Contact No."), true);
            string contactInfo = string.Join(_en ? "\r\n" : " - ", new[] { _en ? null : V("Phone"), V("Email"), V("Address") }.Where(s => !string.IsNullOrEmpty(s)));
            string contact = string.Join(" - ", new[] { V("ContactName"), V("ContactPhone") }.Where(s => s != ""));
            if (_en && V("Phone") != "") contact = contact == "" ? V("Phone") : contact;
            Cell(0, Y(630), 418, 98, contactInfo, false, 8.5f, TextAlignment.MiddleCenter);
            Cell(418, Y(630), 471, 98, contact, false, 8.5f, TextAlignment.MiddleCenter);

            // ===== Đặt phòng bởi / Hình thức thanh toán =====
            Cell(0, Y(728), 179, 27, T("Đặt phòng bởi", "Reserved by"), true);
            Cell(179, Y(728), 710, 27, V("BookerName"), false, 9, TextAlignment.MiddleLeft);
            Cell(0, Y(755), 179, 118, T("Hình thức thanh toán", "Method of payment"), true);
            string[] pay = { T("Tiền mặt:", "Cash:"), T("Thẻ tín dụng", "Credit card:"), "Voucher:", T("Công ty:", "Company:") };
            float[] py = { 755, 786, 817, 845, 873 };
            for (int i = 0; i < 4; i++)
            {
                Cell(179, Y(py[i]), 103, py[i + 1] - py[i], pay[i], true, 8.5f, TextAlignment.MiddleLeft);
                if (i != 1) Cell(282, Y(py[i]), 607, py[i + 1] - py[i], "", false);
            }
            // Thẻ: Master / Visa / Amex / JCB / Diners Club + ô vuông
            float[] cx = { 282, 415, 523, 652, 745, 889 };
            string[] cards = { "Master", "Visa", "Amex", "JCB", "Diners Club" };
            for (int i = 0; i < 5; i++)
            {
                Cell(cx[i], Y(786), cx[i + 1] - cx[i], 31, cards[i], false, 9, TextAlignment.MiddleLeft);
                Box(cx[i + 1] - 38, Y(793), 28, 17);
            }

            // ===== Chú ý =====
            Cell(0, Y(873), 889, 47, " " + T("Chú ý:", "Remark:"), true, 9.5f, TextAlignment.TopLeft);

            // ===== Cam kết của khách hàng =====
            string commit = T(
                "- Tuân thủ mọi nội quy của khách sạn. Trong trường hợp vi phạm thì đơn vị quản lý có quyền áp dụng các biện pháp.\r\n" +
                "- Tài sản có giá trị đồ trang sức, tiền, thiết bị điện tử cá nhân,… phải được mang theo người hoặc cất vào két sắt trong mỗi phòng. Khách sạn sẽ không chịu trách nhiệm về việc mất mát tài sản.\r\n" +
                "- Thanh toán tiền phòng nếu công ty du lịch / công ty khác, người đặt phòng không thanh toán số tiền này.",
                "- Comply with all hotel regulations. Hotel has the right to sanction violations of the regulations.\r\n" +
                "- Valuable assets such as jewelry, money, personal electronic equipment etc. must be carried or kept in the safe box provided in each room. The hotel will not be responsible for any loss.\r\n" +
                "- Pay the room charges if the travel agent / other company / booker does not pay this amount.");
            Cell(0, Y(920), 889, 26, " " + T("Cam kết của khách hàng", "Customer commitment:"), true, 9.5f, TextAlignment.BottomLeft, borders: BorderSide.Left | BorderSide.Right);
            Cell(0, Y(946), 889, 74, commit, false, 8.5f, TextAlignment.TopLeft, borders: BorderSide.Left | BorderSide.Right | BorderSide.Bottom, padLeft: 8);

            // ===== Chữ ký =====
            float sy = Y(1020);
            Cell(0, sy, 296, 85, "", false);
            Cell(296, sy, 296, 85, "", false);
            Cell(592, sy, 297, 85, "", false);
            Text(0, sy + 4, 296, 20, T("Chữ ký của quý khách", "Guest's signature"), 9, true, TextAlignment.MiddleCenter);
            Text(296, sy + 4, 296, 20, T("Lễ tân", "Receptionist"), 9, true, TextAlignment.MiddleCenter);
            Text(592, sy + 4, 297, 20, T("Giám sát", "Supervisor"), 9, true, TextAlignment.MiddleCenter);
            for (int i = 0; i < 3; i++)
                Text(i * 296 + 10, sy + 62, 276, 18, T("Ngày", "Date") + ": ........../........../..........", 8.5f, false, TextAlignment.MiddleLeft);

            _band.HeightF = (sy + 90) * S;
        }

        // ----- helpers (toạ độ theo pixel mẫu, nhân S) -----
        private XRLabel Cell(float x, float y, float w, float h, string text, bool bold, float size = 9.5f,
            TextAlignment align = TextAlignment.MiddleCenter, bool italic = false, BorderSide borders = BorderSide.All, int padLeft = 2)
        {
            var style = (bold ? DXFontStyle.Bold : DXFontStyle.Regular) | (italic ? DXFontStyle.Italic : DXFontStyle.Regular);
            var l = new XRLabel
            {
                LocationF = new PointF(x * S, y * S),
                SizeF = new SizeF(w * S, h * S),
                Text = text ?? "",
                Multiline = true,
                WordWrap = true,
                CanGrow = false,
                Borders = borders,
                BorderWidth = 1,
                BorderColor = Color.Black,
                Font = new DXFont("Arial", size, style),
                TextAlignment = align,
                Padding = new PaddingInfo(padLeft, 2, 1, 1, 100f)
            };
            _band.Controls.Add(l);
            return l;
        }

        private void Text(float x, float y, float w, float h, string text, float size, bool bold, TextAlignment align, BorderSide borders = BorderSide.None, string font = "Arial")
        {
            _band.Controls.Add(new XRLabel
            {
                LocationF = new PointF(x * S, y * S),
                SizeF = new SizeF(w * S, h * S),
                Text = text,
                Borders = borders,
                BackColor = Color.Transparent,
                Font = new DXFont(font, size, bold ? DXFontStyle.Bold : DXFontStyle.Regular),
                TextAlignment = align
            });
        }

        private void Box(float x, float y, float w, float h)
        {
            _band.Controls.Add(new XRLabel { LocationF = new PointF(x * S, y * S), SizeF = new SizeF(w * S, h * S), Borders = BorderSide.All, BorderWidth = 1, Text = "" });
        }

        private void Frame(float x, float y, float w, float h)
        {
            _band.Controls.Add(new XRLabel { LocationF = new PointF(x * S, y * S), SizeF = new SizeF(w * S, h * S), Borders = BorderSide.All, BorderWidth = 2, Text = "", BackColor = Color.Transparent });
        }
    }
}
