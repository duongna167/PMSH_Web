using System.Data;
using System.Globalization;
using System.Reflection;
using System.Text.Json;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Primitives;
using Reservation.Controllers;
using Reservation.Dto;
using Miscellaneous.Services.Implements;
using Miscellaneous.Services.Interfaces;

internal static class ReservationCardIdChecks
{
    public static void Run(IConfiguration config, SqlConnection connection, bool includeMealTransfer = false)
    {
        object Scalar(string sql)
        {
            using var command = new SqlCommand(sql, connection);
            return command.ExecuteScalar()!;
        }
        void Execute(string sql)
        {
            using var command = new SqlCommand(sql, connection);
            command.ExecuteNonQuery();
        }
        void Check(bool condition, string message)
        {
            if (!condition) throw new Exception(message);
            Console.WriteLine("PASS: " + message);
        }
        var oldCulture = CultureInfo.CurrentCulture;
        int profileId = 0, reservationId = 0;
        var businessDate = Convert.ToDateTime(Scalar("SELECT TOP(1) BusinessDate FROM dbo.BusinessDate")).Date;
        var template = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.Profile ORDER BY ID")));
        var profile = (ProfileModel)template.Snapshot();
        profile.ID = 0;
        profile.Account = "Codex, Card preservation fixture";
        profile.Firstname = "Card preservation fixture";
        var model = new ReservationModel();
        foreach (var property in typeof(ReservationModel).GetProperties())
        {
            if (property.PropertyType == typeof(string)) property.SetValue(model, "");
            if (property.PropertyType == typeof(DateTime)) property.SetValue(model, new DateTime(1900, 1, 1));
        }
        int user = Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.Users ORDER BY ID"));
        int roomType = Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.RoomType WHERE IsPseudo=0 ORDER BY ID"));
        int nationality = profile.NationalityID > 0 ? profile.NationalityID : Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.Nationality WHERE ID>0 ORDER BY ID"));
        int market = Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.Market ORDER BY ID"));
        int reservationType = Convert.ToInt32(Scalar("SELECT TOP(1) ID FROM dbo.ReservationType ORDER BY ID"));
        var beforeDate = businessDate;
        try
        {
            CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo("en-US");
            profileId = Convert.ToInt32(ProfileBO.Instance.Insert(profile));
            model.ProfileIndividualId = profileId;
            model.LastName = profile.Account;
            model.FirstName = profile.Firstname;
            model.ConfirmationNo = (ReservationBO.GetTopConfirmationNo() + 100000).ToString(CultureInfo.InvariantCulture);
            model.ReservationNo = "0"; // Fixture cannot be picked up by a running Night Audit.
            model.MainGuest = true;
            model.RoomTypeId = model.RtcId = roomType;
            model.RoomType = Convert.ToString(Scalar($"SELECT Code FROM dbo.RoomType WHERE ID={roomType}"))!;
            model.ArrivalDate = model.OriginalArrivalDate = businessDate;
            model.DepartureDate = model.OriginalDepartureDate = businessDate.AddDays(1);
            model.NoOfNight = model.NoOfRoom = 1;
            model.NoOfAdult = 2;
            model.CurrencyId = "VND";
            model.Rate = model.RateAfterTax = 1000000;
            model.ReservationTypeId = reservationType;
            model.ReservationTypeCode = Convert.ToString(Scalar($"SELECT Code FROM dbo.ReservationType WHERE ID={reservationType}"))!;
            model.UserInsertId = model.UserUpdateId = user;
            model.CreateDate = model.UpdateDate = DateTime.Now;
            model.CardId = "TEST-CARD-001";
            reservationId = Convert.ToInt32(ReservationBO.Instance.Insert(model));
            Execute($"UPDATE dbo.Reservation SET ShareRoom={reservationId} WHERE ID={reservationId}");
            if (includeMealTransfer)
            {
                int packageId = Convert.ToInt32(Scalar("SELECT ISNULL(MIN(ID),0) FROM dbo.Package WHERE Active=1 AND Breakfast=1 AND Lunch=1 AND Dinner=1"));
                Check(packageId > 0, "a full-board package is available for the isolated meal fixture");
                Execute($"UPDATE dbo.Reservation SET DepartureDate='{businessDate.AddDays(2):yyyyMMdd}' WHERE ID={reservationId}");
                ReservationPackageBO.Instance.Insert(new ReservationPackageModel
                {
                    ReservationID = reservationId, PackageID = packageId, BeginDate = businessDate,
                    EndDate = businessDate.AddDays(2), Quantity = 1, CurrencyID = "VND"
                });
                foreach (var date in new[] { businessDate, businessDate.AddDays(1) })
                    ReservationRateBO.Instance.Insert(new ReservationRateModel
                    { ReservationID = reservationId, RateDate = date, CurrencyID = "VND" });
                Execute(ReservationMealSync.BuildSql(reservationId, businessDate));
                Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={reservationId} AND Breakfast=1 AND Lunch=0 AND Dinner=0 AND FixedMeal=0")) == 1,
                    "full-board defaults to breakfast only on departure");
                Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.ReservationRate WHERE ReservationID={reservationId} AND RateDate='{businessDate:yyyyMMdd}' AND Dinner=1 AND Lunch=0 AND Breakfast=0")) == 1,
                    "arrival dinner remains available to transfer");
                int TotalMeals() => Convert.ToInt32(Scalar($"SELECT SUM(n) FROM (SELECT CONVERT(int,Breakfast)+CONVERT(int,Lunch)+CONVERT(int,Dinner) n FROM dbo.Reservation WHERE ID={reservationId} UNION ALL SELECT CONVERT(int,Breakfast)+CONVERT(int,Lunch)+CONVERT(int,Dinner) FROM dbo.ReservationRate WHERE ReservationID={reservationId}) meals"));
                int beforeTransfer = TotalMeals();
                var transfer = new MealChangeRequest
                {
                    Type = 0, FromDate = businessDate, FromMeal = 2, ToDate = businessDate.AddDays(2), ToMeal = 1,
                    ReservationIds = new() { reservationId }, Description = "Codex departure meal fixture"
                };
                var service = new MiscellaneousService();
                var moved = service.ProcessMealChange(transfer, "CodexMealCheck", 0);
                Check(moved.Processed == 1 && TotalMeals() == beforeTransfer, "Meal management transfers dinner to departure lunch without adding an extra meal");
                Check(service.ProcessMealChange(transfer, "CodexMealCheck", 0).Processed == 0,
                    "the same dinner cannot be transferred twice");
                Execute(ReservationMealSync.BuildSql(reservationId, businessDate));
                Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={reservationId} AND FixedMeal=1 AND Breakfast=1 AND Lunch=1 AND Dinner=0")) == 1
                    && Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.ReservationRate WHERE ReservationID={reservationId} AND RateDate='{businessDate:yyyyMMdd}' AND FixedMeal=1 AND Dinner=0")) == 1,
                    "package recalculation preserves both ends of the manual transfer");
            }

            SaveReservationRequest Request()
            {
                var request = new SaveReservationRequest();
                foreach (var property in typeof(SaveReservationRequest).GetProperties().Where(property => property.PropertyType == typeof(string)))
                    property.SetValue(request, "0");
                request.ReservationId = reservationId.ToString();
                request.ProfileIndividualId = profileId.ToString();
                request.LastName = model.LastName; request.FirstName = model.FirstName;
                request.RoomTypeId = request.RtcId = roomType.ToString();
                request.RoomId = "0"; request.RoomNo = "";
                request.Nationality = nationality.ToString();
                request.MarketId = market.ToString();
                request.ReservationType = reservationType.ToString(); request.ReservationTypeCode = model.ReservationTypeCode;
                request.RateCode = ""; request.Packages = ""; request.ItemInventory = "0";
                request.Arrival = businessDate.ToString("yyyy-MM-dd"); request.Departure = businessDate.AddDays(2).ToString("yyyy-MM-dd");
                request.PickUpDate = request.DropOffDate = request.Arrival;
                request.DateOfBirth = profile.DateOfBirth.ToString("yyyy-MM-dd");
                request.NoOfRoom = "1"; request.NoOfNight = "2"; request.NoOfAdult = "2";
                request.RateAmount = request.RateAfter = "1000000";
                request.UserId = user.ToString(); request.UserName = "CodexCardCheck";
                request.Eta = "14:00"; request.Etd = "12:00";
                request.Comment = "Card preservation check";
                return request;
            }
            ReservationController Controller() => new(null!, null!, config, null!, null!, null!, null!, null!, null!, null!, null!, null!, null!, null!)
                { ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() } };
            void Success(IActionResult result, string name)
            {
                var json = JsonSerializer.SerializeToElement(((JsonResult)result).Value);
                Check(json.GetProperty("code").GetInt32() == 0, name + ": " + json.GetProperty("msg").GetString());
                Check((string)Scalar($"SELECT CardID FROM dbo.Reservation WHERE ID={reservationId}") == "TEST-CARD-001", name + " keeps the existing CardID");
                if (includeMealTransfer)
                    Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={reservationId} AND FixedMeal=1 AND Breakfast=1 AND Lunch=1 AND Dinner=0")) == 1,
                        name + " preserves the manually transferred departure lunch");
            }
            foreach (int status in new[] { 0, 1, 6 })
            {
                Execute($"UPDATE dbo.Reservation SET Status={status},CardID='TEST-CARD-001' WHERE ID={reservationId}");
                Success(Controller().SaveReservation(Request()), "SaveReservation status " + status);
                Check((string)Scalar($"SELECT Comment FROM dbo.Reservation WHERE ID={reservationId}") == "Card preservation check", "ordinary reservation changes still save");
            }

            var legacyForm = new Dictionary<string, StringValues>(StringComparer.OrdinalIgnoreCase);
            foreach (var property in typeof(SaveReservationRequest).GetProperties().Where(property => property.PropertyType == typeof(string)))
                legacyForm[property.Name] = Convert.ToString(property.GetValue(Request())) ?? "0";
            legacyForm["rsvID"] = reservationId.ToString(); legacyForm["perrsonInCharge"] = "0";
            foreach (bool roomPlan in new[] { false, true })
            {
                Execute($"UPDATE dbo.Reservation SET Status=0,CardID='TEST-CARD-001' WHERE ID={reservationId}");
                var controller = Controller();
                controller.Request.Form = new FormCollection(legacyForm);
                Success(roomPlan ? controller.EditReservationRoomPlan(reservationId) : controller.EditReservation(reservationId), roomPlan ? "EditReservationRoomPlan" : "EditReservation");
            }
            Execute($"UPDATE dbo.Reservation SET Status=0,CardID='' WHERE ID={reservationId}");
            var empty = JsonSerializer.SerializeToElement(((JsonResult)Controller().SaveReservation(Request())).Value);
            Check(empty.GetProperty("code").GetInt32() == 0 && (string)Scalar($"SELECT CardID FROM dbo.Reservation WHERE ID={reservationId}") == "", "a reservation with no issued card stays empty");
            Check(beforeDate == Convert.ToDateTime(Scalar("SELECT TOP(1) BusinessDate FROM dbo.BusinessDate")).Date, "business date unchanged");
        }
        finally
        {
            CultureInfo.CurrentCulture = oldCulture;
            if (reservationId > 0)
            {
                Execute($"DELETE FROM dbo.MealChangeHistory WHERE ReservationID={reservationId}; DELETE FROM dbo.ReservationPackage WHERE ReservationID={reservationId};");
                Execute($"DELETE FROM dbo.ReservationPromotion WHERE ReservationID={reservationId}; DELETE FROM dbo.ReservationItemInventory WHERE ReservationID={reservationId}; DELETE FROM dbo.ReservationRate WHERE ReservationID={reservationId}; DELETE FROM dbo.ReservationOptions WHERE ReservationID={reservationId}; DELETE FROM dbo.ReservationGroupAmountByCurrency WHERE ReservationGroupID IN(SELECT ID FROM dbo.ReservationGroup WHERE ConfirmationNo IN(SELECT ConfirmationNo FROM Reservation WHERE ID={reservationId}) OR ConfirmationNo={model.ConfirmationNo}); DELETE FROM dbo.ReservationGroup WHERE ConfirmationNo IN(SELECT ConfirmationNo FROM Reservation WHERE ID={reservationId}) OR ConfirmationNo={model.ConfirmationNo}; DELETE FROM dbo.ReservationAmountByCurrency WHERE ReservationID={reservationId}; DELETE FROM dbo.ActivityLog WHERE TableName='Reservation' AND ObjectID={reservationId}; DELETE FROM dbo.Reservation WHERE ID={reservationId};");
            }
            if (profileId > 0)
            {
                Execute($"DELETE FROM dbo.ActivityLog WHERE TableName='Profile' AND ObjectID={profileId}; DELETE FROM dbo.Profile WHERE ID={profileId};");
            }
            Check(Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Reservation WHERE ID={reservationId}")) == 0
                && Convert.ToInt32(Scalar($"SELECT COUNT(*) FROM dbo.Profile WHERE ID={profileId}")) == 0, "isolated fixture cleaned up");
        }
    }
}
