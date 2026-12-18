using Microsoft.Extensions.Logging;
using BaseBusiness.Auth;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using System.Data;

namespace FrontDesk.Controllers;

public partial class FrontDeskController
{
    [HttpGet]
    [RequireFunction("fo_HuneKeyRoom_web")]
    public IActionResult HuneKeyRoom()
    {
        ViewBag.HuneZones = PropertyUtils.ConvertToList<ZoneModel>(ZoneBO.Instance.FindAll());
        return PartialView("~/Views/FrontDesk/HuneKeyRoom.cshtml");
    }

    [HttpGet]
    [RequireFunction("fo_HuneKeyRoom_web")]
    public IActionResult SearchHuneKeyGuests(string room = "", string name = "", string group = "",
        string company = "", string confirmationNo = "", string crsNo = "", int zoneId = 0,
        int guestType = 0, int typeSearch = 2)
    {
        if (guestType < 0 || guestType > 2 || typeSearch < 0 || typeSearch > 3)
            return BadRequest(new { message = "Invalid guest filter." });
        try
        {
            var date = TextUtils.GetBusinessDate().ToString("yyyy/MM/dd");
            var dt = TextUtils.getTable("spSearchGuestCreateKey",
                new SqlParameter("@Room", room ?? ""), new SqlParameter("@Name", name ?? ""),
                new SqlParameter("@Group", group ?? ""), new SqlParameter("@Company", company ?? ""),
                new SqlParameter("@Block", ""), new SqlParameter("@Party", ""),
                new SqlParameter("@ArrivalDateFrom", SqlDbType.NVarChar, 30) { Value = date },
                new SqlParameter("@ArrivalDateTo", SqlDbType.NVarChar, 30) { Value = date },
                new SqlParameter("@OrderBy", SqlDbType.Int) { Value = 0 }, new SqlParameter("@ConfirmationNo", confirmationNo ?? ""),
                new SqlParameter("@CRSNo", crsNo ?? ""), new SqlParameter("@Package", ""),
                new SqlParameter("@GuestType", SqlDbType.NVarChar, 3) { Value = guestType.ToString() },
                new SqlParameter("@ZoneID", SqlDbType.Int) { Value = zoneId },
                new SqlParameter("@TypeSearch", SqlDbType.Int) { Value = typeSearch });
            var rows = dt.AsEnumerable().Select(row => dt.Columns.Cast<DataColumn>().ToDictionary(
                col => col.ColumnName, col => row[col] == DBNull.Value ? null : row[col])).ToList();
            return Json(rows);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Cannot search Hune key room guests");
            return StatusCode(500, new { message = "Cannot load the key room guest list." });
        }
    }
}
