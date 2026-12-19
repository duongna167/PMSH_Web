using BaseBusiness.Auth;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using DevExpress.Charts.Native;
using DevExpress.Data.ODataLinq;
using DevExpress.DataAccess.DataFederation;
using DevExpress.DataAccess.DataFederation;
using DevExpress.XtraCharts.Native;
using HouseKeeping.Commons.Helpers;
using HouseKeeping.Services.Interfaces;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using Microsoft.IdentityModel.Tokens;
using Microsoft.VisualBasic;
using System;
using System.Collections;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Reflection.Metadata;
using System.Security.Policy;
using System.ServiceModel.Channels;
using System.Text;
using System.Threading.Tasks;
using static BaseBusiness.util.ValidationUtils;
using static DevExpress.CodeParser.CodeStyle.Formatting.Rules;
using static System.Runtime.InteropServices.JavaScript.JSType;

namespace HouseKeeping.Controllers
{
    public class HouseKeepingController : Controller
    {
        private readonly IConfiguration _configuration;
        private readonly ILogger<HouseKeepingController> _logger;
        private readonly IMemoryCache _cache;
        private readonly IHouseKeepingService _iHouseKeepingService;
        public HouseKeepingController(ILogger<HouseKeepingController> logger,
             IMemoryCache cache, IConfiguration configuration, IHouseKeepingService iHouseKeepingService)
        {
            _cache = cache;
            _logger = logger;
            _configuration = configuration;
            _iHouseKeepingService = iHouseKeepingService;
        }
        #region RoomControlPanel
        [RequireFunction("rmg_RoomControlPanel")]
        public IActionResult RoomControlPanel()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            return PartialView();
        }
        [HttpGet]
        public IActionResult RoomControlPanelData(DateTime fromDate, DateTime toDate, string zone)
        {
            try
            {
                zone = ZoneListOrAll(zone);
                DataTable dataTable = _iHouseKeepingService.RoomControlPanelData(fromDate, toDate, zone);

                // Tạo danh sách các ngày trong khoảng fromDate -> toDate
                var dateRange = Enumerable.Range(0, (toDate - fromDate).Days + 1)
                                          .Select(offset => fromDate.AddDays(offset))
                                          .ToList();

                var result = dataTable.AsEnumerable().Select(d =>
                {
                    var rowData = new Dictionary<string, object>
                    {
                        ["Statisticname"] = d["Statisticname"]?.ToString() ?? "",
                        ["Index"] = d["Index"]?.ToString() ?? ""
                    };

                    foreach (var date in dateRange)
                    {
                        string columnName = date.ToString("yyyy-MM-dd"); // đồng bộ với JS
                        string dtColName = date.ToString("yyyy/MM/dd");   // tên cột trong DataTable

                        if (dataTable.Columns.Contains(dtColName))
                        {
                            var cellValue = d[dtColName];
                            rowData[columnName] = cellValue == DBNull.Value ? "" : cellValue;
                        }
                        else
                        {
                            rowData[columnName] = ""; // nếu không có cột thì cũng để ""
                        }
                    }

                    return rowData;
                }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    success = false,
                    error = "Execution Timeout",
                    detail = ex.Message
                });
            }
        }
        #endregion

        #region RoomFacilityForecast
        [RequireFunction("rmg_RoomFacilityForecast")]
        public IActionResult RoomFacilityForecast()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            return PartialView();
        }


        [HttpGet]
        public IActionResult RoomFacilityForecastData(DateTime fromDate, DateTime toDate, string? zone)
        {
            try
            {
                fromDate = fromDate.Date;
                toDate = toDate.Date;
                if (!ModelState.IsValid || fromDate < new DateTime(1753, 1, 1) || toDate < new DateTime(1753, 1, 1) || toDate == DateTime.MaxValue.Date)
                    return BadRequest(new { message = "Please select valid From and To dates." });
                if (fromDate > toDate)
                    return BadRequest(new { message = "From Date must not be after To Date." });
                zone = ZoneListOrAll(zone ?? "");
                DataTable dataTable = _iHouseKeepingService.RoomFacilityForecastData(fromDate, toDate, zone);

                // Tạo danh sách các ngày trong khoảng fromDate -> toDate
                var dateRange = Enumerable.Range(0, (toDate - fromDate).Days + 1)
                                          .Select(offset => fromDate.AddDays(offset))
                                          .ToList();

                var result = dataTable.AsEnumerable().Select(d =>
                {
                    var rowData = new Dictionary<string, object>
                    {
                        ["Statisticname"] = d["Statisticname"]?.ToString() ?? "",
                        ["Index"] = d["Index"]?.ToString() ?? ""
                    };

                    foreach (var date in dateRange)
                    {
                        string columnName = date.ToString("yyyy-MM-dd"); // đồng bộ với JS
                        string dtColName = date.ToString("yyyy/MM/dd");   // tên cột trong DataTable

                        if (dataTable.Columns.Contains(dtColName))
                        {
                            var cellValue = d[dtColName];
                            rowData[columnName] = cellValue == DBNull.Value ? "" : cellValue;
                        }
                        else
                        {
                            rowData[columnName] = ""; // nếu không có cột thì cũng để ""
                        }
                    }

                    return rowData;
                }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to load Room Facility Forecast.");
                return StatusCode(500, new { message = "Unable to load Room Facility Forecast. Please try again." });
            }
        }
        #endregion

        #region RoomAvailability
        [RequireFunction("rmg_RoomAvailibility")]
        public IActionResult RoomAvailability()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            List<ReservationTypeModel> listrety = PropertyUtils.ConvertToList<ReservationTypeModel>(ReservationTypeBO.Instance.FindAll());
            ViewBag.ReservationType = listrety;
            return PartialView();
        }
        [HttpGet]
        public IActionResult RoomAvailabilityData(DateTime fromDate, string zone, string restype, int displayofday, string showNonDeduct, string showOcc3, string showRoomNight, string includeOutOfOrder, string includeOverbooking, string includeAllotment)
        {
            try
            {
                string zoneold = zone;
                zone = zone ?? "";
                int totalDays;
                DateTime toDate;
                if (displayofday == 0)
                {
                    totalDays = 36;
                    toDate = fromDate.AddDays(35);
                }
                else
                {
                    totalDays = displayofday + 1; // cộng thêm 1 để chạy đủ
                    toDate = fromDate.AddDays(displayofday);
                }

                List<string> columnNames = new List<string>();
                List<string> isnullExpressions = new List<string>();
                string expressionString = getParaDate(fromDate, toDate)[1];

                // Dạng từng ngày [dM]
                for (int i = 0; i < 36; i++)
                {
                    DateTime currentDate = fromDate.AddDays(i);
                    string day = currentDate.Day.ToString();       // Không format "00" để tránh lỗi 017
                    string month = currentDate.Month.ToString();   // Không thêm số 0
                    string column = $"[{day}{month}]";
                    columnNames.Add(column);
                }

                List<int> idrestype = PropertyUtils
                    .ConvertToList<ReservationTypeModel>(ReservationTypeBO.Instance.FindAll())
                    .Select(x => x.ID)      // chỉ lấy ID
                    .ToList();

                // Nối các ID thành chuỗi cách nhau dấu ,
                string idList = string.Join(",", idrestype);
                idList = GetSplitString(idList);
                zone = GetSplitString(zone);

                idList = string.IsNullOrEmpty(restype) ? idList : restype;

                string columnsString = string.Join(",", columnNames);
                string _pZoneCode = "";
                string[] _pZone = zone.Split(',');
                if (_pZone != null)
                {
                    _pZoneCode = "'" + string.Join("','", _pZone) + "'";
                }

                var ttRoomNight = ZoneBO.TotalRoomNight(_pZoneCode);
                DataTable dataTable = _iHouseKeepingService.RoomAvailabilityData(fromDate, toDate, zone, columnsString, expressionString, idList, includeOverbooking, includeAllotment);
                DataTable dataTable1 = _iHouseKeepingService.GetRoomByAllotment(fromDate, toDate, zone, columnsString, expressionString, idList, includeOverbooking, includeAllotment);
                DataTable dataTable2 = _iHouseKeepingService.GetBookedRoom(fromDate, toDate, zone, columnsString, expressionString, idList, includeOverbooking, includeAllotment);

                // Theo dõi số lần xuất hiện của DisplaySequence "666" và "333"
                var displaySequenceCounts = new Dictionary<string, int>();
                var filteredRows = dataTable.AsEnumerable()
                    .Where(row =>
                    {
                        string displaySequence = row["DisplaySequence"]?.ToString() ?? "";
                        if (displaySequence == "666" || displaySequence == "333")
                        {
                            displaySequenceCounts.TryGetValue(displaySequence, out int count);
                            displaySequenceCounts[displaySequence] = count + 1;
                            // Giữ hàng nếu là lần xuất hiện thứ hai, bỏ nếu là lần đầu
                            return count == 1;
                        }
                        return true; // Giữ tất cả các hàng khác
                    }).ToList();

                // Lấy hàng từ dataTable1 và dataTable2 (nếu có) hoặc tạo hàng mặc định
                var allotmentRow = dataTable1.AsEnumerable().FirstOrDefault() ?? new DataTable().NewRow();
                var bookedRoomRow = dataTable2.AsEnumerable().FirstOrDefault() ?? new DataTable().NewRow();

                // Tách hàng OOO (DisplaySequence = "99999")
                var oooRow = filteredRows.FirstOrDefault(row => row["DisplaySequence"]?.ToString() == "99999");
                var nonOooRows = filteredRows.Where(row => row["DisplaySequence"]?.ToString() != "99999").ToList();

                // Lọc filteredRows theo điều kiện RoomType không phải "0" hoặc "" và DisplaySequence không phải "99999"
                var rowsToSum = filteredRows.Where(row =>
                {
                    string roomType = row["RoomType"]?.ToString() ?? "";
                    string displaySeq = row["DisplaySequence"]?.ToString() ?? "";
                    return roomType != "0" && roomType != "" && displaySeq != "99999";
                }).ToList();

                // Tính tổng cho các cột Date1 đến Date36 và TotalRooms cho Availability
                var sums = new Dictionary<string, double>();

                // Tính tổng TotalRooms từ rowsToSum
                double totalRoomsSum = 0;
                bool hasValidTotalRooms = false;
                foreach (var row in rowsToSum)
                {
                    try
                    {
                        string value = row["TotalRooms"]?.ToString() ?? "";
                        if (!string.IsNullOrEmpty(value) && double.TryParse(value, out double numericValue))
                        {
                            totalRoomsSum += numericValue;
                            hasValidTotalRooms = true;
                        }
                    }
                    catch
                    {
                        // Bỏ qua nếu cột không tồn tại hoặc giá trị không hợp lệ
                    }
                }
                sums["TotalRooms"] = hasValidTotalRooms ? totalRoomsSum : double.NaN;

                // Tính tổng cho Date1 đến Date36
                for (int i = 1; i <= 36; i++)
                {
                    string columnName = $"Date{i}";
                    double filteredRowsSum = 0;
                    bool hasValidFilteredRowsSum = false;
                    // Tính tổng từ rowsToSum
                    foreach (var row in rowsToSum)
                    {
                        try
                        {
                            if (row.Table.Columns.Contains(columnName))
                            {
                                string value = row[columnName]?.ToString() ?? "";
                                if (!string.IsNullOrEmpty(value) && double.TryParse(value, out double numericValue))
                                {
                                    filteredRowsSum += numericValue;
                                    hasValidFilteredRowsSum = true;
                                }
                            }
                        }
                        catch
                        {
                            // Bỏ qua nếu cột không tồn tại hoặc giá trị không hợp lệ
                        }
                    }

                    // Tính giá trị từ bookedRoomRow
                    double bookedRoomValue = 0;
                    bool hasValidBookedRoomValue = false;
                    try
                    {
                        if (bookedRoomRow.Table.Columns.Contains(columnName))
                        {
                            string value = bookedRoomRow[columnName]?.ToString() ?? "";
                            if (!string.IsNullOrEmpty(value) && double.TryParse(value, out double numericValue))
                            {
                                bookedRoomValue = numericValue;
                                hasValidBookedRoomValue = true;
                            }
                        }
                    }
                    catch
                    {
                        // Bỏ qua nếu cột không tồn tại hoặc giá trị không hợp lệ
                    }

                    // Tổng cuối cùng cho Availability
                    sums[columnName] = (hasValidFilteredRowsSum || hasValidBookedRoomValue) ? filteredRowsSum + bookedRoomValue : double.NaN;
                }

                // Tính % OCC cho Date1 đến Date36
                Dictionary<string, string> occPercentages = new Dictionary<string, string>();
                double availabilityValue = sums.ContainsKey("TotalRooms") && !double.IsNaN(sums["TotalRooms"]) ? sums["TotalRooms"] : 0;
                for (int i = 1; i <= 36; i++)
                {
                    string columnName = $"Date{i}";
                    double bookedValue = 0;
                    bool hasValidBookedValue = false;
                    try
                    {
                        if (bookedRoomRow.Table.Columns.Contains(columnName))
                        {
                            string value = bookedRoomRow[columnName]?.ToString() ?? "";
                            if (!string.IsNullOrEmpty(value) && double.TryParse(value, out double numericValue))
                            {
                                bookedValue = numericValue;
                                hasValidBookedValue = true;
                            }
                        }
                    }
                    catch
                    {
                        // Bỏ qua nếu cột không tồn tại hoặc giá trị không hợp lệ
                    }

                    // Tính % OCC = (Booked / Availability) × 100
                    if (hasValidBookedValue && availabilityValue != 0 && !double.IsNaN(availabilityValue))
                    {
                        occPercentages[columnName] = $"{Math.Round((bookedValue / availabilityValue) * 100, 1)}%";
                    }
                    else
                    {
                        occPercentages[columnName] = "";
                    }
                }

                // Tạo hàng mới cho Availability và % OCC
                var availabilityRow = new DataTable().NewRow();
                var occRow = new DataTable().NewRow();

                // Tính tổng theo ZoneCode nếu zoneold có nhiều hơn 1 giá trị
                var zoneSums = new Dictionary<string, Dictionary<string, double>>();
                var zoneSumRows = new List<DataRow>();
                if (!string.IsNullOrEmpty(zoneold) && zoneold.Contains(","))
                {
                    string[] zones = zoneold.Split(',', StringSplitOptions.RemoveEmptyEntries);
                    if (zones.Length > 1)
                    {
                        // Tính tổng Availability từ các zone
                        var availabilitySums = new Dictionary<string, double>();
                        availabilitySums["TotalRooms"] = 0;
                        for (int i = 1; i <= 36; i++)
                        {
                            availabilitySums[$"Date{i}"] = 0;
                        }

                        foreach (var z in zones)
                        {
                            var zoneRows = filteredRows.Where(row => row["ZoneCode"]?.ToString() == z).ToList();
                            var zoneSum = new Dictionary<string, double>();

                            // Tính tổng TotalRooms cho ZoneCode
                            double zoneTotalRoomsSum = 0;
                            bool hasValidZoneTotalRooms = false;
                            foreach (var row in zoneRows)
                            {
                                try
                                {
                                    string value = row["TotalRooms"]?.ToString() ?? "";
                                    if (!string.IsNullOrEmpty(value) && double.TryParse(value, out double numericValue))
                                    {
                                        zoneTotalRoomsSum += numericValue;
                                        hasValidZoneTotalRooms = true;
                                    }
                                }
                                catch
                                {
                                    // Bỏ qua nếu cột không tồn tại hoặc giá trị không hợp lệ
                                }
                            }
                            zoneSum["TotalRooms"] = hasValidZoneTotalRooms ? zoneTotalRoomsSum : double.NaN;
                            availabilitySums["TotalRooms"] += hasValidZoneTotalRooms ? zoneTotalRoomsSum : 0;

                            // Tính tổng cho Date1 đến Date36 cho ZoneCode
                            for (int i = 1; i <= 36; i++)
                            {
                                string columnName = $"Date{i}";
                                double zoneFilteredSum = 0;
                                bool hasValidZoneFilteredSum = false;
                                foreach (var row in zoneRows)
                                {
                                    try
                                    {
                                        if (row.Table.Columns.Contains(columnName))
                                        {
                                            string value = row[columnName]?.ToString() ?? "";
                                            if (!string.IsNullOrEmpty(value) && double.TryParse(value, out double numericValue))
                                            {
                                                zoneFilteredSum += numericValue;
                                                hasValidZoneFilteredSum = true;
                                            }
                                        }
                                    }
                                    catch
                                    {
                                        // Bỏ qua nếu cột không tồn tại hoặc giá trị không hợp lệ
                                    }
                                }
                                zoneSum[columnName] = hasValidZoneFilteredSum ? zoneFilteredSum : double.NaN;
                                availabilitySums[columnName] += hasValidZoneFilteredSum ? zoneFilteredSum : 0;
                            }
                            zoneSums[z] = zoneSum;
                            zoneSumRows.Add(new DataTable().NewRow());
                        }

                        // Cập nhật sums cho Availability từ tổng của các zone
                        sums["TotalRooms"] = availabilitySums["TotalRooms"];
                        for (int i = 1; i <= 36; i++)
                        {
                            string columnName = $"Date{i}";
                            sums[columnName] = availabilitySums[columnName];
                        }
                    }
                }

                // Tạo danh sách các hàng để kết hợp theo thứ tự yêu cầu
                var combinedRows = new List<DataRow>();
                combinedRows.AddRange(nonOooRows); // 1. Các hàng từ dataTable (trừ OOO)
                combinedRows.Add(bookedRoomRow);   // 2. BookedRoom
                combinedRows.Add(allotmentRow);    // 3. Allotment
                if (oooRow != null)
                    combinedRows.Add(oooRow);      // 4. OOO
                combinedRows.Add(availabilityRow); // 5. Availability
                combinedRows.Add(occRow);         // 6. % OCC
                combinedRows.AddRange(zoneSumRows); // 7. ZoneCode sums (dynamic)

                var result = (from d in combinedRows
                              select new
                              {
                                  DisplaySequence = d != bookedRoomRow && d != allotmentRow && d != availabilityRow && d != occRow && !zoneSumRows.Contains(d) && !string.IsNullOrEmpty(d["DisplaySequence"]?.ToString()) ? d["DisplaySequence"].ToString() : "",
                                  RoomType = d == bookedRoomRow ? "BookedRoom" :
                                             d == allotmentRow ? "Allotment" :
                                             d == availabilityRow ? "Availability" :
                                             d == occRow ? "% OCC" :
                                             zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? $" {zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))}" :
                                             (!string.IsNullOrEmpty(d["DisplaySequence"]?.ToString()) && d["DisplaySequence"].ToString() == "99999" ? "OOO" :
                                             (!string.IsNullOrEmpty(d["DisplaySequence"]?.ToString()) && d["DisplaySequence"].ToString() == "333" && displaySequenceCounts.ContainsKey("333") && displaySequenceCounts["333"] > 1 ? "R.Night" :
                                             (!string.IsNullOrEmpty(d["RoomType"]?.ToString()) ? d["RoomType"].ToString() : ""))),
                                  TotalRooms = d == availabilityRow ? (double.IsNaN(sums["TotalRooms"]) ? "" : sums["TotalRooms"].ToString()) :
                                               zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["TotalRooms"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["TotalRooms"].ToString()) :
                                               (d != bookedRoomRow && d != allotmentRow && d != availabilityRow && d != occRow && !string.IsNullOrEmpty(d["DisplaySequence"]?.ToString()) && d["DisplaySequence"].ToString() == "333" && displaySequenceCounts.ContainsKey("333") && displaySequenceCounts["333"] > 1 && ttRoomNight != null && ttRoomNight.Count > 0 ? ttRoomNight[0].TotalRoomNight.ToString() : (d != bookedRoomRow && d != allotmentRow && d != availabilityRow && d != occRow && !string.IsNullOrEmpty(d["TotalRooms"]?.ToString()) ? d["TotalRooms"].ToString() : "")),
                                  Date1 = d == availabilityRow ? (double.IsNaN(sums["Date1"]) ? "" : sums["Date1"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date1") ? occPercentages["Date1"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date1"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date1"].ToString()) :
                                          (d.Table.Columns.Contains("Date1") ? (d["Date1"]?.ToString() ?? "") : ""),
                                  Date2 = d == availabilityRow ? (double.IsNaN(sums["Date2"]) ? "" : sums["Date2"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date2") ? occPercentages["Date2"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date2"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date2"].ToString()) :
                                          (d.Table.Columns.Contains("Date2") ? (d["Date2"]?.ToString() ?? "") : ""),
                                  Date3 = d == availabilityRow ? (double.IsNaN(sums["Date3"]) ? "" : sums["Date3"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date3") ? occPercentages["Date3"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date3"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date3"].ToString()) :
                                          (d.Table.Columns.Contains("Date3") ? (d["Date3"]?.ToString() ?? "") : ""),
                                  Date4 = d == availabilityRow ? (double.IsNaN(sums["Date4"]) ? "" : sums["Date4"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date4") ? occPercentages["Date4"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date4"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date4"].ToString()) :
                                          (d.Table.Columns.Contains("Date4") ? (d["Date4"]?.ToString() ?? "") : ""),
                                  Date5 = d == availabilityRow ? (double.IsNaN(sums["Date5"]) ? "" : sums["Date5"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date5") ? occPercentages["Date5"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date5"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date5"].ToString()) :
                                          (d.Table.Columns.Contains("Date5") ? (d["Date5"]?.ToString() ?? "") : ""),
                                  Date6 = d == availabilityRow ? (double.IsNaN(sums["Date6"]) ? "" : sums["Date6"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date6") ? occPercentages["Date6"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date6"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date6"].ToString()) :
                                          (d.Table.Columns.Contains("Date6") ? (d["Date6"]?.ToString() ?? "") : ""),
                                  Date7 = d == availabilityRow ? (double.IsNaN(sums["Date7"]) ? "" : sums["Date7"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date7") ? occPercentages["Date7"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date7"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date7"].ToString()) :
                                          (d.Table.Columns.Contains("Date7") ? (d["Date7"]?.ToString() ?? "") : ""),
                                  Date8 = d == availabilityRow ? (double.IsNaN(sums["Date8"]) ? "" : sums["Date8"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date8") ? occPercentages["Date8"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date8"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date8"].ToString()) :
                                          (d.Table.Columns.Contains("Date8") ? (d["Date8"]?.ToString() ?? "") : ""),
                                  Date9 = d == availabilityRow ? (double.IsNaN(sums["Date9"]) ? "" : sums["Date9"].ToString()) :
                                          d == occRow ? (occPercentages.ContainsKey("Date9") ? occPercentages["Date9"] : "") :
                                          zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date9"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date9"].ToString()) :
                                          (d.Table.Columns.Contains("Date9") ? (d["Date9"]?.ToString() ?? "") : ""),
                                  Date10 = d == availabilityRow ? (double.IsNaN(sums["Date10"]) ? "" : sums["Date10"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date10") ? occPercentages["Date10"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date10"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date10"].ToString()) :
                                           (d.Table.Columns.Contains("Date10") ? (d["Date10"]?.ToString() ?? "") : ""),
                                  Date11 = d == availabilityRow ? (double.IsNaN(sums["Date11"]) ? "" : sums["Date11"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date11") ? occPercentages["Date11"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date11"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date11"].ToString()) :
                                           (d.Table.Columns.Contains("Date11") ? (d["Date11"]?.ToString() ?? "") : ""),
                                  Date12 = d == availabilityRow ? (double.IsNaN(sums["Date12"]) ? "" : sums["Date12"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date12") ? occPercentages["Date12"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date12"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date12"].ToString()) :
                                           (d.Table.Columns.Contains("Date12") ? (d["Date12"]?.ToString() ?? "") : ""),
                                  Date13 = d == availabilityRow ? (double.IsNaN(sums["Date13"]) ? "" : sums["Date13"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date13") ? occPercentages["Date13"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date13"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date13"].ToString()) :
                                           (d.Table.Columns.Contains("Date13") ? (d["Date13"]?.ToString() ?? "") : ""),
                                  Date14 = d == availabilityRow ? (double.IsNaN(sums["Date14"]) ? "" : sums["Date14"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date14") ? occPercentages["Date14"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date14"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date14"].ToString()) :
                                           (d.Table.Columns.Contains("Date14") ? (d["Date14"]?.ToString() ?? "") : ""),
                                  Date15 = d == availabilityRow ? (double.IsNaN(sums["Date15"]) ? "" : sums["Date15"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date15") ? occPercentages["Date15"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date15"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date15"].ToString()) :
                                           (d.Table.Columns.Contains("Date15") ? (d["Date15"]?.ToString() ?? "") : ""),
                                  Date16 = d == availabilityRow ? (double.IsNaN(sums["Date16"]) ? "" : sums["Date16"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date16") ? occPercentages["Date16"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date16"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date16"].ToString()) :
                                           (d.Table.Columns.Contains("Date16") ? (d["Date16"]?.ToString() ?? "") : ""),
                                  Date17 = d == availabilityRow ? (double.IsNaN(sums["Date17"]) ? "" : sums["Date17"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date17") ? occPercentages["Date17"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date17"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date17"].ToString()) :
                                           (d.Table.Columns.Contains("Date17") ? (d["Date17"]?.ToString() ?? "") : ""),
                                  Date18 = d == availabilityRow ? (double.IsNaN(sums["Date18"]) ? "" : sums["Date18"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date18") ? occPercentages["Date18"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date18"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date18"].ToString()) :
                                           (d.Table.Columns.Contains("Date18") ? (d["Date18"]?.ToString() ?? "") : ""),
                                  Date19 = d == availabilityRow ? (double.IsNaN(sums["Date19"]) ? "" : sums["Date19"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date19") ? occPercentages["Date19"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date19"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date19"].ToString()) :
                                           (d.Table.Columns.Contains("Date19") ? (d["Date19"]?.ToString() ?? "") : ""),
                                  Date20 = d == availabilityRow ? (double.IsNaN(sums["Date20"]) ? "" : sums["Date20"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date20") ? occPercentages["Date20"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date20"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date20"].ToString()) :
                                           (d.Table.Columns.Contains("Date20") ? (d["Date20"]?.ToString() ?? "") : ""),
                                  Date21 = d == availabilityRow ? (double.IsNaN(sums["Date21"]) ? "" : sums["Date21"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date21") ? occPercentages["Date21"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date21"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date21"].ToString()) :
                                           (d.Table.Columns.Contains("Date21") ? (d["Date21"]?.ToString() ?? "") : ""),
                                  Date22 = d == availabilityRow ? (double.IsNaN(sums["Date22"]) ? "" : sums["Date22"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date22") ? occPercentages["Date22"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date22"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date22"].ToString()) :
                                           (d.Table.Columns.Contains("Date22") ? (d["Date22"]?.ToString() ?? "") : ""),
                                  Date23 = d == availabilityRow ? (double.IsNaN(sums["Date23"]) ? "" : sums["Date23"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date23") ? occPercentages["Date23"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date23"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date23"].ToString()) :
                                           (d.Table.Columns.Contains("Date23") ? (d["Date23"]?.ToString() ?? "") : ""),
                                  Date24 = d == availabilityRow ? (double.IsNaN(sums["Date24"]) ? "" : sums["Date24"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date24") ? occPercentages["Date24"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date24"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date24"].ToString()) :
                                           (d.Table.Columns.Contains("Date24") ? (d["Date24"]?.ToString() ?? "") : ""),
                                  Date25 = d == availabilityRow ? (double.IsNaN(sums["Date25"]) ? "" : sums["Date25"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date25") ? occPercentages["Date25"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date25"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date25"].ToString()) :
                                           (d.Table.Columns.Contains("Date25") ? (d["Date25"]?.ToString() ?? "") : ""),
                                  Date26 = d == availabilityRow ? (double.IsNaN(sums["Date26"]) ? "" : sums["Date26"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date26") ? occPercentages["Date26"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date26"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date26"].ToString()) :
                                           (d.Table.Columns.Contains("Date26") ? (d["Date26"]?.ToString() ?? "") : ""),
                                  Date27 = d == availabilityRow ? (double.IsNaN(sums["Date27"]) ? "" : sums["Date27"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date27") ? occPercentages["Date27"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date27"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date27"].ToString()) :
                                           (d.Table.Columns.Contains("Date27") ?(d["Date27"]?.ToString() ?? "") : ""),
                                  Date28 = d == availabilityRow ? (double.IsNaN(sums["Date28"]) ? "" : sums["Date28"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date28") ? occPercentages["Date28"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date28"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date28"].ToString()) :
                                           (d.Table.Columns.Contains("Date28") ? (d["Date28"]?.ToString() ?? "") : ""),
                                  Date29 = d == availabilityRow ? (double.IsNaN(sums["Date29"]) ? "" : sums["Date29"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date29") ? occPercentages["Date29"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date29"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date29"].ToString()) :
                                           (d.Table.Columns.Contains("Date29") ? (d["Date29"]?.ToString() ?? "") : ""),
                                  Date30 = d == availabilityRow ? (double.IsNaN(sums["Date30"]) ? "" : sums["Date30"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date30") ? occPercentages["Date30"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date30"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date30"].ToString()) :
                                           (d.Table.Columns.Contains("Date30") ? (d["Date30"]?.ToString() ?? "") : ""),
                                  Date31 = d == availabilityRow ? (double.IsNaN(sums["Date31"]) ? "" : sums["Date31"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date31") ? occPercentages["Date31"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date31"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date31"].ToString()) :
                                           (d.Table.Columns.Contains("Date31") ? (d["Date31"]?.ToString() ?? "") : ""),
                                  Date32 = d == availabilityRow ? (double.IsNaN(sums["Date32"]) ? "" : sums["Date32"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date32") ? occPercentages["Date32"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date32"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date32"].ToString()) :
                                           (d.Table.Columns.Contains("Date32") ? (d["Date32"]?.ToString() ?? "") : ""),
                                  Date33 = d == availabilityRow ? (double.IsNaN(sums["Date33"]) ? "" : sums["Date33"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date33") ? occPercentages["Date33"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date33"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date33"].ToString()) :
                                           (d.Table.Columns.Contains("Date33") ? (d["Date33"]?.ToString() ?? "") : ""),
                                  Date34 = d == availabilityRow ? (double.IsNaN(sums["Date34"]) ? "" : sums["Date34"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date34") ? occPercentages["Date34"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date34"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date34"].ToString()) :
                                           (d.Table.Columns.Contains("Date34") ? (d["Date34"]?.ToString() ?? "") : ""),
                                  Date35 = d == availabilityRow ? (double.IsNaN(sums["Date35"]) ? "" : sums["Date35"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date35") ? occPercentages["Date35"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date35"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date35"].ToString()) :
                                           (d.Table.Columns.Contains("Date35") ? (d["Date35"]?.ToString() ?? "") : ""),
                                  Date36 = d == availabilityRow ? (double.IsNaN(sums["Date36"]) ? "" : sums["Date36"].ToString()) :
                                           d == occRow ? (occPercentages.ContainsKey("Date36") ? occPercentages["Date36"] : "") :
                                           zoneSumRows.Contains(d) && zoneSums.Count > 0 && zoneSumRows.IndexOf(d) < zoneSums.Count ? (zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date36"].ToString() == "NaN" ? "" : zoneSums[zoneSums.Keys.ElementAt(zoneSumRows.IndexOf(d))]["Date36"].ToString()) :
                                           (d.Table.Columns.Contains("Date36") ? (d["Date36"]?.ToString() ?? "") : "")
                              }).ToList();

                DataTable dataTable3 = _iHouseKeepingService.SelectAvailibilityColor(fromDate, toDate);

                return Json(new
                {
                    fromDate = fromDate.ToString("yyyy-MM-dd"),
                    toDate = toDate.ToString("yyyy-MM-dd"),
                    data = result
                });
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        private string[] getParaDate(DateTime fromDate, DateTime toDate)
        {
            string paraDate = "";
            string paraDateConvert = "";
            int dateIndex = 1;
            for (DateTime date = fromDate; date <= toDate; date += new TimeSpan(1, 0, 0, 0))
            {
                string strIndex = dateIndex.ToString();
                paraDateConvert += "'Date" + strIndex + "' = Convert(nvarchar,sum(isnull([" + date.Day.ToString() + date.Month.ToString() + "],0))),";
                paraDate += "[" + date.Day.ToString() + date.Month.ToString() + "],";
                dateIndex += 1;
            }

            paraDate = paraDate.Remove(paraDate.Length - 1);
            paraDateConvert = paraDateConvert.Remove(paraDateConvert.Length - 1);
            string[] result = new string[2];
            result[0] = paraDate;
            result[1] = paraDateConvert;
            return result;
        }

        #region RoomStatus
        [RequireFunction("rmg_RoomStatusGirdView")]
        public IActionResult RoomStatus()
        {
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;
            List<RoomModel> listroom = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindAll());
            ViewBag.RoomList = listroom;
            return PartialView();
        }

        [HttpPost]
        public IActionResult CheckLogStatus(List<int> id, DateTime fromDate, DateTime toDate, string username)
        {
            username = string.IsNullOrEmpty(username) ? "" : username;
            int idroom = id[0];
            RoomModel modelRoom = (RoomModel)RoomBO.Instance.FindByPrimaryKey(idroom);
            try
            {
                DataTable dataTable = _iHouseKeepingService.CheckLogStatus(modelRoom.RoomNo, fromDate, toDate, username);

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  RoomNo = !string.IsNullOrEmpty(d["RoomNo"].ToString()) ? d["RoomNo"].ToString() : "",
                                  OldValue = !string.IsNullOrEmpty(d["OldValue"].ToString()) ? d["OldValue"].ToString() : "",
                                  NewValue = !string.IsNullOrEmpty(d["NewValue"].ToString()) ? d["NewValue"].ToString() : "",
                                  UserName = !string.IsNullOrEmpty(d["UserName"].ToString()) ? d["UserName"].ToString() : "",
                                  Action = !string.IsNullOrEmpty(d["Action"].ToString()) ? d["Action"].ToString() : "",
                                  ComputerName = !string.IsNullOrEmpty(d["ComputerName"].ToString()) ? d["ComputerName"].ToString() : "",
                                  ChangeDate = !string.IsNullOrEmpty(d["ChangeDate"].ToString()) ? d["ChangeDate"].ToString() : ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpPost]
        public IActionResult UpdateRoomStatusPopup(int status, List<int> roomIds, int isFromTo, string loginName)
        {
            try
            {
                string hostName = Dns.GetHostName();
                List<UsersModel> list = PropertyUtils.ConvertToList<UsersModel>(
                    UsersBO.Instance.FindByAttribute("LoginName", loginName)
                );
                int userId = list.Count > 0 ? list[0].ID : 0;

                List<string> failedRooms = new List<string>();

                if (isFromTo == 0)
                {
                    foreach (var id in roomIds)
                    {
                        RoomModel modelRoom = (RoomModel)RoomBO.Instance.FindByPrimaryKey(id);
                        if (modelRoom == null)
                        {
                            failedRooms.Add($"Room ID {id} not found.");
                            continue;
                        }

                        InsertHistory(modelRoom.RoomNo, modelRoom.HKStatusID.ToString(), status.ToString(), DateTime.Now, hostName, "Manual", modelRoom.ID, "Room", loginName);

                        modelRoom.HKStatusID = status;
                        modelRoom.UpdateDate = DateTime.Now;
                        modelRoom.UserUpdateID = userId;

                        RoomBO.Instance.Update(modelRoom);
                    }
                }
                else
                {
                    if (roomIds.Count < 2)
                        return Json(new { success = false, message = "Missing From and To Room IDs." });

                    int fromId = roomIds[0];
                    int toId = roomIds[1];
                    int minId = Math.Min(fromId, toId);
                    int maxId = Math.Max(fromId, toId);

                    // Lấy tất cả phòng
                    List<RoomModel> allRooms = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindAll());

                    var selectedRooms = allRooms
                    .Where(r => int.Parse(r.RoomNo) >= minId && int.Parse(r.RoomNo) <= maxId)
                    .OrderBy(r => r.ID)
                    .ToList();


                    foreach (var modelRoom in selectedRooms)
                    {


                        InsertHistory(modelRoom.RoomNo, modelRoom.HKStatusID.ToString(), status.ToString(), DateTime.Now, hostName, "Manual", modelRoom.ID, "Room", loginName);

                        modelRoom.HKStatusID = status;
                        modelRoom.UpdateDate = DateTime.Now;
                        modelRoom.UserUpdateID = userId;

                        RoomBO.Instance.Update(modelRoom);
                    }
                }

                if (failedRooms.Count > 0)
                {
                    return Json(new { success = false, message = string.Join("\n", failedRooms) });
                }

                return Json(new { success = true, message = "Room status updated successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        [HttpPost]
        public IActionResult UpdateRoomStatus(List<int> ids, int status, string loginName)
        {
            try
            {
                string hostName = Dns.GetHostName();
                List<UsersModel> list = PropertyUtils.ConvertToList<UsersModel>(UsersBO.Instance.FindByAttribute("LoginName", loginName));
                int userId = list.Count > 0 ? list[0].ID : 0;

                List<string> failedRooms = new List<string>();

                foreach (var id in ids)
                {
                    RoomModel modelRoom = (RoomModel)RoomBO.Instance.FindByPrimaryKey(id);
                    if (modelRoom == null)
                    {
                        failedRooms.Add($"Room ID {id} not found.");
                        continue;
                    }

                    // Nếu phòng đang OOS hoặc OOO (giả định là status 5 hoặc 6)
                    if (modelRoom.HKStatusID == 5 || modelRoom.HKStatusID == 6)
                    {
                        failedRooms.Add($"Cannot change status for Out Of Order/Service room: {modelRoom.RoomNo}");
                        continue;
                    }

                    // Ghi lịch sử thay đổi
                    InsertHistory(modelRoom.RoomNo, modelRoom.HKStatusID.ToString(), status.ToString(), DateTime.Now, hostName, "Manual", modelRoom.ID, "Room", loginName);

                    modelRoom.HKStatusID = status;
                    modelRoom.UpdateDate = DateTime.Now;
                    modelRoom.UserUpdateID = userId;

                    RoomBO.Instance.Update(modelRoom);
                }

                if (failedRooms.Count > 0)
                {
                    return Json(new { success = false, message = string.Join("\n", failedRooms) });
                }

                return Json(new { success = true, message = "Room status updated successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }


        [HttpGet]
        public IActionResult RoomStatusData(int cleannon_room, int clean, int dirty, int pickup, int oocheck, int oscheck, int vacant, int occupied, int arrivals, int arrived, int stayover, int dayuse, int dueout, int departed, int notReserved, int departuredarr, string roomType, string zone, string roomFrom, string roomTo)
        {
            roomType = roomType ?? "";
            zone = zone ?? "";
            roomFrom = roomFrom ?? "";
            roomTo = roomTo ?? "";
            try
            {
                // Giống WinForms (frmHkpRoomStatus): @CurrentDate = business date, lọc theo RoomType/Zone/From-To room
                DateTime businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll())[0].BusinessDate;
                DataTable dataTable = _iHouseKeepingService.RoomStatusData(cleannon_room, clean, dirty, pickup, oocheck, oscheck, vacant, occupied, arrivals, arrived, stayover, dayuse, dueout, departed, notReserved, departuredarr, FormatIdList(roomType), FormatIdList(zone), roomFrom.Trim(), roomTo.Trim(), businessDate);

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  ID = !string.IsNullOrEmpty(d["ID"].ToString()) ? d["ID"].ToString() : "",
                                  RoomNumber = !string.IsNullOrEmpty(d["Room Number"].ToString()) ? d["Room Number"].ToString() : "",
                                  RoomType = !string.IsNullOrEmpty(d["Room Type"].ToString()) ? d["Room Type"].ToString() : "",
                                  RoomStatus = !string.IsNullOrEmpty(d["Room Status"].ToString()) ? d["Room Status"].ToString() : "",
                                  FOStatus = !string.IsNullOrEmpty(d["FO Status"].ToString()) ? d["FO Status"].ToString() : "",
                                  Floor = !string.IsNullOrEmpty(d["Floor"].ToString()) ? d["Floor"].ToString() : "",
                                  RoomClass = !string.IsNullOrEmpty(d["Room Class"].ToString()) ? d["Room Class"].ToString() : "",
                                  HKStatusID = !string.IsNullOrEmpty(d["HKStatusID"].ToString()) ? d["HKStatusID"].ToString() : "",
                                  ReservationStatus = !string.IsNullOrEmpty(d["Reservation Status"].ToString()) ? d["Reservation Status"].ToString() : "",
                                  Arrival = d["Arrival"] != DBNull.Value ? Convert.ToDateTime(d["Arrival"]).ToString("dd/MM/yyyy") : "",
                                  RoomName = !string.IsNullOrEmpty(d["RoomName"].ToString()) ? d["RoomName"].ToString() : ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }




        #endregion

        #region HouseStatus
        [RequireFunction("rmg_HouseStatus")]
        public IActionResult HouseStatus()
        {
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            return PartialView(); // mở dạng popup (openOnHome)
        }
        [HttpGet]
        public IActionResult HouseStatusData(DateTime datebunisess, string roomtype, string zone)
        {
            roomtype = string.IsNullOrEmpty(roomtype) ? "0" : roomtype;

            zone = string.IsNullOrEmpty(zone) ? "0" : zone;
            try
            {
                // Một lần gọi cho cả màn; số trong Tables[] là thứ tự result set của spRmgHouseStatus_v2
                DataSet data = _iHouseKeepingService.HouseStatus_v2(datebunisess, roomtype, zone);

                DataTable dataTable = data.Tables[0];

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  TotalPhysicalRoom = !string.IsNullOrEmpty(d["TotalPhysicalRoom"].ToString()) ? d["TotalPhysicalRoom"].ToString() : "",
                              }).ToList();

                DataTable dataTable1 = data.Tables[1];

                var result1 = (from d in dataTable1.AsEnumerable()
                               select new
                               {
                                   OutOfOrder = !string.IsNullOrEmpty(d["OutOfOrder"].ToString()) ? d["OutOfOrder"].ToString() : "",
                               }).ToList();

                DataTable dataTable2 = data.Tables[2];

                var result2 = (from d in dataTable2.AsEnumerable()
                               select new
                               {
                                   OutOfService = !string.IsNullOrEmpty(d["OutOfService"].ToString()) ? d["OutOfService"].ToString() : "",
                               }).ToList();

                DataTable dataTable3 = data.Tables[3];

                var result3 = (from d in dataTable3.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable4 = data.Tables[4];

                var result4 = (from d in dataTable4.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable5 = data.Tables[5];

                var result5 = (from d in dataTable5.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable6 = data.Tables[6];

                var result6 = (from d in dataTable6.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable7 = data.Tables[7];

                var result7 = (from d in dataTable7.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable8 = data.Tables[8];

                var result8 = (from d in dataTable8.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable9 = data.Tables[9];

                var result9 = (from d in dataTable9.AsEnumerable()
                               select new
                               {
                                   TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                   TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                               }).ToList();

                DataTable dataTable10 = data.Tables[10];

                var result10 = (from d in dataTable10.AsEnumerable()
                                select new
                                {
                                    TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                    TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                                }).ToList();

                DataTable dataTable11 = data.Tables[11];

                var result11 = (from d in dataTable11.AsEnumerable()
                                select new
                                {
                                    Vacant = !string.IsNullOrEmpty(d["Vacant"].ToString()) ? d["Vacant"].ToString() : "",
                                    occ = !string.IsNullOrEmpty(d["OCC"].ToString()) ? d["OCC"].ToString() : "",
                                }).ToList();


                DataTable dataTable12 = data.Tables[12];

                var result12 = (from d in dataTable12.AsEnumerable()
                                select new
                                {
                                    Vacant = !string.IsNullOrEmpty(d["Vacant"].ToString()) ? d["Vacant"].ToString() : "",
                                    occ = !string.IsNullOrEmpty(d["OCC"].ToString()) ? d["OCC"].ToString() : "",
                                }).ToList();

                DataTable dataTable13 = data.Tables[13];

                var result13 = (from d in dataTable13.AsEnumerable()
                                select new
                                {
                                    Vacant = !string.IsNullOrEmpty(d["Vacant"].ToString()) ? d["Vacant"].ToString() : "",
                                    occ = !string.IsNullOrEmpty(d["OCC"].ToString()) ? d["OCC"].ToString() : "",
                                }).ToList();

                DataTable dataTable14 = data.Tables[14];

                var result14 = (from d in dataTable14.AsEnumerable()
                                select new
                                {
                                    Vacant = !string.IsNullOrEmpty(d["Vacant"].ToString()) ? d["Vacant"].ToString() : "",
                                    occ = !string.IsNullOrEmpty(d["OCC"].ToString()) ? d["OCC"].ToString() : "",
                                }).ToList();

                DataTable dataTable15 = data.Tables[15];

                var result15 = (from d in dataTable15.AsEnumerable()
                                select new
                                {
                                    Vacant = !string.IsNullOrEmpty(d["Vacant"].ToString()) ? d["Vacant"].ToString() : "",
                                    occ = !string.IsNullOrEmpty(d["OCC"].ToString()) ? d["OCC"].ToString() : "",
                                }).ToList();

                DataTable dataTable16 = data.Tables[16];

                var result16 = (from d in dataTable16.AsEnumerable()
                                select new
                                {
                                    TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                    TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                                }).ToList();

                DataTable dataTable17 = data.Tables[17];

                var result17 = (from d in dataTable17.AsEnumerable()
                                select new
                                {
                                    TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                    TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                                }).ToList();

                DataTable dataTable18 = data.Tables[18];

                var result18 = (from d in dataTable18.AsEnumerable()
                                select new
                                {
                                    TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                    TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                                }).ToList();

                DataTable dataTable19 = data.Tables[19];

                var result19 = (from d in dataTable19.AsEnumerable()
                                select new
                                {
                                    TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                    TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",
                                }).ToList();

                DataTable dataTable20 = data.Tables[20];

                var result20 = (from d in dataTable20.AsEnumerable()
                                select new
                                {
                                    Amount = !string.IsNullOrEmpty(d["Amount"].ToString()) ? d["Amount"].ToString() : "",

                                }).ToList();


                DataTable dataTable21 = data.Tables[21];

                var result21 = (from d in dataTable21.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();


                DataTable dataTable22 = data.Tables[21];

                var result22 = (from d in dataTable22.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();

                DataTable dataTable23 = data.Tables[22];

                var result23 = (from d in dataTable23.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();

                DataTable dataTable24 = data.Tables[23];

                var result24 = (from d in dataTable24.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();


                DataTable dataTable25 = data.Tables[24];

                var result25 = (from d in dataTable25.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();


                DataTable dataTable26 = data.Tables[25];

                var result26 = (from d in dataTable26.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();

                DataTable dataTable27 = data.Tables[26];

                var result27 = (from d in dataTable27.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();


                DataTable dataTable28 = data.Tables[27];

                var result28 = (from d in dataTable28.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();


                DataTable dataTable29 = data.Tables[28];

                var result29 = (from d in dataTable29.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();
                DataTable dataTable30 = data.Tables[29];

                var result30 = (from d in dataTable30.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();

                DataTable dataTable31 = data.Tables[30];

                var result31 = (from d in dataTable31.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();

                DataTable dataTable32 = data.Tables[31];

                var result32 = (from d in dataTable32.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();


                DataTable dataTable33 = data.Tables[32];

                var result33 = (from d in dataTable33.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();
                DataTable dataTable34 = data.Tables[33];

                var result34 = (from d in dataTable34.AsEnumerable()
                                select new
                                {
                                    vip = !string.IsNullOrEmpty(d["vip"].ToString()) ? d["vip"].ToString() : "",

                                }).ToList();
                DataTable dataTable35 = data.Tables[34];

                var result35 = (from d in dataTable35.AsEnumerable()
                                select new
                                {
                                    TotalRooms = !string.IsNullOrEmpty(d["TotalRooms"].ToString()) ? d["TotalRooms"].ToString() : "",
                                    TotalPersons = !string.IsNullOrEmpty(d["TotalPersons"].ToString()) ? d["TotalPersons"].ToString() : "",

                                }).ToList();
                List<RoomModel> roomzone = RoomBO.GetRoomZone(roomtype, zone)
                                         .Where(r => r.ID != 0)
                                         .ToList();

                return Json(new
                {
                    TotalPhysicalRoom = result,
                    OutOfOrder = result1,
                    OutOfService = result2,
                    StayOver = result3,
                    DepartureExpected = result4,
                    DepartureActual = result5,
                    ArrivalExpected = result6,
                    ArrivalActual = result7,
                    ExtendedStay = result8,
                    EarlyDeparture = result9,
                    DayUseRoom = result10,

                    HKInspected = result11,
                    HKClean = result12,
                    HKDirty = result13,
                    HKOutOfOrder = result14,
                    HKOutOfService = result15,

                    EndOfDayGroupAndBlock = result16,
                    EndOfDayIndividual = result17,
                    EndOfDayCHU = result18,
                    EndOfDayMaxOccTonight = result19,
                    EndOfDayRoomRevenue = result20,

                    EndOfDayMaxOccTonightVIP = result21,
                    EndOfDayMaxOccTonightVIPCount = result22,
                    EndOfDayIndividualVIP = result23,
                    EndOfDayGroupAndBlockVIP = result24,
                    EndOfDayCHUVIP = result25,

                    DepartureExpectedVIP = result26,
                    StayOverVIP = result27,
                    DepartureActualVIP = result28,
                    ArrivalExpectedVIP = result29,
                    ArrivalActualVIP = result30,
                    ExtendedStayVIP = result31,
                    EarlyDepartureVIP = result32,
                    DayUseRoomVIP = result33,
                    WakeInRoomVIP = result34,

                    WalkInRoom = result35,
                    Roomzone = roomzone
                });



            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public IActionResult DataHSdetail(DateTime datebunisess, string roomtype, string zone, string inputId)
        {
            roomtype = string.IsNullOrEmpty(roomtype) ? "0" : roomtype;
            zone = string.IsNullOrEmpty(zone) ? "0" : zone;

            try
            {
                List<object> result = new List<object>();

                string DateOnly(DataRow d, string col)
                    => d.Field<DateTime?>(col)?.ToString("yyyy-MM-dd") ?? "";

                if (inputId == "outOfService")
                {
                    DataTable dt = _iHouseKeepingService.HouseStatusRoomDetail(datebunisess, roomtype, zone, "oos");
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Direction = d["Direction"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "outOfOrder")
                {
                    DataTable dt = _iHouseKeepingService.HouseStatusRoomDetail(datebunisess, roomtype, zone, "ooo");
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        FromDate = DateOnly(d, "From Date"),
                        ToDate = DateOnly(d, "To Date")
                    }).ToList<object>();
                }
                else if (inputId == "stayoverRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityStayOverDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "depExpectedRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityDepartureExpectedDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "actualRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityDepartureActualDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "arrivalExpectedRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityArrivalExpectedDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date"),
                        Adult = d["Adult"]?.ToString() ?? "",
                        Child = d["Child"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "arrivalActualRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityArrivalActualDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date"),
                        Adult = d["Adult"]?.ToString() ?? "",
                        Child = d["Child"]?.ToString() ?? "",
                        EmployeeCI = d["Employee CI"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "extendedStaysRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityExtendedStayDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date"),
                        Adult = d["Adult"]?.ToString() ?? "",
                        Child = d["Child"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "earlyDeparturesRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityEarlyDepartureDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "dayUseRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityDayUseRoomDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "walkinRoom")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityWalkInRoomDetail(datebunisess, roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "cleanVacant")
                {
                    DataTable dt = _iHouseKeepingService.StatusHKVacantCleanDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "cleanOccupied")
                {
                    DataTable dt = _iHouseKeepingService.StatusHKInspectedOCCDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "cleannonVacant")
                {
                    DataTable dt = _iHouseKeepingService.StatusHKVCNDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "cleannonOccupied")
                {
                    DataTable dt = _iHouseKeepingService.StatusHKCleanOCCDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "doeoutOccupied")
                {
                    DataTable dt = _iHouseKeepingService.StatusActivityDueOutDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        Guest = d["Guest"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        ReservationNumber = d["Reservation Number"]?.ToString() ?? "",
                        RoomNo = d["Room No"]?.ToString() ?? "",
                        ArrivalDate = DateOnly(d, "Arrival Date"),
                        DepartureDate = DateOnly(d, "Departure Date")
                    }).ToList<object>();
                }
                else if (inputId == "dirtyVacant")
                {
                    DataTable dt = _iHouseKeepingService.StatusHKVacantDirtyDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "dirtyOccupied")
                {
                    DataTable dt = _iHouseKeepingService.StatusHKDirtyOCCDetail(roomtype, zone);
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "outoforderVacant")
                {
                    DataTable dt = _iHouseKeepingService.HouseStatusRoomDetail(datebunisess, roomtype, zone, "ooo");
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "outofserviveVacant")
                {
                    DataTable dt = _iHouseKeepingService.HouseStatusRoomDetail(datebunisess, roomtype, zone, "oos-vacant");
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }
                else if (inputId == "outofserviveOccupied")
                {
                    DataTable dt = _iHouseKeepingService.HouseStatusRoomDetail(datebunisess, roomtype, zone, "oos-occupied");
                    result = dt.AsEnumerable().Select(d => new
                    {
                        RoomName = d["Room Name"]?.ToString() ?? "",
                        RoomType = d["Room Type"]?.ToString() ?? "",
                        Zone = d["Zone"]?.ToString() ?? ""
                    }).ToList<object>();
                }

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }


        #endregion  

        #region RoomPlan
        [RequireFunction("rmg_RoomPlan")]
        public IActionResult RoomPlan()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;
            List<RoomModel> listroom = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindAll());
            ViewBag.RoomList = listroom;
            List<FloorModel> listfloor = PropertyUtils.ConvertToList<FloorModel>(FloorBO.Instance.FindAll());
            ViewBag.FloorList = listfloor;
            //ViewBag.cboNationality = ListItemHelper.GetNationalityProvider();
            //ViewBag.cboTitle = ListItemHelper.GetTitleProvider();
            //ViewBag.cboCity = ListItemHelper.GetCityProvider();
            //ViewBag.cboVIP = ListItemHelper.GetVIPProvider();
            //ViewBag.cboMemberType = ListItemHelper.GetMemberTypeProvider();
            //ViewBag.cboProfileAgent = ListItemHelper.GetProfileAgentProvider();
            //ViewBag.cboProfileCompany = ListItemHelper.GetProfileCompanyProvider();
            //ViewBag.cboProfileContact = ListItemHelper.GetProfileContactProvider();
            //ViewBag.cboRoomType = ListItemHelper.GetRoomTyeProvider();
            //ViewBag.cboCurrency = ListItemHelper.GetCurrencyProvider();
            //ViewBag.cboPackage = ListItemHelper.GetPackagesProvider();
            //ViewBag.cboReason = ListItemHelper.GetReasonProvider();
            //ViewBag.cboReservationType = ListItemHelper.GetReservationTypeProvider();
            //ViewBag.cboSource = ListItemHelper.GetSourceProvider();
            //ViewBag.cboMarket = ListItemHelper.GetMarketProvider();
            //ViewBag.cboProfile = ListItemHelper.GetProfileProvider();
            //ViewBag.cboAllotmentType = ListItemHelper.GetAllotmentTypeProvider();
            //ViewBag.cboPersonInCharge = ListItemHelper.GetPersonInChargeProvider();
            //ViewBag.cboPaymentMethod = ListItemHelper.GetPaymentMethodProvider();
            //ViewBag.cboPromotion = ListItemHelper.GetPromotionProvider();
            //ViewBag.cboGroupPreferenceProvider = ListItemHelper.GetGroupPreferenceProvider();
            //ViewBag.cboTransportType = ListItemHelper.GetTransportTypeProvider();
            //ViewBag.cboItem = ListItemHelper.GetItemInventoryProvider();
            return View();
        }
        [HttpGet]
        public IActionResult RoomPlanData(DateTime fromDate, DateTime toDate, int orderbyroom, string owner)
        {
            owner = string.IsNullOrEmpty(owner) ? "" : owner;

            try
            {
                DataTable dataTable = _iHouseKeepingService.RoomPlanData(fromDate, toDate, orderbyroom, owner);

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  RoomNo = d["RoomNo"].ToString() ?? "",
                                  RoomID = d["RoomID"].ToString() ?? "",
                                  RoomTypeCode = d["RoomTypeCode"].ToString() ?? "",
                                  Status = d["Status"].ToString() ?? "",
                                  FOStatus = d["FOStatus"].ToString() ?? "",
                                  HKStatus = d["HKStatus"].ToString() ?? "",
                                  ZoneCode = d["ZoneCode"].ToString() ?? "",
                                  Smoking = d["Smoking"].ToString() ?? "",
                                  Floor = d["Floor"].ToString() ?? "",
                                  RoomNumber = d["RoomNumber"].ToString() ?? "",
                                  Comment = d["Comment"].ToString() ?? "",
                                  LastName = d["LastName"].ToString() ?? "",
                                  ArrivalDate = d["ArrivalDate"].ToString() ?? "",
                                  DepartureDate = d["DepartureDate"].ToString() ?? "",
                                  ConfirmationNo = d["ConfirmationNo"].ToString() ?? "",
                                  CreateDate = d["CreateDate"].ToString() ?? "",
                                  PaymentMethod = d["PaymentMethod"].ToString() ?? "",
                                  Agent = d["Agent"].ToString() ?? "",
                                  Company = d["Company"].ToString() ?? "",
                                  ShareRoomName = d["ShareRoomName"].ToString() ?? "",
                                  ReservationID = d["ReservationID"].ToString() ?? "",
                                  ReservationStatus = d["ReservationStatus"].ToString() ?? "",
                                  OOOID = d["OOOID"].ToString() ?? "",
                                  Code = d["Code"].ToString() ?? "",
                                  Description = d["Description"].ToString() ?? "",
                                  OOOStatus = d["OOOStatus"].ToString() ?? "",
                                  DisplaySequence = d["DisplaySequence"].ToString() ?? "",
                                  Type = d["Type"].ToString() ?? ""
                              }).ToList();


                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetRoomID(int ID)
        {
            try
            {
                RoomModel room = (RoomModel)RoomBO.Instance.FindByPrimaryKey(ID);
                return Json(room);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region FloorPlan
        [RequireFunction("rmg_FloorPlan")]
        public IActionResult FloorPlan()
        {

            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;

            List<FloorModel> listfloor = PropertyUtils.ConvertToList<FloorModel>(FloorBO.Instance.FindAll());
            ViewBag.FloorList = listfloor;

            List<BlockModel> listbl = PropertyUtils.ConvertToList<BlockModel>(BlockBO.Instance.FindAll());
            ViewBag.BlockList = listbl;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            return View();
        }

        [HttpGet]
        public IActionResult FloorPlanData(string block, string floor, string roomtype, string owner, string zone)
        {
            try
            {
                int maxRoomCount = 0;
                var tableData = new List<Dictionary<string, object>>();
                var statusCounts = new Dictionary<string, int>();

                // Lấy danh sách tầng
                List<FloorModel> listfloor = PropertyUtils.ConvertToList<FloorModel>(FloorBO.Instance.FindAll());

                // Lấy danh sách phòng và convert sang DataTable
                var roomcount = RoomBO.GetRoomCountPlan();
                DataTable dtTotalRoom = PropertyUtils.ConvertToDataTable(roomcount);

                // Tính toán các trạng thái phòng
                statusCounts["OCN"] = dtTotalRoom.Select("HKStatusID=0 AND FOStatus=1").Length;
                statusCounts["VCN"] = dtTotalRoom.Select("HKStatusID=1 AND FOStatus=1").Length;
                statusCounts["OOO"] = dtTotalRoom.Select("HKStatusID=5 AND HKFOStatus=FOStatus AND FOPerson=HKPersons").Length;
                statusCounts["OOS"] = dtTotalRoom.Select("HKStatusID=6 AND HKFOStatus=FOStatus AND FOPerson=HKPersons").Length;
                statusCounts["VD"] = dtTotalRoom.Select("HKStatusID=2 AND FOStatus=0").Length;
                statusCounts["VC"] = dtTotalRoom.Select("HKStatusID=4 AND FOStatus=0").Length;
                statusCounts["OD"] = dtTotalRoom.Select("HKStatusID=2 AND FOStatus=1").Length;
                statusCounts["OC"] = dtTotalRoom.Select("HKStatusID=4 AND FOStatus=1").Length;
                statusCounts["DISC"] = dtTotalRoom.Select("HKFOStatus <> FOStatus OR FOPerson <> HKPersons").Length;
                statusCounts["DO"] = dtTotalRoom.Select("HKStatusID=7").Length;
                statusCounts["TOTAL"] = statusCounts.Values.Sum();

                // Duyệt từng tầng
                foreach (var f in listfloor)
                {
                    var suffixes = (f.Name == "1") ? new[] { "-A" } : new[] { "-A", "-B" };

                    foreach (var suffix in suffixes)
                    {
                        var floorCode = f.Name + suffix;

                        // Lấy danh sách phòng theo tầng
                        var rooms = RoomBO.GetFloorPlan(block, suffix, floorCode, zone);
                        if (rooms == null) continue;

                        if (rooms.Count > maxRoomCount)
                            maxRoomCount = rooms.Count;

                        var row = new Dictionary<string, object>
                        {
                            ["Floor"] = floorCode
                        };

                        // Lọc room theo floor và roomtype nếu có
                        var filteredRooms = rooms
                            .Where(r =>
                                (string.IsNullOrEmpty(floor) || r.Floor == floor) &&
                                (string.IsNullOrEmpty(roomtype) || r.RoomTypeID.ToString() == roomtype))
                            .ToList();

                        for (int i = 0; i < maxRoomCount; i++)
                        {
                            if (i < filteredRooms.Count)
                            {
                                var r = filteredRooms[i];

                                row[(i + 1).ToString()] = new
                                {
                                    RoomNo = r.RoomNo,
                                    HKStatusID = r.HKStatusID,
                                    FOStatus = r.FOStatus,
                                    HKFOStatus = r.HKFOStatus,
                                    FOPerson = r.FOPerson,
                                    HKPersons = r.HKPersons,
                                    RoomType = r.RoomName
                                };
                            }
                            else
                            {
                                row[(i + 1).ToString()] = null;
                            }
                        }

                        tableData.Add(row);
                    }
                }

                return Json(new
                {
                    MaxRoomCount = maxRoomCount,
                    Data = tableData,
                    StatusCounts = statusCounts
                });
            }
            catch (Exception ex)
            {
                return Json(new { Error = ex.Message });
            }
        }
        #endregion

        #region AttendantPoint
        [RequireFunction("hkp_AttendantPoint")]
        public IActionResult AttendantPoint()
        {

            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpAttendantList = listatt;
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            return PartialView();
        }

        [HttpGet]
        public IActionResult AttendantPointData(DateTime fromDate, DateTime toDate, string attendant)
        {
            attendant = attendant ?? "";
            try
            {
                var attendantPointData = hkpAttendantPointBO.GethkpAttendantPoint(fromDate, toDate, attendant);
                DataTable dtattendantPoint = PropertyUtils.ConvertToDataTable(attendantPointData);

                var result = (from d in dtattendantPoint.AsEnumerable()
                              select new
                              {
                                  ID = !string.IsNullOrEmpty(d["ID"].ToString()) ? d["ID"].ToString() : "",
                                  AttendantDate = d["AttendantDate"] == DBNull.Value ? "" : Convert.ToDateTime(d["AttendantDate"]).ToString("yyyy-MM-dd"),
                                  AttendantID = d["AttendantID"]?.ToString() ?? "",
                                  Points = d["Points"]?.ToString() ?? "",
                                  CreatedBy = d["CreatedBy"]?.ToString() ?? "",
                                  CreatedDate = d["CreatedDate"] == DBNull.Value ? "" : Convert.ToDateTime(d["CreatedDate"]).ToString("yyyy-MM-dd"),
                                  UpdatedBy = d["UpdatedBy"]?.ToString() ?? "",
                                  UpdatedDate = d["UpdatedDate"] == DBNull.Value ? "" : Convert.ToDateTime(d["UpdatedDate"]).ToString("yyyy-MM-dd"),
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public IActionResult DeleteAttendantPoint(string ID)
        {
            try
            {

                hkpAttendantPointBO.Instance.Delete(Convert.ToInt32(ID));



                return Json(new { success = true, message = "AttendantPoint delete successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        [HttpPost]
        public IActionResult UpdateAttendantPoint(string ID, DateTime? Date, int AttendantID, int Point = 0)
        {
            try
            {
                var loginName = HttpContext.Session.GetString("LoginName");
                if (string.IsNullOrWhiteSpace(loginName))
                    return Json(new { success = false, message = "Your session has expired. Please sign in again." });
                if (AttendantID <= 0) return Json(new { success = false, message = "AttendantID is required." });
                DateTime BusinessDate = TextUtils.GetBussinessDateTime();
                var updatedAt = DateTime.Now;
                hkpAttendantPointModel modelH = new hkpAttendantPointModel
                {
                    AttendantDate = Date ?? BusinessDate,
                    AttendantID = AttendantID,
                    Points = Point,
                    CreatedBy = loginName,
                    CreatedDate = updatedAt,
                    UpdatedBy = loginName,
                    UpdatedDate = updatedAt,

                };

                if (string.IsNullOrEmpty(ID))
                {
                    hkpAttendantPointBO.Instance.Insert(modelH);
                }
                else
                {
                    hkpAttendantPointModel modelhkpAtten = (hkpAttendantPointModel)hkpAttendantPointBO.Instance.FindByPrimaryKey(Convert.ToInt32(ID));


                    modelhkpAtten.AttendantDate = Date ?? BusinessDate;
                    modelhkpAtten.UpdatedBy = loginName;
                    modelhkpAtten.UpdatedDate = updatedAt;
                    modelhkpAtten.Points = Point;
                    modelhkpAtten.AttendantID = AttendantID;
                    hkpAttendantPointBO.Instance.Update(modelhkpAtten);
                }



                return Json(new { success = true, message = "AttendantPoint insert successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        #endregion

        #region TaskSheetStatus
        [RequireFunction("hkp_TaskSheetStatus")]
        public IActionResult TaskSheetStatus()
        {

            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpAttendantList = listatt;
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            return PartialView();
        }

        [HttpGet]
        public IActionResult TaskSheetStatusData(DateTime fromDate, DateTime toDate, string attendant, string room, string zone)
        {
            attendant = attendant ?? "";
            room = room ?? "";
            zone = zone ?? "";

            try
            {
                attendant = FormatIdList(attendant);
                zone = FormatIdList(zone);
                DataTable dataTable = _iHouseKeepingService.TaskSheetStatusData(fromDate, toDate, attendant, room, zone);

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  colIndex = d["colIndex"]?.ToString() ?? "",
                                  RoomNo = d["RoomNo"]?.ToString() ?? "",
                                  RoomType = d["RoomType"]?.ToString() ?? "",
                                  hkstatusID = d["HKStatusID"]?.ToString() ?? "",
                                  fostatus = d["FOStatus"]?.ToString() ?? "",
                                  Attendant = d["Attendant"]?.ToString() ?? "",
                                  TaskDate = d["TaskDate"] != DBNull.Value ? Convert.ToDateTime(d["TaskDate"]) : (DateTime?)null,
                                  TimeIn = d["TimeIn"]?.ToString() ?? "",
                                  TimeOut = d["TimeOut"]?.ToString() ?? "",
                                  TasksheetID = d["TasksheetID"]?.ToString() ?? "",
                                  AttendantID = d["AttendantID"]?.ToString() ?? "",
                                  Complete = d["Complete"]?.ToString() ?? "",
                                  Rooms = d["Rooms"]?.ToString() ?? "",
                                  Credits = d["Credits"]?.ToString() ?? ""

                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region MakeupServiceRoom

        public IActionResult MakeupServiceRoom()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;

            List<hkpSectionModel> listsshkp = PropertyUtils.ConvertToList<hkpSectionModel>(hkpSectionBO.Instance.FindAll());
            ViewBag.hkpSectionList = listsshkp;

            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;

            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpAttendantList = listatt;

            List<hkpFacilityTaskModel> listhkpft = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(hkpFacilityTaskBO.Instance.FindAll());
            ViewBag.hkpFacilityTaskList = listhkpft;

            return View();
        }

        // Turndown Management (popup, mở từ menu Make up Service Room; nút T.sheet mở màn TurndownTasksheet)
        public IActionResult TurndownManagement()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            ViewBag.ZoneList = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.hkpSectionList = PropertyUtils.ConvertToList<hkpSectionModel>(hkpSectionBO.Instance.FindAll());
            ViewBag.RoomTypeList = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.hkpAttendantList = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpFacilityTaskList = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(hkpFacilityTaskBO.Instance.FindAll());
            return PartialView();
        }

        [HttpPost]
        public IActionResult AutoMakeupServiceRoom(DateTime taskdateauto, string taskcodeauto, string attendantauto, string maxcreditauto, string userName, string roomIDs)
        {
            taskcodeauto = taskcodeauto ?? "";
            attendantauto = attendantauto ?? "";
            maxcreditauto = maxcreditauto ?? "";
            userName = userName ?? "";
            roomIDs = roomIDs ?? "";
            string[] _pSectionID = attendantauto
                .Split(',', StringSplitOptions.RemoveEmptyEntries)
                .Select(x => x.Trim())
                .ToArray();

            // Lấy toàn bộ danh sách Attendant từ DB
            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(
                hkpAttendantBO.Instance.FindAll()
            );

            // ✅ Lấy SectionID theo AttendantID trong _pSectionID
            var sectionIDs = listatt
                .Where(a => _pSectionID.Contains(a.ID.ToString()))
                .Select(a => a.SectionID)
                .Distinct()
                .ToList();
            var sectionIDsArray = sectionIDs.Select(x => x.ToString()).ToArray();

            SplitSection(sectionIDsArray);
            roomIDs = GetSplitString(roomIDs);
            string _ListSection = "";
            _ListSection = GetSplitString(_ListSection);
            try
            {
                DataTable Source = _iHouseKeepingService.AutoMakeupServiceRoom(roomIDs, _ListSection);
                if (Source.Rows.Count == 0)
                {
                    return Json(new { success = false, message = "Please choose attendant other" });
                }
                int[] _AttendantID = null;

                if (!string.IsNullOrEmpty(attendantauto))
                {
                    _AttendantID = attendantauto
                        .Split(',')                // tách thành ["1","2","3"]
                        .Select(x => int.Parse(x)) // convert sang int
                        .ToArray();                // ra int[]
                }
                if (_AttendantID == null)
                {
                    _SectionID = Section(Source, ref _ListSection);
                    _AttendantID = GetAttendant(ref attendantauto);
                }

                #region 2.Process Attendant by Section
                for (int i = 0; i < _SectionID.Length; i++)
                {
                    ProcessSourceAutoMakeupServiceRoom(Source, int.Parse(_SectionID[i].ToString()), attendantauto, taskdateauto, userName, taskcodeauto, maxcreditauto);
                }
                #endregion
                return Json(new { success = true, message = "Successfully" });
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public IActionResult ViewTurnDown(string roomTypead, string sectionAd, string zoneAd, string fromRoom, string toRoom, string HKStatusID, string ReservationStatus, string arrived, string turndownStatus)
        {
            roomTypead = roomTypead ?? "";
            sectionAd = sectionAd ?? "";
            zoneAd = zoneAd ?? "";
            fromRoom = fromRoom ?? "";
            toRoom = toRoom ?? "";
            arrived = arrived ?? "";
            try
            {
                HKStatusID = FormatIdList(HKStatusID);
                ReservationStatus = FormatIdList(ReservationStatus);
                turndownStatus = FormatIdList(turndownStatus);
                roomTypead = FormatIdList(roomTypead);
                sectionAd = FormatIdList(sectionAd);
                zoneAd = FormatIdList(zoneAd);
                DataTable dataTable = _iHouseKeepingService.ViewTurnDown(roomTypead, sectionAd, zoneAd, fromRoom, toRoom, HKStatusID, ReservationStatus, arrived, turndownStatus);
                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  Check = d["Check"]?.ToString() ?? "",
                                  RoomNo = d["RoomNo"]?.ToString() ?? "",
                                  RoomType = d["RoomType"]?.ToString() ?? "",
                                  hkstatusID = d["HKStatusID"]?.ToString() ?? "",
                                  VIP = d["VIP"]?.ToString() ?? "",
                                  Nationanity = d["Nationanity"]?.ToString() ?? "",
                                  GuestName = d["GuestName"]?.ToString() ?? "",
                                  Status = d["Status"]?.ToString() ?? "",
                                  TurndownStatus = d["TurndownStatus"]?.ToString() ?? "",
                                  ReservationID = d["ReservationID"]?.ToString() ?? "",
                                  RoomID = d["RoomID"]?.ToString() ?? "",
                                  Color = d["Color"]?.ToString() ?? ""
                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }



        #endregion

        #region RoomAttendentDailyWorksheet
        [RequireFunction("hkp_RoomAttendentDailyWorksheet")]
        public IActionResult RoomAttendentDailyWorksheet(bool isPopup = false, string tasksheetnew = null)
        {
            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpAttendantList = listatt;

            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;

            List<hkpTaskSheetModel> listhkpts = PropertyUtils
                .ConvertToList<hkpTaskSheetModel>(hkpTaskSheetBO.Instance.FindAll())
                .Where(x => x.TaskSheetDate.Date == businessDateModel[0].BusinessDate.Date)
                .ToList();
            ViewBag.hkpTaskSheetList = listhkpts;
            ViewBag.ZoneList = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());

            if (isPopup)
            {
                ViewBag.TaskSheetNew = tasksheetnew;
                return PartialView("RoomAttendentDailyWorksheet");
            }

            return PartialView();
        }
        [HttpGet]
        public IActionResult RoomAttendentDailyWorksheetData(DateTime fromDate, string attendant, string tasksheet, string roomStatus, string zone)
        {

            attendant = attendant ?? "";
            tasksheet = tasksheet ?? "";
            roomStatus = roomStatus ?? "";

            try
            {

                attendant = FormatIdList(attendant);
                tasksheet = FormatIdList(tasksheet);
                roomStatus = FormatIdList(roomStatus);
                List<hkpFacilityCodeModel> listhkpcode = PropertyUtils.ConvertToList<hkpFacilityCodeModel>(hkpFacilityCodeBO.Instance.FindAll());
                string facilityCode = string.Join(",", listhkpcode.Where(x => !string.IsNullOrEmpty(x.Code)).OrderBy(x => x.Code).Select(x => x.Code));

                DataTable dataTable = _iHouseKeepingService.RoomAttendentDailyWorksheetData(fromDate, attendant, tasksheet, roomStatus, facilityCode);

                // Lọc theo Zone (SP không có tham số zone nên lọc theo RoomNo thuộc zone đã chọn)
                HashSet<string> zoneRooms = null;
                if (!string.IsNullOrWhiteSpace(zone))
                {
                    var zoneIds = zone.Split(',', StringSplitOptions.RemoveEmptyEntries)
                                      .Select(x => int.TryParse(x.Trim(), out var zid) ? zid : -1)
                                      .ToHashSet();
                    zoneRooms = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindAll())
                                      .Where(r => zoneIds.Contains(r.ZoneID))
                                      .Select(r => (r.RoomNo ?? "").Trim())
                                      .ToHashSet();
                }
                var result = (from d in dataTable.AsEnumerable()
                              where zoneRooms == null || zoneRooms.Contains((d["RoomNo"]?.ToString() ?? "").Trim())
                              select new
                              {
                                  colIndex = d["colIndex"]?.ToString() ?? "",
                                  TasksheetNo = d["TasksheetNo"]?.ToString() ?? "",
                                  RoomNo = d["RoomNo"]?.ToString() ?? "",
                                  RoomType = d["RoomType"]?.ToString() ?? "",
                                  Credits = d["Credits"]?.ToString() ?? "",
                                  FacilityTask = d["FacilityTask"]?.ToString() ?? "",
                                  hkstatusID_color = d["HKStatusID"]?.ToString() ?? "",
                                  TimeIn = d["TimeIn"]?.ToString() ?? "",
                                  TimeOut = d["TimeOut"]?.ToString() ?? "",
                                  FOStatus = d["FOStatus"]?.ToString() ?? "",
                                  Description = d["Description"]?.ToString() ?? "",
                                  Attendant = d["Attendant"]?.ToString() ?? "",
                                  AttendantID = d["AttendantID"]?.ToString() ?? "",
                                  TasksheetID = d["TasksheetID"]?.ToString() ?? "",
                                  TasksheetDetailID = d["TasksheetDetailID"]?.ToString() ?? "",
                                  ReservationID = d["ReservationID"]?.ToString() ?? "",
                                  Color = d["Color"]?.ToString() ?? "",
                                  RoomID = d["RoomID"]?.ToString() ?? "",
                                  Complete = d["Complete"]?.ToString() ?? "",
                                  ID = d["ID"]?.ToString() ?? "",
                                  AM = d["AM"]?.ToString() ?? "",
                                  BM = d["BM"]?.ToString() ?? "",
                                  BR = d["BR"]?.ToString() ?? "",
                                  BT = d["BT"]?.ToString() ?? "",
                                  Chocolate = d["Chocolate"]?.ToString() ?? "",
                                  FT = d["FT"]?.ToString() ?? "",
                                  HT = d["HT"]?.ToString() ?? "",
                                  MW = d["MW"]?.ToString() ?? "",
                                  SL = d["SL"]?.ToString() ?? "",
                                  TB = d["TB"]?.ToString() ?? "",
                                  TR = d["TR"]?.ToString() ?? "",
                                  YK = d["YK"]?.ToString() ?? ""
                              }).ToList();

                DataTable dataTable2 = _iHouseKeepingService.TurndownTasksheet(fromDate, attendant, roomStatus);
                // Lấy toàn bộ TaskSheet của ngày fromDate (bỏ lọc theo tham số attendant)
                var taskSheetList = PropertyUtils.ConvertToList<hkpTaskSheetModel>(
        hkpTaskSheetBO.Instance.FindByAttribute("TasksheetDate", fromDate.ToString("yyyy-MM-dd"))
    ).Where(x => x.TaskSheetDate.Date == fromDate.Date)
     .ToList();

                // Map dữ liệu result2 kèm TaskSheetNo theo AttendantID của từng dòng
                var result2 = (from d in dataTable2.AsEnumerable()
                               where zoneRooms == null || zoneRooms.Contains((d["RoomNo"]?.ToString() ?? "").Trim())
                               let attendantIdStr = Convert.ToString(d["AttendantID"]) ?? ""
                               let attendantIdInt = int.TryParse(attendantIdStr, out var tempId) ? tempId : 0
                               let taskSheetNo = taskSheetList.FirstOrDefault(ts => ts.AttendantID == attendantIdInt).TaskSheetNo
                               select new
                               {
                                   TaskDate = d["TaskDate"]?.ToString() ?? "",
                                   RoomNo = d["RoomNo"]?.ToString() ?? "",
                                   RoomType = d["RoomType"]?.ToString() ?? "",
                                   HKStatusID = d["HKStatusID"]?.ToString() ?? "",
                                   FOStatus = d["FOStatus"]?.ToString() ?? "",
                                   Credits = d["Credits"]?.ToString() ?? "",
                                   Section = d["Section"]?.ToString() ?? "",
                                   TurndownStatus = d["TurndownStatus"]?.ToString() ?? "",
                                   FacilityTask = d["FacilityTask"]?.ToString() ?? "",
                                   Attendant = d["Attendant"]?.ToString() ?? "",
                                   AttendantID = attendantIdStr,
                                   TaskSheetNo = taskSheetNo,
                                   RoomStatusID = d["RoomStatusID"]?.ToString() ?? "",
                                   TimeIn = d["TimeIn"]?.ToString() ?? "",
                                   TimeOut = d["TimeOut"]?.ToString() ?? "",
                                   LastName = d["LastName"]?.ToString() ?? "",
                                   ArrivalDate = d["ArrivalDate"]?.ToString() ?? "",
                                   DepartureDate = d["DepartureDate"]?.ToString() ?? "",
                                   Status = d["Status"]?.ToString() ?? "",
                                   VIP = d["VIP"]?.ToString() ?? "",
                                   Adult = d["Adult"]?.ToString() ?? "",
                                   Child = d["Child"]?.ToString() ?? "",
                                   ArrivalTime = d["ArrivalTime"]?.ToString() ?? "",
                                   TasksheetID = d["TasksheetID"]?.ToString() ?? "",
                                   Specials = d["Specials"]?.ToString() ?? ""
                               }).ToList();

                return Json(new
                {
                    result1 = result,
                    result2 = result2
                });

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        #endregion

        #region  TurndownTasksheet
        public IActionResult TurndownTasksheet()
        {
            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpAttendantList = listatt;

            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;



            return PartialView();
        }

        // Report của Turndown Tasksheet (spRptTurndownTasksheet) - nút Report
        [HttpGet]
        public IActionResult TurndownTasksheetReportData(DateTime fromDate, string attendant, string roomStatus)
        {
            try
            {
                attendant = FormatIdList(attendant ?? "");
                roomStatus = FormatIdList(roomStatus ?? "");

                DataTable dt = _iHouseKeepingService.TurndownTasksheet(fromDate, attendant, roomStatus);
                var taskSheetList = PropertyUtils.ConvertToList<hkpTaskSheetModel>(
                        hkpTaskSheetBO.Instance.FindByAttribute("TasksheetDate", fromDate.ToString("yyyy-MM-dd"))
                    ).Where(x => x.TaskSheetDate.Date == fromDate.Date).ToList();

                string Str(DataRow d, string col) => dt.Columns.Contains(col) && d[col] != DBNull.Value ? d[col].ToString() : "";

                var result = (from d in dt.AsEnumerable()
                              let attendantIdStr = Str(d, "AttendantID")
                              let attendantIdInt = int.TryParse(attendantIdStr, out var tempId) ? tempId : 0
                              select new
                              {
                                  TaskDate = Str(d, "TaskDate"),
                                  RoomNo = Str(d, "RoomNo"),
                                  RoomType = Str(d, "RoomType"),
                                  HKStatusID = Str(d, "HKStatusID"),
                                  FOStatus = Str(d, "FOStatus"),
                                  Credits = Str(d, "Credits"),
                                  Section = Str(d, "Section"),
                                  TurndownStatus = Str(d, "TurndownStatus"),
                                  FacilityTask = Str(d, "FacilityTask"),
                                  Attendant = Str(d, "Attendant"),
                                  AttendantID = attendantIdStr,
                                  TaskSheetNo = taskSheetList.Where(ts => ts.AttendantID == attendantIdInt).Select(ts => ts.TaskSheetNo).FirstOrDefault(),
                                  TimeIn = Str(d, "TimeIn"),
                                  TimeOut = Str(d, "TimeOut"),
                                  LastName = Str(d, "LastName"),
                                  ArrivalDate = Str(d, "ArrivalDate"),
                                  DepartureDate = Str(d, "DepartureDate"),
                                  Status = Str(d, "Status"),
                                  VIP = Str(d, "VIP"),
                                  Adult = Str(d, "Adult"),
                                  Child = Str(d, "Child"),
                                  ArrivalTime = Str(d, "ArrivalTime"),
                                  Specials = Str(d, "Specials")
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return StatusCode(500, ex.Message);
            }
        }

        [HttpGet]
        public IActionResult TurndownTasksheetData(DateTime fromDate, string attendant, string IsDueOut, string roomStatus)
        {
            attendant = attendant ?? "";
            roomStatus = roomStatus ?? "";
            IsDueOut = IsDueOut ?? "";
            attendant = FormatIdList(attendant);
            roomStatus = FormatIdList(roomStatus);

            try
            {
                DataTable dataTable = _iHouseKeepingService.TurndownTasksheetData(fromDate, attendant, IsDueOut, roomStatus);

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  TasksheetNo = d["TasksheetNo"]?.ToString() ?? "",
                                  RoomNo = d["RoomNo"]?.ToString() ?? "",
                                  RoomType = d["RoomType"]?.ToString() ?? "",
                                  Credits = d["Credits"]?.ToString() ?? "",
                                  FacilityTask = d["FacilityTask"]?.ToString() ?? "",
                                  hkstatusID_color = d["HKStatusID"]?.ToString() ?? "",
                                  FOStatus = d["FOStatus"]?.ToString() ?? "",
                                  Attendant = d["Attendant"]?.ToString() ?? "",
                                  AttendantID = d["AttendantID"]?.ToString() ?? "",
                                  TasksheetID = d["TasksheetID"]?.ToString() ?? "",
                                  ReservationID = d["ReservationID"]?.ToString() ?? "",
                                  Color = d["Color"]?.ToString() ?? "",
                                  TimeIn = d["TimeIn"]?.ToString() ?? "",
                                  TimeOut = d["TimeOut"]?.ToString() ?? "",
                                  RoomID = d["RoomID"]?.ToString() ?? "",
                                  Description = d["Description"]?.ToString() ?? "",
                                  TasksheetDetailID = d["TasksheetDetailID"]?.ToString() ?? ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }



        #endregion

        // Xóa 1 dòng facility của tasksheet (nút Delete trong màn Tasksheet Detail - giống frmTurndownTasksheetDetail)
        [HttpPost]
        public IActionResult DeleteTasksheetFacility(int id)
        {
            try
            {
                if (id <= 0)
                    return Json(new { success = false, message = "Facility ID not found." });

                hkpTaskSheetFacilityBO.Instance.Delete(id);
                return Json(new { success = true, message = "Facility code deleted successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        #region Turndown Tasksheet - Add facility / Change status (frmTurndownFacilityCode, frmTurndownChangeStatus)
        // Danh sách Facility Category (cột trái của popup Add)
        [HttpGet]
        public IActionResult TurndownFacilityCategories(string name)
        {
            try
            {
                string where = string.IsNullOrWhiteSpace(name) ? "" : " WHERE Name LIKE N'%" + name.Trim().Replace("'", "''") + "%'";
                DataTable dt = TextUtils.Select("SELECT ID AS FacilityCategoryID, Code, Name FROM dbo.hkpFacilityCategory WITH (NOLOCK)" + where);
                return Json(dt.AsEnumerable().Select(r => new
                {
                    facilityCategoryID = r["FacilityCategoryID"],
                    code = r["Code"]?.ToString(),
                    name = r["Name"]?.ToString()
                }).ToList());
            }
            catch (Exception ex)
            {
                return StatusCode(500, new { error = ex.Message });
            }
        }

        // Danh sách Facility Code theo category
        [HttpGet]
        public IActionResult TurndownFacilityCodes(int categoryId, string name)
        {
            try
            {
                string where = string.IsNullOrWhiteSpace(name) ? "" : " AND Description LIKE N'%" + name.Trim().Replace("'", "''") + "%'";
                DataTable dt = TextUtils.Select("SELECT ID AS FacilityID, Code, Description FROM dbo.hkpFacilityCode WITH (NOLOCK) WHERE FacilityCategoryID = " + categoryId + where);
                return Json(dt.AsEnumerable().Select(r => new
                {
                    facilityID = r["FacilityID"],
                    code = r["Code"]?.ToString(),
                    description = r["Description"]?.ToString()
                }).ToList());
            }
            catch (Exception ex)
            {
                return StatusCode(500, new { error = ex.Message });
            }
        }

        // OK trong popup Add: thêm các facility vào từng TasksheetDetail đã chọn
        [HttpPost]
        public IActionResult TurndownAddFacility(string tasksheetDetailIds, string facilityIds, string quantities)
        {
            ProcessTransactions pt = null;
            try
            {
                var detailIds = (tasksheetDetailIds ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries).Select(x => int.Parse(x.Trim())).Where(x => x > 0).ToList();
                var facIds = (facilityIds ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries).Select(x => int.Parse(x.Trim())).ToList();
                var qtys = (quantities ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries).Select(x => int.Parse(x.Trim())).ToList();

                if (detailIds.Count == 0)
                    return Json(new { success = false, message = "Task sheet not exits to add facility." });
                if (facIds.Count == 0 || facIds.Count != qtys.Count)
                    return Json(new { success = false, message = "Please add facility to grid Facility Detail." });

                string user = HttpContext.Session.GetString("LoginName") ?? "System";
                DateTime now = TextUtils.GetSystemDate();

                pt = new ProcessTransactions();
                pt.OpenConnection();
                pt.BeginTransaction();
                for (int i = 0; i < facIds.Count; i++)
                {
                    foreach (int detailId in detailIds)
                    {
                        var m = new hkpTaskSheetFacilityModel
                        {
                            FacilityCodeID = facIds[i],
                            Quantity = qtys[i],
                            TaskSheetDetailID = detailId,
                            CreatedBy = user,
                            UpdatedBy = user,
                            CreatedDate = now,
                            UpdatedDate = now
                        };
                        pt.Insert(m);
                    }
                }
                pt.CommitTransaction();
                return Json(new { success = true, message = "Facility added to task sheet successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
            finally
            {
                pt?.CloseConnection();
            }
        }

        // OK trong popup Change: đổi Room Status và/hoặc Time In/Out (giống frmTurndownChangeStatus)
        [HttpPost]
        public IActionResult TurndownChangeStatus(string roomNos, string roomIds, string oldStatuses, bool changeStatus, int hkStatusId,
                                                  bool changeTime, bool changeTimeIn, string timeIn, bool changeTimeOut, string timeOut)
        {
            ProcessTransactions pt = null;
            try
            {
                var rooms = (roomNos ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries).Select(x => x.Trim()).Where(x => x != "").ToList();
                var ids = (roomIds ?? "").Split(',', StringSplitOptions.RemoveEmptyEntries).Select(x => int.Parse(x.Trim())).ToList();
                var olds = (oldStatuses ?? "").Split('|').ToList();
                if (rooms.Count == 0)
                    return Json(new { success = false, message = "Please select a row first!" });

                var timeRx = new System.Text.RegularExpressions.Regex(@"^([01]\d|2[0-3]):[0-5]\d$");
                if (changeTime && changeTimeIn && !timeRx.IsMatch(timeIn ?? ""))
                    return Json(new { success = false, message = "Format time not correct. Please format time by 24 hour" });
                if (changeTime && changeTimeOut && !timeRx.IsMatch(timeOut ?? ""))
                    return Json(new { success = false, message = "Format time not correct. Please format time by 24 hour" });
                if (changeStatus && (hkStatusId < 1 || hkStatusId > 4))
                    return Json(new { success = false, message = "Invalid room status." });

                DateTime busDate = ((BusinessDateModel)PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll())[0]).BusinessDate;
                string roomList = string.Join(",", rooms.Select(r => "N'" + r.Replace("'", "''") + "'"));
                string[] statusNames = { "Clean Non - Checked", "Dirty", "Pickup", "Clean" };
                string user = HttpContext.Session.GetString("LoginName") ?? "System";

                pt = new ProcessTransactions();
                pt.OpenConnection();
                pt.BeginTransaction();
                if (changeStatus)
                {
                    pt.ExcuteSQL("UPDATE dbo.Room SET HKStatusID = " + hkStatusId + " WHERE RoomNo IN (" + roomList + ")");
                }
                if (changeTime)
                {
                    string sub = "WHERE ID IN (SELECT a.ID FROM dbo.hkpTasksheetDetail a WITH (NOLOCK), dbo.hkpTasksheet b WITH (NOLOCK) " +
                                 "WHERE a.TasksheetID = b.ID AND a.RoomNo IN (" + roomList + ") AND DATEDIFF(day,b.TasksheetDate,'" + busDate.ToString("yyyy/MM/dd") + "') = 0)";
                    if (changeTimeIn)
                        pt.ExcuteSQL("UPDATE dbo.hkpTasksheetDetail SET TimeIn = '" + timeIn + "' " + sub);
                    if (changeTimeOut)
                        pt.ExcuteSQL("UPDATE dbo.hkpTasksheetDetail SET TimeOut = '" + timeOut + "' " + sub);
                }
                pt.CommitTransaction();

                // Lịch sử đổi trạng thái phòng
                if (changeStatus)
                {
                    for (int i = 0; i < rooms.Count && i < ids.Count; i++)
                        InsertHistory(rooms[i], i < olds.Count ? olds[i] : "", statusNames[hkStatusId - 1], busDate, TextUtils.GetHostName(), "Manual", ids[i], "Room", user);
                }
                return Json(new { success = true, message = "Changed successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
            finally
            {
                pt?.CloseConnection();
            }
        }
        #endregion

        [HttpGet]
        public IActionResult TasksheetDetailByRoom(string roomNo)
        {
            try
            {
                DataTable dt = _iHouseKeepingService.TasksheetDetailSearchByRoom(GetSplitString((roomNo ?? "").Trim()));
                var rows = dt.AsEnumerable().Select(r => dt.Columns.Cast<DataColumn>()
                    .ToDictionary(c => char.ToLowerInvariant(c.ColumnName[0]) + c.ColumnName.Substring(1), c => r[c] == DBNull.Value ? null : r[c])).ToList();
                return Json(rows);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        #region  TaskAssignment
        [RequireFunction("hkp_TaskAssignment")]
        public IActionResult TaskAssignment()
        {

            List<hkpFacilityTaskModel> listhkpft = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(hkpFacilityTaskBO.Instance.FindAll());
            ViewBag.hkpFacilityTaskList = listhkpft;
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.BusinessDate = businessDateModel[0].BusinessDate;
            List<hkpTaskSheetModel> listhkpts = PropertyUtils
              .ConvertToList<hkpTaskSheetModel>(hkpTaskSheetBO.Instance.FindAll())
              .Where(x => x.TaskSheetDate.Date == businessDateModel[0].BusinessDate.Date)
              .ToList();
            ViewBag.hkpTaskSheetList = listhkpts;

            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;

            List<hkpSectionModel> listsshkp = PropertyUtils.ConvertToList<hkpSectionModel>(hkpSectionBO.Instance.FindAll());
            ViewBag.hkpSectionList = listsshkp;
            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
            ViewBag.hkpAttendantList = listatt;
            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;

            List<FloorModel> listfloor = PropertyUtils.ConvertToList<FloorModel>(FloorBO.Instance.FindAll());
            ViewBag.FloorList = listfloor;
            return PartialView(); // mở dạng popup trên màn đang đứng (openTaskAssignment)
        }

        [HttpGet]
        public IActionResult TaskAssignmentData(DateTime fromDate, string tasksheet, string zone)
        {
            tasksheet = tasksheet ?? "";
            zone = zone ?? "";
            if (string.IsNullOrWhiteSpace(zone))
            {
                List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());

                // Ghép các zone theo định dạng: HT'',''DM'',''A1'',''A2
                zone = string.Join("','", listzo.Select(z => z.Code));
            }
            try
            {
                DataTable dataTable = _iHouseKeepingService.TaskAssignmentData(fromDate, tasksheet, zone);

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  TaskDate = d["TaskDate"].ToString() ?? "",
                                  TaskSheetNo = d["TaskSheetNo"].ToString() ?? "",
                                  Section = d["Section"].ToString() ?? "",
                                  Credits = d["Credits"].ToString() ?? "",
                                  Rooms = d["Rooms"].ToString() ?? "",
                                  CompletedOn = d["CompletedOn"].ToString() ?? "",
                                  Status = d["Status"].ToString() ?? "",
                                  TaskInstructions = d["TaskInstructions"].ToString() ?? "",
                                  ID = d["ID"].ToString() ?? "",
                                  FacilityTaskID = d["FacilityTaskID"].ToString() ?? "",
                                  Attendant = d["Attendant"].ToString() ?? "",
                                  Employee = d["Employee"].ToString() ?? "",
                                  TaskCode = d["TaskCode"].ToString() ?? ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public IActionResult TaskSheetReport(DateTime fromDatere, DateTime toDatere, string taskcodeexpan, string attendantrepop, string tasksheetpopre, string reportstyle, string dueoutonly)
        {
            taskcodeexpan = taskcodeexpan ?? "";
            attendantrepop = attendantrepop ?? "";
            tasksheetpopre = tasksheetpopre ?? "";
            reportstyle = reportstyle ?? "";
            dueoutonly = dueoutonly ?? "";
            try
            {
                DataTable dataTable = new DataTable();

                if (reportstyle == "1")
                {
                    dataTable = _iHouseKeepingService.RoomAttendantDailyWorkSheet(fromDatere, toDatere, taskcodeexpan, attendantrepop, tasksheetpopre, dueoutonly);
                    var result = (from d in dataTable.AsEnumerable()
                                  select new
                                  {
                                      RoomNo = d["Room No."]?.ToString() ?? "",
                                      RoomType = d["Room Type"]?.ToString() ?? "",
                                      VC = d["VC"]?.ToString() ?? "",
                                      OD = d["OD"]?.ToString() ?? "",
                                      DO = d["DO"]?.ToString() ?? "",
                                      VD = d["VD"]?.ToString() ?? "",
                                      OOO = d["OOO"]?.ToString() ?? "",
                                      OOS = d["OOS"]?.ToString() ?? "",
                                      IN = d["IN"]?.ToString() ?? "",
                                      OUT = d["OUT"]?.ToString() ?? "",
                                      Status = d["Status"]?.ToString() ?? "",
                                      MW = d["MW"]?.ToString() ?? "",
                                      BR = d["BR"]?.ToString() ?? "",
                                      YK = d["YK"]?.ToString() ?? "",
                                      SL = d["SL"]?.ToString() ?? "",
                                      BT = d["BT"]?.ToString() ?? "",
                                      FT = d["FT"]?.ToString() ?? "",
                                      TB = d["TB"]?.ToString() ?? "",
                                      TR = d["TR"]?.ToString() ?? "",
                                      HT = d["HT"]?.ToString() ?? "",
                                      BM = d["BM"]?.ToString() ?? "",
                                      AM = d["AM"]?.ToString() ?? "",
                                      Chocolate = d["Chocolate"]?.ToString() ?? "",
                                      Note = d["Note"]?.ToString() ?? "",
                                      TaskSheetDate = d["TaskSheetDate"] is DateTime sheetDate ? sheetDate.ToString("yyyy-MM-dd") : "",
                                      AttendantID = d["AttendantID"]?.ToString() ?? "",
                                      TaskSheetNo = d["TaskSheetNo"]?.ToString() ?? "",
                                      EmployeeName = d["EmployeeName"]?.ToString() ?? "",
                                      MainGuestNationality = d["MainGuestNationality"]?.ToString() ?? "",
                                      Special = d["Special"]?.ToString() ?? "",
                                      ItemInventory = d["ItemInventory"]?.ToString() ?? ""
                                  }).ToList();
                    return Json(result);
                }
                else if (reportstyle == "2")
                {
                    dataTable = _iHouseKeepingService.RAWorkSheet(fromDatere, toDatere, taskcodeexpan, attendantrepop, tasksheetpopre, dueoutonly);
                    var result = (from d in dataTable.AsEnumerable()
                                  select new
                                  {
                                      RoomNo = d["Room No."]?.ToString() ?? "",
                                      RoomStatus = d["Room Status"]?.ToString() ?? "",
                                      IN = d["IN"]?.ToString() ?? "",
                                      OUT = d["OUT"]?.ToString() ?? "",
                                      StatusChange = d["Status Change"]?.ToString() ?? "",
                                      Choco = d["Choco."]?.ToString() ?? "",
                                      EB = d["EB"]?.ToString() ?? "",
                                      VIP = d["VIP"]?.ToString() ?? "",
                                      Bath = d["Bath"]?.ToString() ?? "",
                                      Hand = d["Hand"]?.ToString() ?? "",
                                      Face = d["Face"]?.ToString() ?? "",
                                      Mat = d["Mat"]?.ToString() ?? "",
                                      Remarks = d["Remarks"]?.ToString() ?? "",
                                      TaskSheetDate = d["TaskSheetDate"]?.ToString() ?? "",
                                      AttendantID = d["AttendantID"]?.ToString() ?? "",
                                      TaskSheetNo = d["TaskSheetNo"]?.ToString() ?? "",
                                      EmployeeName = d["EmployeeName"]?.ToString() ?? ""
                                  }).ToList();
                    return Json(result);
                }
                else if (reportstyle == "3")
                {
                    dataTable = _iHouseKeepingService.SupChecklistFloor(fromDatere, toDatere, taskcodeexpan, attendantrepop, tasksheetpopre, dueoutonly);
                    var result = (from d in dataTable.AsEnumerable()
                                  select new
                                  {
                                      RoomNo = d["Room No."]?.ToString() ?? "",
                                      RoomStatus = d["Room Status"]?.ToString() ?? "",
                                      TimeIn = d["TimeIn"]?.ToString() ?? "",
                                      TimeOut = d["TimeOut"]?.ToString() ?? "",
                                      StatusChange = d["Status Change"]?.ToString() ?? "",
                                      Note = d["Note"]?.ToString() ?? "",
                                      Floor = d["Floor"]?.ToString() ?? "",
                                      Country = d["Country"]?.ToString() ?? "",
                                      Specials = d["Specials"]?.ToString() ?? "",
                                      RoomType = d["RoomType"]?.ToString() ?? "",
                                      ItemInventory = d["ItemInventory"]?.ToString() ?? ""
                                  }).ToList();
                    return Json(result);
                }

                return Json("");
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public IActionResult SaveTaskSheetDetail(string taskcodenew, string attendantnew, DateTime businessDate, string userName)
        {
            if (!ModelState.IsValid || businessDate == default)
                return BadRequest(new { message = "A valid business date is required." });
            if (string.IsNullOrWhiteSpace(taskcodenew))
                return BadRequest(new { message = "Please select a task code." });
            if (!int.TryParse(attendantnew, out int attendantId) || attendantId <= 0)
                return BadRequest(new { message = "Please select an attendant." });

            try
            {
                businessDate = businessDate.Date;
                taskcodenew = taskcodenew ?? "";
                attendantnew = attendantnew ?? "";
                List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());
                var filteredList = listatt.Where(x => x.ID == attendantId).ToList();
                if (filteredList.Count == 0)
                    return BadRequest(new { message = "The selected attendant no longer exists." });
                hkpSectionModel hkpss = (hkpSectionModel)hkpSectionBO.Instance.FindByPrimaryKey(filteredList[0].SectionID);
                if (hkpss == null || hkpss.ID <= 0)
                    return BadRequest(new { message = "The selected attendant has no valid section." });

                List<hkpFacilityTaskModel> listTasks = new List<hkpFacilityTaskModel>();

                var taskCodeList = taskcodenew.Split(',')
                                              .Where(x => !string.IsNullOrWhiteSpace(x))
                                              .Select(x => Convert.ToInt32(x.Trim()))
                                              .ToList();

                foreach (var code in taskCodeList)
                {
                    var jkpFt = (hkpFacilityTaskModel)hkpFacilityTaskBO.Instance.FindByPrimaryKey(code);
                    if (jkpFt != null)
                    {
                        listTasks.Add(jkpFt);
                    }
                }

                // Tạo chuỗi ngăn cách bởi dấu phẩy, ví dụ: "C,F,T"
                string result = string.Join(",", listTasks.Select(t => t.Code));

                List<hkpTaskSheetModel> listats = PropertyUtils.ConvertToList<hkpTaskSheetModel>(hkpTaskSheetBO.Instance.FindAll());

                var filteredListts = listats
                .Where(x => x.TaskSheetDate.Date == businessDate)
                .ToList();

                // Lấy số lớn nhất (nếu có)
                int maxTaskSheetNo = filteredListts.Any()
                    ? filteredListts.Max(x => x.TaskSheetNo)
                    : 0;


                // (Tuỳ chọn) Tạo mã mới tiếp theo
                int newTaskSheetNo = maxTaskSheetNo + 1;
                hkpTaskSheetModel modelts = new hkpTaskSheetModel
                {
                    TaskSheetDate = businessDate,
                    TaskSheetNote = "",
                    Status = false,
                    CreatedBy = userName,
                    CreatedDate = DateTime.Now,
                    SessionID = hkpss.ID.ToString(),
                    SessionName = hkpss.Code,
                    FacilityTaskID = taskcodenew,
                    FacilityTask = result,
                    TaskSheetNo = newTaskSheetNo,
                    AttendantID = attendantId,
                    UpdateBy = userName,
                    UpdateDate = DateTime.Now,
                };
                int tasksheetno = (int)hkpTaskSheetBO.Instance.Insert(modelts);

                var savedTaskSheet = (hkpTaskSheetModel)hkpTaskSheetBO.Instance.FindByPrimaryKey(tasksheetno);

                return Json(savedTaskSheet.TaskSheetNo);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to create housekeeping task sheet.");
                return StatusCode(500, new { message = "Failed to save the task sheet." });
            }
        }
        [HttpGet]
        public IActionResult ExpandedTaskSheet(string zoneexpan, string taskcodeExpanded, string hkpSectionExpanded)
        {
            zoneexpan = zoneexpan ?? "";
            taskcodeExpanded = taskcodeExpanded ?? "";
            hkpSectionExpanded = hkpSectionExpanded ?? "";
            try
            {
                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                int maxRows = -1;
                int bestPage = -1;
                DataTable bestDataTable = null;
                DateTime businessDate = businessDateModel[0].BusinessDate;

                // Iterate through pages -1, 0, 1
                DataTable combinedDataTable = new DataTable();
                bool isFirst = true;

                foreach (int page in new int[] { -1, 0, 1 })
                {
                    DataTable dataTable = _iHouseKeepingService.HKPGetTaskSheets(businessDate, page, zoneexpan, taskcodeExpanded, hkpSectionExpanded);

                    if (dataTable != null && dataTable.Rows.Count > 0)
                    {
                        if (isFirst)
                        {
                            combinedDataTable = dataTable.Copy();
                            isFirst = false;
                        }
                        else
                        {
                            combinedDataTable.Merge(dataTable, false, MissingSchemaAction.Add);
                        }
                    }
                }

                if (combinedDataTable.Rows.Count == 0)
                {
                    bestDataTable = combinedDataTable;
                }
                else
                {
                    var uniqueRows = combinedDataTable.AsEnumerable()
                        .GroupBy(row => row["ID"])
                        .Select(g => g.First())
                        .OrderBy(row =>
                        {
                            var idVal = row["ID"];
                            return idVal == DBNull.Value ? int.MinValue : Convert.ToInt32(idVal);
                        })
                        .ToList();

                    bestDataTable = combinedDataTable.Clone();
                    foreach (var row in uniqueRows)
                    {
                        bestDataTable.ImportRow(row);
                    }
                }

                // Tiếp tục phần chuyển đổi result...
                var result = (from d in bestDataTable.AsEnumerable()
                              select new
                              {
                                  ID = d["ID"]?.ToString() ?? "",
                                  TaskSheetNo = d["TaskSheetNo"]?.ToString() ?? ""
                              }).ToList();

                string status = "'DO,OOO,VC,VCN,OD,VD,OCN,OC'"; // Loại bỏ dấu nháy thừa
                status = GetSplitString(status);

                // Tạo danh sách để lưu kết quả turndown dưới dạng DTO
                List<List<object>> turndownResults = new List<List<object>>();
                foreach (var item in result)
                {
                    string taskid = item.ID;
                    DataTable turndownDataTable = _iHouseKeepingService.HKPTurndownTaskSheetGrid(taskid, status);

                    // Chuyển đổi turndownDataTable thành danh sách DTO
                    var turndownRows = (from row in turndownDataTable.AsEnumerable()
                                        select new
                                        {
                                            TaskSheetID = row["TaskSheetID"]?.ToString() ?? "",
                                            TaskSheetDetailID = row["TaskSheetDetailID"]?.ToString() ?? "",
                                            RoomStatus = row["RoomStatus"]?.ToString() ?? "",
                                            RoomNo = row["RoomNo"]?.ToString() ?? "",
                                            Credit = row["Credit"] != DBNull.Value ? Convert.ToDecimal(row["Credit"]).ToString() : "0",
                                            TaskSheetNo = row["TaskSheetNo"]?.ToString() ?? "",
                                            EmployeeName = row["EmployeeName"]?.ToString() ?? "",
                                            TurndownStatus = row["TurndownStatus"]?.ToString() ?? ""
                                        }).ToList();
                    turndownResults.Add(turndownRows.Cast<object>().ToList());
                }

                return Json(turndownResults);
            }
            catch (Exception ex)
            {

                return StatusCode(500, new { error = ex.Message });
            }
        }
        [HttpPost]
        public IActionResult MoveTaskSheetDetails(string selectedRows, int targetTaskSheetData)
        {
            selectedRows = selectedRows ?? "";


            try
            {
                var ids = selectedRows.Split(',')
                                      .Where(x => !string.IsNullOrWhiteSpace(x))
                                      .Select(id => int.Parse(id))
                                      .ToList();

                foreach (var id in ids)
                {
                    // Tìm record theo từng id
                    hkpTaskSheetDetailModel jkpFt = (hkpTaskSheetDetailModel)hkpTaskSheetDetailBO.Instance.FindByPrimaryKey(id);

                    if (jkpFt != null)
                    {
                        // Gán TaskSheetID mới
                        jkpFt.TaskSheetID = targetTaskSheetData;

                        // Cập nhật record
                        hkpTaskSheetDetailBO.Instance.Update(jkpFt);
                    }
                }

                return Json(new { success = true, message = "TasksheetDetails Update successfully" });
            }
            catch (Exception ex)
            {
                return StatusCode(500, new { error = ex.Message });
            }
        }

        [HttpPost]
        public IActionResult CreateNewTaskSheet(string taskDetailIDs, int targetTaskSheetData)
        {
            taskDetailIDs = taskDetailIDs ?? "";


            try
            {
                hkpTaskSheetModel oldTSM = (hkpTaskSheetModel)hkpTaskSheetBO.Instance.FindByPrimaryKey(targetTaskSheetData);

                List<hkpTaskSheetModel> listats = PropertyUtils.ConvertToList<hkpTaskSheetModel>(hkpTaskSheetBO.Instance.FindAll());

                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                DateTime businessDate = businessDateModel[0].BusinessDate;
                var filteredListts = listats
                .Where(x => x.TaskSheetDate.Date == businessDate)
                .ToList();

                // Lấy số lớn nhất (nếu có)
                int maxTaskSheetNo = filteredListts.Any()
                    ? filteredListts.Max(x => x.TaskSheetNo)
                    : 0;


                // (Tuỳ chọn) Tạo mã mới tiếp theo
                int newTaskSheetNo = maxTaskSheetNo + 1;
                hkpTaskSheetModel model = new hkpTaskSheetModel();
                model.Status = false;
                model.TaskSheetDate = businessDate;
                model.TaskSheetNo = newTaskSheetNo;
                model.AttendantID = oldTSM.AttendantID;
                model.FacilityTaskID = oldTSM.FacilityTaskID;
                model.FacilityTask = oldTSM.FacilityTask;
                model.FacilityInstructions = oldTSM.FacilityInstructions;
                model.SessionID = oldTSM.SessionID;
                model.SessionName = oldTSM.SessionName;
                model.CreatedBy = oldTSM.CreatedBy;
                model.CreatedDate = DateTime.Now;
                model.UpdateBy = oldTSM.CreatedBy;
                model.UpdateDate = DateTime.Now;
                model.ID = (int)hkpTaskSheetBO.Instance.Insert(model);




                var ids = taskDetailIDs.Split(',')
                                      .Where(x => !string.IsNullOrWhiteSpace(x))
                                      .Select(id => int.Parse(id))
                                      .ToList();

                foreach (var id in ids)
                {
                    // Tìm record theo từng id
                    hkpTaskSheetDetailModel jkpFt = (hkpTaskSheetDetailModel)hkpTaskSheetDetailBO.Instance.FindByPrimaryKey(id);

                    if (jkpFt != null)
                    {
                        // Gán TaskSheetID mới
                        jkpFt.TaskSheetID = model.ID;

                        // Cập nhật record
                        hkpTaskSheetDetailBO.Instance.Update(jkpFt);
                    }
                }

                return Json(new { success = true, message = "Tasksheet Insert  successfully" });


            }
            catch (Exception ex)
            {
                return StatusCode(500, new { error = ex.Message });
            }
        }

        [HttpPost]
        public IActionResult SaveRoomTaskSheetDetail(string roomturndown, DateTime taskdate, string tasksheetroom, string taskcodenewroom, string maxcredit, string descriptiontc, string userName)
        {
            try
            {
                // Bước 1: Tách danh sách task code thành danh sách object
                var taskCodeList = taskcodenewroom.Split(',')
                                        .Where(x => !string.IsNullOrWhiteSpace(x))
                                        .Select(x => Convert.ToInt32(x.Trim()))
                                        .ToList();

                List<hkpFacilityTaskModel> listTasks = new List<hkpFacilityTaskModel>();
                foreach (var code in taskCodeList)
                {
                    var jkpFt = (hkpFacilityTaskModel)hkpFacilityTaskBO.Instance.FindByPrimaryKey(code);
                    if (jkpFt != null)
                    {
                        listTasks.Add(jkpFt);
                    }
                }

                // Ghép các mã task lại thành chuỗi, ví dụ: "C,F,T"
                string result = string.Join(",", listTasks.Select(t => t.Code));

                // Bước 2: Tách danh sách room ID
                var roomIdList = roomturndown.Split(',')
                                        .Where(x => !string.IsNullOrWhiteSpace(x))
                                        .Select(x => Convert.ToInt32(x.Trim()))
                                        .ToList();
                List<hkpTaskSheetModel> listhkpts = PropertyUtils
             .ConvertToList<hkpTaskSheetModel>(hkpTaskSheetBO.Instance.FindAll())
             .Where(x => x.TaskSheetNo == Convert.ToInt32(tasksheetroom)
                      && x.TaskSheetDate.Date == taskdate)
             .ToList();
                // Bước 3: Lặp qua từng room ID và insert bản ghi
                foreach (var roomId in roomIdList)
                {
                    var room = (RoomModel)RoomBO.Instance.FindByPrimaryKey(roomId);
                    hkpTaskSheetDetailModel modelts = new hkpTaskSheetDetailModel
                    {
                        TaskSheetID = listhkpts[0].ID,
                        CreatedBy = userName,
                        UpdatedBy = userName,
                        UpdatedDate = DateTime.Now,
                        CreatedDate = DateTime.Now,
                        IsCompleted = false,
                        Status = 0,
                        TimeIn = "",
                        FacilityTaskID = taskcodenewroom,
                        FacilityTask = result,
                        TaskNote = descriptiontc,
                        Credit = Convert.ToInt32(maxcredit),
                        RoomNo = room.RoomNo,
                        RoomType = room.RoomTypeCode,
                        HKStatusID = room.HKStatusID,
                        FOStatus = room.FOStatus,

                    };

                    hkpTaskSheetDetailBO.Instance.Insert(modelts);
                }
                //DataTable dataTable = _iHouseKeepingService.TasksheetDetailsSearch(listhkpts[0].ID);
                //var result2 = (from d in dataTable.AsEnumerable()
                //              select new
                //              {
                //                  Room = d["Room"]?.ToString() ?? "",
                //                  RoomType = d["RoomType"]?.ToString() ?? "",
                //                  Credits = d["Credits"]?.ToString() ?? "",
                //                  Section = d["Section"]?.ToString() ?? "",
                //                  Floor = d["Floor"]?.ToString() ?? "",
                //                  hkstatusID = d["_HKStatusID"]?.ToString() ?? "",
                //                  TimeIn = d["TimeIn"]?.ToString() ?? "",
                //                  TimeOut = d["TimeOut"]?.ToString() ?? "",
                //                  TaskNote = d["TaskNote"]?.ToString() ?? "",
                //                  TaskCode = d["TaskCode"]?.ToString() ?? "",
                //                  Status = d["Status"]?.ToString() ?? "",
                //                  CompletedStatus = d["CompletedStatus"]?.ToString() ?? "",
                //                  ID = d["ID"]?.ToString() ?? "",
                //                  TasksheetID = d["TasksheetID"]?.ToString() ?? "",
                //                  AttendantID = d["AttendantID"]?.ToString() ?? "",
                //                  flag = d["flag"]?.ToString() ?? "",
                //                  HKStatusID = d["HKStatusID"]?.ToString() ?? "",
                //                  FOStatus = d["FOStatus"]?.ToString() ?? ""
                //              }).ToList()

                return Json(new { success = true, message = "TasksheetDetails insert successfully.", taskSheetID = listhkpts[0].ID });
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public IActionResult ViewTaskDetailGrid(int id)
        {
            try
            {
                DataTable dataTable = _iHouseKeepingService.TasksheetDetailsSearch(id);
                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  Room = d["Room"]?.ToString() ?? "",
                                  RoomType = d["RoomType"]?.ToString() ?? "",
                                  Credits = d["Credits"]?.ToString() ?? "",
                                  Section = d["Section"]?.ToString() ?? "",
                                  Floor = d["Floor"]?.ToString() ?? "",
                                  HKStatusID_Internal = d["_HKStatusID"]?.ToString() ?? "",
                                  TimeIn = d["TimeIn"]?.ToString() ?? "",
                                  TimeOut = d["TimeOut"]?.ToString() ?? "",
                                  TaskNote = d["TaskNote"]?.ToString() ?? "",
                                  TaskCode = d["TaskCode"]?.ToString() ?? "",
                                  Status = d["Status"]?.ToString() ?? "",
                                  CompletedStatus = d["CompletedStatus"]?.ToString() ?? "",
                                  ID = d["ID"]?.ToString() ?? "",
                                  TasksheetID = d["TasksheetID"]?.ToString() ?? "",
                                  AttendantID = d["AttendantID"]?.ToString() ?? "",
                                  flag = d["flag"]?.ToString() ?? "",
                                  HKStatusID = d["HKStatusID"]?.ToString() ?? "",
                                  FOStatus = d["FOStatus"]?.ToString() ?? ""
                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }


        #endregion

        #region GuestServiceStatus
        [RequireFunction("hkp_GuestServiceStatus")]
        public IActionResult GuestServiceStatus()
        {
            List<RoomModel> listroom = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindAll());

            // Lọc FOStatus = 1 và sắp xếp theo RoomNo
            var filteredRoomList = listroom
                .Where(r => r.FOStatus == 1)
                .OrderBy(r => r.RoomNo)
                .ToList();
            List<FloorModel> listfloor = PropertyUtils.ConvertToList<FloorModel>(FloorBO.Instance.FindAll());
            ViewBag.RoomList = filteredRoomList;
            ViewBag.FloorList = listfloor;

            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            return PartialView();
        }
        [HttpGet]
        public IActionResult GuestServiceStatusData(int servicestatsu, string room, string roomStatus, string zone)
        {
            try
            {
                DataTable dataTable = _iHouseKeepingService.GuestServiceStatusData(servicestatsu, room, roomStatus, zone);

                // Đọc cột an toàn: thiếu cột trong kết quả SP thì trả rỗng thay vì lỗi cả request
                string Str(DataRow d, string col) =>
                    dataTable.Columns.Contains(col) && d[col] != DBNull.Value ? d[col].ToString() : "";
                DateTime? Dt(DataRow d, string col) =>
                    dataTable.Columns.Contains(col) && d[col] != DBNull.Value ? Convert.ToDateTime(d[col]) : (DateTime?)null;

                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  ID = Str(d, "ID"),
                                  Check = Str(d, "Check"),
                                  RoomNo = Str(d, "RoomNo"),
                                  RoomTypeCode = Str(d, "RoomTypeCode"),
                                  hkstatus = Str(d, "HKStatus"),
                                  fostatus = Str(d, "FOStatus"),
                                  GuestServiceStatus = Str(d, "GuestServiceStatus"),

                                  Floor = Str(d, "Floor"),
                                  ReservationStatus = Str(d, "ReservationStatus"),
                                  ResvID = Str(d, "ResvID"),
                                  CreatedBy = Str(d, "CreatedBy"),
                                  CreatedDate = Dt(d, "CreatedDate"),
                                  UpdatedBy = Str(d, "UpdatedBy"),
                                  UpdatedDate = Dt(d, "UpdatedDate"),
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return StatusCode(500, ex.Message);
            }
        }
        [HttpPost]
        public IActionResult EditGuestService(List<RoomModel> ids, int servicestatus)
        {
            try
            {


                foreach (var id in ids)
                {
                    RoomModel modelRoom = (RoomModel)RoomBO.Instance.FindByPrimaryKey(id.ID);
                    modelRoom.GuestServiceStatus = servicestatus;
                    modelRoom.TurndownStatus = servicestatus;


                    RoomBO.Instance.Update(modelRoom);
                }


                return Json(new { success = true, message = "Room status updated successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        #endregion

        private IActionResult ProcessSourceAutoMakeupServiceRoom(DataTable Source, int _secID, string attendantauto, DateTime taskdateauto, string userName, string taskcodeauto, string maxcreditauto)
        {
            var getdetailts = hkpAttendantBO.GethkpAttendantProcessSource(_secID, GetSplitString(attendantauto));
            DataTable dt = PropertyUtils.ConvertToDataTable(getdetailts);
            //  DataTable dt = TextUtils.Select("SELECT DISTINCT ID FROM dbo.hkpAttendant WITH (NOLOCK) WHERE SectionID = " + _secID + " AND ID IN ('" + ClassReservation.GetSplitString(_ListAttendant) + "') ");
            if (dt.Rows.Count > 0)
            {
                int _NoOfRoom = 0;
                decimal _pRoom = 0;
                DataTable dtTemp = null;
                GetDataTable_By(Source, _secID.ToString(), ref dtTemp);
                _pRoom = Convert.ToDecimal(dtTemp.Rows.Count.ToString()) / Convert.ToDecimal(dt.Rows.Count.ToString());
                _NoOfRoom = Convert.ToInt32(_pRoom);
                //_NoOfRoom = dtTemp.Rows.Count / dt.Rows.Count;
                int[] _TaskCode = null;
                if (!string.IsNullOrWhiteSpace(taskcodeauto))
                {
                    _TaskCode = taskcodeauto
                        .Split(',', StringSplitOptions.RemoveEmptyEntries)
                        .Select(id => int.TryParse(id, out int val) ? val : 0)
                        .Where(val => val > 0)
                        .ToArray();
                }

                // Lấy danh sách tất cả FacilityTask
                List<hkpFacilityTaskModel> listhkpft = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(
                    hkpFacilityTaskBO.Instance.FindAll()
                );

                // Lọc lấy Instructions và nối thành chuỗi
                string instructionsList = "";
                if (_TaskCode != null && _TaskCode.Length > 0)
                {
                    instructionsList = string.Join(", ",
                        listhkpft
                            .Where(t => _TaskCode.Contains(t.ID)) // hoặc TaskCode nếu model có
                            .Select(t => t.Instructions)
                            .Where(s => !string.IsNullOrWhiteSpace(s))
                    );
                }
                string codeList = "";
                if (_TaskCode != null && _TaskCode.Length > 0)
                {
                    codeList = string.Join(", ",
                        listhkpft
                            .Where(t => _TaskCode.Contains(t.ID)) // lọc theo ID
                            .Select(t => t.Code) // lấy Code
                            .Where(s => !string.IsNullOrWhiteSpace(s))
                    );
                }
                #region 4.Model
                hkpTaskSheetModel mTS = new hkpTaskSheetModel();
                mTS.TaskSheetDate = taskdateauto;
                //mTS.TaskSheetNote = txtDescription.Text.Trim();
                mTS.Status = false;
                mTS.CreatedBy = mTS.UpdateBy = userName;
                mTS.CreatedDate = mTS.UpdateDate = DateTime.Now;
                mTS.SessionID = _secID.ToString();
                if (_secID > 0)
                {
                    hkpSectionModel mSec = (hkpSectionModel)hkpSectionBO.Instance.FindByPrimaryKey(_secID);
                    if (mSec != null)
                        mTS.SessionName = mSec.Code;
                }
                mTS.FacilityTaskID = taskcodeauto;
                mTS.FacilityTask = codeList;
                mTS.FacilityInstructions = instructionsList;

                hkpTaskSheetDetailModel mTSD = new hkpTaskSheetDetailModel();
                mTSD.CreatedBy = mTSD.UpdatedBy = userName;
                mTSD.CreatedDate = mTSD.UpdatedDate = DateTime.Now;
                mTSD.IsCompleted = false;
                mTSD.Status = 0;
                //mTSD.TaskNote = txtDescription.Text.Trim();
                mTSD.TimeIn = "";
                mTSD.TimeOut = "";
                mTSD.FacilityTaskID = taskcodeauto;
                mTSD.FacilityTask = codeList;
                mTSD.Credit = Convert.ToDecimal(maxcreditauto);
                mTSD.CompletedStatus = "";
                #endregion

                //Mở conn
                ProcessTransactions pt = new ProcessTransactions();
                pt.OpenConnection();
                pt.BeginTransaction();
                try
                {
                    for (int i = 0; i < dt.Rows.Count; i++)
                    {
                        if (i == dtTemp.Rows.Count)
                            break;
                        //Insert to hkpTasksheet
                        mTS.TaskSheetNo = GetMaxTasksheetNo(taskdateauto);
                        mTS.AttendantID = TextUtils.ToInt(dt.Rows[i][0].ToString());
                        int _tsID = TextUtils.ToInt(pt.Insert(mTS).ToString());

                        int count = 0;
                        //Insert to hkpTasksheetDetail
                        for (int j = 0; j < dtTemp.Rows.Count; j++)
                        {
                            if (dtTemp.Rows[j]["flag"].ToString() == "0")
                            {
                                mTSD.TaskSheetID = _tsID;
                                mTSD.RoomNo = dtTemp.Rows[j]["RoomNo"].ToString();
                                mTSD.RoomType = dtTemp.Rows[j]["RoomTypeCode"].ToString();
                                mTSD.HKStatusID = TextUtils.ToInt(dtTemp.Rows[j]["HKStatusID"].ToString());
                                mTSD.FOStatus = TextUtils.ToInt(dtTemp.Rows[j]["FOStatus"].ToString());
                                pt.Insert(mTSD);
                                //Update Datatable
                                dtTemp.Rows[j]["flag"] = "1";
                                count = count + 1;
                                if (count == _NoOfRoom && i < dt.Rows.Count - 1)
                                    break;
                            }
                        }
                    }
                    //Nếu không bị lỗi - ghi dữ liệu vào bảng
                    pt.CommitTransaction();
                }
                catch (Exception ex)
                {
                    //Đóng connection
                    pt.CloseConnection();
                    return Json(new { success = false, message = "False" });
                }
                //Nếu bị lỗi Rollback lại dữ liệu đã ghi
                finally
                {
                    pt.CloseConnection();
                }

            }
            return Json(new { success = true, message = "Rooms retrieved successfully" });
        }
        private void SplitSection(string[] _SecID)
        {
            string pSection = "";
            for (int j = 0; j < _SecID.Length; j++)
            {
                if (j == 0)
                {
                    pSection = _SecID[0].ToString();
                    _ListSection = _SecID[0].ToString();
                }
                else
                {
                    if (_SecID[j].ToString() != pSection)
                    {
                        string[] _arr = _ListSection.Split(',');
                        if (Array.IndexOf(_arr, _SecID[j].ToString()) < 0)
                            _ListSection = _ListSection + "," + _SecID[j].ToString();
                        pSection = _SecID[j].ToString();
                    }
                }
            }
            _SectionID = _ListSection.Split(',');
        }

        // Ô Zone để trống ("All"): stored procedure lọc ZoneCode IN (...) nên phải truyền đủ tất cả zone
        private string ZoneListOrAll(string zone)
        {
            if (!string.IsNullOrWhiteSpace(zone))
                return FormatIdList(zone);

            var codes = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll())
                                     .Select(z => z.Code)
                                     .Where(code => !string.IsNullOrWhiteSpace(code));
            return FormatIdList(string.Join(",", codes));
        }

        private string FormatIdList(string ids)
        {
            if (string.IsNullOrWhiteSpace(ids))
                return "";

            var parts = ids.Split(',', StringSplitOptions.RemoveEmptyEntries)
                           .Select(x => x.Trim());

            return string.Join("','", parts);
        }

        [HttpGet]
        public IActionResult ViewTaskAddUserGrid()
        {
            try
            {
                var getEmployee = hkpEmployeeBO.GetEmployee();
                DataTable dtgetEmployee = PropertyUtils.ConvertToDataTable(getEmployee);

                var result = (from d in dtgetEmployee.AsEnumerable()
                              select new
                              {
                                  ID = !string.IsNullOrEmpty(d["ID"].ToString()) ? d["ID"].ToString() : "",
                                  Name = d["Name"]?.ToString() ?? "",
                                  IsActive = d["IsActive"]?.ToString() ?? "",
                                  CreatedBy = d["CreatedBy"]?.ToString() ?? "",
                                  CreatedDate = d["CreatedDate"]?.ToString() ?? "",
                                  UpdatedBy = d["UpdatedBy"]?.ToString() ?? "",
                                  UpdatedDate = d["UpdatedDate"]?.ToString() ?? "",
                                  Inactive = d["Inactive"]?.ToString() ?? "",
                                  Description = d["Description"]?.ToString() ?? ""

                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }



        [HttpPost]
        public IActionResult SaveEmployeeTaskAss(List<int> idts, List<int> idau)
        {
            try
            {

                List<string> tsIds = new List<string>();
                List<string> tsNames = new List<string>();

                foreach (var id in idau)
                {
                    var hkpEmp = (hkpEmployeeModel)hkpEmployeeBO.Instance.FindByPrimaryKey(id);
                    if (hkpEmp != null)
                    {
                        tsIds.Add(id.ToString());
                        tsNames.Add(hkpEmp.Name);
                    }
                }
                string tsIdsString = string.Join(",", tsIds);
                string tsNamesString = string.Join(", ", tsNames);

                foreach (var taskSheetId in idts)
                {
                    var mTS = (hkpTaskSheetModel)hkpTaskSheetBO.Instance.FindByPrimaryKey(taskSheetId);
                    if (mTS != null)
                    {
                        mTS.EmployeeID = tsIdsString;
                        mTS.EmployeeName = tsNamesString;

                        hkpTaskSheetBO.Instance.Update(mTS);
                    }
                }




                return Json(new { success = true, message = "Add user successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        [HttpPost]
        public IActionResult DeleteTasksheet(List<int> idts)
        {
            try
            {
                if (idts == null || idts.Count == 0)
                {
                    return Json(new { success = false, message = "No tasksheet IDs provided." });
                }

                foreach (var id in idts)
                {
                    // Xóa TaskSheet chính
                    hkpTaskSheetBO.Instance.Delete(id);

                    // Lấy danh sách detail liên quan
                    var details = PropertyUtils.ConvertToList<hkpTaskSheetDetailModel>(
                        hkpTaskSheetDetailBO.Instance.FindByAttribute("TaskSheetID", id)
                    );

                    // Xóa từng detail
                    foreach (var detail in details)
                    {
                        hkpTaskSheetDetailBO.Instance.Delete(detail.ID); // Giả sử detail có thuộc tính ID
                    }
                }

                return Json(new { success = true, message = "Tasksheet(s) and details deleted successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        [HttpPost]
        public IActionResult CompletedDetailtasksheet(int idts, string taskSheetNo, string hkStatusID_Internal)
        {
            try
            {
                var detailsList = PropertyUtils.ConvertToList<hkpTaskSheetDetailModel>(hkpTaskSheetDetailBO.Instance.FindByAttribute("ID", idts));

                if (detailsList != null && detailsList.Count > 0)
                {
                    var detail = detailsList.First(); // lấy bản ghi đầu tiên
                    detail.Status = 1;
                    detail.CompletedStatus = hkStatusID_Internal;

                    hkpTaskSheetDetailBO.Instance.Update(detail);
                    var taskSheetdetailModel = PropertyUtils.ConvertToList<hkpTaskSheetDetailModel>(hkpTaskSheetDetailBO.Instance.FindByAttribute("TasksheetID", detail.TaskSheetID));
                    bool isComplete = !taskSheetdetailModel.Any(d => d.Status == 0);
                    if (isComplete)
                    {
                        var taskSheetModel = (hkpTaskSheetModel)hkpTaskSheetBO.Instance.FindByPrimaryKey(detail.TaskSheetID);
                        if (taskSheetModel != null)
                        {
                            taskSheetModel.Status = true;
                            hkpTaskSheetBO.Instance.Update(taskSheetModel);
                        }
                    }

                }
                else
                {
                    return Json(new { success = false, message = "No detail found for the given TaskSheetID." });
                }


                return Json(new { success = true, message = "Tasksheet(s) marked as completed successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        [HttpPost]
        public IActionResult Completedtasksheet(List<int> idts)
        {
            try
            {
                if (idts == null || idts.Count == 0)
                {
                    return Json(new { success = false, message = "No tasksheet IDs provided." });
                }

                foreach (var taskSheetId in idts)
                {
                    CompleteTasksheet(taskSheetId);
                }

                return Json(new { success = true, message = "Tasksheet(s) marked as completed successfully." });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        private void CompleteTasksheet(int taskSheetId)
        {
            // 1. Update TaskSheet
            var taskSheetModel = (hkpTaskSheetModel)hkpTaskSheetBO.Instance.FindByPrimaryKey(taskSheetId);
            if (taskSheetModel != null)
            {
                taskSheetModel.Status = true;
                hkpTaskSheetBO.Instance.Update(taskSheetModel);
            }

            // 2. Update all TaskSheetDetail
            var details = PropertyUtils.ConvertToList<hkpTaskSheetDetailModel>(
                hkpTaskSheetDetailBO.Instance.FindByAttribute("TaskSheetID", taskSheetId)
            );
            foreach (var detail in details)
            {
                detail.Status = 1;
                hkpTaskSheetDetailBO.Instance.Update(detail);

                // 3. Update Room
                var roomList = RoomBO.Instance.FindByAttribute("RoomNo", detail.RoomNo);
                if (roomList != null && roomList.Count > 0)
                {
                    var roomModel = roomList[0] as RoomModel;
                    if (roomModel != null)
                    {
                        roomModel.TurndownStatus = 3;
                        // roomModel.GuestServiceStatus = 3; // Nếu cần set thêm
                        RoomBO.Instance.Update(roomModel);
                    }
                }
            }
        }


        string _ListRoomNotAss = "";
        [HttpPost]
        public IActionResult AutoTasksheet(DateTime taskdateauto, string includeroomAS, string vcAuto, string vcnAuto, string vdAuto, string doAuto, string ocAuto, string ocnAuto, string odAuto, string oooAuto, string oosAuto, string arrivalOnly, string floorauto, string roomTypeauto, string zonecodeauto, string subzonecodeauto, string taskcodeauto, string attendantauto, string maxcreditauto, string descriptionauto, string userName)
        {
            includeroomAS = includeroomAS ?? "";
            vcAuto = vcAuto ?? "";
            vcnAuto = vcnAuto ?? "";
            vdAuto = vdAuto ?? "";
            doAuto = doAuto ?? "";
            ocAuto = ocAuto ?? "";
            ocnAuto = ocnAuto ?? "";
            odAuto = odAuto ?? "";
            oooAuto = oooAuto ?? "";
            oosAuto = oosAuto ?? "";
            arrivalOnly = arrivalOnly ?? "";
            floorauto = floorauto ?? "";
            roomTypeauto = roomTypeauto ?? "";
            zonecodeauto = zonecodeauto ?? "";
            subzonecodeauto = subzonecodeauto ?? "";
            taskcodeauto = taskcodeauto ?? "";
            attendantauto = attendantauto ?? "";
            maxcreditauto = maxcreditauto ?? "";
            descriptionauto = descriptionauto ?? "";
            userName = userName ?? "";
            try
            {
                if (!string.IsNullOrEmpty(attendantauto))
                    return Process_by_Attendant(taskdateauto, includeroomAS, vcAuto, vcnAuto, vdAuto, doAuto, ocAuto, ocnAuto, odAuto, oooAuto, oosAuto, arrivalOnly, floorauto, roomTypeauto, zonecodeauto, subzonecodeauto, taskcodeauto, attendantauto, maxcreditauto, descriptionauto, userName);
                else
                    return Process(taskdateauto, includeroomAS, vcAuto, vcnAuto, vdAuto, doAuto, ocAuto, ocnAuto, odAuto, oooAuto, oosAuto, arrivalOnly, floorauto, roomTypeauto, zonecodeauto, subzonecodeauto, taskcodeauto, attendantauto, maxcreditauto, descriptionauto, userName);
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        private IActionResult Process_by_Attendant(DateTime taskdateauto, string includeroomAS, string vcAuto, string vcnAuto, string vdAuto, string doAuto, string ocAuto, string ocnAuto, string odAuto, string oooAuto, string oosAuto, string arrivalOnly, string floorauto, string roomTypeauto, string zonecodeauto, string subzonecodeauto, string taskcodeauto, string attendantauto, string maxcreditauto, string descriptionauto, string userName)
        {
            #region Room & FO Status
            string IsDueOut = "";
            string HKStatusID = "";
            string FOStatus = "";

            string HK_FO = "";
            if (vcAuto == "1")
                HK_FO = " AND( (a.HKStatusID = 4 AND a.FOStatus = 0)";
            if (vcnAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 1 AND a.FOStatus = 0)";
                else
                    HK_FO = " AND( (a.HKStatusID = 1 AND a.FOStatus = 0)";
            if (vdAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 2 AND a.FOStatus = 0)";
                else
                    HK_FO = " AND( (a.HKStatusID = 2 AND a.FOStatus = 0)";
            if (doAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 7 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 7 AND a.FOStatus = 1)";
            if (ocAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 4 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 4 AND a.FOStatus = 1)";
            if (ocnAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 1 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 1 AND a.FOStatus = 1)";
            if (odAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 2 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 2 AND a.FOStatus = 1)";
            if (oosAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 6)";
                else
                    HK_FO = " AND( (a.HKStatusID = 6)";
            if (oooAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 5)";
                else
                    HK_FO = " AND( (a.HKStatusID = 5)";

            if (HK_FO != "")
                HK_FO = HK_FO + ")";
            #endregion

            #region Get Room Not Ass
            if (includeroomAS == "1")
            {
                ProcessIncludeAssigned(taskdateauto, taskcodeauto);
            }
            string floorautop = GetSplitString(floorauto);
            string roomTypeautop = GetSplitString(roomTypeauto);
            string zonecodeautop = GetSplitString(zonecodeauto);
            string subzonecodeautop = GetSplitString(subzonecodeauto);
            _ListRoomNotAss = GetSplitString(_ListRoomNotAss);
            #endregion
            DataTable Source = _iHouseKeepingService.TasksheetAutomatically(HK_FO, taskdateauto, floorautop, roomTypeautop, zonecodeautop, subzonecodeautop, includeroomAS, arrivalOnly, _ListRoomNotAss);
            if (Source.Rows.Count == 0)
            {
                return Json(new { success = false, message = "Room not available for your requests" });
            }
            int[] _AttendantID = null;
            if (!string.IsNullOrWhiteSpace(attendantauto))
            {
                _AttendantID = attendantauto
                    .Split(',', StringSplitOptions.RemoveEmptyEntries)
                    .Select(id => int.TryParse(id, out int val) ? val : 0)
                    .Where(val => val > 0)
                    .ToArray();
            }
            List<hkpAttendantModel> listatt = PropertyUtils.ConvertToList<hkpAttendantModel>(hkpAttendantBO.Instance.FindAll());

            // Lọc SectionID theo AttendantID
            int[] _aSectionID = null;
            if (_AttendantID != null && _AttendantID.Length > 0)
            {
                _aSectionID = listatt
                    .Where(a => _AttendantID.Contains(a.ID))
                    .Select(a => a.SectionID)
                    .Distinct() // tránh trùng
                    .ToArray();
            }

            #region 3.Update datatable 
            int _NoOfRoom = 0;
            decimal _pRoom = Convert.ToDecimal(Source.Rows.Count.ToString()) / Convert.ToDecimal(_AttendantID.Length);
            _NoOfRoom = Convert.ToInt32(_pRoom);
            for (int i = 0; i < _AttendantID.Length; i++)
            {
                int Count = 0;
                for (int k = 0; k < Source.Rows.Count; k++)
                {
                    if (_aSectionID[i] == TextUtils.ToInt(Source.Rows[k]["SectionID"].ToString()))
                    {
                        Count = Count + 1;
                        Source.Rows[k]["AttendantID"] = _AttendantID[i].ToString();
                    }
                    if (Count == _NoOfRoom)
                        break;
                }
            }


            #endregion

            #region 5.Process

            #region Model
            int[] _TaskCode = null;
            if (!string.IsNullOrWhiteSpace(taskcodeauto))
            {
                _TaskCode = taskcodeauto
                    .Split(',', StringSplitOptions.RemoveEmptyEntries)
                    .Select(id => int.TryParse(id, out int val) ? val : 0)
                    .Where(val => val > 0)
                    .ToArray();
            }

            // Lấy danh sách tất cả FacilityTask
            List<hkpFacilityTaskModel> listhkpft = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(
                hkpFacilityTaskBO.Instance.FindAll()
            );

            // Lọc lấy Instructions và nối thành chuỗi
            string instructionsList = "";
            if (_TaskCode != null && _TaskCode.Length > 0)
            {
                instructionsList = string.Join(", ",
                    listhkpft
                        .Where(t => _TaskCode.Contains(t.ID)) // hoặc TaskCode nếu model có
                        .Select(t => t.Instructions)
                        .Where(s => !string.IsNullOrWhiteSpace(s))
                );
            }
            string codeList = "";
            if (_TaskCode != null && _TaskCode.Length > 0)
            {
                codeList = string.Join(", ",
                    listhkpft
                        .Where(t => _TaskCode.Contains(t.ID)) // lọc theo ID
                        .Select(t => t.Code) // lấy Code
                        .Where(s => !string.IsNullOrWhiteSpace(s))
                );
            }
            hkpTaskSheetModel mTS = new hkpTaskSheetModel();
            mTS.TaskSheetDate = taskdateauto;
            mTS.TaskSheetNote = descriptionauto;
            mTS.Status = false;
            mTS.CreatedBy = mTS.UpdateBy = userName;
            mTS.CreatedDate = mTS.UpdateDate = DateTime.Now;

            //mTS.SessionID = _secID.ToString();
            //if (Source.Rows.Count > 0)
            //    mTS.SessionName = Source.Rows[0]["Section"].ToString();

            mTS.FacilityTaskID = taskcodeauto;
            mTS.FacilityTask = codeList;



            mTS.FacilityInstructions = instructionsList;

            hkpTaskSheetDetailModel mTSD = new hkpTaskSheetDetailModel();
            mTSD.CreatedBy = mTSD.UpdatedBy = userName;
            mTSD.CreatedDate = mTSD.UpdatedDate = DateTime.Now;
            mTSD.IsCompleted = false;
            mTSD.Status = 0;
            mTSD.TaskNote = descriptionauto.Trim();
            mTSD.TimeIn = "";
            mTSD.TimeOut = "";
            mTSD.FacilityTaskID = taskcodeauto;
            mTSD.FacilityTask = codeList;
            mTSD.Credit = decimal.Parse(maxcreditauto);
            mTSD.CompletedStatus = "";
            #endregion

            //Mở conn
            ProcessTransactions pt = new ProcessTransactions();
            pt.OpenConnection();
            pt.BeginTransaction();
            try
            {
                for (int j = 0; j < _AttendantID.Length; j++)
                {
                    string _tempSecID = "";
                    string _tempSecName = "";
                    int Count = 0;
                    //Insert to hkpTasksheet
                    mTS.TaskSheetNo = GetMaxTasksheetNo(taskdateauto);
                    mTS.AttendantID = _AttendantID[j];
                    int _tsID = TextUtils.ToInt(pt.Insert(mTS).ToString());

                    #region Insert to hkpTasksheetDetail
                    for (int k = 0; k < Source.Rows.Count; k++)
                    {
                        if ((_AttendantID[j] == TextUtils.ToInt(Source.Rows[k]["AttendantID"].ToString()) && TextUtils.ToInt(Source.Rows[k]["flag"].ToString()) == 0)
                            || (j == _AttendantID.Length - 1 && TextUtils.ToInt(Source.Rows[k]["flag"].ToString()) == 0))
                        {
                            if (_tempSecID != "")
                            {
                                _tempSecID = _tempSecID + "," + Source.Rows[k]["SectionID"].ToString();
                                _tempSecName = _tempSecName + "," + Source.Rows[k]["Section"].ToString();
                            }
                            else
                            {
                                _tempSecID = Source.Rows[k]["SectionID"].ToString();
                                _tempSecName = Source.Rows[k]["Section"].ToString();
                            }

                            mTSD.TaskSheetID = _tsID;
                            mTSD.RoomNo = Source.Rows[k]["RoomNo"].ToString();
                            mTSD.RoomType = Source.Rows[k]["RoomTypeCode"].ToString();
                            mTSD.HKStatusID = TextUtils.ToInt(Source.Rows[k]["HKStatusID"].ToString());
                            mTSD.FOStatus = TextUtils.ToInt(Source.Rows[k]["FOStatus"].ToString());
                            pt.Insert(mTSD);
                            //Update Datatable
                            Source.Rows[k]["flag"] = "1";
                            Count = Count + 1;
                            if (Count == _NoOfRoom && j < _AttendantID.Length - 1)
                                break;
                        }
                    }
                    #endregion

                    #region If is less than --> Continue
                    if (Count < _NoOfRoom)
                    {
                        int _Co = 0;
                        for (int l = 0; l < Source.Rows.Count; l++)
                        {
                            if (TextUtils.ToInt(Source.Rows[l]["AttendantID"].ToString()) == 0 && TextUtils.ToInt(Source.Rows[l]["flag"].ToString()) == 0)
                            {
                                if (_tempSecID != "")
                                {
                                    _tempSecID = _tempSecID + "," + Source.Rows[l]["SectionID"].ToString();
                                    _tempSecName = _tempSecName + "," + Source.Rows[l]["Section"].ToString();
                                }
                                else
                                {
                                    _tempSecID = Source.Rows[l]["SectionID"].ToString();
                                    _tempSecName = Source.Rows[l]["Section"].ToString();
                                }

                                mTSD.TaskSheetID = _tsID;
                                mTSD.RoomNo = Source.Rows[l]["RoomNo"].ToString();
                                mTSD.RoomType = Source.Rows[l]["RoomTypeCode"].ToString();
                                mTSD.HKStatusID = TextUtils.ToInt(Source.Rows[l]["HKStatusID"].ToString());
                                mTSD.FOStatus = TextUtils.ToInt(Source.Rows[l]["FOStatus"].ToString());
                                pt.Insert(mTSD);
                                //Update Datatable
                                Source.Rows[l]["flag"] = "1";
                                Source.Rows[l]["AttendantID"] = _AttendantID[j].ToString();
                                _Co = _Co + 1;
                                if (_Co == _NoOfRoom - Count && j < _AttendantID.Length - 1)
                                    break;
                            }
                        }
                    }
                    #endregion

                    #region Update section to hkpTasksheet
                    if (_tempSecID != "" && _tempSecName != "")
                    {
                        mTS.ID = _tsID;
                        mTS.SessionID = GetSection(_tempSecID.Split(','));
                        mTS.SessionName = GetSection(_tempSecName.Split(','));
                        pt.Update(mTS);
                    }
                    #endregion

                }
                //Nếu không bị lỗi - ghi dữ liệu vào bảng
                pt.CommitTransaction();
            }
            catch (Exception ex)
            {
                //Đóng connection
                pt.CloseConnection();

                return Json(new { success = false, message = "False" });
            }
            //Nếu bị lỗi Rollback lại dữ liệu đã ghi
            finally
            {
                pt.CloseConnection();
            }
            #endregion
            return Json(new { success = true, message = "Rooms retrieved successfully" });
        }
        private int GetMaxTasksheetNo(DateTime taskdateauto)
        {

            var getmax = hkpTaskSheetBO.GetMaxTasksheetNo(taskdateauto);
            DataTable dt = PropertyUtils.ConvertToDataTable(getmax);

            return TextUtils.ToInt(dt.Rows[0]["TaskSheetNo"].ToString()) + 1;
        }
        private static string GetSection(string[] _Sec)
        {
            string pSection = "";
            string pListSec = "";
            for (int j = 0; j < _Sec.Length; j++)
            {
                if (j == 0)
                {
                    pSection = _Sec[0].ToString();
                    pListSec = _Sec[0].ToString();
                }
                else
                {
                    if (_Sec[j].ToString() != pSection)
                    {
                        string[] _arr = pListSec.Split(',');
                        if (Array.IndexOf(_arr, _Sec[j].ToString()) < 0)
                            pListSec = pListSec + "," + _Sec[j].ToString();

                        pSection = _Sec[j].ToString();
                    }
                }
            }
            return pListSec;
        }
        int[] _AttendantID = null;
        string[] _SectionID = null;
        string _ListSection = "";
        string _ListAttendant = "";
        private IActionResult Process(DateTime taskdateauto, string includeroomAS, string vcAuto, string vcnAuto, string vdAuto, string doAuto, string ocAuto, string ocnAuto, string odAuto, string oooAuto, string oosAuto, string arrivalOnly, string floorauto, string roomTypeauto, string zonecodeauto, string subzonecodeauto, string taskcodeauto, string attendantauto, string maxcreditauto, string descriptionauto, string userName)
        {
            #region Room & FO Status
            string IsDueOut = "";
            string HKStatusID = "";
            string FOStatus = "";

            string HK_FO = "";
            if (vcAuto == "1")
                HK_FO = " AND( (a.HKStatusID = 4 AND a.FOStatus = 0)";
            if (vcnAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 1 AND a.FOStatus = 0)";
                else
                    HK_FO = " AND( (a.HKStatusID = 1 AND a.FOStatus = 0)";
            if (vdAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 2 AND a.FOStatus = 0)";
                else
                    HK_FO = " AND( (a.HKStatusID = 2 AND a.FOStatus = 0)";
            if (doAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 7 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 7 AND a.FOStatus = 1)";
            if (ocAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 4 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 4 AND a.FOStatus = 1)";
            if (ocnAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 1 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 1 AND a.FOStatus = 1)";
            if (odAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 2 AND a.FOStatus = 1)";
                else
                    HK_FO = " AND( (a.HKStatusID = 2 AND a.FOStatus = 1)";
            if (oosAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 6)";
                else
                    HK_FO = " AND( (a.HKStatusID = 6)";
            if (oooAuto == "1")
                if (HK_FO != "")
                    HK_FO = HK_FO + " OR (a.HKStatusID = 5)";
                else
                    HK_FO = " AND( (a.HKStatusID = 5)";

            if (HK_FO != "")
                HK_FO = HK_FO + ")";
            #endregion

            #region Get Room Not Ass
            if (includeroomAS == "1")
            {
                ProcessIncludeAssigned(taskdateauto, taskcodeauto);
            }
            string floorautop = GetSplitString(floorauto);
            string roomTypeautop = GetSplitString(roomTypeauto);
            string zonecodeautop = GetSplitString(zonecodeauto);
            string subzonecodeautop = GetSplitString(subzonecodeauto);
            _ListRoomNotAss = GetSplitString(_ListRoomNotAss);
            #endregion
            DataTable Source = _iHouseKeepingService.TasksheetAutomatically(HK_FO, taskdateauto, floorautop, roomTypeautop, zonecodeautop, subzonecodeautop, includeroomAS, arrivalOnly, _ListRoomNotAss);
            if (Source.Rows.Count == 0)
            {
                return Json(new { success = false, message = "Room not available for your requests" });
            }
            if (_AttendantID == null)
            {
                _SectionID = Section(Source, ref _ListSection);
                _AttendantID = GetAttendant(ref _ListAttendant);
            }
            #region 2.Process Attendant by Section
            for (int i = 0; i < _SectionID.Length; i++)
            {
                ProcessSource(Source, int.Parse(_SectionID[i].ToString()), taskdateauto, floorauto, roomTypeauto, zonecodeauto, subzonecodeauto, taskcodeauto, attendantauto, maxcreditauto, descriptionauto, userName);
            }
            #endregion
            return Json(new { success = true, message = "Rooms retrieved successfully" });
        }
        private IActionResult ProcessSource(DataTable Source, int _secID, DateTime taskdateauto, string floorauto, string roomTypeauto, string zonecodeauto, string subzonecodeauto, string taskcodeauto, string attendantauto, string maxcreditauto, string descriptionauto, string userName)
        {
            int[] _TaskCode = null;
            if (!string.IsNullOrWhiteSpace(taskcodeauto))
            {
                _TaskCode = taskcodeauto
                    .Split(',', StringSplitOptions.RemoveEmptyEntries)
                    .Select(id => int.TryParse(id, out int val) ? val : 0)
                    .Where(val => val > 0)
                    .ToArray();
            }

            // Lấy danh sách tất cả FacilityTask
            List<hkpFacilityTaskModel> listhkpft = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(
                hkpFacilityTaskBO.Instance.FindAll()
            );

            // Lọc lấy Instructions và nối thành chuỗi
            string instructionsList = "";
            if (_TaskCode != null && _TaskCode.Length > 0)
            {
                instructionsList = string.Join(", ",
                    listhkpft
                        .Where(t => _TaskCode.Contains(t.ID)) // hoặc TaskCode nếu model có
                        .Select(t => t.Instructions)
                        .Where(s => !string.IsNullOrWhiteSpace(s))
                );
            }
            string codeList = "";
            if (_TaskCode != null && _TaskCode.Length > 0)
            {
                codeList = string.Join(", ",
                    listhkpft
                        .Where(t => _TaskCode.Contains(t.ID)) // lọc theo ID
                        .Select(t => t.Code) // lấy Code
                        .Where(s => !string.IsNullOrWhiteSpace(s))
                );
            }
            //DataTable dt = TextUtils.Select("SELECT DISTINCT ID FROM dbo.hkpAttendant WITH (NOLOCK) WHERE SectionID = " + _secID + " AND ID IN ('" + ClassReservation.GetSplitString(_ListAttendant) + "') ");
            var getdetailts = hkpAttendantBO.GethkpAttendantProcessSource(_secID, GetSplitString(_ListAttendant));
            DataTable dt = PropertyUtils.ConvertToDataTable(getdetailts);
            if (dt.Rows.Count > 0)
            {
                int _NoOfRoom = 0;
                decimal _pRoom = 0;
                decimal a = 0;
                DataTable dtTemp = null;
                GetDataTable_By(Source, _secID.ToString(), ref dtTemp);
                _pRoom = Convert.ToDecimal(dtTemp.Rows.Count.ToString()) / Convert.ToDecimal(dt.Rows.Count.ToString());
                _NoOfRoom = Convert.ToInt32(_pRoom);
                //_NoOfRoom = dtTemp.Rows.Count / dt.Rows.Count;  

                #region 4.Model
                hkpTaskSheetModel mTS = new hkpTaskSheetModel();
                mTS.TaskSheetDate = taskdateauto;
                mTS.TaskSheetNote = descriptionauto.Trim();
                mTS.Status = false;
                mTS.CreatedBy = mTS.UpdateBy = userName;
                mTS.CreatedDate = mTS.UpdateDate = DateTime.Now;
                mTS.SessionID = _secID.ToString();
                if (dtTemp.Rows.Count > 0)
                    mTS.SessionName = dtTemp.Rows[0]["Section"].ToString();

                mTS.FacilityTaskID = taskcodeauto;
                mTS.FacilityTask = codeList;
                mTS.FacilityInstructions = instructionsList;

                hkpTaskSheetDetailModel mTSD = new hkpTaskSheetDetailModel();
                mTSD.CreatedBy = mTSD.UpdatedBy = userName;
                mTSD.CreatedDate = mTSD.UpdatedDate = DateTime.Now;
                mTSD.IsCompleted = false;
                mTSD.Status = 0;
                mTSD.TaskNote = descriptionauto.Trim();
                mTSD.TimeIn = "";
                mTSD.TimeOut = "";
                mTSD.FacilityTaskID = taskcodeauto;
                mTSD.FacilityTask = codeList;
                mTSD.Credit = decimal.Parse(maxcreditauto);
                mTSD.CompletedStatus = "";
                #endregion

                //Mở conn
                ProcessTransactions pt = new ProcessTransactions();
                pt.OpenConnection();
                pt.BeginTransaction();
                try
                {
                    for (int i = 0; i < dt.Rows.Count; i++)
                    {
                        if (i == dtTemp.Rows.Count)
                            break;
                        //Insert to hkpTasksheet
                        mTS.TaskSheetNo = GetMaxTasksheetNo(taskdateauto);
                        mTS.AttendantID = TextUtils.ToInt(dt.Rows[i][0].ToString());
                        int _tsID = TextUtils.ToInt(pt.Insert(mTS).ToString());

                        int count = 0;
                        //Insert to hkpTasksheetDetail
                        for (int j = 0; j < dtTemp.Rows.Count; j++)
                        {
                            if (dtTemp.Rows[j]["flag"].ToString() == "0")
                            {
                                mTSD.TaskSheetID = _tsID;
                                mTSD.RoomNo = dtTemp.Rows[j]["RoomNo"].ToString();
                                mTSD.RoomType = dtTemp.Rows[j]["RoomTypeCode"].ToString();
                                mTSD.HKStatusID = TextUtils.ToInt(dtTemp.Rows[j]["HKStatusID"].ToString());
                                mTSD.FOStatus = TextUtils.ToInt(dtTemp.Rows[j]["FOStatus"].ToString());
                                pt.Insert(mTSD);
                                //Update Datatable
                                dtTemp.Rows[j]["flag"] = "1";
                                count = count + 1;
                                if (count == _NoOfRoom && i < dt.Rows.Count - 1)
                                    break;
                            }
                        }
                    }
                    //Nếu không bị lỗi - ghi dữ liệu vào bảng
                    pt.CommitTransaction();

                }
                catch (Exception ex)
                {
                    //Đóng connection
                    pt.CloseConnection();
                    return Json(new { success = false, message = "False" });
                }
                //Nếu bị lỗi Rollback lại dữ liệu đã ghi
                finally
                {
                    pt.CloseConnection();
                }

            }
            return Json(new { success = true, message = "Rooms retrieved successfully" });
        }
        private void GetDataTable_By(DataTable _Origin, string _para, ref DataTable dt)
        {
            dt = _Origin.Clone();
            foreach (DataRow drow in _Origin.Select("SectionID='" + _para + "'"))
            {
                dt.ImportRow(drow);
            }
        }
        private int[] GetAttendant(ref string _ListAtt)
        {
            //DataTable dt = TextUtils.Select("SELECT ID FROM dbo.hkpAttendant WITH (NOLOCK) WHERE SectionID IN ('" + ClassReservation.GetSplitString(_ListSection) + "') ");
            var getdetailts = hkpAttendantBO.GethkpAttendantbySect(GetSplitString(_ListSection));
            DataTable dt = PropertyUtils.ConvertToDataTable(getdetailts);
            if (dt.Rows.Count > 0)
            {
                _AttendantID = new int[dt.Rows.Count];
                for (int i = 0; i < dt.Rows.Count; i++)
                {
                    _AttendantID[i] = int.Parse(dt.Rows[i][0].ToString());
                    if (i == 0)
                        _ListAtt = dt.Rows[i][0].ToString();
                    else
                        _ListAtt = _ListAtt + "," + dt.Rows[i][0].ToString();
                }
            }
            return _AttendantID;
        }
        private static string[] Section(DataTable dt, ref string _ListSec)
        {
            string pSection = "";
            for (int j = 0; j < dt.Rows.Count; j++)
            {
                if (j == 0)
                {
                    pSection = dt.Rows[0]["SectionID"].ToString();
                    _ListSec = pSection;
                }
                else
                {
                    if (dt.Rows[j]["SectionID"].ToString() != pSection)
                    {
                        string[] _arr = _ListSec.Split(',');
                        if (Array.IndexOf(_arr, dt.Rows[j]["SectionID"].ToString()) < 0)
                            _ListSec = _ListSec + "," + dt.Rows[j]["SectionID"].ToString();
                        pSection = dt.Rows[j]["SectionID"].ToString();
                    }
                }
            }
            return _ListSec.Split(',');
        }
        private void ProcessIncludeAssigned(DateTime taskdateauto, string taskcodeauto)
        {
            var getdetailts = hkpTaskSheetDetailBO.GethkpTaskSheetDetail(taskdateauto);
            DataTable dt = PropertyUtils.ConvertToDataTable(getdetailts);
            List<hkpFacilityTaskModel> listhkpft = PropertyUtils.ConvertToList<hkpFacilityTaskModel>(hkpFacilityTaskBO.Instance.FindAll());

            // Tách taskcodeauto thành mảng ID (chuỗi)
            var arrId = taskcodeauto.Split(',', StringSplitOptions.RemoveEmptyEntries);

            // Lọc danh sách theo ID và lấy ra chuỗi Code
            var listCode = listhkpft
                .Where(x => arrId.Contains(x.ID.ToString()))  // So sánh theo ID
                .Select(x => x.Code)                          // Lấy trường Code
                .ToList();

            // Gộp các Code lại thành 1 chuỗi, cách nhau dấu phẩy
            string resultCodes = string.Join(",", listCode);

            _ListRoomNotAss = "";
            if (dt.Rows.Count > 0)
            {
                if (taskcodeauto != "")
                {
                    string[] _arrTaskCode = resultCodes.Split(',');
                    for (int i = 0; i < dt.Rows.Count; i++)
                    {
                        string[] _arrRo = dt.Rows[i]["FacilityTask"].ToString().Split(',');
                        for (int j = 0; j < _arrTaskCode.Length; j++)
                        {
                            if (Array.IndexOf(_arrRo, _arrTaskCode[j].ToString()) >= 0)
                            {
                                if (_ListRoomNotAss == "")
                                    _ListRoomNotAss = dt.Rows[i]["RoomNo"].ToString();
                                else
                                    _ListRoomNotAss = _ListRoomNotAss + "," + dt.Rows[i]["RoomNo"].ToString();
                            }
                        }
                    }
                }
            }
        }
        public static string GetSplitString(string Name)
        {
            string paraName;
            string[] arrConfirmationNo = null;
            paraName = "";
            if (Name != "")
            {
                arrConfirmationNo = Name.Split(',');
                if (arrConfirmationNo.Length > 0)
                {
                    for (int i = 0; i < arrConfirmationNo.Length; i++)
                    {
                        if (i != 0)
                            paraName = paraName + "'" + "," + "'" + arrConfirmationNo[i].ToString().Trim();
                        else
                            paraName = arrConfirmationNo[i].ToString().Trim();
                    }
                }
            }
            return paraName;
        }

        public static void InsertHistory(string roomNo, string oldValue, string newValue, DateTime systemDate, string computerName, string action, int objectID, string tableName, string loginName)
        {
            RoomStatusHistoryModel modelH = new RoomStatusHistoryModel();
            modelH.ChangeDate = systemDate;
            modelH.OldValue = oldValue;
            modelH.NewValue = newValue;
            modelH.RoomNo = roomNo;
            modelH.ComputerName = computerName;
            modelH.UserName = loginName;
            modelH.Action = action;
            modelH.ObjectID = objectID;
            modelH.TableName = tableName;
            RoomStatusHistoryBO.Instance.Insert(modelH);
        }

        [HttpGet]
        public IActionResult GetLostAndFound(DateTime fromDate, DateTime toDate)
        {
            try
            {


                DataTable dataTable = _iHouseKeepingService.LostAndFound(fromDate, toDate);
                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {

                                  ID = !string.IsNullOrEmpty(d["ID"].ToString()) ? d["ID"] : "",
                                  Name = !string.IsNullOrEmpty(d["Name"].ToString()) ? d["Name"] : "",
                                  TransactionDate = !string.IsNullOrEmpty(d["TransactionDate"].ToString()) ? d["TransactionDate"] : "",
                                  Description = !string.IsNullOrEmpty(d["Description"].ToString()) ? d["Description"] : "",
                                  Code = !string.IsNullOrEmpty(d["Code"].ToString()) ? d["Code"] : "",
                                  Location = !string.IsNullOrEmpty(d["Location"].ToString()) ? d["Location"] : "",
                                  Finder = !string.IsNullOrEmpty(d["Finder"].ToString()) ? d["Finder"] : "",
                                  SurrenderBy = !string.IsNullOrEmpty(d["SurrenderBy"].ToString()) ? d["SurrenderBy"] : "",
                                  SignatureName = !string.IsNullOrEmpty(d["SignatureName"].ToString()) ? d["SignatureName"] : "",
                                  PlaceStore = !string.IsNullOrEmpty(d["PlaceStore"].ToString()) ? d["PlaceStore"] : "",
                                  SendDate = !string.IsNullOrEmpty(d["SendDate"].ToString()) ? d["SendDate"] : "",
                                  SendName = !string.IsNullOrEmpty(d["SendName"].ToString()) ? d["SendName"] : "",
                                  CodeQualityType = !string.IsNullOrEmpty(d["CodeQualityType"].ToString()) ? d["CodeQualityType"] : "",
                                  Notes = !string.IsNullOrEmpty(d["Notes"].ToString()) ? d["Notes"] : "",
                                  CreatedBy = !string.IsNullOrEmpty(d["CreatedBy"].ToString()) ? d["CreatedBy"] : "",
                                  CreatedDate = !string.IsNullOrEmpty(d["CreatedDate"].ToString()) ? d["CreatedDate"] : "",
                                  UpdatedBy = !string.IsNullOrEmpty(d["UpdatedBy"].ToString()) ? d["UpdatedBy"] : "",
                                  UpdateDate = !string.IsNullOrEmpty(d["UpdateDate"].ToString()) ? d["UpdateDate"] : "",
                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
            //  report.DataSource = dataTable;

            // Không cần gán parameter
            // report.RequestParameters = false;

            // return PartialView("_ReportViewerPartial", report);
        }
        public IActionResult LostAndFound()
        {
            List<lafZoneModel> listzone = PropertyUtils.ConvertToList<lafZoneModel>(lafZoneBO.Instance.FindAll());
            ViewBag.lafZoneList = listzone;
            return PartialView();
        }

        [HttpPost]
        public ActionResult InsertLostAndFound()
        {

            ProcessTransactions pt = new ProcessTransactions();
            var errors = new List<ValidationError>(); // Danh sách chứa lỗi

            try
            {
                // 1. Lấy dữ liệu và Validate cơ bản ngay lập tức
                string statusStr = Request.Form["laf_statusID"].ToString();
                string zoneStr = Request.Form["laf_zoneID"].ToString();
                string description = Request.Form["laf_description"].ToString();
                string finder = Request.Form["laf_finder"].ToString();
                string location = Request.Form["laf_location"].ToString();
                string qualityTypeID = Request.Form["laf_qualityTypeID"].ToString();


                // Ví dụ một số logic validate (bạn có thể thêm bớt tùy nghiệp vụ)
                if (string.IsNullOrWhiteSpace(description))
                    errors.Add(new ValidationError { Field = "laf_description", Message = "Description cannot be left blank." });
                if (string.IsNullOrWhiteSpace(zoneStr))
                    errors.Add(new ValidationError { Field = "laf_zoneID", Message = "Please select a zone" });

                if (string.IsNullOrWhiteSpace(finder))
                    errors.Add(new ValidationError { Field = "laf_finder", Message = "Finder cannot be left blank." });

                if (string.IsNullOrWhiteSpace(location))
                    errors.Add(new ValidationError { Field = "laf_location", Message = "Location cannot be left blank." });

                if (string.IsNullOrEmpty(statusStr) || statusStr == "0")
                    errors.Add(new ValidationError { Field = "laf_statusID", Message = "Please select a status" });
                if (string.IsNullOrEmpty(qualityTypeID) || qualityTypeID == "0")
                    errors.Add(new ValidationError { Field = "laf_qualityTypeID", Message = "Please select a quantity" });

                // Nếu có lỗi thì dừng lại và trả về luôn
                if (errors.Count > 0)
                {
                    return Json(new { success = false, errors = errors, message = "Validation failed" });
                }

                // 2. Bắt đầu Transaction sau khi dữ liệu đã sạch
                pt.OpenConnection();
                pt.BeginTransaction();

                lafLostAndFoundModel lafModel = new lafLostAndFoundModel();
                DateTime businessDate = TextUtils.GetBussinessDateTime();

                // Mapping dữ liệu
                lafModel.StatusID = int.Parse(statusStr);
                lafModel.ZoneID = !string.IsNullOrEmpty(zoneStr) ? int.Parse(zoneStr) : 0;
                lafModel.Description = description;
                lafModel.Location = location;
                lafModel.Finder = finder;

                lafModel.SurrenderBy = Request.Form["laf_surrenderBy"].ToString() ?? "";
                lafModel.SignatureName = Request.Form["laf_signatureName"].ToString() ?? "";
                lafModel.PlaceStore = Request.Form["laf_placeStore"].ToString() ?? "";
                lafModel.SendName = Request.Form["laf_sendName"].ToString() ?? "";
                lafModel.Notes = Request.Form["laf_notes"].ToString() ?? "";

                lafModel.TransactionDate = !string.IsNullOrEmpty(Request.Form["laf_transactionDate"])
                                           ? DateTime.Parse(Request.Form["laf_transactionDate"].ToString())
                                           : businessDate;

                lafModel.SendDate = !string.IsNullOrEmpty(Request.Form["laf_sendDate"])
                                    ? DateTime.Parse(Request.Form["laf_sendDate"].ToString())
                                    : DateTime.MinValue;

                lafModel.QualityTypeID = !string.IsNullOrEmpty(Request.Form["laf_qualityTypeID"])
                                         ? int.Parse(Request.Form["laf_qualityTypeID"].ToString())
                                         : 0;

                // Thông tin người dùng
                lafModel.CreatedBy = HttpContext.Session.GetString("LoginName") ?? "System";
                lafModel.UpdatedBy = lafModel.CreatedBy;
                lafModel.CreatedDate = businessDate;
                lafModel.UpdateDate = businessDate;

                // Gọi BO để lưu
                long lafId = lafLostAndFoundBO.Instance.Insert(lafModel);

                pt.CommitTransaction();
                return Json(new { success = true, id = lafId });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { success = false, message = "Unexpected error", error = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        [HttpPost]
        public ActionResult UpdateLostAndFound()
        {
            ProcessTransactions pt = new ProcessTransactions();
            var errors = new List<ValidationError>();

            try
            {
                // 1. Lấy dữ liệu thô từ Form
                string idStr = Request.Form["ID"].ToString();
                string statusStr = Request.Form["laf_statusID"].ToString();
                string description = Request.Form["laf_description"].ToString();
                string finder = Request.Form["laf_finder"].ToString();
                string location = Request.Form["laf_location"].ToString();
                string zoneStr = Request.Form["laf_zoneID"].ToString();
                string qualityTypeID = Request.Form["laf_QualityTypeID"].ToString();


                // 2. Validation (Logic tương tự ProfileService)
                if (string.IsNullOrWhiteSpace(description))
                    errors.Add(new ValidationError { Field = "laf_description", Message = "Description cannot be left blank." });
                if (string.IsNullOrWhiteSpace(zoneStr))
                    errors.Add(new ValidationError { Field = "laf_zoneID", Message = "Please select a zone" });

                if (string.IsNullOrWhiteSpace(finder))
                    errors.Add(new ValidationError { Field = "laf_finder", Message = "Finder cannot be left blank." });

                if (string.IsNullOrWhiteSpace(location))
                    errors.Add(new ValidationError { Field = "laf_location", Message = "Location cannot be left blank." });

                if (string.IsNullOrEmpty(statusStr) || statusStr == "0")
                    errors.Add(new ValidationError { Field = "laf_statusID", Message = "Please select a status" });
                if (string.IsNullOrEmpty(qualityTypeID) || qualityTypeID == "0")
                    errors.Add(new ValidationError { Field = "laf_qualityTypeID", Message = "Please select a quantity" });

                // Nếu có lỗi, trả về ngay lập tức (giống ValidationFail bên Profile)
                if (errors.Count > 0)
                {
                    return Json(new { success = false, message = "Validation failed", errors = errors });
                }

                // 3. Tìm đối tượng cũ trong Database
                int id = int.Parse(idStr);
                var lafModel = lafLostAndFoundBO.Instance.FindByPrimaryKey(id) as lafLostAndFoundModel;

                if (lafModel == null)
                {
                    return Json(new { success = false, message = "No record was found to update" });
                }

                // 4. Thực hiện Transaction và Mapping
                pt.OpenConnection();
                pt.BeginTransaction();
                DateTime businessDate = TextUtils.GetBussinessDateTime();

                // Map các trường dữ liệu
                lafModel.StatusID = !string.IsNullOrEmpty(statusStr) ? int.Parse(statusStr) : 0;
                lafModel.ZoneID = !string.IsNullOrEmpty(Request.Form["laf_zoneID"]) ? int.Parse(Request.Form["laf_zoneID"].ToString()) : 0;
                lafModel.Description = description;
                lafModel.Location = location;
                lafModel.Finder = finder;

                lafModel.SurrenderBy = Request.Form["laf_surrenderBy"].ToString() ?? "";
                lafModel.SignatureName = Request.Form["laf_signatureName"].ToString() ?? "";
                lafModel.PlaceStore = Request.Form["laf_placeStore"].ToString() ?? "";
                lafModel.SendName = Request.Form["laf_sendName"].ToString() ?? "";
                lafModel.Notes = Request.Form["laf_notes"].ToString() ?? "";

                lafModel.TransactionDate = !string.IsNullOrEmpty(Request.Form["laf_transactionDate"])
                                           ? DateTime.Parse(Request.Form["laf_transactionDate"].ToString())
                                           : businessDate;

                lafModel.SendDate = !string.IsNullOrEmpty(Request.Form["laf_sendDate"])
                                    ? DateTime.Parse(Request.Form["laf_sendDate"].ToString())
                                    : DateTime.MinValue;

                lafModel.QualityTypeID = !string.IsNullOrEmpty(Request.Form["laf_qualityTypeID"])
                                         ? int.Parse(Request.Form["laf_qualityTypeID"].ToString())
                                         : 0;

                // Cập nhật thông tin audit
                lafModel.UpdatedBy = HttpContext.Session.GetString("LoginName") ?? "System";
                lafModel.UpdateDate = businessDate;

                // 5. Lưu vào Database
                lafLostAndFoundBO.Instance.Update(lafModel);

                pt.CommitTransaction();
                return Json(new { success = true, message = "Update successful" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { success = false, message = "System error", error = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        [HttpPost]
        public ActionResult DeleteLostAndFound()
        {
            try
            {

                lafLostAndFoundModel lafModel = (lafLostAndFoundModel)lafLostAndFoundBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["id"].ToString()));
                if (lafModel == null || lafModel.ID == 0)
                {
                    return Json(new { code = 1, msg = "Can not find Lost And Found" });

                }
                lafLostAndFoundBO.Instance.Delete(int.Parse(Request.Form["id"].ToString()));
                return Json(new { code = 0, msg = "Delete Lost And Found was successfully" });

            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }

        }
        [HttpGet]
        public ActionResult UpdateRoomStatus()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                DateTime GetBusinessDate = businessDateModel[0].BusinessDate;

                string sql = "SELECT RoomNo, Status FROM Reservation WITH(NOLOCK)" +
                    " WHERE datediff(day, ArrivalDate, '" + GetBusinessDate.ToString("yyyy/MM/dd") + "') >= 0" +
                    " AND datediff(day, DepartureDate, '" + GetBusinessDate.ToString("yyyy/MM/dd") + "') <= 0" +
                    " AND MainGuest = 1" +
                    " AND RoomID > 0" +
                    " AND Status NOT IN (3,4,7)";
                string roomNo = "";
                DataTable dt = pt.Select(sql);
                foreach (DataRow row in dt.Rows)
                {
                    roomNo = row[0].ToString();
                    var RoomNoUp = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindByAttribute("RoomNo", roomNo)).FirstOrDefault();

                    DataRow[] rows = dt.Select("RoomNo = '" + roomNo + "'");
                    if (rows.Length == 1)
                    {
                        int status = (int)row[1];
                        switch (status)
                        {
                            case 1:
                                status = 2;
                                break;
                            case 2:
                                status = 5;
                                break;
                            case 5:
                                status = 0;
                                break;
                            case 6:
                                status = 4;
                                break;
                            case 8:
                                status = 3;
                                break;
                            default:
                                status = 0;
                                break;
                        }
                        //sql = "UPDATE Room SET CurrResvStatus = " + status + " WHERE RoomNo = '" + roomNo + "'";
                        RoomNoUp.CurrResvStatus = status;

                        // Gọi BO để lưu
                        RoomBO.Instance.Update(RoomNoUp);

                    }
                    else if (rows.Length == 2)
                    {
                        //sql = "UPDATE Room SET CurrResvStatus = 7 WHERE RoomNo = '" + roomNo + "'";
                        RoomNoUp.CurrResvStatus = 7;

                        // Gọi BO để lưu
                        RoomBO.Instance.Update(RoomNoUp);
                    }
                    else
                    {
                        //sql = "UPDATE Room SET CurrResvStatus = 0 WHERE RoomNo = '" + roomNo + "'";
                        RoomNoUp.CurrResvStatus = 0;

                        // Gọi BO để lưu
                        RoomBO.Instance.Update(RoomNoUp);
                    }
                    //pt.UpdateCommand(sql);
                }
                sql = "SELECT RoomNo FROM Reservation WITH(NOLOCK) " +
                    " WHERE datediff(day, ArrivalDate, '" + GetBusinessDate.ToString("yyyy/MM/dd") + "') < 0 " +
                    " AND MainGuest = 1 " +
                    " AND RoomID > 0 " +
                    " AND Status NOT IN (3,4,7) " +
                    " AND RoomNo NOT IN ( " +
                        " SELECT RoomNo " +
                        " FROM Reservation WITH(NOLOCK) " +
" WHERE datediff(day, ArrivalDate, '" + GetBusinessDate.ToString("yyyy/MM/dd") + "') >= 0 " +
                        " AND datediff(day, DepartureDate, '" + GetBusinessDate.ToString("yyyy/MM/dd") + "') <= 0 " +
                        " AND MainGuest = 1 " +
                        " AND RoomID > 0 " +
                        " AND Status NOT IN (3,4,7) " +
                    " )";

                var listroom = RoomBO.GetRoom(sql); // List<RoomModel>

                if (listroom != null && listroom.Any())
                {
                    // Ghép danh sách RoomNo thành chuỗi 'A101','A102',...
                    var roomNoss = string.Join(",",
                        listroom.Select(r => $"'{r.RoomNo}'"));

                    string updateSql = $"UPDATE Room SET CurrResvStatus = 0 WHERE RoomNo IN ({roomNoss})";

                    pt.UpdateCommand(updateSql);
                }


                //foreach (var room in listroom)
                //{
                //    // Lấy model đầu tiên theo RoomNo
                //    var RoomNoUp = PropertyUtils.ConvertToList<RoomModel>(
                //                       RoomBO.Instance.FindByAttribute("RoomNo", room.RoomNo))
                //                   .FirstOrDefault();

                //    if (RoomNoUp != null)
                //    {
                //        RoomNoUp.CurrResvStatus = 0;
                //        RoomBO.Instance.Update(RoomNoUp);
                //    }
                //}


                //pt.UpdateCommand("UPDATE Room SET CurrResvStatus = 0 WHERE RoomNo IN (" + sql + ")");
                string roomNos = "";
                foreach (DataRow row in dt.Rows)
                    roomNos += row[0].ToString() + ",";
                dt = pt.Select(sql);
                foreach (DataRow row in dt.Rows)
                    roomNos += row[0].ToString() + ",";
                roomNos = roomNos.TrimEnd(',');
                sql = "UPDATE Room SET CurrResvStatus = 6 WHERE RoomNo NOT IN (" + roomNos + ")";
                pt.UpdateCommand(sql);

                sql = "SELECT KeyValue FROM ConfigSystem WITH(NOLOCK) WHERE KeyName = 'ExtraBedCode'";
                dt = pt.Select(sql);
                if (dt.Rows.Count == 0)
                    dt.Rows.Add("1902,1904,1906,1908");

                sql = "SELECT DISTINCT a.RoomNo FROM dbo.Reservation a WITH (NOLOCK), dbo.ReservationFixedCharge b WITH (NOLOCK) " +
                      "WHERE a.ID = b.ReservationID AND b.TransactionCode IN (" + dt.Rows[0][0] + ") AND a.Status NOT IN (0,3,4,7) " +
                      "AND (DATEDIFF(day,b.PostingDate, dbo.getBusinessDate()) = 0 OR (DATEDIFF(day,b.BeginDate, dbo.getBusinessDate()) >= 0 AND DATEDIFF(day,b.EndDate-1,dbo.getBusinessDate()) <= 0 )) " +
                      "AND a.RoomID > 0 ORDER BY a.RoomNo ";
                dt = pt.Select(sql);
                if (dt.Rows.Count > 0)
                {
                    roomNos = "";
                    for (int i = 0; i < dt.Rows.Count; i++)
                        roomNos += dt.Rows[i][0] + ",";
                    roomNos = roomNos.Trim(',');

                    sql = "UPDATE Room SET HasExtraBed = 0";
                    pt.UpdateCommand(sql);
                    sql = "UPDATE Room SET HasExtraBed = 1 WHERE RoomNo IN (" + roomNos + ")";
                    pt.UpdateCommand(sql);
                }
                //sql = "SELECT DISTINCT RoomNo, Country FROM Reservation WITH(NOLOCK)" +
                //    " WHERE datediff(day, ArrivalDate, dbo.getBusinessDate()) >=  0" +
                //    " AND datediff(day, DepartureDate, dbo.getBusinessDate()) <= 0" +
                //    " AND MainGuest = 1" +
                //    " AND Status NOT IN (3,4,7)" +
                //    " AND RoomNo <> ''";
                string query = "SELECT b.RoomNo,b.NoOfAdult,SUM(ISNULL(b.NoOfChild,0)+ ISNULL(b.NoOfChild1,0)) AS Surcharge, a.Country " +
                      "FROM dbo.Reservation a WITH (NOLOCK), dbo.ReservationRate b WITH (NOLOCK) " +
"WHERE a.ID = b.ReservationID AND (datediff(day, b.RateDate, dbo.getBusinessDate()) =  0 OR a.Status = 6) " +
                      "AND a.MainGuest = 1 AND a.ReservationNo > 0 AND b.RoomType <> 'XXX' AND a.Status NOT IN (3,4,7) AND b.RoomID > 0 " +
                      "GROUP BY b.RoomNo,b.NoOfAdult,a.Country ORDER BY b.RoomNo ";


                var list = RoomBO.UpdateRoomStatus(query);
                dt = PropertyUtils.ConvertToDataTable(list);
                //dt = pt.Select(sql);
                //update db
                //update db
                sql = "UPDATE Room SET MainGuestNationality = '', Surcharge = 0 ";
                pt.UpdateCommand(sql);
                //Process new
                if (dt.Rows.Count > 0)
                {
                    for (int i = 0; i < dt.Rows.Count; i++)
                    {
                        sql = "UPDATE Room SET MainGuestNationality = '" + dt.Rows[i]["Country"].ToString() + "', Surcharge = " + TextUtils.ToInt(dt.Rows[i]["Surcharge"].ToString()) + " " +
                              "WHERE RoomNo = " + dt.Rows[i]["RoomNo"].ToString();
                        pt.UpdateCommand(sql);
                    }
                }
                pt.CommitTransaction();
                return Json(new { success = true, message = "Rooms status updated successfully!" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { success = false, message = ex.Message });

            }
            finally
            {
                pt.CloseConnection();
            }

        }
        #region HKPStatusData
        public IActionResult HKPStatus()
        {
            return PartialView();
        }

        [HttpGet]
        public IActionResult HKPStatusData()
        {
            try
            {
                // Bỏ phòng ảo (loại DMR, mã lưu trên phòng là "xxx"): không phải phòng khách nên không cần buồng phòng
                string sql = @"SELECT  [Room Status] = [dbo].[fnGetHkpStatus](r.HKStatusID),z.Code, r.* FROM Room r WITH (NOLOCK) left JOIN Zone z WITH (NOLOCK) ON r.ZoneID = z.ID WHERE r.HKStatusID IN (1,2,3,4) AND NOT EXISTS (SELECT 1 FROM RoomType t WITH (NOLOCK) WHERE t.ID = r.RoomTypeID AND t.IsPseudo = 1)";



                DataTable dt = TextUtils.Select(sql);
                var result = (from d in dt.AsEnumerable()
                              select new
                              {
                                  ID = d["ID"]?.ToString(),
                                  RoomNo = d["RoomNo"]?.ToString(),
                                  RoomName = d["RoomName"]?.ToString(),
                                  Floor = d["Floor"]?.ToString(),
                                  RoomTypeCode = d["RoomTypeCode"]?.ToString(),
                                  RoomTypeID = d["RoomTypeID"]?.ToString(),
                                  FOStatus = !string.IsNullOrEmpty(d["FOStatus"].ToString()) ? d["FOStatus"].ToString() : "",
                                  HKStatusID = !string.IsNullOrEmpty(d["HKStatusID"].ToString()) ? d["HKStatusID"].ToString() : "",
                                  CreatedDate = d["CreateDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["CreateDate"]),
                                  UpdatedDate = d["UpdateDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["UpdateDate"]),
                                  RoomStatus = !string.IsNullOrEmpty(d["Room Status"].ToString()) ? d["Room Status"].ToString() : "",
                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    success = false,
                    message = ex.Message
                });
            }
        }
        #endregion
        #region Room Assignment
        public IActionResult RoomAssignment()
        {
            List<ZoneModel> listzo = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
            ViewBag.ZoneList = listzo;
            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;
            List<ReservationTypeModel> listrtype = PropertyUtils.ConvertToList<ReservationTypeModel>(ReservationTypeBO.Instance.FindAll());
            ViewBag.ReservationTypeList = listrtype;
            List<VIPModel> listvip = PropertyUtils.ConvertToList<VIPModel>(VIPBO.Instance.FindAll());
            ViewBag.VIPList = listvip;
            return PartialView("~/Views/FrontDesk/RoomAssignment.cshtml");
        }
        [HttpGet]
        public IActionResult RoomAssignmentData(DateTime arrival, string groupProfile, string vipcode, string name, string reservationTypeCode, string crsno, string roomTypeCode, string roomNo, string confirmationNo)
        {
            try
            {
                groupProfile = groupProfile ?? "";
                vipcode = vipcode ?? "";
                name = name ?? "";
                reservationTypeCode = reservationTypeCode ?? "";
                crsno = crsno ?? "";
                roomTypeCode = roomTypeCode ?? "";
                roomNo = roomNo ?? "";
                confirmationNo = confirmationNo ?? "";


                DataTable dataTable = _iHouseKeepingService.RoomAssignmentData(arrival, groupProfile, vipcode, name, reservationTypeCode, crsno, roomTypeCode, roomNo, confirmationNo);
                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {

                                  HKStatus = d["HKStatus"] != DBNull.Value ? d["HKStatus"].ToString() : "",
                                  RoomNo = d["RoomNo"] != DBNull.Value ? d["RoomNo"].ToString() : "",
                                  RoomType = d["RoomType"] != DBNull.Value ? d["RoomType"].ToString() : "",
                                  ConfirmationNo = d["ConfirmationNo"] != DBNull.Value ? d["ConfirmationNo"].ToString() : "",
                                  CRSNo = d["CRSNo"] != DBNull.Value ? d["CRSNo"].ToString() : "",
                                  ReservationNo = d["ReservationNo"] != DBNull.Value ? d["ReservationNo"].ToString() : "",
                                  GuestName = d["GuestName"] != DBNull.Value ? d["GuestName"].ToString() : "",
                                  ETA = d["ETA"] != DBNull.Value ? d["ETA"].ToString() : "",

                                  Rms = d["Rms"] != DBNull.Value ? d["Rms"].ToString() : "",

                                  DepartureDate = d["DepartureDate"] != DBNull.Value ? Convert.ToDateTime(d["DepartureDate"]).ToString("dd/MM/yyyy") : "",

                                  Adults = d["Adults"] != DBNull.Value ? Convert.ToInt32(d["Adults"]) : 0,
                                  Child = d["Child"] != DBNull.Value ? Convert.ToInt32(d["Child"]) : 0,
                                  Child1 = d["Child1"] != DBNull.Value ? Convert.ToInt32(d["Child1"]) : 0,
                                  Child2 = d["Child2"] != DBNull.Value ? Convert.ToInt32(d["Child2"]) : 0,

                                  MG = d["MG"] != DBNull.Value ? d["MG"].ToString() : "",
                                  ReservationTypeCode = d["ReservationTypeCode"] != DBNull.Value ? d["ReservationTypeCode"].ToString() : "",
                                  Agent = d["Agent"] != DBNull.Value ? d["Agent"].ToString() : "",
                                  Source = d["Source"] != DBNull.Value ? d["Source"].ToString() : "",
                                  Company = d["Company"] != DBNull.Value ? d["Company"].ToString() : "",
                                  Group = d["Group"] != DBNull.Value ? d["Group"].ToString() : "",

                                  ID = d["ID"] != DBNull.Value ? Convert.ToInt32(d["ID"]) : 0,
                                  ProfileIndividualID = d["ProfileIndividualID"] != DBNull.Value ? Convert.ToInt32(d["ProfileIndividualID"]) : 0,
                                  RoomTypeID = d["RoomTypeID"] != DBNull.Value ? Convert.ToInt32(d["RoomTypeID"]) : 0,
                                  RoomID = d["RoomID"] != DBNull.Value ? Convert.ToInt32(d["RoomID"]) : 0,

                                  Color = d["Color"] != DBNull.Value ? d["Color"].ToString() : "",
                                  ShareRoom = d["ShareRoom"] != DBNull.Value ? d["ShareRoom"].ToString() : "",
                                  Status = d["Status"] != DBNull.Value ? d["Status"].ToString() : "",
                                  RateCodeID = d["RateCodeID"] != DBNull.Value ? Convert.ToInt32(d["RateCodeID"]) : 0

                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
            //  report.DataSource = dataTable;

            // Không cần gán parameter
            // report.RequestParameters = false;

            // return PartialView("_ReportViewerPartial", report);
        }
        #endregion

        #region  PostingMinibar
        public IActionResult PostingMinibar()
        {

            return PartialView();
        }
        [HttpGet]
        public IActionResult GetFolioMiniBar(int roomId)
        {
            try
            {
                string sql = $"SELECT Folio.* FROM Reservation WITH (NOLOCK), Room WITH (NOLOCK), Folio WITH (NOLOCK) where Room.ID = Reservation.RoomID and Reservation.Status = 1 and Folio.ReservationID = Reservation.ID and Room.ID = '{roomId}' ";



                DataTable dt = TextUtils.Select(sql);
                var result = (from d in dt.AsEnumerable()
                              select new
                              {
                                  ID = d["ID"]?.ToString(),
                                  ARNo = d["ARNo"]?.ToString(),
                                  FolioDate = d["FolioDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["FolioDate"]),
                                  FolioNo = d["FolioNo"]?.ToString(),
                                  ReservationID = d["ReservationID"]?.ToString(),
                                  ProfileID = d["ProfileID"]?.ToString(),
                                  AccountName = d["AccountName"]?.ToString(),
                                  Status = d["Status"] == DBNull.Value ? (int?)null : Convert.ToInt32(d["Status"]),
                                  IsMasterFolio = d["IsMasterFolio"] == DBNull.Value ? false : Convert.ToBoolean(d["IsMasterFolio"]),
                                  ConfirmationNo = d["ConfirmationNo"]?.ToString(),
                                  BalanceUSD = d["BalanceUSD"] == DBNull.Value ? 0m : Convert.ToDecimal(d["BalanceUSD"]),
                                  BalanceVND = d["BalanceVND"] == DBNull.Value ? 0m : Convert.ToDecimal(d["BalanceVND"]),
                                  IsPrintVAT = d["IsPrintVAT"] == DBNull.Value ? false : Convert.ToBoolean(d["IsPrintVAT"]),
                                  CreateDate = d["CreateDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["CreateDate"]),
                                  UpdateDate = d["UpdateDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["UpdateDate"]),
                                  UserUpdateID = d["UserUpdateID"]?.ToString(),
                                  UserInsertID = d["UserInsertID"]?.ToString()

                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    success = false,
                    message = ex.Message
                });
            }
        }

        [HttpGet]
        public IActionResult GetMinibarByArticle()
        {
            try
            {
                string sql = $"select * from Article WITH (NOLOCK) where IsMiniBar=1";



                DataTable dt = TextUtils.Select(sql);
                var result = (from d in dt.AsEnumerable()
                              select new
                              {
                                  ID = d["ID"]?.ToString(),
                                  Code = d["Code"]?.ToString(),
                                  Description = d["Description"]?.ToString(),
                                  TransactionCode = d["TransactionCode"]?.ToString(),

                                  DefaultPrice = d["DefaultPrice"] == DBNull.Value ? 0m : Convert.ToDecimal(d["DefaultPrice"]),
                                  CurrencyID = d["CurrencyID"]?.ToString(),

                                  IsActive = d["IsActive"] == DBNull.Value ? false : Convert.ToBoolean(d["IsActive"]),
                                  UnitID = d["UnitID"]?.ToString(),
                                  ConversionUnitID = d["ConversionUnitID"]?.ToString(),

                                  Exchange = d["Exchange"] == DBNull.Value ? 0m : Convert.ToDecimal(d["Exchange"]),
                                  ArticleType = d["ArticleType"]?.ToString(),
                                  Supplement = d["Supplement"]?.ToString(),

                                  CreateDate = d["CreateDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["CreateDate"]),
                                  UpdateDate = d["UpdateDate"] == DBNull.Value ? (DateTime?)null : Convert.ToDateTime(d["UpdateDate"]),

                                  UserUpdateID = d["UserUpdateID"]?.ToString(),
                                  UserInsertID = d["UserInsertID"]?.ToString(),

                                  IsMiniBar = d["IsMiniBar"] == DBNull.Value ? false : Convert.ToBoolean(d["IsMiniBar"]),
                                  IsTransfer = d["IsTransfer"] == DBNull.Value ? false : Convert.ToBoolean(d["IsTransfer"])

                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    success = false,
                    message = ex.Message
                });
            }
        }
        [HttpPost]
        public IActionResult PostingFolio(int roomId, string roomNo, string roomTypeCode, int roomTypeID, int folioid, string accountName, int _RsvID, string transactionCode, string _CurrencyID, string quantity, string articleCode, int price, int userID, string userName)
        {
            try
            {

                ProcessTransactions pt = new ProcessTransactions();
                try
                {
                    #region Mở kết nối và bắt đầu 1 Transaction
                    pt.OpenConnection();
                    pt.BeginTransaction();
                    #endregion

                    #region Lấy ra thông tin của FolioID

                    int _RsvID_Return = 0;
                    int _Amount = 0;
                    int FolioID = folioid;
                    _RsvID = _RsvID_Return;
                    string _TransCode = transactionCode;
                    int _RmID = roomId;
                    int _RmTypeID = roomTypeID;
                    string reservationID = _RsvID.ToString();
                    string _RmTypeCode = roomTypeCode;
                    string _Quan = quantity;
                    string _ArCode = articleCode;
                    _Amount = price * int.Parse(_Quan);
                    #endregion

                    if (FolioID > 0)
                    {
                        #region Khai báo Model

                        FolioDetailModel mFD_Detail = new FolioDetailModel();
                        FolioDetailModel mFD_Master = new FolioDetailModel();

                        #endregion

                        #region Lấy ra thông tin của TransCode

                        //lấy Transactions từ aticle

                        TransactionsModel mT = new TransactionsModel();
                        List<TransactionsModel> lst = PropertyUtils.ConvertToList<TransactionsModel>(TransactionsBO.Instance.FindByAttribute("Code", _TransCode));


                        if (lst.Count > 0)
                        {
                            mT = (TransactionsModel)lst[0];
                        }
                        else
                        {

                            return Json(new { success = false, message = "Cant not find Adjustment Code {0} in Transactions" });
                        }

                        #endregion

                        #region Gán giá trị cho các biến Static
                        //datdp(06.10.11)
                        //Tan(01.02.18) ANh hòa bảo bỏ qua
                        //if (_IsPostedAR == true)
                        //{
                        //    mFD_Detail.IsPostedAR = true;
                        //    mFD_Master.IsPostedAR = true;
                        //}
                        //else
                        //{
                        //    mFD_Detail.IsPostedAR = false;
                        //    mFD_Master.IsPostedAR = false;
                        //}
                        mFD_Detail.IsPostedAR = false;
                        mFD_Master.IsPostedAR = false;

                        //if (_ProID != 0)
                        //{
                        //    mFD_Detail.ProfitCenterID = _ProID;
                        //    mFD_Detail.ProfitCenterCode = _ProCode;
                        //}
                        //else
                        //{
                        //    mFD_Detail.ProfitCenterID = ProfitCenterID;
                        //    mFD_Detail.ProfitCenterCode = ProfitCenterCode;
                        //}
                        mFD_Detail.ProfitCenterID = 0;
                        mFD_Detail.ProfitCenterCode = "";

                        //lấy room ID
                        mFD_Detail.RoomID = _RmID;
                        mFD_Detail.RoomTypeID = _RmTypeID;
                        mFD_Detail.RoomType = _RmTypeCode;
                        mFD_Detail.Status = false;

                        mFD_Detail.CurrencyID = _CurrencyID;
                        mFD_Detail.CurrencyMaster = "";

                        mFD_Detail.ReservationID = Int32.Parse(reservationID);
                        mFD_Detail.OriginReservationID = Int32.Parse(reservationID);

                        mFD_Detail.FolioID = FolioID;
                        mFD_Detail.OriginFolioID = mFD_Detail.FolioID;

                        mFD_Detail.Quantity = int.Parse(_Quan);
                        mFD_Detail.TransactionDate = DateTime.Now;
                        mFD_Detail.PackageID = 0;

                        mFD_Detail.UserInsertID = userID;
                        mFD_Detail.UserUpdateID = userID;
                        mFD_Detail.CreateDate = DateTime.Now;
                        mFD_Detail.UpdateDate = DateTime.Now;
                        //if (AutoPosting == true)
                        //{
                        //    mFD_Detail.UserID = 0;
                        //    mFD_Detail.UserName = "$$";
                        //    mFD_Detail.CashierNo = "";
                        //    mFD_Detail.ShiftID = 0;
                        //}
                        //else
                        //{
                        mFD_Detail.UserID = userID;
                        mFD_Detail.UserName = userName;
                        mFD_Detail.CashierNo = userName;
                        mFD_Detail.ShiftID = 0;
                        //}
                        //if (_ProID != 0)
                        //{
                        //    mFD_Master.ProfitCenterID = _ProID;
                        //    mFD_Master.ProfitCenterCode = _ProCode;
                        //}
                        //else
                        //{
                        //    mFD_Master.ProfitCenterID = ProfitCenterID;
                        //    mFD_Master.ProfitCenterCode = ProfitCenterCode;
                        //}
                        mFD_Master.ProfitCenterID = 0;
                        mFD_Master.ProfitCenterCode = "";

                        mFD_Master.Status = false;

                        mFD_Master.CurrencyID = _CurrencyID;
                        mFD_Master.CurrencyMaster = _CurrencyID;

                        mFD_Master.RoomID = _RmID;
                        mFD_Master.RoomTypeID = _RmTypeID;
                        mFD_Master.RoomType = _RmTypeCode;

                        mFD_Master.ReservationID = Int32.Parse(reservationID);
                        mFD_Master.OriginReservationID = Int32.Parse(reservationID);

                        mFD_Master.FolioID = FolioID;
                        mFD_Master.OriginFolioID = mFD_Master.FolioID;

                        mFD_Master.Quantity = int.Parse(_Quan);
                        mFD_Master.TransactionDate = DateTime.Now;
                        mFD_Master.PackageID = 0;

                        mFD_Master.UserInsertID = userID;
                        mFD_Master.UserUpdateID = userID;
                        mFD_Master.CreateDate = DateTime.Now;
                        mFD_Master.UpdateDate = DateTime.Now;
                        //if (AutoPosting == true)userID
                        //{
                        //    mFD_Master.UserID = 0;
                        //    mFD_Master.UserName = "$$";
                        //    mFD_Master.CashierNo = "";
                        //    mFD_Master.ShiftID = 0;
                        //}
                        //else
                        //{
                        mFD_Master.UserID = userID;
                        mFD_Master.UserName = userName;
                        mFD_Master.CashierNo = userName;
                        mFD_Master.ShiftID = 0;
                        //}
                        #endregion

                        #region Kiểm tra xem Transaction này có ở trong Generate ?

                        List<GenerateTransactionModel> arr = PropertyUtils.ConvertToList<GenerateTransactionModel>(GenerateTransactionBO.Instance.FindByAttribute("TransactionCode", _TransCode));
                        #endregion

                        bool TaxInclude = true;
                        #region Nếu chưa tồn tại trong Generate.
                        if ((arr == null) || (arr.Count == 0))
                        {

                            //Gán thông tin cho các propertie còn lại
                            mFD_Detail.IsSplit = false;
                            mFD_Detail.Reference = "";
                            mFD_Detail.Supplement = "";

                            mFD_Detail.TransactionGroupID = mT.TransactionGroupID;
                            mFD_Detail.TransactionSubgroupID = mT.TransactionSubGroupID;
                            mFD_Detail.GroupCode = mT.GroupCode;
                            mFD_Detail.SubgroupCode = mT.SubgroupCode;
                            mFD_Detail.GroupType = mT.GroupType;

                            mFD_Detail.ArticleCode = _ArCode;
                            mFD_Detail.TransactionCode = mT.Code;
                            ////tan ân
                            //if (_TransDesc.Length > 0)
                            //    mFD_Detail.Description = _TransDesc;//mT.Description;
                            //else
                            mFD_Detail.Description = mT.Description;
                            mFD_Detail.Amount = _Amount;
                            mFD_Detail.AmountBeforeTax = _Amount;
                            mFD_Detail.Price = mFD_Detail.Amount / mFD_Detail.Quantity;

                            mFD_Detail.AmountMaster = TextUtils.ExchangeCurrency(DateTime.Now, _CurrencyID, _CurrencyID, _Amount);
                            mFD_Detail.AmountMasterBeforeTax = mFD_Detail.AmountMaster;

                            mFD_Detail.AmountGross = mFD_Detail.Amount;
                            mFD_Detail.AmountMasterGross = mFD_Detail.AmountMaster;

                            mFD_Detail.PostType = 1;
                            mFD_Detail.RowState = 1;

                            //Thực hiện Post
                            mFD_Detail.ID = (int)pt.Insert(mFD_Detail);

                            mFD_Detail.InvoiceNo = mFD_Detail.ID.ToString();
                            mFD_Detail.TransactionNo = mFD_Detail.ID.ToString();

                            pt.Update(mFD_Detail);
                            ////Update số dư.
                            ////tan 010218 tam thoi bo qua chua biet
                            //UpdateBalance(_RsvID, FolioID, pt, ref _Message);

                            //// Ghi histoty
                            //if (mFD_Detail.GroupType != 1)
                            //    ActionPosting.InsertHistory(pt, _SysDate, _BusinessDate, mFD_Detail.FolioID, mFD_Detail.FolioID, mFD_Detail.InvoiceNo, ActionPosting.HistoryType.Basic_Post,
                            //        ActionPosting.GetActionText(ActionPosting.HistoryType.Basic_Post, mFD_Detail.TransactionCode, mFD_Detail.Description),
                            //        Global.UserName, mFD_Detail.TransactionCode, mFD_Detail.Description, mFD_Detail.Amount, mFD_Detail.Supplement, "", "", "");
                            //else
                            //    ActionPosting.InsertHistory(pt, _SysDate, _BusinessDate, mFD_Detail.FolioID, mFD_Detail.FolioID, mFD_Detail.InvoiceNo, ActionPosting.HistoryType.Payment,
                            //        ActionPosting.GetActionText(ActionPosting.HistoryType.Payment, mFD_Detail.TransactionCode, mFD_Detail.Description),
                            //        Global.UserName, mFD_Detail.TransactionCode, mFD_Detail.Description, mFD_Detail.Amount, mFD_Detail.Supplement, "", "", "");
                            //Trả về thông tin
                            //_AmountReturn = mFD_Detail.Amount;
                            //_AmountLocalReturn = mFD_Detail.AmountMaster;
                            //_TransNoReturn = mFD_Detail.TransactionNo;
                        }
                        #endregion

                        #region Nếu đã tồn tại trong Generate -> lấy ra và thực hiện
                        else
                        {
                            #region Khai báo biến
                            decimal s1 = 0, s2 = 0, s3 = 0;
                            decimal CurrentAmount = 0;
                            decimal BaseAmount = _Amount;
                            decimal Rate = 0;
                            GenerateTransactionModel mGT;
                            #endregion

                            #region Lấy ra thông tin của amount trước thuế
                            if (TaxInclude == true)
                                BaseAmount = GetAmount(arr, Convert.ToDecimal(BaseAmount));
                            #endregion

                            #region Insert dòng tổng

                            mFD_Master.IsSplit = true;
                            mFD_Master.Reference = "";
                            mFD_Master.Supplement = "";

                            mFD_Master.TransactionGroupID = mT.TransactionGroupID;
                            mFD_Master.TransactionSubgroupID = mT.TransactionSubGroupID;
                            mFD_Master.GroupCode = mT.GroupCode;
                            mFD_Master.SubgroupCode = mT.SubgroupCode;
                            mFD_Master.GroupType = mT.GroupType;

                            mFD_Master.ArticleCode = _ArCode;
                            mFD_Master.TransactionCode = mT.Code;

                            ////Tân tạm bỏ
                            //if (_TransDesc.Length > 0)
                            //    mFD_Master.Description = _TransDesc;//mT.Description;
                            //else
                            mFD_Master.Description = mT.Description;

                            mFD_Master.Quantity = Int32.Parse(_Quan);

                            mFD_Master.Price = 0;
                            mFD_Master.Amount = 0;
                            mFD_Master.AmountMaster = 0;
                            mFD_Master.AmountBeforeTax = 0;
                            mFD_Master.AmountMasterBeforeTax = 0;

                            mFD_Master.PostType = 2;
                            mFD_Master.RowState = 1;

                            mFD_Master.ID = (int)pt.Insert(mFD_Master);

                            mFD_Master.InvoiceNo = mFD_Master.ID.ToString();
                            mFD_Master.TransactionNo = mFD_Master.ID.ToString();
                            #endregion

                            for (int j = 0; j < arr.Count; j++)
                            {
                                #region Đổ dữ liệu vào Model
                                mGT = (GenerateTransactionModel)arr[j];
                                #endregion

                                #region Lấy ra  CurrentAmount
                                if (mGT.Type == 0)
                                {
                                    if (mGT.BaseAmount == 0)
                                        CurrentAmount = (mGT.Percentage * BaseAmount) / 100;
                                    else if (mGT.BaseAmount == 1)
                                        CurrentAmount = (mGT.Percentage * s1) / 100;
                                    else if (mGT.BaseAmount == 2)
                                        CurrentAmount = (mGT.Percentage * s2) / 100;
                                    else
                                        CurrentAmount = (mGT.Percentage * s3) / 100;
                                }
                                else if (mGT.Type == 1)
                                {
                                    CurrentAmount = mGT.Amount;
                                }
                                CurrentAmount = GetAmountFormat(CurrentAmount);
                                #endregion

                                #region Lấy dữ liệu vào s1,s2,s3
                                if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == false) && (mGT.Subtotal3 == false))
                                {
                                    s1 = s1 + CurrentAmount;
                                }
                                else if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == true) && (mGT.Subtotal3 == false))
                                {
                                    s1 = s1 + CurrentAmount;
                                    s2 = CurrentAmount;
                                }
                                else if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == false) && (mGT.Subtotal3 == true))
                                {
                                    s1 = s1 + CurrentAmount;
                                    s3 = CurrentAmount;
                                }
                                else if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == true) && (mGT.Subtotal3 == true))
                                {
                                    s1 = s1 + CurrentAmount;
                                    s2 = CurrentAmount;
                                    s3 = CurrentAmount;
                                }
                                #endregion

                                #region Đổ dữ liệu vào model Model

                                mFD_Detail.IsSplit = false;
                                mFD_Detail.PostType = 2;
                                mFD_Detail.RowState = 2;

                                mFD_Detail.TransactionGroupID = mGT.TransactionGroupID;
                                mFD_Detail.TransactionSubgroupID = mGT.TransactionSubGroupID;
                                mFD_Detail.GroupCode = mGT.GroupCode;
                                mFD_Detail.SubgroupCode = mGT.SubgroupCode;
                                mFD_Detail.GroupType = mGT.GroupType;

                                mFD_Detail.TransactionCode = mGT.TransactionCodeDetail;
                                mFD_Detail.Description = mGT.Description;

                                if ((TaxInclude == true) && (j == arr.Count - 1))
                                    mFD_Detail.Amount = _Amount - mFD_Master.Amount;
                                else
                                    mFD_Detail.Amount = GetAmountFormat(CurrentAmount);
                                mFD_Detail.AmountBeforeTax = mFD_Detail.Amount;
                                mFD_Detail.Price = mFD_Detail.Amount / mFD_Detail.Quantity;
                                mFD_Detail.AmountGross = mFD_Detail.Amount;
                                if (j == 0)
                                {
                                    // Tính ra tỉ giá nếu là dòng dầu
                                    mFD_Detail.AmountMaster = TextUtils.ExchangeCurrency(DateTime.Now, _CurrencyID, _CurrencyID, mFD_Detail.Amount);
                                    Rate = mFD_Detail.AmountMaster / mFD_Detail.Amount;
                                    // Nếu là dòng đầu -> insert giá trước thuế.
                                    mFD_Master.AmountBeforeTax = mFD_Detail.Amount;
                                    mFD_Master.AmountMasterBeforeTax = mFD_Detail.AmountMaster;
                                }
                                else
                                    mFD_Detail.AmountMaster = mFD_Detail.Amount * Rate;

                                mFD_Detail.AmountMasterBeforeTax = mFD_Detail.AmountMaster;
                                mFD_Detail.AmountMasterGross = mFD_Detail.AmountMaster;

                                #endregion

                                #region Insert Du lieu

                                mFD_Detail.InvoiceNo = mFD_Master.InvoiceNo;
                                mFD_Detail.TransactionNo = mFD_Master.TransactionNo;
                                mFD_Detail.ID = (int)pt.Insert(mFD_Detail);

                                mFD_Master.AmountMaster = mFD_Master.AmountMaster + mFD_Detail.AmountMaster;
                                mFD_Master.Amount = mFD_Master.Amount + mFD_Detail.Amount;

                                #endregion
                            }
                            // Tính giá Gross
                            mFD_Master.AmountGross = mFD_Master.Amount;
                            mFD_Master.AmountMasterGross = mFD_Master.AmountMaster;
                            // Tính giá Net nếu số tiền nhập vào là giá sau thuế
                            if (TaxInclude == true)
                            {
                                mFD_Master.Amount = _Amount;
                                mFD_Master.AmountMaster = _Amount * Rate;
                            }
                            mFD_Master.Price = mFD_Master.Amount / mFD_Master.Quantity;

                            pt.Update(mFD_Master);
                            //Update số dư.
                            //UpdateBalance(_RsvID, FolioID, pt, ref _Message);

                            // Ghi histoty
                            //if (mFD_Master.GroupType != 1)
                            //    ActionPosting.InsertHistory(pt, _SysDate, _BusinessDate, mFD_Master.FolioID, mFD_Master.FolioID, mFD_Master.InvoiceNo, ActionPosting.HistoryType.Gen_Post,
                            //        ActionPosting.GetActionText(ActionPosting.HistoryType.Gen_Post, mFD_Master.TransactionCode, mFD_Master.Description),
                            //        Global.UserName, mFD_Master.TransactionCode, mFD_Master.Description, mFD_Master.Amount, mFD_Master.Supplement, "", "", "");
                            //else
                            //    ActionPosting.InsertHistory(pt, _SysDate, _BusinessDate, mFD_Master.FolioID, mFD_Master.FolioID, mFD_Master.InvoiceNo, ActionPosting.HistoryType.Payment,
                            //        ActionPosting.GetActionText(ActionPosting.HistoryType.Payment, mFD_Master.TransactionCode, mFD_Master.Description),
                            //        Global.UserName, mFD_Master.TransactionCode, mFD_Master.Description, mFD_Master.Amount, mFD_Master.Supplement, "", "", "");

                            ////Trả về thông tin
                            //_AmountReturn = mFD_Master.Amount;
                            //_AmountLocalReturn = mFD_Master.AmountMaster;
                            //_TransNoReturn = mFD_Master.TransactionNo;
                        }
                        #endregion

                        #region Commit-Return
                        pt.CommitTransaction();
                        pt.CloseConnection();
                        string[] strArrayReturn1 = { "true" };
                        return Json(new { success = true, message = "Posting successfully." });
                        #endregion

                    }
                    else if (FolioID == -1)
                    {
                        string _Message = "Folio is locked.";
                        string[] strArrayReturn = { "false", _Message };
                        return Json(new { success = false, message = _Message });

                    }
                    else
                    {
                        string[] strArrayReturn = { "true" };
                        return Json(new { success = true, message = "Posting successfully." });
                    }
                }
                catch (Exception ex)
                {
                    pt.CloseConnection();
                    string _Message = ex.Message;
                    string[] strArrayReturn = { "false", _Message };
                    return Json(new { success = false, message = _Message });

                }




            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        decimal GetAmount(List<GenerateTransactionModel> arr, decimal InputAmount)
        {
            #region Khai báo biến

            string s1 = "B0", s2 = "B0", s3 = "B0";
            string BaseAmount = "B";
            string CurrentAmount = "";

            GenerateTransactionModel mGT;

            string result = "";

            #endregion

            for (int i = 0; i < arr.Count; i++)
            {
                #region Do du lieu vao Model
                mGT = (GenerateTransactionModel)arr[i];
                #endregion

                #region Lay ra CurrentAmount

                if (mGT.BaseAmount == 0)
                    CurrentAmount = "B" + Convert.ToString(Convert.ToDecimal(mGT.Percentage) / 100);
                else if (mGT.BaseAmount == 1)
                    CurrentAmount = "B" + (mGT.Percentage * GetNumber(s1)) / 100;
                else if (mGT.BaseAmount == 2)
                    CurrentAmount = "B" + (mGT.Percentage * GetNumber(s2)) / 100;
                else
                    CurrentAmount = "B" + (mGT.Percentage * GetNumber(s3)) / 100;

                #endregion

                #region Lay du lieu vao s1,s2,s3
                if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == false) && (mGT.Subtotal3 == false))
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(CurrentAmount));
                }
                else if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == true) && (mGT.Subtotal3 == false))
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(CurrentAmount));
                    s2 = CurrentAmount;
                }
                else if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == false) && (mGT.Subtotal3 == true))
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(CurrentAmount));
                    s3 = CurrentAmount;
                }
                else if ((mGT.Subtotal1 == true) && (mGT.Subtotal2 == true) && (mGT.Subtotal3 == true))
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(CurrentAmount));
                    s2 = CurrentAmount;
                    s3 = CurrentAmount;
                }
                #endregion

                if (result.Equals(""))
                    result = CurrentAmount;
                else
                    result = "B" + (GetNumber(result) + GetNumber(CurrentAmount));
            }

            return InputAmount / GetNumber(result);
        }
        decimal GetNumber(string InputAmount)
        {
            return Convert.ToDecimal(InputAmount.Trim('B'));
        }
        decimal GetAmountFormat(decimal Amount)
        {
            Decimal Result = Convert.ToDecimal(Amount.ToString("###,###,###.00"));
            return Result;
        }

        #endregion
    }
}

