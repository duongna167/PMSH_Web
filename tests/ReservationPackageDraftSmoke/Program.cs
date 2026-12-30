using System.Data;
using System.Globalization;
using System.Reflection;
using System.Text.Json;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Reservation.Controllers;
using Reservation.Dto;
using Billing.Services.Implements;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc.Rendering;
using Reservation.Services.Implements;

static void Check(bool value, string message)
{
    if (!value) throw new Exception(message);
    Console.WriteLine("PASS: " + message);
}
static MethodInfo Method(string name) => typeof(ReservationController).GetMethod(name, BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Instance)!;
static JsonElement Result(IActionResult result) => JsonSerializer.SerializeToElement(((JsonResult)result).Value);
var begin = new DateTime(2026, 12, 27);
var validate = Method("ValidateDraftPackage");
void Validate(ReservationPackageDraftRequest draft) => validate.Invoke(null, new object[] { draft, begin, begin.AddDays(2), begin });
Validate(new() { PackageId = 1, Quantity = 2, BeginDate = begin, EndDate = begin.AddDays(1) });
Check(true, "valid package draft accepted");
foreach (var invalid in new[] {
    new ReservationPackageDraftRequest { PackageId = 1, Quantity = 0, BeginDate = begin, EndDate = begin },
    new ReservationPackageDraftRequest { PackageId = 1, Quantity = 1, BeginDate = begin.AddDays(-1), EndDate = begin },
    new ReservationPackageDraftRequest { PackageId = 1, Quantity = 1, BeginDate = begin, EndDate = begin.AddDays(3) },
    new ReservationPackageDraftRequest { PackageId = -1, Quantity = 1, BeginDate = begin, EndDate = begin }
})
{
    bool rejected = false;
    try { Validate(invalid); } catch (TargetInvocationException ex) when (ex.InnerException is ArgumentException) { rejected = true; }
    Check(rejected, "invalid quantity/package/date rejected");
}

if (!args.Contains("--database")) return;
AppContext.SetSwitch("Switch.Microsoft.Data.SqlClient.UseManagedNetworkingOnWindows", true);
// Run from WebApp so the existing database layer reads its normal appsettings.json.
var config = new ConfigurationBuilder().SetBasePath(Directory.GetCurrentDirectory()).AddJsonFile("appsettings.json").Build();
using var connection = new SqlConnection(config.GetConnectionString("DefaultConnection"));
connection.Open();
object Scalar(string sql) { using var command = new SqlCommand(sql, connection); return command.ExecuteScalar()!; }
Check((string)Scalar("SELECT DB_NAME()") == "oneSPMS_new", "integration checks target the test database");
if (args.Contains("--card-id") || args.Contains("--departure-meals"))
{
    ReservationCardIdChecks.Run(config, connection, args.Contains("--departure-meals"));
    return;
}
if (args.Contains("--form-context"))
{
    var formController = new ReservationController(null!, null!, config, new ReservationService(), null!, null!, null!, null!, null!, null!, null!, null!, null!, null!);
    formController.ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() };
    formController.Request.Headers["X-Requested-With"] = "XMLHttpRequest";
    var independent = (PartialViewResult)formController.NewReservation(null!);
    Check(independent.ViewData!["SuppressDuplicateReservationOptionPartials"] is false, "AJAX from an independent page includes Packages and the complete options runtime by default");
    foreach (var name in new[] { "cboPackage", "cboNationality", "cboRoomType", "cboRoom", "cboRoomClass", "cboTransaction" })
        Check(independent.ViewData[name] is IEnumerable<SelectListItem> items && items.Any(), "independent New Reservation initializes " + name);
    var reused = (PartialViewResult)formController.NewReservation(null!, withOptions: false);
    Check(reused.ViewData!["SuppressDuplicateReservationOptionPartials"] is true, "Search Reservation can explicitly reuse its existing options without duplicate dialogs");
    var reopened = (PartialViewResult)formController.NewReservation(null!, withOptions: true);
    Check(reopened.ViewData!["SuppressDuplicateReservationOptionPartials"] is false, "save/reopen can request a fresh options runtime when the old form is replaced");
    return;
}
int syncIndex = Array.IndexOf(args, "--sync-main");
if (syncIndex >= 0 && syncIndex + 1 < args.Length)
{
    int mainID = int.Parse(args[syncIndex + 1]);
    Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={mainID} AND MainGuest=1")) == 1, "explicit main reservation exists");
    var beforeLedger = Scalar($"SELECT ISNULL(SUM(AmountMaster),0) FROM dbo.FolioDetail WHERE ReservationID={mainID} AND RowState=1");
    ReservationPackageSharing.SyncFromMain(mainID);
    Check(Equals(beforeLedger, Scalar($"SELECT ISNULL(SUM(AmountMaster),0) FROM dbo.FolioDetail WHERE ReservationID={mainID} AND RowState=1")), "synchronizing shared package summaries leaves posted totals unchanged");
    Console.WriteLine("Updated inherited package summaries for main reservation " + mainID);
    return;
}
var controller = new ReservationController(null!, null!, config, null!, null!, null!, null!, null!, null!, null!, null!, null!, null!, null!);
var businessDate = TextUtils.GetBusinessDate().Date;
int packageID = 0;
DateTime arrival = businessDate, departure = businessDate.AddDays(1);
foreach (DataRow row in TextUtils.Select("SELECT ID FROM dbo.Package WHERE Active=1 ORDER BY ID").Rows)
{
    for (int day = 0; day < 7; day++)
    {
        var preview = Result(controller.PreviewReservationPackage(Convert.ToInt32(row["ID"]), businessDate.AddDays(day), businessDate.AddDays(day + 1), "VND"));
        if (preview.GetProperty("code").GetInt32() == 0 && preview.GetProperty("totalPriceAfterTax").GetDecimal() > 0)
        { packageID = Convert.ToInt32(row["ID"]); arrival = businessDate.AddDays(day); departure = arrival.AddDays(1); break; }
    }
    if (packageID > 0) break;
}
Check(packageID > 0, "read-only preview finds an active VND package without a reservation ID");
int templateID = Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.Reservation WHERE MainGuest=1 AND ProfileIndividualID>0 AND RoomTypeID>0 ORDER BY ID DESC"));
var template = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(templateID);
int userID = template.UserInsertId;
var draft = new ReservationPackageDraftRequest { PackageId = packageID, Quantity = 2, BeginDate = arrival, EndDate = departure };

// Exercise the real persistence/recalculation routine, then roll back every test row.
int testID = 0;
var pt = new ProcessTransactions();
pt.OpenConnection(); pt.BeginTransaction();
try
{
    var model = (ReservationModel)template.Snapshot();
    model.ID = 0; model.ConfirmationNo = (ReservationBO.GetTopConfirmationNo() + 100000).ToString();
    model.ReservationNo = "1"; model.RoomId = 0; model.RoomNo = ""; model.RateCodeId = 0;
    model.CurrencyId = "VND"; model.ArrivalDate = arrival; model.DepartureDate = departure;
    model.NoOfNight = 1; model.NoOfRoom = 1; model.Status = 0; model.PackageId = 0; model.Packages = "";
    ReservationBO.Instance.PreSavingChecking(model);
    testID = Convert.ToInt32(pt.Insert(model)); model.ID = testID; model.ShareRoom = testID; pt.Update(model);
    Method("SyncReservationRates").Invoke(controller, new object?[] { model, testID, userID, "", true, true, null, pt });
    Method("SaveDraftReservationPackages").Invoke(null, new object[] { model, new List<ReservationPackageDraftRequest> { draft }, userID, "Codex draft smoke", pt });
    var saved = pt.Select($"SELECT COUNT(*) N, MIN(Quantity) Qty FROM dbo.ReservationPackage WHERE ReservationID={testID}");
    Check(Convert.ToInt32(saved.Rows[0]["N"]) > 0 && Convert.ToInt32(saved.Rows[0]["Qty"]) == 2, "package detail rows and quantity saved with reservation transaction");
    Check(!string.IsNullOrWhiteSpace(((ReservationModel)pt.FindByPK("Reservation", testID)).Packages), "reservation package codes recalculated");
    Check(pt.Select($"SELECT ID FROM dbo.ReservationOptions WHERE ReservationID={testID} AND PackageOption=1").Rows.Count > 0, "package option enabled");
    var sharer = (ReservationModel)model.Snapshot();
    sharer.ID = 0; sharer.MainGuest = false; sharer.NoOfRoom = 0; sharer.Rate = sharer.RateAfterTax = 0; sharer.Packages = "";
    int sharerID = Convert.ToInt32(pt.Insert(sharer));
    ReservationBO.CopyTbReservationPackage(testID, sharerID, userID, pt);
    Check(ReservationPackageSharing.ResolveOwnerID(sharerID, pt) == testID, "split room sharer inherits the main guest's packages");
    var inherited = (ReservationModel)pt.FindByPK("Reservation", sharerID);
    Check(inherited.Packages == ((ReservationModel)pt.FindByPK("Reservation", testID)).Packages, "sharer summary displays the main package codes");
    Check(pt.Select($"SELECT ID FROM dbo.ReservationPackage WHERE ReservationID={sharerID}").Rows.Count == 0, "inheritance does not duplicate chargeable package rows");
    ReservationBO.GetAmountByCurrency(sharerID, userID, pt);
    Check(Convert.ToDecimal(pt.Select($"SELECT ISNULL(SUM(AmountAfterTax),0) Amount FROM dbo.ReservationAmountByCurrency WHERE ReservationID={sharerID}").Rows[0]["Amount"]) == 0, "inherited packages do not add a second charge for the sharer");
    pt.UpdateCommand($"UPDATE dbo.Reservation SET ConfirmationNo='99999998' WHERE ID={sharerID}");
    Check(ReservationPackageSharing.ResolveOwnerID(sharerID, pt) == sharerID, "a matching legacy ShareRoom in a different confirmation cannot inherit packages");
}
finally { try { pt.RollBack(); } catch { } finally { pt.CloseConnection(); } }
Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={testID}")) == 0
    && Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.ReservationPackage WHERE ReservationID={testID}")) == 0, "rolling back removes reservation and package details together");

// A bad second package must roll back the complete SaveReservation path, including the first package.
var request = new SaveReservationRequest();
foreach (var property in typeof(SaveReservationRequest).GetProperties().Where(property => property.PropertyType == typeof(string))) property.SetValue(request, "0");
var profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(template.ProfileIndividualId);
request.ReservationId = "0"; request.ProfileIndividualId = profile.ID.ToString();
request.ProfileAgentId = "0"; request.ProfileCompanyId = "0"; request.ItemInventory = "";
request.LastName = profile.Account; request.FirstName = profile.Firstname;
request.Arrival = arrival.ToString("yyyy-MM-dd"); request.Departure = departure.ToString("yyyy-MM-dd");
request.DateOfBirth = profile.DateOfBirth.ToString("yyyy-MM-dd");
request.PickUpDate = request.DropOffDate = request.Arrival;
request.RoomTypeId = template.RoomTypeId.ToString(); request.RtcId = template.RtcId.ToString();
request.ReservationType = template.ReservationTypeId.ToString(); request.ReservationTypeCode = template.ReservationTypeCode;
request.MarketId = template.MarketId.ToString(); request.MarketCode = template.MarketCode;
request.Nationality = profile.NationalityID > 0 ? profile.NationalityID.ToString() : Convert.ToString(Scalar("SELECT TOP(1) ID FROM dbo.Nationality WHERE ID>0 ORDER BY ID"));
request.NoOfRoom = "1"; request.NoOfNight = "1"; request.NoOfAdult = "2"; request.UserId = userID.ToString();
request.UserName = "CodexDraftTest"; request.Eta = "14:00"; request.Etd = "12:00";
request.Packages = ""; request.DraftPackages = new() { draft, new() { PackageId = -1, Quantity = 1, BeginDate = arrival, EndDate = departure } };
string[] tables = { "Reservation", "ReservationPackage", "ReservationRate", "Folio", "ReservationOptions", "ReservationAmountByCurrency", "ReservationGroup", "ReservationGroupAmountByCurrency", "ActivityLog" };
var counts = tables.ToDictionary(table => table, table => Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM dbo.[{table}]")));
string beforeProfile = Convert.ToString(Scalar($"SELECT * FROM dbo.Profile WHERE ID={profile.ID} FOR JSON PATH,INCLUDE_NULL_VALUES"))!;
var failed = Result(controller.SaveReservation(request));
Console.WriteLine("Combined save result: " + failed.GetProperty("msg").GetString());
Check(failed.GetProperty("code").GetInt32() == 1 && failed.GetProperty("msg").GetString()!.Contains("Please select a package"), "invalid second package fails the full reservation save after the first package was processed");
foreach (var table in tables) Check(Convert.ToInt64(Scalar($"SELECT COUNT_BIG(*) FROM dbo.[{table}]")) == counts[table], table + " has no committed rows after failed combined save");
Check(beforeProfile == Convert.ToString(Scalar($"SELECT * FROM dbo.Profile WHERE ID={profile.ID} FOR JSON PATH,INCLUDE_NULL_VALUES")), "profile update also rolls back after package validation failure");

// Regression for the posted room-charge invoice in the user's screenshot: DN has a zero catalog price.
int zeroInvoice = Convert.ToInt32(Scalar(@"SELECT ISNULL(MAX(CONVERT(int,root.InvoiceNo)),0) FROM dbo.FolioDetail root
JOIN dbo.ConfigSystem config ON config.KeyName='RoomCharge_P' AND config.KeyValue=root.TransactionCode
JOIN dbo.ReservationPackage rp ON rp.ReservationID=root.OriginReservationID
JOIN dbo.Package p ON p.ID=rp.PackageID AND p.IncludedInRate=1
WHERE root.RowState=1 AND root.PostType=3 AND rp.Price=0 AND rp.PriceAfterTax=0 AND rp.CreateDate<=root.CreateDate
AND root.TransactionDate>=rp.BeginDate AND root.TransactionDate<rp.EndDate AND rp.PostingRhythmID=1"));
if (zeroInvoice > 0)
{
    string sql = $"SELECT COUNT_BIG(*) FROM dbo.FolioDetail WHERE InvoiceNo='{zeroInvoice}'";
    var beforeCount = Scalar(sql);
    var detail = new PostService().TransactionDetail(zeroInvoice);
    Check(detail.AsEnumerable().Any(row => row["IsPackageInfo"] is true && Convert.ToDecimal(row["Amount"]) == 0), "Billing shows the included zero-priced package alongside posted room/tax details");
    Check(Equals(beforeCount, Scalar(sql)), "viewing included package information does not modify posted accounting entries");
}
