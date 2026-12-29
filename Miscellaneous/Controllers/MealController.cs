using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using BaseBusiness.Auth;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Logging;
using Miscellaneous.Services.Interfaces;

namespace Miscellaneous.Controllers
{
    [Route("Meal/[action]")]
    public class MealController : Controller
    {
        private readonly IMiscellaneousService _misc;
        private readonly IMealService _meal;
        private readonly ILogger<MealController> _logger;

        public MealController(IMiscellaneousService misc, IMealService meal, ILogger<MealController> logger)
        {
            _misc = misc;
            _meal = meal;
            _logger = logger;
        }

        [HttpGet, RequireFunction("meal_Main")]
        public IActionResult Index()
        {
            ViewBag.MealBusinessDate = _misc.GetMealBusinessDate().ToString("yyyy-MM-dd");
            ViewBag.Properties = PropertyUtils.ConvertToList<PropertyModel>(PropertyBO.Instance.FindAll())
                .Where(p => p != null && !p.Inactive)
                .OrderBy(p => p.PropertyName)
                .ToList();
            return PartialView("~/Views/Meal/Index.cshtml");
        }

        [HttpGet, RequireFunction("meal_Main", "meal_MealChangeManager", "meal_MealHistory", "meal_ReportMeal")]
        public IActionResult MealConfigs()
        {
            var items = _meal.MealConfigs().Select(x => new { id = x.Id, name = x.Name });
            return Json(new { success = true, items });
        }

        [HttpPost, ValidateAntiForgeryToken, RequireFunction("meal_Main", "meal_MealChangeManager", "meal_MealHistory", "meal_ReportMeal")]
        public IActionResult SaveMealConfig(int id)
        {
            if (!_meal.TrySetMealConfig(id))
                return BadRequest(new { success = false, message = "Please select a restaurant." });
            return Json(new { success = true });
        }

        [HttpPost, ValidateAntiForgeryToken, RequireFunction("meal_Main")]
        public IActionResult UseMeal(string cardId)
        {
            try
            {
                var result = _meal.UseMeal(cardId);
                var g = result.Guest;
                return Json(new
                {
                    success = result.Success,
                    status = result.Status,
                    message = result.Message,
                    shiftName = result.ShiftName,
                    time = result.Time,
                    guest = g == null ? null : new
                    {
                        reservationId = g.ReservationId,
                        name = g.Name,
                        roomNo = g.RoomNo,
                        cardId = g.CardId,
                        arrival = g.Arrival,
                        departure = g.Departure,
                        breakfast = g.Breakfast,
                        lunch = g.Lunch,
                        dinner = g.Dinner,
                        usedBreakfast = g.UsedBreakfast,
                        usedLunch = g.UsedLunch,
                        usedDinner = g.UsedDinner,
                        checkedOut = g.CheckedOut,
                        photos = g.Photos
                    }
                });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Cannot process meal card");
                return StatusCode(500, new { success = false, message = "Cannot process the meal card." });
            }
        }

        [HttpGet, RequireFunction("meal_MealChangeManager")]
        public IActionResult MealChange()
        {
            FillSearchBag();
            return PartialView("~/Views/Meal/MealChange.cshtml");
        }

        [HttpGet, RequireFunction("meal_MealHistory")]
        public IActionResult MealHistory()
        {
            FillSearchBag();
            return PartialView("~/Views/Meal/MealHistory.cshtml");
        }

        [HttpGet, RequireFunction("meal_MealChangeManager", "meal_MealHistory")]
        public IActionResult SearchMealGuests(string confirmationNo, string roomNo, string zone, string guestName, string rsvHolder,
            string cardID, bool roomSharer, DateTime? arrFrom, DateTime? arrTo, int searchType, string excludeIds)
        {
            var status = searchType switch { 1 => "1,6", 2 => "0,5", 3 => "0", 4 => "1", 5 => "6", 6 => "2", _ => "" };
            return Read(() => Rows(_misc.IssuingCardToGuests("", confirmationNo?.Trim(), "", roomNo?.Trim(), zone,
                guestName?.Trim(), rsvHolder?.Trim(), roomSharer ? "" : "Y", "",
                arrFrom ?? DateTime.MinValue, arrTo ?? DateTime.MinValue, status,
                searchType == 7 ? "Y" : "", searchType == 8 ? "Y" : "", cardID?.Trim().Replace("_", ""), excludeIds)));
        }

        [HttpGet, RequireFunction("meal_MealChangeManager", "meal_MealHistory")]
        public IActionResult GetMealGuestInfo(int reservationId) =>
            Read(() => new
            {
                meal = _misc.MealSummary(reservationId),
                history = Rows(_misc.MealChangeHistory(reservationId))
            });

        [HttpGet, RequireFunction("meal_MealChangeManager", "meal_MealHistory")]
        public IActionResult GetMealDetails(int[] reservationIds) =>
            Read(() =>
            {
                var data = _misc.MealDetails(reservationIds ?? Array.Empty<int>());
                return new
                {
                    details = data.Details.Select(x => new
                    {
                        guestname = x.GuestName,
                        date = x.Date,
                        breakfast = x.Breakfast,
                        lunch = x.Lunch,
                        dinner = x.Dinner
                    }),
                    dailyusing = data.DailyUsing.Select(x => new
                    {
                        stt = x.Stt,
                        usingdate = x.UsingDate,
                        breakfast = x.Breakfast,
                        lunch = x.Lunch,
                        dinner = x.Dinner
                    })
                };
            });

        [HttpPost, ValidateAntiForgeryToken, RequireFunction("meal_MealChangeManagerOK")]
        public IActionResult ProcessMealChange(MealChangeRequest request)
        {
            var message = Validate(request);
            if (message != null) return BadRequest(new { success = false, message });
            try
            {
                var result = _misc.ProcessMealChange(request, HttpContext.Session.GetString("LoginName") ?? "",
                    HttpContext.Session.GetInt32(MealRights.SessionKey) ?? 0);
                return Json(new { success = true, processed = result.Processed, skipped = result.Skipped });
            }
            catch (InvalidOperationException ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Cannot process meal change");
                return StatusCode(500, new { success = false, message = "Cannot process meal. No data was changed." });
            }
        }

        [HttpGet, RequireFunction("meal_ReportMeal")]
        public IActionResult MealReport()
        {
            ViewBag.MealBusinessDate = _misc.GetMealBusinessDate().ToString("yyyy-MM-dd");
            return PartialView("~/Views/Meal/MealReport.cshtml");
        }

        [HttpGet, RequireFunction("meal_ReportMeal")]
        public IActionResult GetMealReport(DateTime fromDate, DateTime toDate, int type) =>
            ReadMealReport(fromDate, toDate, () => type is >= 0 and <= 2
                ? _misc.MealReport(fromDate, toDate, type)
                : throw new ArgumentException("Invalid meal change type."));

        [HttpGet, RequireFunction("meal_ReportMeal", "meal_Main")]
        public IActionResult GetMealSearchCustom(DateTime fromDate, DateTime toDate, string mealShiftID = "", string roomNo = "") =>
            ReadMealReport(fromDate, toDate, () => _misc.ReportCustom(fromDate, toDate, mealShiftID, roomNo));

        [HttpGet, RequireFunction("meal_ReportMeal")]
        public IActionResult GetReportCancelMeal(DateTime fromDate, DateTime toDate) =>
            ReadMealReport(fromDate, toDate, () => _misc.ReportCancelMeal(fromDate, toDate));

        [HttpGet, RequireFunction("meal_ReportMeal")]
        public IActionResult GetReportWaiveMeal(DateTime fromDate, DateTime toDate, string mealShift = "", string roomNo = "") =>
            ReadMealReport(fromDate, toDate, () => _misc.ReportWaiveMeal(fromDate, toDate, mealShift, roomNo));

        [HttpGet, RequireFunction("meal_ReportMeal")]
        public IActionResult GetReportUsedBreakFastMeal(DateTime fromDate, DateTime toDate, string roomNo = "") =>
            ReadMealReport(fromDate, toDate, () => _misc.ReportUsedBreakFastMeal(fromDate, toDate, roomNo));

        [HttpGet, RequireFunction("meal_ReportMeal")]
        public IActionResult GetReportUseBreakFastMeal(DateTime fromDate, DateTime toDate, string roomNo = "") =>
            ReadMealReport(fromDate, toDate, () => _misc.ReportUseBreakFastMeal(fromDate, toDate, roomNo));

        [HttpPost, ValidateAntiForgeryToken, RequireFunction("meal_ReportMeal")]
        public IActionResult CancelReportedMeal(int id)
        {
            if (id <= 0) return BadRequest(new { success = false, message = "Please select a meal record." });
            try
            {
                if (!_misc.CancelReportedMeal(id))
                    return BadRequest(new { success = false, message = "Only active meal records from the current business date can be cancelled. Refresh the report and try again." });
                return Json(new { success = true });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Cannot cancel meal record {MealID}", id);
                return StatusCode(500, new { success = false, message = "Cannot cancel the meal record." });
            }
        }

        private void FillSearchBag()
        {
            ViewBag.MealBusinessDate = _misc.GetMealBusinessDate().ToString("yyyy-MM-dd");
            ViewBag.ZoneCodes = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll())
                .Select(z => z.Code).Where(c => !string.IsNullOrWhiteSpace(c)).OrderBy(c => c).ToList();
        }

        private string Validate(MealChangeRequest request)
        {
            if (!ModelState.IsValid || request.FromDate == default || request.ToDate == default
                || request.Type is < 0 or > 3 || request.FromMeal is < 0 or > 2 || request.ToMeal is < 0 or > 2)
                return "Invalid data.";

            var businessDate = _misc.GetMealBusinessDate();
            var from = request.FromDate.Date;
            var to = request.ToDate.Date;
            var errors = new List<string>();

            if (request.Type == 0 && request.FromMeal == request.ToMeal && from == to)
                errors.Add("Please choose date and meal to continue");
            if ((request.Type == 1 || request.Type == 2) && to < from)
                errors.Add("To date >= From date");
            if (to < businessDate)
                errors.Add("To date >= Business date");
            if (from < businessDate)
                errors.Add("From date >= Business date");
            if (request.Type == 0 && request.FromMeal == 0 && request.ToMeal > 0)
                errors.Add("Breakfast cannot move to Lunch or Dinner");
            if (request.ReservationIds == null || request.ReservationIds.Count == 0)
                errors.Add("Please select a guest before");

            return errors.Count == 0 ? null : string.Join("\n", errors);
        }

        private IActionResult Read(Func<object> load)
        {
            try
            {
                return Json(load());
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Cannot load meal data");
                return StatusCode(500, new { success = false, message = "Cannot load data. Please check the database configuration." });
            }
        }

        private IActionResult ReadMealReport(DateTime fromDate, DateTime toDate, Func<DataTable> load)
        {
            if (!ModelState.IsValid || fromDate == default || toDate == default || fromDate.Date > toDate.Date)
                return BadRequest(new { success = false, message = "Please enter a valid date range (From Date <= To Date)." });
            try
            {
                DataTable table = load();
                var rows = table.AsEnumerable().Select(row => table.Columns.Cast<DataColumn>().ToDictionary(
                    col => System.Text.Json.JsonNamingPolicy.CamelCase.ConvertName(col.ColumnName),
                    col => row[col] == DBNull.Value ? null : row[col]));
                return Json(rows);
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Cannot load meal report from {FromDate} to {ToDate}", fromDate, toDate);
                return StatusCode(500, new { success = false, message = "Cannot load meal report. Please check the database configuration." });
            }
        }

        private static List<Dictionary<string, object>> Rows(DataTable table) =>
            table.AsEnumerable().Select(row => table.Columns.Cast<DataColumn>().ToDictionary(
                col => col.ColumnName.ToLowerInvariant(),
                col => row[col] == DBNull.Value ? null : row[col])).ToList();
    }
}
