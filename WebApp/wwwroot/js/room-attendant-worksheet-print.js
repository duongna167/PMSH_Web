// Việt Anh - 04/12/2026
// Bản in "Room Attendant Daily Work Sheet" trên giấy A4 ngang, dàn theo mẫu Crystal Report bản WinForms.
// Mỗi trang đều có đủ phần đầu (tiêu đề, chú thích, thông tin, tiêu đề cột) và phần cuối (chú giải, ghi chú, chữ ký).
// Mỗi Task Sheet bắt đầu ở một trang mới.
(function () {

    // key: tên trường trả về từ /HouseKeeping/TaskSheetReport; width: % chiều ngang bảng
    var COLUMNS = [
        { key: "#", width: 3 },
        { key: "roomNo", width: 5.8, nowrap: true },
        { key: "attendantID", width: 3.8, qty: true }, // thủ tục trả Room.Surcharge dưới tên AttendantID
        { key: "roomType", width: 4 },
        { key: "mainGuestNationality", width: 3.8 },
        { key: "vc", width: 2.7 }, { key: "od", width: 2.7 }, { key: "do", width: 2.7 }, { key: "vd", width: 2.7 }, { key: "ooo", width: 3.2 },
        { key: "in", width: 4.2 }, { key: "out", width: 4.2 },
        { key: "", width: 4.4 },                     // Time - Status: để trống cho nhân viên ghi tay
        { key: "mw", width: 3.2, qty: true }, { key: "br", width: 3, qty: true }, { key: "yk", width: 2.8, qty: true }, { key: "sl", width: 3.2, qty: true },
        { key: "bt", width: 3.4, qty: true }, { key: "ft", width: 3.4, qty: true }, { key: "ht", width: 3.4, qty: true }, { key: "bm", width: 2.8, qty: true }, { key: "am", width: 2.8, qty: true },
        { key: "special", width: 6, left: true },
        { key: "itemInventory", width: 4, left: true },
        { key: "status", width: 3.6 },               // Resv Status: SO / ARR / DO / BTB
        { key: "note", width: 11.2 }                 // Arrival / Departure
    ];

    var CSS = [
        "@page { size: A4 landscape; margin: 0; }",
        "* { box-sizing: border-box; }",
        "html, body { margin: 0; padding: 0; background: #fff; color: #000; font-family: Arial, Helvetica, sans-serif; font-size: 8.5pt; }",
        "body { -webkit-print-color-adjust: exact; print-color-adjust: exact; }",
        ".page { width: 297mm; height: 209mm; padding: 8mm; overflow: hidden; page-break-after: always; break-after: page; }",
        ".page:last-child { page-break-after: auto; break-after: auto; }",
        "@media screen { body { background: #a9a9a9; } .page { background: #fff; margin: 12px auto; box-shadow: 0 2px 8px rgba(0,0,0,.35); } }",
        ".top { display: flex; justify-content: space-between; align-items: flex-start; font-weight: bold; }",
        ".printed { font-weight: normal; text-align: right; }",
        ".page-no { height: 4mm; }",
        ".title { text-align: center; font-weight: bold; font-size: 11pt; line-height: 1.35; margin: 2mm 0 1mm; }",
        ".legend-label { font-weight: bold; font-style: italic; text-decoration: underline; margin-bottom: 1mm; }",
        ".legends { display: flex; justify-content: space-between; }",
        ".legend { border-collapse: collapse; border: 1px solid #000; }",
        ".legend th { border-bottom: 1px solid #000; padding: 0 4px; }",
        ".legend td { text-align: center; padding: 0 4px; }",
        ".legend.bed { width: 39%; }",
        ".legend.bath { width: 51%; }",
        ".employee { font-weight: bold; margin-top: 3mm; }",
        ".info { display: flex; gap: 6mm; font-weight: bold; margin: 2mm 0 3mm; }",
        ".info > div { display: flex; align-items: flex-end; gap: 3mm; }",
        ".info .line { flex: 1; border-bottom: 1.5px solid #000; min-height: 4.5mm; font-weight: normal; padding-left: 2mm; }",
        ".rows { width: 100%; border-collapse: collapse; table-layout: fixed; }",
        ".rows th, .rows td { border: 1px solid #000; padding: 1px 2px; text-align: center; vertical-align: middle; overflow-wrap: anywhere; }",
        ".rows th { font-size: 8pt; line-height: 1.15; overflow-wrap: normal; padding: 1px 0; }",
        ".rows td { height: 5mm; line-height: 1.2; }",
        ".rows td.left { text-align: left; }",
        ".rows td.nowrap { white-space: nowrap; padding: 1px 0; }",
        ".notes { display: grid; grid-template-columns: 19mm 1fr; row-gap: 1mm; margin-top: 2.5mm; }",
        ".notes b:nth-of-type(3) + span { border-bottom: 1.5px solid #000; height: 6mm; }",
        ".signs { display: flex; gap: 19mm; margin-top: 5mm; font-weight: bold; }",
        ".sign { flex: 1; display: flex; align-items: flex-start; gap: 3mm; }",
        ".sign > span { min-width: 21mm; }",
        ".sign > div { flex: 1; border-top: 1.5px solid #000; margin-top: 4mm; text-align: center; padding-top: .5mm; }"
    ].join("\n");

    function esc(value) {
        return String(value === null || value === undefined ? "" : value)
            .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    }

    function pad(n) { return (n < 10 ? "0" : "") + n; }

    function printedOn(d) {
        return pad(d.getDate()) + "." + pad(d.getMonth() + 1) + "." + String(d.getFullYear()).slice(-2) + " " +
            pad(d.getHours()) + ":" + pad(d.getMinutes()) + ":" + pad(d.getSeconds());
    }

    // yyyy-MM-dd... -> dd/MM/yyyy
    function formatDate(value) {
        var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(value || "");
        return m ? m[3] + "/" + m[2] + "/" + m[1] : (value || "");
    }

    function cellText(column, row, index) {
        if (column.key === "#") return index;
        if (!row || !column.key) return "";
        var text = String(row[column.key] === null || row[column.key] === undefined ? "" : row[column.key]).trim();
        if (column.qty && Number(text) === 0) return "";
        return text;
    }

    function rowHtml(row, index) {
        return "<tr>" + COLUMNS.map(function (column) {
            return "<td" + (column.left ? " class=\"left\"" : column.nowrap ? " class=\"nowrap\"" : "") + ">" + esc(cellText(column, row, index)) + "</td>";
        }).join("") + "</tr>";
    }

    function pageHtml(sheet, now, branding) {
        var cols = COLUMNS.map(function (c) { return "<col style=\"width:" + c.width + "%\">"; }).join("");
        return "<div class=\"content\">" +
            PMSHPrint.html(branding) + "<div class=\"top\"><div></div>" +
            "<div class=\"printed\">Printed On: " + printedOn(now) + "<div class=\"page-no\"></div></div></div>" +
            "<div class=\"title\">Housekeeping Department<br>Room Attendant Daily Work Sheet</div>" +
            "<div class=\"legend-label\">Legends:</div>" +
            "<div class=\"legends\">" +
            "<table class=\"legend bed\"><tr><th colspan=\"4\">BED ROOM</th></tr><tr><td>Water</td><td>Cafe</td><td>Tea</td><td>Sugar</td></tr></table>" +
            "<table class=\"legend bath\"><tr><th colspan=\"10\">BATH ROOM</th></tr><tr><td><b>BT</b></td><td>Bath Towel</td><td><b>FT</b></td><td>Face Towel</td>" +
            "<td><b>HT</b></td><td>Hand Towel</td><td><b>BM</b></td><td>Bathmat</td><td><b>AM</b></td><td>Amenities</td></tr></table>" +
            "</div>" +
            "<div class=\"employee\">EmployeeName: " + esc(sheet.employeeName) + "</div>" +
            "<div class=\"info\">" +
            "<div style=\"flex:1\">Floor/Area:<span class=\"line\"></span></div>" +
            "<div style=\"flex:1.2\">Card No.:<span class=\"line\"></span></div>" +
            "<div style=\"flex:.9\">Shift:<span class=\"line\"></span></div>" +
            "<div style=\"flex:1.4\">Date:<span class=\"line\">" + esc(formatDate(sheet.date)) + "</span></div>" +
            "</div>" +
            "<table class=\"rows\"><colgroup>" + cols + "</colgroup><thead>" +
            "<tr><th colspan=\"13\"></th><th colspan=\"4\">BED ROOM</th><th colspan=\"5\">BATH ROOM</th>" +
            "<th rowspan=\"3\">Special</th><th rowspan=\"3\">Item<br>Inv</th><th rowspan=\"3\">Resv<br>Status</th><th rowspan=\"3\">Arrival/Departure</th></tr>" +
            "<tr><th rowspan=\"2\">No.</th><th rowspan=\"2\">Room<br>No.</th><th rowspan=\"2\">Sur.<br>charge</th><th rowspan=\"2\">Room<br>Type</th><th rowspan=\"2\">MG<br>Nat.</th>" +
            "<th colspan=\"5\">Room Status</th><th colspan=\"3\">Time</th>" +
            "<th rowspan=\"2\">Water</th><th rowspan=\"2\">Cafe</th><th rowspan=\"2\">Tea</th><th rowspan=\"2\">Sugar</th>" +
            "<th rowspan=\"2\">Bath<br>Towel</th><th rowspan=\"2\">Face<br>Towel</th><th rowspan=\"2\">Hand<br>Towel</th><th rowspan=\"2\">BM</th><th rowspan=\"2\">AM</th></tr>" +
            "<tr><th>VC</th><th>OD</th><th>DO</th><th>VD</th><th>OOO</th><th>IN</th><th>OUT</th><th>Status</th></tr>" +
            "</thead><tbody></tbody></table>" +
            "<div class=\"notes\">" +
            "<b>TAPS:</b><span>VC - Vacant Clean, OD - Occupied Dirty, DO - Dueout, OOO - OutOfOrder, OC - Occupied Clean, VCN - Vacant clean non check</span>" +
            "<b>Resv.Status:</b><span>SO - StayOver, ARR - Arrivals, DO - Dueout, BTB - BackToBack</span>" +
            "<b>Note:</b><span></span>" +
            "</div>" +
            "<div class=\"signs\">" +
            "<div class=\"sign\"><span>Prepared by:</span><div>Room Attendant - Print Name &amp; Sign</div></div>" +
            "<div class=\"sign\"><span>Checked by:</span><div>Floor Supervisor - Print Name &amp; Sign</div></div>" +
            "</div></div>";
    }

    function groupBySheet(rows) {
        var map = {}, sheets = [];
        rows.forEach(function (row) {
            var key = (row.taskSheetDate || "") + "|" + (row.taskSheetNo || "");
            if (!map[key]) {
                map[key] = { date: row.taskSheetDate || "", no: Number(row.taskSheetNo) || 0, employeeName: row.employeeName || "", rows: [] };
                sheets.push(map[key]);
            }
            map[key].rows.push(row);
        });
        return sheets.sort(function (a, b) { return a.date.localeCompare(b.date) || a.no - b.no; });
    }

    // Đổ dòng vào trang tới khi phần nội dung (kể cả phần cuối) không còn vừa tờ A4 thì sang trang mới
    function buildPages(doc, sheets, branding) {
        var now = new Date();

        function newPage(sheet) {
            var page = doc.createElement("div");
            page.className = "page";
            page.innerHTML = pageHtml(sheet, now, branding);
            doc.body.appendChild(page);
            return page;
        }

        function fits(page) {
            var style = doc.defaultView.getComputedStyle(page);
            var available = page.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom);
            return page.querySelector(".content").offsetHeight <= available;
        }

        sheets.forEach(function (sheet) {
            var page = newPage(sheet);
            var body = page.querySelector(".rows tbody");
            sheet.rows.forEach(function (row, i) {
                body.insertAdjacentHTML("beforeend", rowHtml(row, i + 1));
                if (body.rows.length > 1 && !fits(page)) {
                    var overflow = body.lastElementChild;
                    page = newPage(sheet);
                    body = page.querySelector(".rows tbody");
                    body.appendChild(overflow);
                }
            });
            // Không có dữ liệu thì vẫn in một dòng trống như mẫu
            if (!sheet.rows.length) body.insertAdjacentHTML("beforeend", rowHtml(null, ""));
        });

        var pages = doc.querySelectorAll(".page");
        if (pages.length > 1) {
            Array.prototype.forEach.call(pages, function (page, i) {
                page.querySelector(".page-no").textContent = "Page " + (i + 1) + " / " + pages.length;
            });
        }
    }

    window.printRoomAttendantWorkSheet = async function (rows, defaultDate) {
        var printWindow = window.open("", "", "width=1200,height=800");
        if (!printWindow) {
            alert("The print window was blocked. Please allow pop-ups for this site and try again.");
            return;
        }
        var doc = printWindow.document;
        doc.open();
        doc.write("<!DOCTYPE html><html><head><meta charset=\"utf-8\"><title>Housekeeping Department - Room Attendant Daily Work Sheet</title>" +
            "<style>" + CSS + "</style></head><body></body></html>");
        doc.close();

        var sheets = groupBySheet(rows || []);
        if (!sheets.length) sheets = [{ date: defaultDate || "", employeeName: "", rows: [] }];
        let branding;
        try { branding = await PMSHPrint.load(); }
        catch (error) { printWindow.close(); return; }
        buildPages(doc, sheets, branding);

        printWindow.setTimeout(function () {
            printWindow.focus();
            printWindow.print();
        }, 300);
    };
})();
