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
    public IActionResult SmcCardBalance(string cardNo, int folioId, int reservationId)
    {
        if (HttpContext.Session.GetInt32("UserID") is not > 0) return Unauthorized();
        try
        {
            using var connection = new SqlConnection(_configuration.GetConnectionString("DefaultConnection"));
            connection.Open();
            var quote = new SmcPaymentService(_configuration).EvaluateBenefit(connection, null, cardNo, folioId, reservationId);
            return Json(new { code = 0, cardNo = SmcPaymentService.Card(cardNo), balance = quote.Balance, cardType = quote.CardType,
                grossAmount = quote.GrossAmount, discountAmount = quote.DiscountAmount, netAmount = quote.NetAmount, benefits = quote.Groups });
        }
        catch (Exception ex) { return Json(new { code = 1, msg = ex.Message }); }
    }
}
