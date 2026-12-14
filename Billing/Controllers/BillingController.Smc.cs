using Billing.Services.Implements;
using BaseBusiness.util;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

namespace Billing.Controllers;
public partial class BillingController
{
    [HttpGet]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public IActionResult SmcCardBalance(string cardNo)
    {
        if (HttpContext.Session.GetInt32("UserID") is not > 0) return Unauthorized();
        try
        {
            using var connection = new SqlConnection(_configuration.GetConnectionString("DefaultConnection"));
            connection.Open();
            var balance = new SmcPaymentService(_configuration).Lookup(connection, null, cardNo);
            return Json(new { code = 0, cardNo = balance.CardNo, balance = balance.Balance });
        }
        catch (Exception ex) { return Json(new { code = 1, msg = ex.Message }); }
    }
}
