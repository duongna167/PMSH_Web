using BaseBusiness.Auth;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using DevExpress.Data.Filtering.Helpers;
using DevExpress.Utils.CommonDialogs.Internal;
using DevExpress.Web.Internal;
using DevExpress.XtraPrinting.Preview;
using DevExpress.XtraReports.UI;
using DevExpress.XtraRichEdit.Import.Doc;
using DevExpress.XtraRichEdit.Import.Html;
using DocumentFormat.OpenXml.EMMA;
using DocumentFormat.OpenXml.Packaging;
using DocumentFormat.OpenXml.Spreadsheet;
using DocumentFormat.OpenXml.Wordprocessing;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using Microsoft.IdentityModel.Logging;
using Newtonsoft.Json;
using Reservation.Commons.Helpers;
using Reservation.Dto;
using Reservation.Services.Implements;
using Reservation.Services.Interfaces;
using System;
using System.Buffers.Text;
using System.Collections;
using System.Collections.Generic;
using System.ComponentModel;
using System.Data;
using System.Diagnostics;
using System.Drawing;
using System.Linq;
using System.Net.NetworkInformation;
using System.Security.Cryptography;
using System.Security.Policy;
using System.Text;
using System.Text.Json;
using System.Threading.Tasks;
using System.Transactions;
using System.Xml;
using static DevExpress.CodeParser.CodeStyle.Formatting.Rules;
using static log4net.Appender.RollingFileAppender;
using static Reservation.Dto.ReservationPackageDTO;
using static System.Runtime.InteropServices.JavaScript.JSType;
using Text = DocumentFormat.OpenXml.Wordprocessing.Text;
namespace Reservation.Controllers
{
    public class ReservationController : Controller
    {
        private readonly IConfiguration _configuration;
        private readonly ILogger<ReservationController> _logger;
        private readonly IMemoryCache _cache;
        private readonly IReservationService _iReservationService;
        private readonly IFolioDetailService _iFolioDetailService;
        private readonly IDepositService _iDepositService;
        private readonly IRoutingService _iRoutingService;
        private readonly IGroupReservationService _iGroupReservationService;
        private readonly IMessageService _iMessageService;
        private readonly IShareService _iShareService;
        private readonly IGroupAdminService _iGroupAdminService;
        private readonly IGroupCheckInService _iGroupCheckInService;
        private readonly IWebHostEnvironment _environment;
        private readonly ICancelReservationService _cancelReservation;
        private readonly string _secretKey;
        private readonly string _iv;
        public ReservationController(ILogger<ReservationController> logger,
                IMemoryCache cache, IConfiguration configuration, IReservationService iReservationService, IFolioDetailService folioDetailService,
                IDepositService iDepositService, IRoutingService iRoutingService, IGroupReservationService iGroupReservationService,
                IMessageService iMessageService, IShareService iShareService, IGroupAdminService iGroupAdminService,
                IGroupCheckInService iGroupCheckInService
            , IWebHostEnvironment environment, ICancelReservationService cancel)
        {
            _secretKey = configuration["Encryption:Key"] ?? throw new ArgumentNullException("Encryption:Key is missing in configuration");
            _iv = configuration["Encryption:IV"] ?? throw new ArgumentNullException("Encryption:IV is missing in configuration");

            _cache = cache;
            _logger = logger;
            _configuration = configuration;
            _iReservationService = iReservationService;
            _iFolioDetailService = folioDetailService;
            _iDepositService = iDepositService;
            _iRoutingService = iRoutingService;
            _iGroupReservationService = iGroupReservationService;
            _iMessageService = iMessageService;
            _iShareService = iShareService;
            _iGroupAdminService = iGroupAdminService;
            _iGroupCheckInService = iGroupCheckInService;
            _environment = environment;
            _cancelReservation = cancel;
        }
        [HttpPost]
        public IActionResult EncryptId(int id)
        {
            try
            {
                string encryptedId = Encrypt(id.ToString(), _secretKey, _iv);
                return Json(new { success = true, encryptedId });
            }
            catch (Exception)
            {
                return Json(new { success = false });
            }
        }

        /// <summary>
        /// Chuẩn hóa giờ cho thuộc tính value của &lt;input type="time"&gt; (HH:mm). Giá trị DB thường không đúng định dạng HTML5.
        /// </summary>
        private static string NormalizeTimeForHtmlInput(string? raw, string fallback)
        {
            if (string.IsNullOrWhiteSpace(raw)) return fallback;
            raw = raw.Trim();
            var parts = raw.Split(':');
            if (parts.Length < 2) return fallback;
            if (!int.TryParse(parts[0], out var h) || !int.TryParse(parts[1], out var m))
                return fallback;
            if (h < 0 || h > 23 || m < 0 || m > 59) return fallback;
            return $"{h:D2}:{m:D2}";
        }

        [RequireFunction("resv_ReservationNew")]
        public IActionResult NewReservation(string key, bool withOptions = false)
        {
            int? id = null;
            if (!string.IsNullOrEmpty(key))
            {
                try
                {
                    string decryptedId = Decrypt(key, _secretKey, _iv);
                    id = int.Parse(decryptedId);
                }
                catch (Exception)
                {
                    return BadRequest("Invalid key");
                }
            }

            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

            ViewBag.cboReasonRes = ListItemHelper.GetReasonAdjustForReservationProvider();
            ViewBag.cboNationality = ListItemHelper.GetNationalityProvider();
            ViewBag.cboNationality = ListItemHelper.GetNationalityProvider();
            ViewBag.cboTitle = ListItemHelper.GetTitleProviderRSV();
            ViewBag.cboCity = ListItemHelper.GetCityProvider();
            ViewBag.cboVIP = ListItemHelper.GetVIPProvider();
            ViewBag.cboMemberType = ListItemHelper.GetMemberTypeProvider();

            ViewBag.cboRoomType = ListItemHelper.GetRoomTyeProvider();
            ViewBag.cboCurrency = ListItemHelper.GetCurrencyProvider();
            ViewBag.cboPackage = ListItemHelper.GetPackagesProvider();
            ViewBag.cboReason = ListItemHelper.GetReasonProvider();
            ViewBag.cboReservationType = ListItemHelper.GetReservationTypeProvider();
            ViewBag.cboSource = ListItemHelper.GetSourceProvider();
            ViewBag.cboMarket = ListItemHelper.GetMarketProvider();
            ViewBag.cboAllotmentType = ListItemHelper.GetAllotmentTypeProvider();
            ViewBag.cboZone = ListItemHelper.GetZoneProvider();
            ViewBag.cboPersonInCharge = ListItemHelper.GetPersonInChargeProvider();
            ViewBag.cboPaymentMethod = ListItemHelper.GetPaymentMethodProvider();
            ViewBag.cboPromotion = ListItemHelper.GetPromotionProvider();
            ViewBag.cboGroupPreferenceProvider = ListItemHelper.GetGroupPreferenceProvider();
            ViewBag.cboTransportType = ListItemHelper.GetTransportTypeProvider();
            ViewBag.businesDate = businessDateModel[0].BusinessDate;
            ViewBag.cboItem = ListItemHelper.GetItemInventoryProvider();
            ViewBag.configETA = NormalizeTimeForHtmlInput(_iReservationService.GetConfigETA(), "06:00");
            ViewBag.configETD = NormalizeTimeForHtmlInput(_iReservationService.GetConfigETD(), "12:00");

            ReservationModel reservation = new ReservationModel();
            if (id.HasValue)
            {
                reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(id.Value);
            }
            ViewBag.Reservation = reservation;
            // Ô Member Type / Promotion chọn theo ID, booking lưu mã Member Type và Promotion ở bảng riêng
            int rsvMemberTypeID = 0, rsvPromotionID = 0;
            if (reservation != null && reservation.ID > 0)
            {
                if (!string.IsNullOrEmpty(reservation.MemberType))
                {
                    DataTable dtMT = TextUtils.Select("SELECT TOP 1 ID FROM dbo.MemberType WITH (NOLOCK) WHERE Code = N'" + reservation.MemberType.Replace("'", "''") + "'");
                    if (dtMT.Rows.Count > 0) rsvMemberTypeID = Convert.ToInt32(dtMT.Rows[0]["ID"]);
                }
                DataTable dtPr = TextUtils.Select("SELECT TOP 1 PromotionID FROM dbo.ReservationPromotion WITH (NOLOCK) WHERE ReservationID = " + reservation.ID);
                if (dtPr.Rows.Count > 0 && dtPr.Rows[0]["PromotionID"] != DBNull.Value) rsvPromotionID = Convert.ToInt32(dtPr.Rows[0]["PromotionID"]);
            }
            ViewBag.ReservationMemberTypeID = rsvMemberTypeID;
            ViewBag.ReservationPromotionID = rsvPromotionID;

            if (Request.Headers["X-Requested-With"] == "XMLHttpRequest")
            {
                // NewReservation được nhúng vào modal trên SearchReservation — trang đó đã include
                // Options/* (Billing, Deposit, …). Không render lại để tránh trùng id DOM (modal Billing
                // bị bind nhầm vào bản ẩn, lần đầu mở Billing chỉ thấy Loading).
                // withOptions = true: trang đang mở chưa có các popup Options (mở New Reservation từ trang khác Search Reservation)
                ViewBag.SuppressDuplicateReservationOptionPartials = !withOptions;
                return PartialView(); // hoặc PartialView("_NewReservationPartial")
            }
            return View();
        }

        private string Encrypt(string plainText, string key, string iv)
        {
            using (Aes aes = Aes.Create())
            {
                aes.Key = Encoding.UTF8.GetBytes(key);
                aes.IV = Encoding.UTF8.GetBytes(iv);
                aes.Mode = CipherMode.CBC;
                aes.Padding = PaddingMode.PKCS7;

                using (var encryptor = aes.CreateEncryptor(aes.Key, aes.IV))
                using (var ms = new System.IO.MemoryStream())
                {
                    using (var cs = new CryptoStream(ms, encryptor, CryptoStreamMode.Write))
                    using (var sw = new System.IO.StreamWriter(cs))
                    {
                        sw.Write(plainText);
                    }
                    return Convert.ToBase64String(ms.ToArray());
                }
            }
        }

        private string Decrypt(string cipherText, string key, string iv)
        {
            using (Aes aes = Aes.Create())
            {
                aes.Key = Encoding.UTF8.GetBytes(key);
                aes.IV = Encoding.UTF8.GetBytes(iv);
                aes.Mode = CipherMode.CBC;
                aes.Padding = PaddingMode.PKCS7;

                using (var decryptor = aes.CreateDecryptor(aes.Key, aes.IV))
                using (var ms = new System.IO.MemoryStream(Convert.FromBase64String(cipherText)))
                using (var cs = new CryptoStream(ms, decryptor, CryptoStreamMode.Read))
                using (var sr = new System.IO.StreamReader(cs))
                {
                    return sr.ReadToEnd();
                }
            }
        }

        [RequireFunction("resv_ReservationSearch")]
        public IActionResult SearchReservation()
        {
            FillReservationOptionLookups();
            return View();
        }

        /// <summary>
        /// Các popup tùy chọn đặt phòng (Billing, Check Out, C/O All, Share, Routing...) dùng chung với Search Reservation,
        /// để màn khác (Guest In House của Cashiering) mở lại đúng các popup đó cho một đặt phòng.
        /// </summary>
        [RequireFunction("resv_ReservationSearch", "cash_Manager")]
        public IActionResult ReservationOptionsHost()
        {
            FillReservationOptionLookups();
            return PartialView();
        }

        /// <summary>Danh sách chọn (ViewBag) mà các popup tùy chọn đặt phòng cần.</summary>
        private void FillReservationOptionLookups()
        {

            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.cboNationality = ListItemHelper.GetNationalityProvider();
            ViewBag.cboTitle = ListItemHelper.GetTitleProvider();
            ViewBag.cboCity = ListItemHelper.GetCityProvider();
            ViewBag.cboVIP = ListItemHelper.GetVIPProvider();
            ViewBag.cboMemberType = ListItemHelper.GetMemberTypeProvider();
            //ViewBag.cboProfileAgent = ListItemHelper.GetProfileAgentProvider();
            //ViewBag.cboProfileCompany = ListItemHelper.GetProfileCompanyProvider();'
            //ViewBag.cboProfileContact = ListItemHelper.GetProfileContactProvider();
            ViewBag.cboRoomType = ListItemHelper.GetRoomTyeProvider();
            ViewBag.cboCurrency = ListItemHelper.GetCurrencyProvider();
            ViewBag.cboPackage = ListItemHelper.GetPackagesProvider();
            ViewBag.cboReason = ListItemHelper.GetReasonProvider();
            ViewBag.cboReservationType = ListItemHelper.GetReservationTypeProvider();
            ViewBag.cboSource = ListItemHelper.GetSourceProvider();
            ViewBag.cboMarket = ListItemHelper.GetMarketProvider();
            ViewBag.cboZone = ListItemHelper.GetZoneProvider();
            ViewBag.cboRoomType = ListItemHelper.GetRoomTyeProvider();
            ViewBag.cboRoom = ListItemHelper.GetRoomProvider();
            ViewBag.cboRoomClass = ListItemHelper.GetRoomClassProvider();
            //ViewBag.cboProfile = ListItemHelper.GetProfileProvider();
            ViewBag.cboAllotmentType = ListItemHelper.GetAllotmentTypeProvider();
            ViewBag.cboPersonInCharge = ListItemHelper.GetPersonInChargeProvider();
            ViewBag.cboPaymentMethod = ListItemHelper.GetPaymentMethodProvider();
            ViewBag.cboPromotion = ListItemHelper.GetPromotionProvider();
            ViewBag.cboGroupPreferenceProvider = ListItemHelper.GetGroupPreferenceProvider();
            ViewBag.cboTransportType = ListItemHelper.GetTransportTypeProvider();
            ViewBag.businesDate = businessDateModel[0].BusinessDate;
            ViewBag.cboItem = ListItemHelper.GetItemInventoryProvider();
            ViewBag.cboTransaction = ListItemHelper.GetTransactionProvider(true, "Choose Transaction");
        }


        [RequireFunction("resv_ReservationNew")]
        public IActionResult NewGroupReservation()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.businesDate = businessDateModel[0].BusinessDate;
            ViewBag.cboMarket = ListItemHelper.GetMarketProvider();
            ViewBag.cboCity = ListItemHelper.GetCityProvider();
            ViewBag.cboPackage = ListItemHelper.GetPackagesProvider();
            ViewBag.cboReservationType = ListItemHelper.GetReservationTypeProvider();

            return PartialView();
        }
        [RequireFunction("resv_ReservationNewGroupReservation")]
        public IActionResult SearchGroupReservationModal()
        {
            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
            ViewBag.businesDate = businessDateModel[0].BusinessDate;
            ViewBag.cboMarket = ListItemHelper.GetMarketProvider();
            ViewBag.cboCity = ListItemHelper.GetCityProvider();
            ViewBag.cboPackage = ListItemHelper.GetPackagesProvider();
            ViewBag.cboReservationType = ListItemHelper.GetReservationTypeProvider();

            return PartialView();
        }
        public IActionResult WaitList()
        {
            ViewBag.cboRoomType = ListItemHelper.GetRoomTyeCodeProvider();
            return View();
        }


        public IActionResult GroupAdmin(string key, string displayType, string name, string roomNo)
        {
            int? id = null;
            if (!string.IsNullOrEmpty(key))
            {
                try
                {
                    string decryptedId = Decrypt(key, _secretKey, _iv);
                    id = int.Parse(decryptedId);
                }
                catch (Exception)
                {
                    return BadRequest("Invalid key");
                }
            }
            List<Dictionary<string, object>> reservations = new List<Dictionary<string, object>>();
            if (id.HasValue)
            {
                DataTable reservationTable = _iGroupAdminService.SearchGroupAdmin(id.ToString(), displayType, name, roomNo);
                reservations = reservationTable.AsEnumerable().Select(row =>
                    reservationTable.Columns.Cast<DataColumn>()
                        .ToDictionary(
                            column => column.ColumnName,
                            column => row[column] is DBNull ? null : row[column]
                        )
                ).ToList();
            }

            ViewBag.Reservation = reservations;
            ViewBag.cboRoomType = ListItemHelper.GetRoomTyeProvider();
            ViewBag.cboFloor = ListItemHelper.GetFloorProvider();
            return View();
        }
        [RequireFunction("resv_ReservationOverbooking")]
        public IActionResult OverBooking()
        {

            ViewBag.cboRoomType = ListItemHelper.GetRoomTyeProvider();

            return PartialView();

        }

        public IActionResult RateCodeAuthor()
        {
            ViewBag.cboUser = ListItemHelper.GetUserProvider();
            ViewBag.cboRateCode = ListItemHelper.GetRateCodeProvider();

            return View();
        }
        #region DatVP __ Commmon
        [HttpGet]
        public async Task<IActionResult> GetInfoProfile(int profileID)
        {
            try
            {

                ProfileModel profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(profileID);

                return Json(profile);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetTransactionPayment(int profileID)
        {
            try
            {

                List<TransactionsModel> trans = PropertyUtils.ConvertToList<TransactionsModel>(TransactionsBO.Instance.FindByAttribute("GroupCode", "PAY"));

                return Json(trans);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetInfoProfileIndividual(int id)
        {
            try
            {
                ReservationModel res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(id);
                ProfileModel profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(res.ProfileIndividualId);

                return Json(profile);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetAllProfiles()
        {
            try
            {
                List<ProfileModel> profile = PropertyUtils.ConvertToList<ProfileModel>(ProfileBO.Instance.FindAll());

                return Json(profile);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetRateCode(DateTime arrivalDate, DateTime departure, int adults, int roomType)
        {
            try
            {
                DataTable myData = _iReservationService.GetRateCode(arrivalDate, departure, adults, roomType);


                var result = (from d in myData.AsEnumerable()
                              select new
                              {
                                  RateCodeID = int.Parse(d["RateCodeID"].ToString()),
                                  RoomTypeID = d["RoomTypeID"].ToString(),
                                  RateCode = d["RateCode"].ToString(),
                                  Amount = d["Amount"].ToString(),
                                  AmountAfterTax = d["AmountAfterTax"].ToString()

                                  //FigureImage = d["FigureImage"].ToString(),

                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return StatusCode(500, new { message = "Internal Server Error", detail = ex.Message });
            }

        }

        [HttpGet]
        public async Task<IActionResult> GetAllRooms(DateTime fromDate, DateTime ToDate, string floor, string roomTypeID, string smoking, string foStatus,
            string hkStatus, string isDummy, string roomNo)
        {
            try
            {
                int roomID = 0;
                int type = 0;
                string hk = "";
                if (string.IsNullOrEmpty(roomNo))
                {
                    roomNo = "";
                }
                if (string.IsNullOrEmpty(floor))
                {
                    floor = "";
                }
                if (string.IsNullOrEmpty(roomTypeID))
                {
                    roomTypeID = "";
                }
                if (string.IsNullOrEmpty(smoking))
                {
                    smoking = "";
                }
                if (string.IsNullOrEmpty(foStatus))
                {
                    foStatus = "";
                }
                if (string.IsNullOrEmpty(hkStatus))
                {
                    hk = "";
                }
                else
                {
                    hk = string.Join("','", hkStatus.Split(','));
                }
                // Không nhận được ngày (ô ngày rỗng) → dùng business date, tránh lỗi SqlDateTime overflow
                if (fromDate.Year < 1900 || ToDate.Year < 1900)
                {
                    DateTime busDate = DateTime.Today;
                    try
                    {
                        var bd = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                        if (bd.Count > 0) busDate = bd[0].BusinessDate;
                    }
                    catch { }
                    if (fromDate.Year < 1900) fromDate = busDate;
                    if (ToDate.Year < 1900) ToDate = fromDate;
                }
                var list = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindAll()).Where(x => x.RoomNo == roomNo).ToList();
                if (list.Count > 0)
                {
                    roomID = list[0].ID;
                }

                DataTable myData = _iReservationService.GetRoomAvailable(fromDate, ToDate, floor, roomTypeID, smoking, foStatus, hk, isDummy, roomNo, roomID, type);
                // spAvailableRoomsSearch (dùng chung WinForm) không áp bộ lọc FO ở nhánh tìm phòng trống → lọc lại ở đây
                string foWant = foStatus == "0" ? "Vacant" : foStatus == "1" ? "Occupied" : "";
                var foRows = myData.AsEnumerable().Where(d => foWant == "" ||
                    string.Equals(d["FO"]?.ToString()?.Trim(), foWant, StringComparison.OrdinalIgnoreCase));
                var result = (from d in foRows
                              select new
                              {
                                  RoomID = d["RoomID"].ToString(),
                                  RoomNo = d["RoomNo"].ToString(),
                                  RoomType = d["RoomType"].ToString(),
                                  HKStatus = d["HKStatus"].ToString(),
                                  FO = d["FO"].ToString(),
                                  Floor = d["Floor"].ToString(),
                                  Connecting = d["Connecting"].ToString(),
                                  RoomTypeID = d["RoomTypeID"].ToString(),
                                  Dummy = d["Dummy"].ToString(),
                                  GuestCheckOut = d["GuestCheckOut"].ToString(),
                                  Balcony = d["Balcony"].ToString(),

                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }


        [HttpGet]
        public async Task<IActionResult> GetAllMarket()
        {
            try
            {
                List<MarketTypeModel> listMarketType = PropertyUtils.ConvertToList<MarketTypeModel>(MarketTypeBO.Instance.FindByAttribute("Inactive", 0));
                List<MarketModel> listMarket = PropertyUtils.ConvertToList<MarketModel>(MarketBO.Instance.FindAll());

                // Phẳng hóa dữ liệu
                // Khoá cây tách riêng: Market Type (cấp cha) "T<id>", Market (cấp con) "M<id>" — tránh trùng ID giữa 2 bảng
                var typeIds = new HashSet<int>(listMarketType.Select(mt => mt.ID));
                var marketTypes = listMarketType.Select(mt => new
                {
                    Key = "T" + mt.ID,
                    Id = mt.ID,
                    Name = mt.Name,
                    Code = mt.Code,
                    ParentKey = "",
                    IsGroup = true
                });

                var markets = listMarket.Where(m => !m.Inactive && typeIds.Contains(m.MarketTypeID)).Select(m => new
                {
                    Key = "M" + m.ID,
                    Id = m.ID,
                    Name = m.Name,
                    Code = m.Code,
                    ParentKey = "T" + m.MarketTypeID,
                    IsGroup = false
                });

                var treeData = marketTypes.Concat(markets).ToList();

                return Json(treeData);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetAllotmentSearch(string code, string marketID, string allotmentTypeID, string profileID, string zone, string isDefault)
        {
            try
            {
                if (string.IsNullOrEmpty(code))
                {
                    code = "";
                }
                if (string.IsNullOrEmpty(marketID) || marketID == "0")
                {
                    marketID = "";
                }
                if (string.IsNullOrEmpty(allotmentTypeID) || allotmentTypeID == "0")
                {
                    allotmentTypeID = "";
                }
                if (string.IsNullOrEmpty(profileID))
                {
                    profileID = "";
                }
                if (string.IsNullOrEmpty(zone))
                {
                    zone = "";
                }
                if (string.IsNullOrEmpty(isDefault))
                {
                    isDefault = "";
                }
                DataTable myData = _iReservationService.GetAllotment(code, marketID, profileID, isDefault, zone, allotmentTypeID);
                List<MarketModel> listMarketType = PropertyUtils.ConvertToList<MarketModel>(MarketBO.Instance.FindByAttribute("Inactive", 0));
                // Chỉ lấy tên các profile có trong danh sách allotment (trước đây nạp toàn bộ ~240k profile → popup treo rất lâu)
                var profileNames = new Dictionary<string, string>();
                var allotProfileIds = myData.AsEnumerable().Select(r => r["ProfileID"]?.ToString()).Where(x => int.TryParse(x, out int v) && v > 0).Distinct().ToList();
                if (allotProfileIds.Count > 0)
                {
                    DataTable dtProf = TextUtils.Select($"SELECT ID, LastName FROM Profile WITH (NOLOCK) WHERE ID IN ({string.Join(",", allotProfileIds)})");
                    foreach (DataRow pr in dtProf.Rows) profileNames[pr["ID"].ToString()] = pr["LastName"]?.ToString() ?? "";
                }
                List<AllotmentTypeModel> listAllotmentType = PropertyUtils.ConvertToList<AllotmentTypeModel>(AllotmentTypeBO.Instance.FindByAttribute("Inactive", 0));

                var result = (from d in myData.AsEnumerable()
                              let marketIDs = d["MarketID"].ToString()
                              let profileIDs = d["ProfileID"].ToString()
                              let allotmentTypeIDs = d["AllotmentTypeID"].ToString()
                              let matchedMarket = listMarketType.FirstOrDefault(m => m.ID.ToString() == marketIDs)
                              let allotmentType = listAllotmentType.FirstOrDefault(m => m.ID.ToString() == allotmentTypeIDs)

                              select new
                              {
                                  ID = d["ID"].ToString(),
                                  Code = d["Code"].ToString(),
                                  AllotmentName = d["AllotmentName"].ToString(),
                                  AccountName = d["AccountName"].ToString(),
                                  MarketID = d["MarketID"].ToString(),
                                  Market = matchedMarket != null ? matchedMarket.Code : "",
                                  Profile = profileNames.TryGetValue(profileIDs, out string pn) ? pn : "",
                                  AllotmentType = allotmentType != null ? allotmentType.Code : "",
                                  CuttOfDay = d["CuttOfDay"].ToString(),
                                  CuttOfDate = d["CuttOfDate"].ToString(),
                                  AllotmentTypeID = d["AllotmentTypeID"].ToString(),
                                  CreateBy = d["CreateBy"].ToString(),
                                  CreateDate = !string.IsNullOrEmpty(d["CreateDate"].ToString()) ? d["CreateDate"] : "",
                                  UpdateBy = d["UpdateBy"].ToString(),
                                  UpdateDate = !string.IsNullOrEmpty(d["UpdateDate"].ToString()) ? d["UpdateDate"] : "",
                                  ProfileID = d["ProfileID"].ToString(),
                                  IsDefault = d["IsDefault"].ToString(),

                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetAllotmentSearchDetail(int allotmentID)
        {
            try
            {
                List<RoomTypeModel> roomTypeModels = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindByAttribute("Inactive", 0));
                string allCodes = string.Join(
                    ",",
                    roomTypeModels.Select(x => $"[{x.Code}]")
                );
                DateTime date = new DateTime(1900, 1, 1);
                DataTable myData = _iReservationService.GetAllotmentDetail(allotmentID, allCodes, date);

                var result = (from d in myData.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  .Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag"
                                  && col.ColumnName != "Total" && col.ColumnName != "From Date" && col.ColumnName != "To Date"
                                  && myData.AsEnumerable().Any(r =>
                                    !r.IsNull(col) && !string.IsNullOrWhiteSpace(r[col].ToString()))

                                    )
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col => d[col.ColumnName]?.ToString()
                                  )).ToList();


                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetAllPreference(string code, int preferenceGroup)
        {
            try
            {
                if (string.IsNullOrEmpty(code))
                {
                    code = "";
                }
                DataTable myData = _iReservationService.GetReservationPreference(code, preferenceGroup);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  PreferenceID = d["PreferenceID"].ToString(),
                                  Code = d["Code"].ToString(),
                                  Description = d["Description"].ToString(),


                              }).ToList();


                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> ReservationRateQueryDetail(DateTime fromDate, DateTime toDate, int roomType, int adults, int noOfNight, int packageID,
            int promotionID, int func, int display, int dayUse, int c1, int c2, int c3, int noOfRoom, string currency)
        {
            try
            {
                string tableName = "VwRatRateQuery";
                string onRows = "RateCode";
                string onRowsAlias = "RateCode";
                string onCols = "Code";
                string sumcol = "A2";

                DataTable myData = _iReservationService.ReservationRateQueryDetail(fromDate, toDate, roomType, adults, noOfNight, packageID,
                 promotionID, tableName, onRows, onRowsAlias, onCols, sumcol, func, currency, display, dayUse, c1, c2, c3, noOfRoom);

                var result = (from d in myData.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col => d[col.ColumnName]?.ToString()
                                  )).ToList();


                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> CaculateNet(DateTime fromDate, DateTime toDate, int rateCodeID, int roomTypeID,
            string currencyID, int packageID, int day, decimal price, string transactionCode, decimal discountPercent, decimal discountAmount)
        {
            try
            {
                if (rateCodeID != 0)
                {
                    var data = _iReservationService.ReservationGetRateQueryDetail(fromDate, toDate, rateCodeID, roomTypeID, currencyID, packageID, day);
                    transactionCode = data.Rows[0]["TransactionCode"].ToString();
                }
                else
                {

                    transactionCode = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindAll()).
                    Where(x => x.KeyName == "RoomCharge").ToList()[0].KeyValue;

                }

                var (originalPrice, priceAfter, priceDiscount, priceAfterDiscount) = _iReservationService.CalculateNet(price, transactionCode, discountAmount, discountPercent);

                // Tạo đối tượng JSON để trả về
                var result = new
                {
                    Price = Math.Round(originalPrice, 0, MidpointRounding.AwayFromZero),
                    PriceAfter = Math.Round(priceAfter, 0, MidpointRounding.AwayFromZero),
                    PriceDiscount = Math.Round(priceDiscount, 0, MidpointRounding.AwayFromZero),
                    PriceAfterDiscount = Math.Round(priceAfterDiscount, 0, MidpointRounding.AwayFromZero)
                };

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        protected static decimal GetAmount(ArrayList arr, decimal InputAmount)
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
        public static decimal GetNumber(string InputAmount)
        {
            return Convert.ToDecimal(InputAmount.Trim('B'));
        }
        [HttpGet]
        public async Task<IActionResult> CaculateNetDiscount(DateTime fromDate, DateTime toDate, int rateCodeID, int roomTypeID,
          string currencyID, int packageID, int day, decimal price, string transactionCode, decimal discountPercent, decimal discountAmount)
        {
            try
            {
                if (rateCodeID != 0)
                {
                    var data = _iReservationService.ReservationGetRateQueryDetail(fromDate, toDate, rateCodeID, roomTypeID, currencyID, packageID, day);
                    transactionCode = data.Rows[0]["TransactionCode"].ToString();
                }
                else
                {

                    transactionCode = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindAll()).
                    Where(x => x.KeyName == "RoomCharge").ToList()[0].KeyValue;

                }
                ArrayList arr = GenerateTransactionBO.Instance.FindByAttribute("TransactionCode", transactionCode);
                decimal AmountNet = price - (price * discountPercent) / 100 - discountAmount;

                AmountNet = Math.Round(AmountNet, 0, MidpointRounding.AwayFromZero);

                decimal Amount = GetAmount(arr, AmountNet);

                Amount = Math.Round(Amount, 0, MidpointRounding.AwayFromZero);



                // Tạo đối tượng JSON để trả về
                var result = new
                {
                    Amount = Amount,
                    AmountNet = AmountNet,

                };
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        //[HttpGet] 
        //public async Task<IActionResult> CaculateNetDiscount(  decimal cleanValueDiscountPercent, decimal cleanValueDiscountAmount, decimal cleanValuerate, decimal cleanValuerate)
        //{
        //    try
        //    {
        //        if (rateCodeID != 0)
        //        {
        //            var data = _iReservationService.ReservationGetRateQueryDetail(fromDate, toDate, rateCodeID, roomTypeID, currencyID, packageID, day);
        //            transactionCode = data.Rows[0]["TransactionCode"].ToString();
        //        }
        //        else
        //        {

        //            transactionCode = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindAll()).
        //            Where(x => x.KeyName == "RoomCharge").ToList()[0].KeyValue;

        //        }
        //        var (originalPrice, priceAfter, priceDiscount, priceAfterDiscount) = _iReservationService.CalculateNet(price, transactionCode, discountAmount, discountPercent);

        //        // Tạo đối tượng JSON để trả về
        //        var result = new
        //        {
        //            Price = originalPrice,
        //            PriceAfter = priceAfter,
        //            PriceDiscount = priceDiscount,
        //            PriceAfterDiscount = priceAfterDiscount
        //        };
        //        return Json(result);
        //    }
        //    catch (Exception ex)
        //    {
        //        return Json(ex.Message);
        //    }
        //}


        [HttpGet]
        public async Task<IActionResult> CaculateNetReverse(DateTime fromDate, DateTime toDate, int rateCodeID, int roomTypeID,
    string currencyID, int packageID, int day, decimal price, string transactionCode, decimal discountPercent, decimal discountAmount)
        {
            try
            {
                if (rateCodeID != 0)
                {
                    var data = _iReservationService.ReservationGetRateQueryDetail(fromDate, toDate, rateCodeID, roomTypeID, currencyID, packageID, day);
                    transactionCode = data.Rows[0]["TransactionCode"].ToString();
                }
                else
                {

                    transactionCode = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindAll()).
                    Where(x => x.KeyName == "RoomCharge").ToList()[0].KeyValue;

                }

                var (originalPrice, priceAfter, priceDiscount, priceAfterDiscount) = _iReservationService.CalculateNetReverse(price, transactionCode, discountAmount, discountPercent);

                // Tạo đối tượng JSON để trả về
                var result = new
                {
                    Price = Math.Round(originalPrice, 0, MidpointRounding.AwayFromZero),
                    PriceAfter = Math.Round(priceAfter, 0, MidpointRounding.AwayFromZero),
                    PriceDiscount = Math.Round(priceDiscount, 0, MidpointRounding.AwayFromZero),
                    PriceAfterDiscount = Math.Round(priceAfterDiscount, 0, MidpointRounding.AwayFromZero)
                };

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetBusinessDate()
        {
            try
            {
                List<BusinessDateModel> listMarket = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());


                return Json(listMarket[0].BusinessDate);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetReasonWaitList()
        {
            try
            {
                List<CommentModel> ressult = PropertyUtils.ConvertToList<CommentModel>(CommentBO.Instance.FindByAttribute("CommentTypeID", 3));


                return Json(ressult);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetPriority()
        {
            try
            {
                List<PriorityModel> ressult = PropertyUtils.ConvertToList<PriorityModel>(PriorityBO.Instance.FindByAttribute("Inactive", 0));


                return Json(ressult);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetRoomType()
        {
            try
            {
                List<RoomTypeModel> ressult = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindByAttribute("Inactive", 0));


                return Json(ressult);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetMarket()
        {
            try
            {
                List<MarketModel> ressult = PropertyUtils.ConvertToList<MarketModel>(MarketBO.Instance.FindByAttribute("Inactive", 0));


                return Json(ressult);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        #endregion

        #region Tạo booking __ Save reservation

        /// <summary>
        /// Đồng bộ tên khách trên booking vào Profile (tránh tên trong booking và profile khác nhau).
        /// Tên dạng "Họ, Tên Đệm" (giống ô Name / form tạo profile): Account = cả chuỗi, LastName = phần trước dấu phẩy,
        /// Firstname = từ đầu sau dấu phẩy, MiddleName = phần còn lại.
        /// </summary>
        private static void ApplyReservationNameToProfile(ProfileModel profile, string name)
        {
            name = (name ?? "").Trim();
            if (profile == null || name.Length == 0 || name == (profile.Account ?? "").Trim())
                return;

            // Định dạng: "Last name Middle name, First name[, Title]" — từ đầu phần 1 = Last name, các từ sau = Middle name,
            // phần 2 = First name; Title (phần 3) được form tách sang ô Title nên không lưu vào Account.
            string[] parts = name.Split(',').Select(x => System.Text.RegularExpressions.Regex.Replace(x.Trim(), @"\s+", " ")).ToArray();
            if (parts.Length >= 2 && parts[0].Length > 0 && parts[1].Length > 0)
            {
                string[] lastTokens = parts[0].Split(' ', StringSplitOptions.RemoveEmptyEntries);
                profile.LastName = lastTokens[0];
                profile.MiddleName = lastTokens.Length > 1 ? string.Join(" ", lastTokens.Skip(1)) : "";
                profile.Firstname = parts[1];
                name = parts[0] + ", " + parts[1];
            }
            else
            {
                profile.LastName = name;
                profile.Firstname = "";
                profile.MiddleName = "";
            }
            profile.Account = name;
            profile.FullAccount = $"{profile.LastName} {profile.MiddleName} {profile.Firstname}".Replace("  ", " ").Trim();
        }

        /// <summary>
        /// Cột Reservation.Packages (nvarchar 80) lưu MÃ package như WinForm (txtPackage.Text), không lưu cả "Mã - Mô tả"
        /// của ô chọn (mô tả dài làm lỗi "String or binary data would be truncated").
        /// </summary>
        private static string PackageCodeOnly(string? text)
        {
            string t = (text ?? "").Trim();
            int sep = t.IndexOf(" - ", StringComparison.Ordinal);
            if (sep > 0) t = t.Substring(0, sep).Trim();
            return t.Length > 80 ? t.Substring(0, 80) : t;
        }

        /// <summary>
        /// Đọc số tiền từ form theo chuẩn của màn Reservation: dấu chấm (.) phân cách hàng nghìn, dấu phẩy (,) là phần thập phân.
        /// Ví dụ "1.250.000" = 1250000, "120,5" = 120.5. Không phụ thuộc culture của server.
        /// </summary>
        private static decimal ParseReservationMoney(string? value)
        {
            string s = (value ?? "").Trim().Replace(" ", "").Replace(".", "").Replace(',', '.');
            return decimal.TryParse(s, System.Globalization.NumberStyles.AllowLeadingSign | System.Globalization.NumberStyles.AllowDecimalPoint,
                System.Globalization.CultureInfo.InvariantCulture, out decimal d) ? d : 0;
        }

        /// <summary>
        /// Cập nhật tên Profile ngay khi rời ô Name trên form New/Edit Reservation (không chờ bấm Save).
        /// Đồng thời đồng bộ tên trên các booking đang dùng profile này và ghi log Profile.
        /// </summary>
        [HttpPost]
        public IActionResult UpdateProfileNameFromReservation(int profileId, string name, int userId, string userName)
        {
            try
            {
                name = (name ?? "").Trim();
                if (profileId <= 0 || name.Length == 0)
                    return Json(new { code = 1, msg = "Invalid profile or name." });

                if (ProfileBO.Instance.FindByPrimaryKey(profileId) is not ProfileModel profile || profile.ID == 0)
                    return Json(new { code = 1, msg = "Could not find profile" });
                if (profile.Type != 0)
                    return Json(new { code = 1, msg = "Only individual profiles can be renamed here." });

                if (name == (profile.Account ?? "").Trim())
                    return Json(new { code = 0, changed = false, firstName = profile.Firstname ?? "" });

                ProfileModel oldData = (ProfileModel)profile.Snapshot();
                ApplyReservationNameToProfile(profile, name);
                profile.UserUpdateID = userId;
                profile.UpdateDate = DateTime.Now;
                ProfileBO.Instance.Update(profile);

                try { BaseBusiness.util.ProfileSyncUtil.SyncIndividualNameToReservations(profile); } catch { }

                var log = new ActivityLogModel
                {
                    TableName = "Profile",
                    ObjectID = profile.ID,
                    UserID = userId,
                    UserName = userName ?? "",
                    ChangeDate = DateTime.Now,
                    Change = "Update",
                    Description = "Update Profile name from Reservation"
                };
                TextUtils.FillValues(log, oldData, profile);
                if (!string.IsNullOrEmpty(log.NewValue))
                    ActivityLogBO.Instance.Insert(log);

                return Json(new { code = 0, changed = true, firstName = profile.Firstname ?? "", msg = "Profile name updated." });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>Màu mặc định của ô Color trên form New Reservation (xanh) = "không tô màu".</summary>
        private const string DefaultReservationColorHex = "#027C75";

        /// <summary>
        /// Đổi màu từ form (#RRGGBB) sang giá trị lưu DB (ARGB int). Rỗng / đen / màu mặc định -> "" (không tô màu dòng
        /// trên grid Search Reservation), tránh mọi booking mới đều bị tô nền xanh.
        /// </summary>
        private static string ToReservationColor(string? hex)
        {
            hex = (hex ?? "").Trim();
            if (hex.Length == 0
                || hex.Equals("#000000", StringComparison.OrdinalIgnoreCase)
                || hex.Equals(DefaultReservationColorHex, StringComparison.OrdinalIgnoreCase))
                return "";
            try { return ColorTranslator.FromHtml(hex).ToArgb().ToString(); }
            catch { return ""; }
        }

        /// <summary>
        /// Đồng bộ bảng ReservationRate theo WinForm frmReservation: mỗi đêm (Arrival → Departure - 1) một dòng.
        /// - Tạo mới: insert đủ các đêm. Có rate code không cho sửa giá (IsModify = 0) → giá từng ngày theo rate code.
        /// - Sửa: xoá các ngày nằm ngoài khoảng mới, thêm các ngày còn thiếu, cập nhật các ngày đang có.
        ///   Giá các ngày đang có chỉ ghi đè khi overwriteRate = true (giữ giá từng ngày đã sửa ở Multiple Rate Code).
        /// - keepBefore (ngày nghiệp vụ): các đêm trước ngày này đã qua Night Audit → giữ nguyên, không xoá/sửa/thêm.
        /// </summary>
        private void SyncReservationRates(ReservationModel m, int reservationID, int userID, string defaultTranCode, bool isNew, bool overwriteRate, DateTime? keepBefore = null)
        {
            DateTime lockedBefore = keepBefore?.Date ?? DateTime.MinValue;
            DateTime arr = m.ArrivalDate.Date, dep = m.DepartureDate.Date;
            int nights = (dep - arr).Days;
            if (nights <= 0) nights = 1;
            string currency = string.IsNullOrWhiteSpace(m.CurrencyId) ? "VND" : m.CurrencyId;

            // Giá theo rate code từng ngày (WinForm _dtRCQ + _GetAmountRateCode)
            DataTable rcq = null;
            bool perDayRC = false;
            if (m.RateCodeId > 0 && m.RtcId > 0)
            {
                try
                {
                    rcq = RdeRateQuery(arr, arr.AddDays(nights - 1), currency, m.RateCodeId, m.RtcId, m.PackageId, out int n);
                    perDayRC = rcq.Rows.Count == nights && rcq.Columns.Contains("IsModify")
                               && rcq.Rows[0]["IsModify"] != DBNull.Value && !Convert.ToBoolean(rcq.Rows[0]["IsModify"]);
                }
                catch { perDayRC = false; }
            }

            void ApplyRate(ReservationRateModel r, int i)
            {
                r.RateCodeID = m.RateCodeId;
                r.CurrencyID = currency;
                r.DiscountAmount = m.DiscountAmount;
                r.DiscountRate = m.DiscountRate;
                r.NoOfAdult = m.NoOfAdult;
                r.NoOfChild = m.NoOfChild;
                r.NoOfChild1 = m.NoOfChild1;
                r.NoOfChild2 = m.NoOfChild2;
                r.DiscountReason = m.DiscountReason ?? "";
                if (perDayRC)
                {
                    var rc = RdeAmountRateCode(rcq, i, m.NoOfAdult, m.NoOfChild, m.NoOfChild1, m.NoOfChild2);
                    r.Rate = rc[0];
                    r.RateAfterTax = rc[1];
                    r.TransactionCode = rcq.Columns.Contains("TransactionCode") ? (rcq.Rows[i]["TransactionCode"]?.ToString() ?? defaultTranCode) : defaultTranCode;
                }
                else
                {
                    r.Rate = m.Rate;
                    r.RateAfterTax = m.RateAfterTax;
                    if (string.IsNullOrEmpty(r.TransactionCode) || isNew) r.TransactionCode = defaultTranCode;
                }
                r.RoomRevenueBeforeTax = r.Rate;
                r.RoomRevenueAfterTax = r.RateAfterTax;
            }
            void ApplyCommon(ReservationRateModel r)
            {
                r.RoomID = m.RoomId;
                r.RoomNo = m.RoomNo ?? "";
                r.RoomTypeID = m.RoomTypeId;
                r.RoomType = m.RoomType ?? "";
                r.RTCID = m.RtcId;
                r.MarketID = m.MarketId;
                r.SourceID = m.SourceId;
                r.AllotmentID = m.AllotmentId;
                r.UserUpdateID = userID;
                r.UpdateDate = DateTime.Now;
            }

            // Các dòng đang có
            var existing = new Dictionary<DateTime, int>();
            if (!isNew)
            {
                DataTable dt = TextUtils.Select($"SELECT ID, RateDate FROM ReservationRate WITH (NOLOCK) WHERE ReservationID = {reservationID} ORDER BY RateDate, ID");
                foreach (DataRow row in dt.Rows)
                {
                    DateTime d = Convert.ToDateTime(row["RateDate"]).Date;
                    int id = Convert.ToInt32(row["ID"]);
                    // Đêm đã qua (trước ngày nghiệp vụ) → giữ nguyên
                    if (d < lockedBefore) continue;
                    // Ngoài khoảng ngày ở, hoặc trùng ngày (dư) → xoá
                    if (d < arr || d >= arr.AddDays(nights) || existing.ContainsKey(d))
                        ReservationRateBO.Instance.Delete(id);
                    else
                        existing[d] = id;
                }
            }

            for (int i = 0; i < nights; i++)
            {
                DateTime d = arr.AddDays(i);
                if (d < lockedBefore) continue; // đêm đã qua: không sửa, không thêm
                if (existing.TryGetValue(d, out int id))
                {
                    var r = ReservationRateBO.Instance.FindByPrimaryKey(id) as ReservationRateModel;
                    if (r == null || r.ID == 0) continue;
                    ApplyCommon(r);
                    if (overwriteRate) ApplyRate(r, i);
                    ReservationRateBO.Instance.Update(r);
                }
                else
                {
                    var r = new ReservationRateModel
                    {
                        ReservationID = reservationID,
                        RateDate = d,
                        FixedRate = false,
                        FixedRateByUser = "",
                        ChangeRateStatus = false,
                        IsTaxInclude = false,
                        UpgradeBy = "",
                        UpgradeWhy = "",
                        UserInsertID = userID,
                        CreateDate = DateTime.Now,
                        Breakfast = false, Lunch = false, Dinner = false, FixedMeal = false
                    };
                    ApplyCommon(r);
                    ApplyRate(r, i);
                    ReservationRateBO.Instance.Insert(r);
                }
            }
        }

        /// <summary>WinForm frmReservation: xoá rồi ghi lại ReservationPromotion theo Promotion đang chọn (rỗng thì chỉ xoá)</summary>
        private static void SaveReservationPromotion(int reservationID, string? promotionIdText)
        {
            if (reservationID <= 0) return;
            int.TryParse(promotionIdText ?? "", out int promotionID);
            TextUtils.UpdateDataBase("DELETE dbo.ReservationPromotion WHERE ReservationID = " + reservationID);
            if (promotionID <= 0) return;
            DataTable dt = TextUtils.Select("SELECT Code, Name FROM dbo.Promotion WITH (NOLOCK) WHERE ID = " + promotionID);
            if (dt.Rows.Count == 0) return;
            string text = (dt.Rows[0]["Code"] + " " + dt.Rows[0]["Name"]).Trim().Replace("'", "''");
            TextUtils.UpdateDataBase("INSERT INTO dbo.ReservationPromotion (ReservationID, PromotionID, Code, Description) VALUES (" +
                reservationID + ", " + promotionID + ", N'" + text + "', N'" + text + "')");
        }

        /// <summary>Thông tin điền vào form khi chọn Allotment (WinForm frmReservation.btnAllotment_Click): Market + Profile (Agent/Company)</summary>
        [HttpGet]
        public IActionResult GetAllotmentPickInfo(int allotmentID)
        {
            try
            {
                if (!(AllotmentBO.Instance.FindByPrimaryKey(allotmentID) is AllotmentModel mA) || mA.ID == 0)
                    return Json(new { code = 1, msg = "Allotment not found" });
                string marketCode = "";
                if (mA.MarketID > 0)
                {
                    DataTable dtM = TextUtils.Select("SELECT Code FROM dbo.Market WITH (NOLOCK) WHERE ID = " + mA.MarketID);
                    if (dtM.Rows.Count > 0) marketCode = dtM.Rows[0]["Code"].ToString();
                }
                int profileType = 0; string account = "", description = "";
                if (mA.ProfileID > 0)
                {
                    DataTable dtP = TextUtils.Select("SELECT Type, Account, Description FROM dbo.Profile WITH (NOLOCK) WHERE ID = " + mA.ProfileID);
                    if (dtP.Rows.Count > 0)
                    {
                        profileType = dtP.Rows[0]["Type"] == DBNull.Value ? 0 : Convert.ToInt32(dtP.Rows[0]["Type"]);
                        account = dtP.Rows[0]["Account"].ToString();
                        description = dtP.Rows[0]["Description"].ToString();
                    }
                }
                return Json(new { code = 0, id = mA.ID, allotmentCode = mA.Code, marketID = mA.MarketID, marketCode, profileID = mA.ProfileID, profileType, account, description });
            }
            catch (Exception ex) { return Json(new { code = 1, msg = ex.Message }); }
        }

        [HttpPost]
        public ActionResult SaveReservation([FromForm] SaveReservationRequest req)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                req ??= new SaveReservationRequest();
                string F(string? s) => s ?? "";

                // Booking đã Check Out (Status = 2): chỉ xem, không cho sửa
                if (int.TryParse(F(req.ReservationId), out int editRsvId) && editRsvId > 0)
                {
                    var existingRsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(editRsvId);
                    if (existingRsv != null && existingRsv.Status == 2)
                        return Json(new { code = 1, msg = "This reservation has been checked out and cannot be modified." });
                }

                pt.OpenConnection();
                pt.BeginTransaction();
                DateTime businessDate = TextUtils.GetBusinessDate();

                ConfigSystemModel configSystems = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindByAttribute("KeyName", "RoomChargeVND")).FirstOrDefault();

                int roomTypeID = 0; int vipID = 0;
                int.TryParse(F(req.MemberType), out int memberTypeID);

                if (string.IsNullOrEmpty(F(req.VipId)))
                {
                    vipID = 0;
                }
                if (!string.IsNullOrEmpty(F(req.RoomTypeId)))
                {
                    roomTypeID = int.Parse(F(req.RoomTypeId));

                }
                if (roomTypeID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Room Type cannot be blank" });

                }
                if (string.IsNullOrEmpty(F(req.ProfileIndividualId)))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Profile cannot be blank" });
                }
                if (string.IsNullOrEmpty(F(req.ReservationTypeCode)))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Reservation Type cannot be blank" });
                }
                if (string.IsNullOrEmpty(F(req.MarketId)))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Market cannot be blank" });

                }
                var nationalitycheck = F(req.Nationality);

                if (string.IsNullOrWhiteSpace(nationalitycheck) || nationalitycheck == "0")
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Nationality cannot be blank" });
                }

                #region kiểm tra phòng khả dụng
                {
                    int.TryParse(F(req.RoomId), out int roomIdCheck);
                    string roomNoCheck = F(req.RoomNo);
                    int.TryParse(F(req.ReservationId), out int rsvIdCheck);
                    if (!DateTime.TryParse(F(req.Arrival), out DateTime arrivalCheck) ||
                        !DateTime.TryParse(F(req.Departure), out DateTime departureCheck))
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Invalid arrival or departure date." });
                    }

                    // RSV060: No.Room > 1 thì không được gán phòng — phải Split ra còn 1 phòng
                    int.TryParse(F(req.NoOfRoom), out int noOfRoomCheck);
                    if (roomIdCheck > 0 && noOfRoomCheck > 1)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "No. Room is greater than 1. Please split the reservation before selecting a room." });
                    }

                    if (roomIdCheck > 0)
                    {
                        // Kiểm tra xem phòng có bị đặt bởi reservation khác trong khoảng thời gian này không
                        DataTable dtRoomConflict = TextUtils.Select(
                            $"SELECT COUNT(*) AS cnt FROM Reservation WITH (NOLOCK) " +
                            $"WHERE RoomID = {roomIdCheck} " +
                            $"  AND ID <> {rsvIdCheck} " +
                            // RSV069: room sharer cùng phòng (cùng nhóm ShareRoom) không tính là trùng phòng
                            (rsvIdCheck > 0
                                ? $"  AND ISNULL(ShareRoom, 0) <> ISNULL((SELECT ShareRoom FROM Reservation WITH (NOLOCK) WHERE ID = {rsvIdCheck}), -1) "
                                : "") +
                            $"  AND Status NOT IN (2, 3, 7) " +
                            $"  AND CAST(ArrivalDate AS DATE) < '{departureCheck:yyyy-MM-dd}' " +
                            $"  AND CAST(DepartureDate AS DATE) > '{arrivalCheck:yyyy-MM-dd}'");

                        int conflict = dtRoomConflict.Rows.Count > 0
                            ? Convert.ToInt32(dtRoomConflict.Rows[0]["cnt"])
                            : 0;

                        if (conflict > 0)
                        {
                            pt.RollBack();
                            return Json(new
                            {
                                code = 1,
                               msg = $"Room {roomNoCheck} is not available from {arrivalCheck:MM/dd/yyyy} to {departureCheck:MM/dd/yyyy}. Please choose another room."
                            } );
                        }
                    }
                }
                #endregion

                string itemInventoryString = F(req.ItemInventory);
                var itemInventory = itemInventoryString
                .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                .Select(s => int.TryParse(s, out var id) ? id : 0)
                .Where(x => x != 0)
                .ToList();


                string itemInventoryRes = "";
                if (itemInventory.Count > 0)
                {
                    foreach (var item in itemInventory)
                    {
                        ItemModel itemModel = (ItemModel)ItemBO.Instance.FindByPrimaryKey(item);
                        if (itemModel != null && itemModel.ID != 0)
                        {

                            itemInventoryRes += itemModel.Code + ",";

                        }
                    }
                }
                MemberTypeModel memberType = (MemberTypeModel)MemberTypeBO.Instance.FindByPrimaryKey(memberTypeID);
                VIPModel vip = (VIPModel)VIPBO.Instance.FindByPrimaryKey(vipID);
                RoomTypeModel roomType = (RoomTypeModel)RoomTypeBO.Instance.FindByPrimaryKey(roomTypeID);
                if (int.Parse(F(req.ReservationId)) == 0)
                {
                    ReservationModel reservationModel = new ReservationModel();
                    #region lưu reservation
                    reservationModel.ConfirmationNo = (ReservationBO.GetTopConfirmationNo() + 1).ToString();
                    reservationModel.ReservationNo = (ReservationBO.GetTopID() + 1).ToString();
                    reservationModel.ReservationDate = businessDate;
                    reservationModel.ProfileAgentId = string.IsNullOrEmpty(F(req.ProfileAgentId)) ? 0 : int.Parse(F(req.ProfileAgentId));
                    reservationModel.AgentName = F(req.AgentName);
                    reservationModel.ProfileCompanyId = string.IsNullOrEmpty(F(req.ProfileCompanyId)) ? 0 : int.Parse(F(req.ProfileCompanyId));
                    reservationModel.CompanyName = F(req.CompanyName);
                    reservationModel.ProfileSourceId = 0;
                    reservationModel.SourceName = "";
                    reservationModel.ProfileGroupId = 0;
                    reservationModel.GroupCode = F(req.GroupCode);
                    reservationModel.GroupName = "";
                    reservationModel.ProfileContactId = string.IsNullOrEmpty(F(req.ProfileContactId)) ? 0 : int.Parse(F(req.ProfileContactId));
                    reservationModel.ContactName = F(req.ContactName);
                    reservationModel.ContactPhone = F(req.ContactPhone);
                    reservationModel.ProfileComment = "";
                    reservationModel.ProfileIndividualId = int.Parse(F(req.ProfileIndividualId));
                    reservationModel.LastName = F(req.LastName);
                    reservationModel.FirstName = F(req.FirstName);
                    if (F(req.Title) != "0" && int.TryParse(F(req.Title), out int titleId) && titleId > 0)
                    {
                        TitleModel title = (TitleModel)TitleBO.Instance.FindByPrimaryKey(titleId);
                        reservationModel.Title = title?.Code ?? "";
                    }
                    else
                    {
                        reservationModel.Title = F(req.Title);

                    }
                    reservationModel.Phone = F(req.Phone);
                    reservationModel.Email = F(req.Email);
                    if (int.Parse(F(req.WalkIn)) == 1)
                    {
                        reservationModel.IsWalkIn = true;
                    }
                    else
                    {
                        reservationModel.IsWalkIn = false;

                    }
                    if (memberType != null)
                    {
                        reservationModel.MemberType = memberType.Code;
                        reservationModel.MemberLevel = memberType.Level;
                    }
                    else
                    {
                        reservationModel.MemberType = "";
                        reservationModel.MemberLevel = "";
                    }
                    reservationModel.MemberNo = F(req.MemberNo);
                    if (vip != null)
                    {
                        reservationModel.VipId = vip.ID;
                        reservationModel.Vip = vip.Code;
                    }
                    else
                    {
                        reservationModel.VipId = 0;
                        reservationModel.Vip = "";
                    }
                    reservationModel.Address = F(req.Address);
                    reservationModel.City = F(req.City);
                    reservationModel.Zip = "";
                    reservationModel.State = "";
                    if (F(req.Nationality) != "0")
                    {
                        NationalityModel nationality = (NationalityModel)NationalityBO.Instance.FindByPrimaryKey(int.Parse(F(req.Nationality)));
                        reservationModel.Country = nationality.Code;
                    }
                    else
                    {
                        reservationModel.Country = "";

                    }
                    reservationModel.Language = "";
                    reservationModel.ArrivalDate = DateTime.Parse(F(req.Arrival));
                    reservationModel.OriginalArrivalDate = DateTime.Parse(F(req.Arrival));
                    reservationModel.NoOfNight = int.Parse(F(req.NoOfNight));
                    reservationModel.DepartureDate = DateTime.Parse(F(req.Departure));
                    reservationModel.OriginalDepartureDate = DateTime.Parse(F(req.Departure));
                    reservationModel.NoOfAdult = int.Parse(F(req.NoOfAdult));
                    reservationModel.NoOfChild = int.Parse(F(req.NoOfChild));
                    reservationModel.NoOfChild1 = int.Parse(F(req.NoOfChild1));
                    reservationModel.NoOfChild2 = int.Parse(F(req.NoOfChild2));
                    reservationModel.NoOfRoom = int.Parse(F(req.NoOfRoom));
                    if (roomType != null)
                    {
                        reservationModel.RoomTypeId = roomType.ID;
                        reservationModel.RoomType = roomType.Code;
                    }
                    else
                    {
                        reservationModel.RoomTypeId = 0;
                        reservationModel.RoomType = "";
                    }
                    reservationModel.RtcId = int.Parse(F(req.RtcId));
                    if (string.IsNullOrEmpty(F(req.RoomNo)))
                    {
                        reservationModel.RoomId = 0;
                        reservationModel.RoomNo = "";
                    }
                    else
                    {
                        reservationModel.RoomId = int.Parse(F(req.RoomId));
                        reservationModel.RoomNo = F(req.RoomNo);
                    }

                    reservationModel.BusinessBlockId = 0;
                    reservationModel.BusinessBlockCode = "";
                    reservationModel.Eta = !string.IsNullOrEmpty(F(req.Eta)) ? F(req.Eta) : "";
                    reservationModel.CheckInDate = DateTime.Parse(F(req.Arrival));
                    reservationModel.Etd = !string.IsNullOrEmpty(F(req.Etd)) ? F(req.Etd) : "";
                    reservationModel.CheckOutDate = DateTime.Parse(F(req.Departure));
                    reservationModel.ReservationTypeId = int.Parse(F(req.ReservationType));
                    reservationModel.ReservationTypeCode = F(req.ReservationTypeCode);
                    if (string.IsNullOrEmpty(F(req.MarketId)))
                    {
                        reservationModel.MarketId = 0;

                    }
                    else
                    {
                        reservationModel.MarketId = int.Parse(F(req.MarketId));

                    }
                    reservationModel.MarketCode = F(req.MarketCode);
                    reservationModel.SourceId = int.Parse(F(req.SourceId));
                    reservationModel.SourceCode = F(req.SourceCode);
                    reservationModel.OriginId = 0;
                    reservationModel.OriginCode = "";
                    reservationModel.CCHolder = "";
                    if (string.IsNullOrEmpty(F(req.BookerId)))
                    {
                        reservationModel.BookerId = 0;
                        reservationModel.BookerName = "";
                    }
                    else
                    {
                        reservationModel.BookerId = int.Parse(F(req.BookerId));
                        reservationModel.BookerName = F(req.BookerName);
                    }

                    reservationModel.BookerDetails = "";
                    if (int.Parse(F(req.NoPost)) == 1)
                    {
                        reservationModel.NoPost = true;

                    }
                    else
                    {
                        reservationModel.NoPost = false;

                    }
                    if (int.Parse(F(req.PrintRate)) == 1)
                    {
                        reservationModel.PrintRate = true;

                    }
                    else
                    {
                        reservationModel.PrintRate = false;

                    }
                    reservationModel.ConfirmationStatus = req.Confirmation == null ? true : F(req.Confirmation) == "1";
                    reservationModel.VideoCheckOutStatus = F(req.VideoCheckOut) == "1";
                    reservationModel.CRSNo = F(req.CrsNo).Trim().Replace("'", "´");
                    reservationModel.DiscountAmount = ParseReservationMoney(req.DiscountAmount);
                    reservationModel.DiscountRate = ParseReservationMoney(req.DiscountRate);
                    reservationModel.DiscountReason = F(req.DiscountReason);
                    reservationModel.Comment = F(req.Comment);
                    reservationModel.BalanceUSD = 0;
                    reservationModel.BalanceVND = ParseReservationMoney(req.RateAfter);
                    reservationModel.ApprovalCode = "";
                    reservationModel.ApprovalAmount = 0;
                    reservationModel.SuiteWith = "";
                    reservationModel.PaymentMethod = "";
                    reservationModel.CreditCardNo = "";
                    reservationModel.ExpirationDate = DateTime.Now;
                    reservationModel.TaxTypeId = 0;
                    reservationModel.ExemptNumber = "";
                    reservationModel.PickupReqdId = int.Parse(F(req.PickedId));
                    reservationModel.PickupTransportType = F(req.PickUpTransportType);
                    reservationModel.PickupStationCode = F(req.PickUpStationCode);
                    reservationModel.PickupCarrierCode = F(req.PickUpCarrierCode);
                    reservationModel.PickupTime = F(req.PickUpTime);
                    reservationModel.PickupTransportNo = F(req.PickUpTransportNo);
                    reservationModel.PickupArrivalDate = DateTime.Parse(F(req.PickUpDate));
                    reservationModel.PickupDescription = F(req.PickUpDescription);
                    reservationModel.DropOffReqdId = int.Parse(F(req.DropOffId));
                    reservationModel.DropOffTransportType = F(req.DropOffTransportType);
                    reservationModel.DropOffStationCode = F(req.DropOffStationCode);
                    reservationModel.DropOffCarrierCode = F(req.DropOffCarrierCode);
                    reservationModel.DropOffTime = F(req.DropOffTime);
                    reservationModel.DropOffTransportNo = F(req.DropOffTransportNo);
                    reservationModel.DropOffDepartureDate = DateTime.Parse(F(req.DropOffDate));
                    reservationModel.DropOffDescription = F(req.DropOffDescription);
                    reservationModel.PackageId = int.Parse(F(req.PackageId));
                    reservationModel.Packages = PackageCodeOnly(F(req.Packages));
                    reservationModel.Relationship = ReservationBO.GetTopID() + 1;
                    reservationModel.Status = DateTime.Parse(F(req.Arrival)) == businessDate ? 5 : 0;
                    reservationModel.PostingMaster = false;
                    reservationModel.MainGuest = true;
                    if (string.IsNullOrEmpty(F(req.RateCode)))
                    {
                        reservationModel.RateCodeId = 0;
                        reservationModel.RateCode = "";
                    }
                    else
                    {
                        reservationModel.RateCodeId = int.Parse(F(req.RateCodeId));
                        reservationModel.RateCode = F(req.RateCode);
                    }
                    reservationModel.Rate = ParseReservationMoney(req.RateAmount);
                    reservationModel.RateAfterTax = ParseReservationMoney(req.RateAfter);
                    reservationModel.FixedRate = false;
                    reservationModel.TotalAmount = ParseReservationMoney(req.RateAmount);
                    reservationModel.CurrencyId = "VND";
                    reservationModel.Party = "";
                    reservationModel.PartyGuest = "";
                    reservationModel.IsPasserBy = false;
                    reservationModel.Color = ToReservationColor(F(req.Color));

                    reservationModel.ARNo = "";
                    reservationModel.ItemInventory = itemInventoryRes;
                    reservationModel.Specials = F(req.Specials);
                    reservationModel.ShareRoom = ReservationBO.GetTopID() + 1;
                    reservationModel.NoShowStatus = false;
                    reservationModel.ShareRoomName = "";
                    reservationModel.AccompanyName = "";
                    reservationModel.RoutingTransaction = "";
                    reservationModel.RoutingToProfile = F(req.FirstName);
                    reservationModel.FixedCharge = "";
                    reservationModel.CommentGroup = "";
                    reservationModel.UserInsertId = int.Parse(F(req.UserId));
                    reservationModel.CreateDate = DateTime.Now;
                    reservationModel.UserUpdateId = int.Parse(F(req.UserId));
                    reservationModel.UpdateDate = DateTime.Now;
                    reservationModel.CreateBy = F(req.UserName);
                    reservationModel.UpdateBy = F(req.UserName);
                    reservationModel.SpecialUpdateBy = F(req.UserName);
                    reservationModel.SpecialUpdateDate = DateTime.Now;
                    reservationModel.IsAdvanceBill = false;
                    if (string.IsNullOrEmpty(F(req.AllotmentId)))
                    {
                        reservationModel.AllotmentId = 0;
                        reservationModel.AllotmentCode = "";
                    }
                    else
                    {
                        reservationModel.AllotmentId = int.Parse(F(req.AllotmentId));
                        reservationModel.AllotmentCode = F(req.AllotmentCode);
                    }
                    reservationModel.PinCode = (ReservationBO.GetTopID() + 1).ToString();
                    reservationModel.PersonInChargeId = int.Parse(F(req.PerrsonInCharge));
                    reservationModel.RoomNight = int.Parse(F(req.RoomNight));
                    reservationModel.CardId = "";
                    reservationModel.Breakfast = false;
                    reservationModel.Dinner = false;
                    reservationModel.Lunch = false;
                    reservationModel.FixedMeal = false;
                    reservationModel.VoucherId = "";
                    int reservationID = Convert.ToInt32(ReservationBO.Instance.Insert(reservationModel));
                    reservationModel.ID = reservationID;
                    SaveReservationPromotion(reservationID, req.PromotionId);
                    // ShareRoom được đoán trước = GetTopID()+1; nếu ID thật khác (identity nhảy / tạo đồng thời)
                    // thì ShareRoom trùng với booking khác → Split / Room Sharer lấy nhầm booking. Gán lại đúng ID.
                    if (reservationModel.ShareRoom != reservationID)
                    {
                        reservationModel.ShareRoom = reservationID;
                        ReservationBO.Instance.Update(reservationModel);
                    }
                    #endregion


                    #region lưu log activity insert reservation
                    ActivityLogModel activityLog = new ActivityLogModel();
                    activityLog.TableName = "Reservation";
                    activityLog.ObjectID = reservationModel.ID;
                    activityLog.UserID = int.Parse(F(req.UserId));
                    activityLog.UserName = F(req.UserName);
                    activityLog.ChangeDate = DateTime.Now;
                    activityLog.Change = "Insert";
                    TextUtils.FillValues(activityLog, (ReservationModel)null, reservationModel);
                    activityLog.Description = $"Create New Reservation: {reservationModel.ConfirmationNo}";
                    ActivityLogBO.Instance.Insert(activityLog);
                    #endregion

                    #region lưu reservation master
                    if (!string.IsNullOrEmpty(F(req.ProfileAgentId)) || !string.IsNullOrEmpty(F(req.ProfileCompanyId)))
                    {
                        ReservationModel reservationMaster = (ReservationModel)reservationModel.Clone();
                        reservationMaster.ReservationNo = "0";
                        reservationMaster.ProfileIndividualId = 0;
                        reservationMaster.LastName = "* " + reservationMaster.AgentName + ", Master *";
                        reservationMaster.FirstName = "Master *";
                        reservationMaster.NoOfAdult = 0;
                        reservationMaster.NoOfChild = reservationMaster.NoOfChild1 = reservationMaster.NoOfChild2 = 0;
                        reservationMaster.IsWalkIn = reservationMaster.IsWalkIn;
                        reservationMaster.RoomTypeId = 8;
                        reservationMaster.RoomType = "DMR";
                        reservationMaster.RtcId = 8;
                        reservationMaster.RoomId = 0;
                        reservationMaster.RoomNo = "";
                        reservationMaster.PostingMaster = true;
                        reservationMaster.MainGuest = false;
                        reservationMaster.ShareRoom = reservationModel.ShareRoom + 1;
                        reservationMaster.Status = DateTime.Parse(F(req.Arrival)) == businessDate ? 5 : 0;
                        int masterId = Convert.ToInt32(ReservationBO.Instance.Insert(reservationMaster));
                        // ShareRoom của Master = chính ID của nó (không đoán trước) để không trùng nhóm booking khác
                        if (masterId > 0 && reservationMaster.ShareRoom != masterId)
                        {
                            reservationMaster.ID = masterId;
                            reservationMaster.ShareRoom = masterId;
                            ReservationBO.Instance.Update(reservationMaster);
                        }
                    }
                    #endregion

                    #region lưu reservation item inventory
                    if (itemInventory.Count > 0)
                    {
                        foreach (var item in itemInventory)
                        {
                            ItemModel itemModel = (ItemModel)ItemBO.Instance.FindByPrimaryKey(item);
                            if (itemModel != null && itemModel.ID != 0)
                            {
                                ReservationItemInventoryModel reservationItemInventory = new ReservationItemInventoryModel();
                                reservationItemInventory.ReservationID = (int)reservationID;
                                reservationItemInventory.ItemID = itemModel.ID;
                                reservationItemInventory.Code = itemModel.Code;
                                reservationItemInventory.Name = itemModel.Name;
                                reservationItemInventory.BeginDate = reservationModel.ArrivalDate;
                                reservationItemInventory.EndDate = reservationModel.DepartureDate;
                                reservationItemInventory.Quantity = 1;
                                reservationItemInventory.RateCode = "";
                                reservationItemInventory.PackageID = reservationModel.PackageId;
                                reservationItemInventory.Package = reservationModel.Packages;
                                reservationItemInventory.ReservationFixedChargeID = 0;
                                reservationItemInventory.UserInsertID = reservationItemInventory.UserUpdateID = int.Parse(F(req.UserId));
                                reservationItemInventory.CreateDate = reservationItemInventory.UpdateDate = DateTime.Now;
                                ReservationItemInventoryBO.Instance.Insert(reservationItemInventory);
                            }

                        }
                    }
                    #endregion

                    #region tạo folio
                    FolioModel folioModel = new FolioModel();
                    folioModel.ARNo = "";
                    folioModel.FolioDate = reservationModel.ReservationDate;
                    folioModel.FolioNo = 1;
                    folioModel.ReservationID = (int)reservationID;
                    folioModel.ProfileID = reservationModel.ProfileIndividualId;
                    // AccountName: dùng tên agent/company/contact nếu có, ngược lại dùng tên individual
                    if (reservationModel.ProfileAgentId > 0 && !string.IsNullOrEmpty(reservationModel.AgentName))
                        folioModel.AccountName = reservationModel.AgentName;
                    else if (reservationModel.ProfileCompanyId > 0 && !string.IsNullOrEmpty(reservationModel.CompanyName))
                        folioModel.AccountName = reservationModel.CompanyName;
                    else if (reservationModel.ProfileContactId > 0 && !string.IsNullOrEmpty(reservationModel.ContactName))
                        folioModel.AccountName = reservationModel.ContactName;
                    else
                        folioModel.AccountName = reservationModel.LastName;
                    folioModel.Status = reservationModel.NoPost == true ? true : false;

                    folioModel.ConfirmationNo = reservationModel.ConfirmationNo;
                    folioModel.BalanceUSD = 0;
                    folioModel.BalanceVND = 0;
                    folioModel.CreateDate = folioModel.UpdateDate = DateTime.Now;
                    folioModel.UserInsertID = folioModel.UserUpdateID = reservationModel.UserInsertId;
                    FolioBO.Instance.Insert(folioModel);
                    #endregion

                    #region lưu reservation amount currency
                    ReservationAmountByCurrencyModel reservationAmountCurrency = new ReservationAmountByCurrencyModel();
                    reservationAmountCurrency.ReservationID = (int)reservationID;
                    reservationAmountCurrency.ConfirmationNo = int.Parse(reservationModel.ConfirmationNo);
                    reservationAmountCurrency.CurrencyID = "VND";
                    reservationAmountCurrency.AmountBeforTax = reservationModel.Rate;
                    reservationAmountCurrency.AmountAfterTax = reservationModel.RateAfterTax;
                    var rsvAmtUserId = int.Parse(F(req.UserId));
                    reservationAmountCurrency.UserInsertID = rsvAmtUserId;
                    reservationAmountCurrency.UserUpdateID = rsvAmtUserId;
                    reservationAmountCurrency.CreateDate = reservationAmountCurrency.UpdateDate = DateTime.Now;
                    ReservationAmountByCurrencyBO.Instance.Insert(reservationAmountCurrency);
                    #endregion

                    #region update profile
                    int profileIndividualIDUpdate = int.Parse(F(req.ProfileIndividualId));
                    ProfileModel profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(profileIndividualIDUpdate);
                    if (profile == null || profile.ID == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Could not find profile" });
                    }
                    ProfileModel oldProfileDataForInsertLog = (ProfileModel)profile?.Snapshot();
                    profile.TitleID = !string.IsNullOrEmpty(F(req.Title)) ? int.Parse(F(req.Title)) : 0;
                    profile.HandPhone = !string.IsNullOrEmpty(F(req.Phone)) ? F(req.Phone) : "";
                    profile.Email = !string.IsNullOrEmpty(F(req.Email)) ? F(req.Email) : "";
                    profile.Address = !string.IsNullOrEmpty(F(req.Address)) ? F(req.Address) : "";
                    profile.PassPort = !string.IsNullOrEmpty(F(req.Passport)) ? F(req.Passport) : "";
                    profile.IdentityCard = !string.IsNullOrEmpty(F(req.IdentityCard)) ? F(req.IdentityCard) : "";
                    profile.DateOfBirth = !string.IsNullOrEmpty(F(req.DateOfBirth)) ? DateTime.Parse(F(req.DateOfBirth)) : DateTime.Now;
                    profile.NationalityID = !string.IsNullOrEmpty(F(req.Nationality)) ? int.Parse(F(req.Nationality)) : 0;
                    profile.City = !string.IsNullOrEmpty(F(req.City)) ? F(req.City) : "";
                    profile.VIPID = !string.IsNullOrEmpty(F(req.VipId)) ? int.Parse(F(req.VipId)) : 0;
                    profile.CreditCard = !string.IsNullOrEmpty(F(req.MemberNo)) ? F(req.MemberNo) : "";
                    ApplyReservationNameToProfile(profile, F(req.LastName));
                    ProfileBO.Instance.Update(profile);
                    #endregion

                    #region Viết log Profile khi tạo booking (đồng bộ với nhánh Update: chỉ ghi khi có thay đổi thực sự)
                    ActivityLogModel profileLogInsert = new ActivityLogModel
                    {
                        TableName = "Profile",
                        ObjectID = profile.ID,
                        UserID = int.Parse(F(req.UserId)),
                        UserName = F(req.UserName),
                        ChangeDate = DateTime.Now,
                        Change = "Update",
                        Description = $"Update Profile Info from new Reservation: {reservationModel.ConfirmationNo}"
                    };
                    TextUtils.FillValues(profileLogInsert, oldProfileDataForInsertLog, profile);
                    if (!string.IsNullOrEmpty(profileLogInsert.NewValue))
                    {
                        ActivityLogBO.Instance.Insert(profileLogInsert);
                    }
                    #endregion

                    #region lưu reservation rate (WinForm: mỗi đêm 1 dòng, từ Arrival đến Departure - 1)
                    SyncReservationRates(reservationModel, (int)reservationID, int.Parse(F(req.UserId)), configSystems?.KeyValue ?? "", true, true);
                    #endregion
                    pt.CommitTransaction();
                    return Json(new { code = 0, id = reservationID, msg = $"The number Confirmation No : {reservationModel.ConfirmationNo}" });

                }
                else
                {
                    ReservationModel reservationModel = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(F(req.ReservationId)));
                    if (reservationModel == null || reservationModel.ID == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Could not find reservation" });

                    }
                    ReservationModel oldReservationData = (ReservationModel)reservationModel.Snapshot();
                    #region edit reservation
                    reservationModel.ProfileAgentId = string.IsNullOrEmpty(F(req.ProfileAgentId)) ? 0 : int.Parse(F(req.ProfileAgentId));
                    reservationModel.AgentName = F(req.AgentName);
                    reservationModel.ProfileCompanyId = string.IsNullOrEmpty(F(req.ProfileCompanyId)) ? 0 : int.Parse(F(req.ProfileCompanyId));
                    reservationModel.CompanyName = F(req.CompanyName);
                    reservationModel.ProfileSourceId = 0;
                    reservationModel.SourceName = "";
                    reservationModel.ProfileGroupId = 0;
                    reservationModel.GroupCode = F(req.GroupCode);
                    reservationModel.GroupName = "";
                    reservationModel.ProfileContactId = string.IsNullOrEmpty(F(req.ProfileContactId)) ? 0 : int.Parse(F(req.ProfileContactId));
                    reservationModel.ContactName = F(req.ContactName);
                    reservationModel.ContactPhone = F(req.ContactPhone);
                    reservationModel.ProfileComment = "";
                    reservationModel.ProfileIndividualId = int.Parse(F(req.ProfileIndividualId));
                    reservationModel.LastName = F(req.LastName);
                    reservationModel.FirstName = F(req.FirstName);
                    if (F(req.Title) != "0" && int.TryParse(F(req.Title), out int titleId) && titleId > 0)
                    {
                        TitleModel title = (TitleModel)TitleBO.Instance.FindByPrimaryKey(titleId);
                        reservationModel.Title = title?.Code ?? "";
                    }
                    else
                    {
                        reservationModel.Title = F(req.Title);

                    }
                    reservationModel.Phone = F(req.Phone);
                    reservationModel.Email = F(req.Email);
                    if (int.Parse(F(req.WalkIn)) == 1)
                    {
                        reservationModel.IsWalkIn = true;
                    }
                    else
                    {
                        reservationModel.IsWalkIn = false;

                    }
                    if (memberType != null)
                    {
                        reservationModel.MemberType = memberType.Code;
                        reservationModel.MemberLevel = memberType.Level;
                    }
                    else
                    {
                        reservationModel.MemberType = "";
                        reservationModel.MemberLevel = "";
                    }
                    reservationModel.MemberNo = F(req.MemberNo);
                    if (vip != null)
                    {
                        reservationModel.VipId = vip.ID;
                        reservationModel.Vip = vip.Code;
                    }
                    else
                    {
                        reservationModel.VipId = 0;
                        reservationModel.Vip = "";
                    }
                    reservationModel.Address = F(req.Address);
                    reservationModel.City = F(req.City);
                    reservationModel.Zip = "";
                    reservationModel.State = "";
                    if (!string.IsNullOrWhiteSpace(F(req.Nationality)) && F(req.Nationality) != "0" && F(req.Nationality) != "null")
                    {
                        NationalityModel nationality = (NationalityModel)NationalityBO.Instance.FindByPrimaryKey(int.Parse(F(req.Nationality)));
                        reservationModel.Country = nationality.Code;
                    }
                    else
                    {
                        reservationModel.Country = "";

                    }
                    reservationModel.Language = "";
                    // Khách đã check-in (1 In-house / 6 Due Out): Arrival cố định, chỉ đổi Departure / số đêm
                    bool editInHouse = oldReservationData.Status == 1 || oldReservationData.Status == 6;
                    DateTime editArrival = editInHouse ? oldReservationData.ArrivalDate : DateTime.Parse(F(req.Arrival));
                    DateTime editDeparture = DateTime.Parse(F(req.Departure));
                    if (editInHouse && editDeparture.Date <= editArrival.Date)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Departure must be after Arrival. Arrival of a checked-in guest cannot be changed." });
                    }
                    reservationModel.ArrivalDate = editArrival;
                    reservationModel.OriginalArrivalDate = editInHouse ? oldReservationData.OriginalArrivalDate : editArrival;
                    reservationModel.NoOfNight = editInHouse ? (int)(editDeparture.Date - editArrival.Date).TotalDays : int.Parse(F(req.NoOfNight));
                    reservationModel.DepartureDate = editDeparture;
                    reservationModel.OriginalDepartureDate = editDeparture;
                    reservationModel.NoOfAdult = int.Parse(F(req.NoOfAdult));
                    reservationModel.NoOfChild = int.Parse(F(req.NoOfChild));
                    reservationModel.NoOfChild1 = int.Parse(F(req.NoOfChild1));
                    reservationModel.NoOfChild2 = int.Parse(F(req.NoOfChild2));
                    reservationModel.NoOfRoom = int.Parse(F(req.NoOfRoom));
                    if (roomType != null)
                    {
                        reservationModel.RoomTypeId = roomType.ID;
                        reservationModel.RoomType = roomType.Code;
                    }
                    else
                    {
                        reservationModel.RoomTypeId = 0;
                        reservationModel.RoomType = "";
                    }
                    reservationModel.RtcId = int.Parse(F(req.RtcId));
                    if (string.IsNullOrEmpty(F(req.RoomNo)))
                    {
                        reservationModel.RoomId = 0;
                        reservationModel.RoomNo = "";
                    }
                    else
                    {
                        reservationModel.RoomId = int.Parse(F(req.RoomId));
                        reservationModel.RoomNo = F(req.RoomNo);
                    }

                    reservationModel.BusinessBlockId = 0;
                    reservationModel.BusinessBlockCode = "";
                    reservationModel.Eta = !string.IsNullOrEmpty(F(req.Eta)) ? F(req.Eta) : "";
                    reservationModel.CheckInDate = DateTime.Parse(F(req.Arrival));
                    reservationModel.Etd = !string.IsNullOrEmpty(F(req.Etd)) ? F(req.Etd) : "";
                    reservationModel.CheckOutDate = DateTime.Parse(F(req.Departure));
                    reservationModel.ReservationTypeId = int.Parse(F(req.ReservationType));
                    reservationModel.ReservationTypeCode = F(req.ReservationTypeCode);
                    if (string.IsNullOrEmpty(F(req.MarketId)))
                    {
                        reservationModel.MarketId = 0;

                    }
                    else
                    {
                        reservationModel.MarketId = int.Parse(F(req.MarketId));

                    }
                    reservationModel.MarketCode = F(req.MarketCode);
                    reservationModel.SourceId = int.Parse(F(req.SourceId));
                    reservationModel.SourceCode = F(req.SourceCode);
                    reservationModel.OriginId = 0;
                    reservationModel.OriginCode = "";
                    reservationModel.CCHolder = "";
                    if (string.IsNullOrEmpty(F(req.BookerId)))
                    {
                        reservationModel.BookerId = 0;
                        reservationModel.BookerName = "";
                    }
                    else
                    {
                        reservationModel.BookerId = int.Parse(F(req.BookerId));
                        reservationModel.BookerName = F(req.BookerName);
                    }

                    reservationModel.BookerDetails = "";
                    if (int.Parse(F(req.NoPost)) == 1)
                    {
                        reservationModel.NoPost = true;

                    }
                    else
                    {
                        reservationModel.NoPost = false;

                    }
                    if (int.Parse(F(req.PrintRate)) == 1)
                    {
                        reservationModel.PrintRate = true;

                    }
                    else
                    {
                        reservationModel.PrintRate = false;

                    }
                    reservationModel.ConfirmationStatus = req.Confirmation == null ? true : F(req.Confirmation) == "1";
                    reservationModel.VideoCheckOutStatus = F(req.VideoCheckOut) == "1";
                    reservationModel.CRSNo = F(req.CrsNo).Trim().Replace("'", "´");
                    reservationModel.DiscountAmount = ParseReservationMoney(req.DiscountAmount);
                    reservationModel.DiscountRate = ParseReservationMoney(req.DiscountRate);
                    reservationModel.DiscountReason = F(req.DiscountReason);
                    reservationModel.Comment = F(req.Comment);
                    reservationModel.BalanceUSD = 0;
                    reservationModel.BalanceVND = ParseReservationMoney(req.RateAfter);
                    reservationModel.ApprovalCode = "";
                    reservationModel.ApprovalAmount = 0;
                    reservationModel.SuiteWith = "";
                    reservationModel.PaymentMethod = "";
                    reservationModel.CreditCardNo = "";
                    reservationModel.ExpirationDate = DateTime.Now;
                    reservationModel.TaxTypeId = 0;
                    reservationModel.ExemptNumber = "";
                    reservationModel.PickupReqdId = int.Parse(F(req.PickedId));
                    reservationModel.PickupTransportType = F(req.PickUpTransportType);
                    reservationModel.PickupStationCode = F(req.PickUpStationCode);
                    reservationModel.PickupCarrierCode = F(req.PickUpCarrierCode);
                    reservationModel.PickupTime = F(req.PickUpTime);
                    reservationModel.PickupTransportNo = F(req.PickUpTransportNo);
                    reservationModel.PickupArrivalDate = DateTime.Parse(F(req.PickUpDate));
                    reservationModel.PickupDescription = F(req.PickUpDescription);
                    reservationModel.DropOffReqdId = int.Parse(F(req.DropOffId));
                    reservationModel.DropOffTransportType = F(req.DropOffTransportType);
                    reservationModel.DropOffStationCode = F(req.DropOffStationCode);
                    reservationModel.DropOffCarrierCode = F(req.DropOffCarrierCode);
                    reservationModel.DropOffTime = F(req.DropOffTime);
                    reservationModel.DropOffTransportNo = F(req.DropOffTransportNo);
                    reservationModel.DropOffDepartureDate = DateTime.Parse(F(req.DropOffDate));
                    reservationModel.DropOffDescription = F(req.DropOffDescription);
                    reservationModel.PackageId = int.Parse(F(req.PackageId));
                    reservationModel.Packages = PackageCodeOnly(F(req.Packages));
                    // Chỉ tính lại Status cho các trạng thái DueIn (0/5).
                    // Nếu đã CheckIn, CheckOut, Cancel... thì giữ nguyên trạng thái hiện tại.
                    if (reservationModel.Status == 0 || reservationModel.Status == 5)
                    {
                        reservationModel.Status = DateTime.Parse(F(req.Arrival)) == businessDate ? 5 : 0;
                    }
                    // RSV076: khách đang ở (1: In House / 6: Due Out) đổi Departure → tính lại trạng thái:
                    // Departure = business date → Due Out (6); Departure > business date → In House (1)
                    else if (reservationModel.Status == 1 || reservationModel.Status == 6)
                    {
                        DateTime newDeparture = reservationModel.DepartureDate.Date;
                        if (newDeparture < businessDate.Date)
                        {
                            pt.RollBack();
                            return Json(new { code = 1, msg = $"Departure date can not be earlier than business date ({businessDate:dd/MM/yyyy})." });
                        }
                        reservationModel.Status = newDeparture == businessDate.Date ? 6 : 1;
                    }
                    reservationModel.PostingMaster = false;
                    //reservationModel.MainGuest = true;
                    if (string.IsNullOrEmpty(F(req.RateCode)))
                    {
                        reservationModel.RateCodeId = 0;
                        reservationModel.RateCode = "";
                    }
                    else
                    {
                        reservationModel.RateCodeId = int.Parse(F(req.RateCodeId));
                        reservationModel.RateCode = F(req.RateCode);
                    }
                    reservationModel.Rate = ParseReservationMoney(req.RateAmount);
                    reservationModel.RateAfterTax = ParseReservationMoney(req.RateAfter);
                    reservationModel.FixedRate = false;
                    reservationModel.TotalAmount = ParseReservationMoney(req.RateAmount);
                    reservationModel.CurrencyId = "VND";
                    reservationModel.Party = "";
                    reservationModel.PartyGuest = "";
                    reservationModel.IsPasserBy = false;
                    reservationModel.Color = ToReservationColor(F(req.Color));
                    reservationModel.ARNo = "";
                    reservationModel.ItemInventory = itemInventoryRes;
                    reservationModel.Specials = F(req.Specials);
                    reservationModel.NoShowStatus = false;
                    reservationModel.ShareRoomName = "";
                    reservationModel.AccompanyName = "";
                    reservationModel.RoutingTransaction = "";
                    reservationModel.RoutingToProfile = F(req.FirstName);
                    reservationModel.FixedCharge = "";
                    reservationModel.CommentGroup = "";
                    reservationModel.UserUpdateId = int.Parse(F(req.UserId));
                    reservationModel.UpdateDate = DateTime.Now;
                    reservationModel.UpdateBy = F(req.UserName);
                    reservationModel.SpecialUpdateBy = F(req.UserName);
                    reservationModel.SpecialUpdateDate = DateTime.Now;
                    reservationModel.IsAdvanceBill = false;
                    if (string.IsNullOrEmpty(F(req.AllotmentId)))
                    {
                        reservationModel.AllotmentId = 0;
                        reservationModel.AllotmentCode = "";
                    }
                    else
                    {
                        reservationModel.AllotmentId = int.Parse(F(req.AllotmentId));
                        reservationModel.AllotmentCode = F(req.AllotmentCode);
                    }
                    reservationModel.PersonInChargeId = int.Parse(F(req.PerrsonInCharge));
                    reservationModel.RoomNight = int.Parse(F(req.RoomNight));
                    reservationModel.CardId = "";
                    reservationModel.Breakfast = false;
                    reservationModel.Dinner = false;
                    reservationModel.Lunch = false;
                    reservationModel.FixedMeal = false;
                    reservationModel.VoucherId = "";
                    reservationModel.UserInsertId = oldReservationData.UserInsertId;
                    reservationModel.CreateDate = oldReservationData.CreateDate;
                    reservationModel.CreateBy = oldReservationData.CreateBy;
                    ReservationBO.Instance.Update(reservationModel);
                    #endregion

                    SaveReservationPromotion(reservationModel.ID, req.PromotionId);
                    #region Item inventory khi sửa booking: ghi lại theo lựa chọn hiện tại
                    if (oldReservationData.ItemInventory != reservationModel.ItemInventory)
                    {
                        TextUtils.UpdateDataBase("DELETE dbo.ReservationItemInventory WHERE ReservationID = " + reservationModel.ID);
                        foreach (var item in itemInventory)
                        {
                            if (!(ItemBO.Instance.FindByPrimaryKey(item) is ItemModel itemModel) || itemModel.ID == 0) continue;
                            ReservationItemInventoryBO.Instance.Insert(new ReservationItemInventoryModel
                            {
                                ReservationID = reservationModel.ID,
                                ItemID = itemModel.ID,
                                Code = itemModel.Code,
                                Name = itemModel.Name,
                                BeginDate = reservationModel.ArrivalDate,
                                EndDate = reservationModel.DepartureDate,
                                Quantity = 1,
                                RateCode = "",
                                PackageID = reservationModel.PackageId,
                                Package = reservationModel.Packages,
                                ReservationFixedChargeID = 0,
                                UserInsertID = int.TryParse(F(req.UserId), out var uIns) ? uIns : 0,
                                UserUpdateID = int.TryParse(F(req.UserId), out var uUpd) ? uUpd : 0,
                                CreateDate = DateTime.Now,
                                UpdateDate = DateTime.Now
                            });
                        }
                    }
                    #endregion

                    #region cập nhật AccountName + ProfileID trong folio khi thay đổi profile/tên khách
                    bool profileOrNameChanged =
                        oldReservationData.ProfileIndividualId != reservationModel.ProfileIndividualId ||
                        oldReservationData.LastName != reservationModel.LastName ||
                        oldReservationData.FirstName != reservationModel.FirstName ||
                        oldReservationData.ProfileAgentId != reservationModel.ProfileAgentId ||
                        oldReservationData.ProfileCompanyId != reservationModel.ProfileCompanyId ||
                        oldReservationData.ProfileContactId != reservationModel.ProfileContactId;

                    if (profileOrNameChanged)
                    {
                        if (reservationModel.Status == 1 || reservationModel.Status == 6)
                        {
                            try
                            {
                                ReservationUtil.IF_GC(
                                    reservationModel.ID,
                                    reservationModel.ProfileIndividualId,
                                    reservationModel.RoomNo ?? "",
                                    reservationModel.MainGuest ? 0 : 1);
                            }
                            catch
                            {
                            }
                        }

                        string newFolioAccountName;
                        if (reservationModel.ProfileAgentId > 0 && !string.IsNullOrEmpty(reservationModel.AgentName))
                            newFolioAccountName = reservationModel.AgentName;
                        else if (reservationModel.ProfileCompanyId > 0 && !string.IsNullOrEmpty(reservationModel.CompanyName))
                            newFolioAccountName = reservationModel.CompanyName;
                        else if (reservationModel.ProfileContactId > 0 && !string.IsNullOrEmpty(reservationModel.ContactName))
                            newFolioAccountName = reservationModel.ContactName;
                        else
                            newFolioAccountName = reservationModel.LastName;

                        List<FolioModel> foliosToSync = PropertyUtils.ConvertToList<FolioModel>(
                            FolioBO.Instance.FindByAttribute("ReservationID", reservationModel.ID));

                        foreach (FolioModel fol in foliosToSync)
                        {
                            // Chỉ cập nhật guest folio (không cập nhật master folio)
                            if (!fol.IsMasterFolio)
                            {
                                fol.ProfileID = reservationModel.ProfileIndividualId;
                                fol.AccountName = newFolioAccountName;
                                FolioBO.Instance.Update(fol);
                            }
                        }
                    }
                    #endregion

                    #region lưu log activity update reservation
                    ActivityLogModel activityLog = new ActivityLogModel();
                    activityLog.TableName = "Reservation";
                    activityLog.ObjectID = reservationModel.ID;
                    activityLog.UserID = int.Parse(F(req.UserId));
                    activityLog.UserName = F(req.UserName);
                    activityLog.ChangeDate = DateTime.Now;
                    // Mỗi trường thay đổi 1 dòng (Change = tên trường, Old/New = giá trị), bỏ trường kỹ thuật / ngày rỗng
                    string LogVal(string v) => string.IsNullOrEmpty(v) || v == "(null)" || v.StartsWith("01/01/0001") || v.StartsWith("1/1/0001") || v.StartsWith("01/01/1900") ? "" : v;
                    string[] skipLog = { "SpecialUpdateDate", "SpecialUpdateBy", "UpdateDate", "UpdateBy", "UserUpdateId", "OriginalArrivalDate", "OriginalDepartureDate" };
                    var rsvChanges = TextUtils.GetModelPropertyChanges(oldReservationData, reservationModel)
                        .Where(c => !skipLog.Contains(c.PropertyName) && LogVal(c.OldValue) != LogVal(c.NewValue)).ToList();
                    foreach (var c in rsvChanges)
                    {
                        ActivityLogBO.Instance.Insert(new ActivityLogModel
                        {
                            TableName = "Reservation",
                            ObjectID = reservationModel.ID,
                            UserID = activityLog.UserID,
                            UserName = activityLog.UserName,
                            ChangeDate = activityLog.ChangeDate,
                            Change = c.PropertyName,
                            OldValue = LogVal(c.OldValue),
                            NewValue = LogVal(c.NewValue),
                            Description = $"Update Reservation: {reservationModel.ConfirmationNo}"
                        });
                    }
                    #endregion

                    #region edit reservation rate (WinForm: đồng bộ mỗi đêm 1 dòng theo Arrival/Departure)
                    // Master (ReservationNo = 0) không tính tiền phòng nên không cần dòng giá
                    if (reservationModel.ReservationNo != "0")
                    {
                        // Giá chỉ ghi đè các ngày khi người dùng đổi giá / rate code / số người trên form;
                        // nếu không thì giữ giá từng ngày đã sửa ở Multiple Rate Code.
                        bool rateChanged = oldReservationData.Rate != reservationModel.Rate
                            || oldReservationData.RateAfterTax != reservationModel.RateAfterTax
                            || oldReservationData.RateCodeId != reservationModel.RateCodeId
                            || oldReservationData.DiscountAmount != reservationModel.DiscountAmount
                            || oldReservationData.DiscountRate != reservationModel.DiscountRate
                            || (oldReservationData.CurrencyId ?? "") != (reservationModel.CurrencyId ?? "")
                            || oldReservationData.NoOfAdult != reservationModel.NoOfAdult
                            || oldReservationData.NoOfChild != reservationModel.NoOfChild
                            || oldReservationData.NoOfChild1 != reservationModel.NoOfChild1
                            || oldReservationData.NoOfChild2 != reservationModel.NoOfChild2;
                        // Chỉ cập nhật các đêm từ ngày nghiệp vụ trở đi; các đêm đã qua Night Audit giữ nguyên
                        SyncReservationRates(reservationModel, reservationModel.ID, int.Parse(F(req.UserId)), configSystems?.KeyValue ?? "", false, rateChanged, businessDate);
                    }
                    #endregion

                    #region Gắn / bỏ phòng: main guest và room sharer (cùng ShareRoom) luôn cùng 1 phòng
                    if (oldReservationData.RoomId != reservationModel.RoomId)
                        ApplyRoomToShareGroup(reservationModel.ID, reservationModel.RoomId, reservationModel.RoomNo ?? "", int.Parse(F(req.UserId)), F(req.UserName));
                    #endregion

                    #region update profile
                    ProfileModel profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(int.Parse(F(req.ProfileIndividualId)));
                    //data cũ để viết log 
                    ProfileModel oldProfileData = (ProfileModel)profile?.Snapshot();
                    if (profile == null || profile.ID == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Could not find profile" });
                    }
                    profile.TitleID = !string.IsNullOrEmpty(F(req.Title)) ? int.Parse(F(req.Title)) : 0;
                    profile.RoomNights = int.Parse(F(req.RoomNight));
                    profile.HandPhone = !string.IsNullOrEmpty(F(req.Phone)) ? F(req.Phone) : "";
                    profile.Email = !string.IsNullOrEmpty(F(req.Email)) ? F(req.Email) : "";
                    profile.Address = !string.IsNullOrEmpty(F(req.Address)) ? F(req.Address) : "";
                    profile.PassPort = !string.IsNullOrEmpty(F(req.Passport)) ? F(req.Passport) : "";
                    profile.IdentityCard = !string.IsNullOrEmpty(F(req.IdentityCard)) ? F(req.IdentityCard) : "";
                    profile.DateOfBirth = !string.IsNullOrEmpty(F(req.DateOfBirth)) ? DateTime.Parse(F(req.DateOfBirth)) : DateTime.Now;
                    profile.NationalityID = !string.IsNullOrEmpty(F(req.Nationality)) ? int.Parse(F(req.Nationality)) : 0;
                    profile.City = !string.IsNullOrEmpty(F(req.City)) ? F(req.City) : "";
                    profile.VIPID = !string.IsNullOrEmpty(F(req.VipId)) ? int.Parse(F(req.VipId)) : 0;
                    profile.CreditCard = !string.IsNullOrEmpty(F(req.MemberNo)) ? F(req.MemberNo) : "";
                    ApplyReservationNameToProfile(profile, F(req.LastName));
                    ProfileBO.Instance.Update(profile);
                    #endregion

                    #region Viết log cho profile nếu update
                    ActivityLogModel profileLog = new ActivityLogModel
                    {
                        TableName = "Profile",
                        ObjectID = profile.ID,
                        UserID = int.Parse(F(req.UserId)),
                        UserName = F(req.UserName),
                        ChangeDate = DateTime.Now,
                        Change = "Update",
                        Description = $"Update Profile Info from Reservation: {reservationModel.ConfirmationNo}"
                    };
                    TextUtils.FillValues(profileLog, oldProfileData, profile);

                    // Chỉ Insert Log nếu có thay đổi
                    if (!string.IsNullOrEmpty(profileLog.NewValue))
                    {
                        ActivityLogBO.Instance.Insert(profileLog);
                    }
                    #endregion

                    pt.CommitTransaction();
                    return Json(new { code = 0, id = reservationModel.ID, msg = $"Update reservation created successfully. ConfirmationNo : {reservationModel.ConfirmationNo}" });
                }


            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message, errors = ex.ToString() });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVP __ search reservation
        [HttpGet]
        public async Task<IActionResult> SearchReservation2(int searchType, string name, string firstName, string reservationHolder, string confirmationNo,
            string crsNo, string roomNo, string roomType, string package, string zone, DateTime arrivalFrom, int chooseFromDate, int chooseToDate, DateTime arrivalTo, string roomSharer, string owner)
        {
            try
            {
                string formattedDate = arrivalFrom.ToString("yyyy-MM-dd");
                string formattedDate2 = arrivalTo.ToString("yyyy-MM-dd");
                if (chooseFromDate == 0)
                {
                    formattedDate = "";
                }
                if (chooseToDate == 0)
                {
                    formattedDate2 = "";
                }
                var data = _iReservationService.SearchReservation(searchType, name, firstName, reservationHolder, confirmationNo,
                crsNo, roomNo, roomType, package, zone, formattedDate, formattedDate2, roomSharer, owner);

                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col => d[col.ColumnName]?.ToString()
                                  )).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message, data = Array.Empty<object>() });
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetProfileIndividual()
        {
            try
            {
                List<ProfileModel> roomTypeModels = ReservationBO.GetProfileIndividual();
                return Json(roomTypeModels);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetReservationByID(int ID)
        {
            try
            {
                ReservationModel reservationModel = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(ID);
                return Json(reservationModel);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpPost]
        public ActionResult EditReservation(int ID)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                int memberTypeID = 0; int roomTypeID = 0; int vipID = 0;
                if (string.IsNullOrEmpty(Request.Form["memberType"].ToString()))
                {
                    memberTypeID = 0;
                }
                if (string.IsNullOrEmpty(Request.Form["vipID"].ToString()))
                {
                    vipID = 0;
                }
                if (!string.IsNullOrEmpty(Request.Form["roomTypeID"].ToString()))
                {
                    roomTypeID = int.Parse(Request.Form["roomTypeID"].ToString());
                }
                if (string.IsNullOrEmpty(Request.Form["lastName"].ToString()))
                {
                    return Json(new { code = 1, msg = "Profile cannot be blank" });
                }
                if (string.IsNullOrEmpty(Request.Form["reservationTypeCode"].ToString()))
                {
                    return Json(new { code = 1, msg = "Reservation Type cannot be blank" });
                }
                if (decimal.Parse(Request.Form["rateAmount"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Rate cannot be blank " });

                }
                MemberTypeModel memberType = (MemberTypeModel)MemberTypeBO.Instance.FindByPrimaryKey(memberTypeID);
                VIPModel vip = (VIPModel)VIPBO.Instance.FindByPrimaryKey(vipID);
                RoomTypeModel roomType = (RoomTypeModel)RoomTypeBO.Instance.FindByPrimaryKey(roomTypeID);
                ReservationModel reservationModel = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
                #region edit reservation
                reservationModel.ConfirmationNo = (ReservationBO.GetTopConfirmationNo() + 1).ToString();
                reservationModel.ReservationNo = (ReservationBO.GetTopID() + 1).ToString();
                reservationModel.ReservationDate = businessDate[0].BusinessDate;
                reservationModel.ProfileAgentId = int.Parse(Request.Form["profileAgentID"].ToString());
                reservationModel.AgentName = Request.Form["agentName"].ToString();
                reservationModel.ProfileCompanyId = int.Parse(Request.Form["profileCompanyID"].ToString());
                reservationModel.CompanyName = Request.Form["companyName"].ToString();
                reservationModel.ProfileSourceId = 0;
                reservationModel.SourceName = "";
                reservationModel.ProfileGroupId = 0;
                reservationModel.GroupCode = Request.Form["groupCode"].ToString();
                reservationModel.GroupName = "";
                reservationModel.ProfileContactId = int.Parse(Request.Form["profileContactID"].ToString());
                reservationModel.ContactName = Request.Form["contactName"].ToString();
                reservationModel.ContactPhone = Request.Form["contactPhone"].ToString();
                reservationModel.ProfileComment = "";
                reservationModel.ProfileIndividualId = int.Parse(Request.Form["profileIndividualID"].ToString());
                reservationModel.LastName = Request.Form["lastName"].ToString();
                reservationModel.FirstName = Request.Form["firstName"].ToString();
                reservationModel.Title = Request.Form["title"].ToString();
                reservationModel.Phone = Request.Form["phone"].ToString();
                reservationModel.Email = Request.Form["email"].ToString();
                if (memberType != null)
                {
                    reservationModel.MemberType = memberType.Code;
                    reservationModel.MemberLevel = memberType.Level;
                }
                else
                {
                    reservationModel.MemberType = "";
                    reservationModel.MemberLevel = "";
                }
                reservationModel.MemberNo = Request.Form["memberNo"].ToString();
                if (vip != null)
                {
                    reservationModel.VipId = vip.ID;
                    reservationModel.Vip = vip.Code;
                }
                else
                {
                    reservationModel.VipId = 0;
                    reservationModel.Vip = "";
                }
                reservationModel.Address = Request.Form["address"].ToString();
                reservationModel.City = Request.Form["city"].ToString();
                reservationModel.Zip = "";
                reservationModel.State = "";
                reservationModel.Country = Request.Form["nationality"].ToString();
                reservationModel.Language = "";
                reservationModel.ArrivalDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.OriginalArrivalDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.NoOfNight = int.Parse(Request.Form["noOfNight"].ToString());
                reservationModel.DepartureDate = DateTime.Parse(Request.Form["departure"].ToString());
                reservationModel.OriginalDepartureDate = DateTime.Parse(Request.Form["departure"].ToString());
                reservationModel.NoOfAdult = int.Parse(Request.Form["noOfAdult"].ToString());
                reservationModel.NoOfChild = int.Parse(Request.Form["noOfChild"].ToString());
                reservationModel.NoOfChild1 = int.Parse(Request.Form["noOfChild1"].ToString());
                reservationModel.NoOfChild2 = int.Parse(Request.Form["noOfChild2"].ToString());
                reservationModel.NoOfRoom = int.Parse(Request.Form["noOfRoom"].ToString());
                if (roomType != null)
                {
                    reservationModel.RoomTypeId = roomType.ID;
                    reservationModel.RoomType = roomType.Code;
                }
                else
                {
                    reservationModel.RoomTypeId = 0;
                    reservationModel.RoomType = "";
                }
                reservationModel.RtcId = int.Parse(Request.Form["rtcID"].ToString());
                if (string.IsNullOrEmpty(Request.Form["roomNo"].ToString()))
                {
                    reservationModel.RoomId = 0;
                    reservationModel.RoomNo = "";
                }
                else
                {
                    reservationModel.RoomId = int.Parse(Request.Form["roomID"].ToString());
                    reservationModel.RoomNo = Request.Form["roomNo"].ToString();
                }

                reservationModel.BusinessBlockId = 0;
                reservationModel.BusinessBlockCode = "";
                reservationModel.Eta = !string.IsNullOrEmpty(Request.Form["eta"].ToString()) ? Request.Form["eta"].ToString() : "";
                reservationModel.CheckInDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.Etd = !string.IsNullOrEmpty(Request.Form["etd"].ToString()) ? Request.Form["etd"].ToString() : "";
                reservationModel.CheckOutDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.ReservationTypeId = int.Parse(Request.Form["reservationType"].ToString());
                reservationModel.ReservationTypeCode = Request.Form["reservationTypeCode"].ToString();
                if (string.IsNullOrEmpty(Request.Form["marketID"].ToString()))
                {
                    reservationModel.MarketId = 0;

                }
                else
                {
                    reservationModel.MarketId = int.Parse(Request.Form["marketID"].ToString());

                }
                reservationModel.MarketCode = Request.Form["marketCode"].ToString();
                reservationModel.SourceId = int.Parse(Request.Form["sourceID"].ToString());
                reservationModel.SourceCode = Request.Form["sourceCode"].ToString();
                reservationModel.OriginId = 0;
                reservationModel.OriginCode = "";
                reservationModel.CCHolder = "";
                if (string.IsNullOrEmpty(Request.Form["bookerID"].ToString()))
                {
                    reservationModel.BookerId = 0;
                    reservationModel.BookerName = "";
                }
                else
                {
                    reservationModel.BookerId = int.Parse(Request.Form["bookerID"].ToString());
                    reservationModel.BookerName = Request.Form["bookerName"].ToString();
                }

                reservationModel.BookerDetails = "";
                reservationModel.NoPost = false;
                reservationModel.PrintRate = true;
                reservationModel.ConfirmationStatus = true;
                reservationModel.VideoCheckOutStatus = false;
                reservationModel.CRSNo = "";
                reservationModel.DiscountAmount = decimal.Parse(Request.Form["discountAmount"].ToString());
                reservationModel.DiscountRate = decimal.Parse(Request.Form["discountRate"].ToString());
                reservationModel.DiscountReason = "";
                reservationModel.Comment = Request.Form["comment"].ToString();
                reservationModel.BalanceUSD = 0;
                reservationModel.BalanceVND = 0;
                reservationModel.ApprovalCode = "";
                reservationModel.ApprovalAmount = 0;
                reservationModel.SuiteWith = "";
                reservationModel.PaymentMethod = "";
                reservationModel.CreditCardNo = "";
                reservationModel.ExpirationDate = DateTime.Now;
                reservationModel.TaxTypeId = 0;
                reservationModel.ExemptNumber = "";
                reservationModel.PickupReqdId = int.Parse(Request.Form["pickedId"].ToString());
                reservationModel.PickupTransportType = Request.Form["pickUpTransportType"].ToString();
                reservationModel.PickupStationCode = Request.Form["pickUpStationCode"].ToString();
                reservationModel.PickupCarrierCode = Request.Form["pickUpCarrierCode"].ToString();
                reservationModel.PickupTime = Request.Form["pickUpTime"].ToString();
                reservationModel.PickupTransportNo = Request.Form["pickUpTransportNo"].ToString();
                reservationModel.PickupArrivalDate = DateTime.Parse(Request.Form["pickUpDate"].ToString());
                reservationModel.PickupDescription = Request.Form["pickUpDescription"].ToString();
                reservationModel.DropOffReqdId = int.Parse(Request.Form["dropOffId"].ToString());
                reservationModel.DropOffTransportType = Request.Form["dropOffTransportType"].ToString();
                reservationModel.DropOffStationCode = Request.Form["dropOffStationCode"].ToString();
                reservationModel.DropOffCarrierCode = Request.Form["dropOffCarrierCode"].ToString();
                reservationModel.DropOffTime = Request.Form["dropOffTime"].ToString();
                reservationModel.DropOffTransportNo = Request.Form["dropOffTransportNo"].ToString();
                reservationModel.DropOffDepartureDate = DateTime.Parse(Request.Form["dropOffDate"].ToString());
                reservationModel.DropOffDescription = Request.Form["dropOffDescription"].ToString();
                reservationModel.PackageId = int.Parse(Request.Form["packageID"].ToString());
                reservationModel.Packages = PackageCodeOnly(Request.Form["packages"].ToString());
                reservationModel.Relationship = ReservationBO.GetTopID() + 1;
                reservationModel.Status = 0;
                reservationModel.PostingMaster = false;
                reservationModel.MainGuest = true;
                if (string.IsNullOrEmpty(Request.Form["rateCode"].ToString()))
                {
                    reservationModel.RateCodeId = 0;
                    reservationModel.RateCode = "";
                }
                else
                {
                    reservationModel.RateCodeId = int.Parse(Request.Form["rateCodeID"].ToString());
                    reservationModel.RateCode = Request.Form["rateCode"].ToString();
                }
                reservationModel.Rate = decimal.Parse(Request.Form["rateAmount"].ToString());
                reservationModel.RateAfterTax = decimal.Parse(Request.Form["rateAfter"].ToString());
                reservationModel.FixedRate = false;
                reservationModel.TotalAmount = decimal.Parse(Request.Form["rateAmount"].ToString());
                reservationModel.CurrencyId = "VND";
                reservationModel.Party = "";
                reservationModel.PartyGuest = "";
                reservationModel.IsPasserBy = false;
                reservationModel.Color = Request.Form["color"].ToString();
                reservationModel.ARNo = "";
                reservationModel.ItemInventory = Request.Form["itemInventory"].ToString();
                reservationModel.Specials = Request.Form["specials"].ToString();
                reservationModel.ShareRoom = ReservationBO.GetTopID() + 1;
                reservationModel.NoShowStatus = false;
                reservationModel.ShareRoomName = "";
                reservationModel.AccompanyName = "";
                reservationModel.RoutingTransaction = "";
                reservationModel.RoutingToProfile = Request.Form["firstName"].ToString();
                reservationModel.FixedCharge = "";
                reservationModel.CommentGroup = "";
                reservationModel.IsWalkIn = false;
                reservationModel.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
                reservationModel.UpdateDate = DateTime.Now;
                reservationModel.UpdateBy = Request.Form["userName"].ToString();
                reservationModel.SpecialUpdateBy = Request.Form["userName"].ToString();
                reservationModel.SpecialUpdateDate = DateTime.Now;
                reservationModel.IsAdvanceBill = false;
                if (string.IsNullOrEmpty(Request.Form["allotmentID"].ToString()))
                {
                    reservationModel.AllotmentId = 0;
                    reservationModel.AllotmentCode = "";
                }
                else
                {
                    reservationModel.AllotmentId = int.Parse(Request.Form["allotmentID"].ToString());
                    reservationModel.AllotmentCode = Request.Form["allotmentCode"].ToString();
                }
                reservationModel.PinCode = (ReservationBO.GetTopID() + 1).ToString();
                reservationModel.PersonInChargeId = int.Parse(Request.Form["perrsonInCharge"].ToString());
                reservationModel.RoomNight = int.Parse(Request.Form["roomNight"].ToString());
                reservationModel.CardId = "";
                reservationModel.Breakfast = false;
                reservationModel.Dinner = false;
                reservationModel.Lunch = false;
                reservationModel.FixedMeal = false;
                reservationModel.VoucherId = "";
                ReservationBO.Instance.Update(reservationModel);
                #endregion

                #region lưu reservation item inventory
                string itemInventoryString = Request.Form["itemInventory"].ToString();
                List<int> itemInventory = itemInventoryString.Split(',')
                                                    .Select(x => int.Parse(x)).Where(x => x != 0)
                                                    .ToList();
                //if (itemInventory.Count > 0)
                //{
                //    foreach (var item in itemInventory)
                //    {
                //        ItemModel itemModel = (ItemModel)ItemBO.Instance.FindByPrimaryKey(item);
                //        if (itemModel != null && itemModel.ID != 0)
                //        {
                //            ReservationItemInventoryModel reservationItemInventory = new ReservationItemInventoryModel();
                //            reservationItemInventory.ReservationID = (int)reservationID;
                //            reservationItemInventory.ItemID = itemModel.ID;
                //            reservationItemInventory.Code = itemModel.Code;
                //            reservationItemInventory.Name = itemModel.Name;
                //            reservationItemInventory.BeginDate = reservationModel.ArrivalDate;
                //            reservationItemInventory.EndDate = reservationModel.DepartureDate;
                //            reservationItemInventory.Quantity = 1;
                //            reservationItemInventory.RateCode = "";
                //            reservationItemInventory.PackageID = reservationModel.PackageId;
                //            reservationItemInventory.Package = reservationModel.Packages;
                //            reservationItemInventory.ReservationFixedChargeID = 0;
                //            reservationItemInventory.UserInsertID = reservationItemInventory.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                //            reservationItemInventory.CreateDate = reservationItemInventory.UpdateDate = DateTime.Now;
                //            ReservationItemInventoryBO.Instance.Insert(reservationItemInventory);
                //        }

                //    }
                //}
                #endregion
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Update reservation created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpPost]
        public ActionResult EditReservationRoomPlan(int ID)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                int memberTypeID = 0; int roomTypeID = 0; int vipID = 0;
                if (string.IsNullOrEmpty(Request.Form["memberType"].ToString()))
                {
                    memberTypeID = 0;
                }
                if (string.IsNullOrEmpty(Request.Form["vipID"].ToString()))
                {
                    vipID = 0;
                }
                if (!string.IsNullOrEmpty(Request.Form["roomTypeID"].ToString()))
                {
                    roomTypeID = int.Parse(Request.Form["roomTypeID"].ToString());
                }
                if (string.IsNullOrEmpty(Request.Form["lastName"].ToString()))
                {
                    return Json(new { code = 1, msg = "Profile cannot be blank" });
                }
                if (string.IsNullOrEmpty(Request.Form["reservationTypeCode"].ToString()))
                {
                    return Json(new { code = 1, msg = "Reservation Type cannot be blank" });
                }
                if (decimal.Parse(Request.Form["rateAmount"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Rate cannot be blank " });

                }
                MemberTypeModel memberType = (MemberTypeModel)MemberTypeBO.Instance.FindByPrimaryKey(memberTypeID);
                VIPModel vip = (VIPModel)VIPBO.Instance.FindByPrimaryKey(vipID);
                RoomTypeModel roomType = (RoomTypeModel)RoomTypeBO.Instance.FindByPrimaryKey(roomTypeID);
                ReservationModel reservationModel = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
                #region edit reservation

                reservationModel.ProfileComment = "";
                reservationModel.LastName = Request.Form["lastName"].ToString();
                reservationModel.FirstName = Request.Form["firstName"].ToString();
                reservationModel.Phone = Request.Form["phone"].ToString();
                reservationModel.Email = Request.Form["email"].ToString();


                reservationModel.ArrivalDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.OriginalArrivalDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.NoOfNight = int.Parse(Request.Form["noOfNight"].ToString());
                reservationModel.DepartureDate = DateTime.Parse(Request.Form["departure"].ToString());
                reservationModel.OriginalDepartureDate = DateTime.Parse(Request.Form["departure"].ToString());
                reservationModel.NoOfAdult = int.Parse(Request.Form["noOfAdult"].ToString());
                reservationModel.NoOfChild = int.Parse(Request.Form["noOfChild"].ToString());
                reservationModel.NoOfChild1 = int.Parse(Request.Form["noOfChild1"].ToString());
                reservationModel.NoOfChild2 = int.Parse(Request.Form["noOfChild2"].ToString());
                reservationModel.NoOfRoom = int.Parse(Request.Form["noOfRoom"].ToString());
                if (roomType != null)
                {
                    reservationModel.RoomTypeId = roomType.ID;
                    reservationModel.RoomType = roomType.Code;
                }
                else
                {
                    reservationModel.RoomTypeId = 0;
                    reservationModel.RoomType = "";
                }
                reservationModel.RtcId = int.Parse(Request.Form["rtcID"].ToString());
                if (string.IsNullOrEmpty(Request.Form["roomNo"].ToString()))
                {
                    reservationModel.RoomId = 0;
                    reservationModel.RoomNo = "";
                }
                else
                {
                    reservationModel.RoomId = int.Parse(Request.Form["roomID"].ToString());
                    reservationModel.RoomNo = Request.Form["roomNo"].ToString();
                }

                reservationModel.Eta = !string.IsNullOrEmpty(Request.Form["eta"].ToString()) ? Request.Form["eta"].ToString() : "";
                reservationModel.CheckInDate = DateTime.Parse(Request.Form["arrival"].ToString());
                reservationModel.Etd = !string.IsNullOrEmpty(Request.Form["etd"].ToString()) ? Request.Form["etd"].ToString() : "";
                reservationModel.CheckOutDate = DateTime.Parse(Request.Form["arrival"].ToString());

                if (string.IsNullOrEmpty(Request.Form["marketID"].ToString()))
                {
                    reservationModel.MarketId = 0;

                }
                else
                {
                    reservationModel.MarketId = int.Parse(Request.Form["marketID"].ToString());

                }

                if (string.IsNullOrEmpty(Request.Form["rateCode"].ToString()))
                {
                    reservationModel.RateCodeId = 0;
                    reservationModel.RateCode = "";
                }
                else
                {
                    reservationModel.RateCodeId = int.Parse(Request.Form["rateCodeID"].ToString());
                    reservationModel.RateCode = Request.Form["rateCode"].ToString();
                }
                reservationModel.Rate = decimal.Parse(Request.Form["rateAmount"].ToString());
                reservationModel.RateAfterTax = decimal.Parse(Request.Form["rateAfter"].ToString());
                reservationModel.FixedRate = false;
                reservationModel.TotalAmount = decimal.Parse(Request.Form["rateAmount"].ToString());
                reservationModel.CurrencyId = "VND";
                reservationModel.Party = "";
                reservationModel.DepositRequest = "";
                reservationModel.PartyGuest = "";
                reservationModel.IsPasserBy = false;
                //reservationModel.Color = Request.Form["color"].ToString();
                reservationModel.ARNo = "";
                reservationModel.ShareRoom = ReservationBO.GetTopID() + 1;
                reservationModel.NoShowStatus = false;
                reservationModel.ShareRoomName = "";
                reservationModel.AccompanyName = "";
                reservationModel.RoutingTransaction = "";
                reservationModel.RoutingToProfile = Request.Form["firstName"].ToString();
                reservationModel.FixedCharge = "";
                reservationModel.CommentGroup = "";
                reservationModel.IsWalkIn = false;
                reservationModel.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
                reservationModel.UpdateDate = DateTime.Now;
                reservationModel.UpdateBy = Request.Form["userName"].ToString();
                reservationModel.SpecialUpdateBy = Request.Form["userName"].ToString();
                reservationModel.SpecialUpdateDate = DateTime.Now;
                reservationModel.IsAdvanceBill = false;
                if (string.IsNullOrEmpty(Request.Form["allotmentID"].ToString()))
                {
                    reservationModel.AllotmentId = 0;
                    reservationModel.AllotmentCode = "";
                }
                else
                {
                    reservationModel.AllotmentId = int.Parse(Request.Form["allotmentID"].ToString());
                    reservationModel.AllotmentCode = Request.Form["allotmentCode"].ToString();
                }
                reservationModel.PinCode = (ReservationBO.GetTopID() + 1).ToString();
                reservationModel.PersonInChargeId = int.Parse(Request.Form["perrsonInCharge"].ToString());
                reservationModel.RoomNight = int.Parse(Request.Form["roomNight"].ToString());
                reservationModel.CardId = "";
                reservationModel.Breakfast = false;
                reservationModel.Dinner = false;
                reservationModel.Lunch = false;
                reservationModel.FixedMeal = false;
                reservationModel.VoucherId = "";
                ReservationBO.Instance.Update(reservationModel);
                #endregion

                #region lưu reservation item inventory
                string itemInventoryString = Request.Form["itemInventory"].ToString();
                List<int> itemInventory = itemInventoryString.Split(',')
                                                    .Select(x => int.Parse(x)).Where(x => x != 0)
                                                    .ToList();
                //if (itemInventory.Count > 0)
                //{
                //    foreach (var item in itemInventory)
                //    {
                //        ItemModel itemModel = (ItemModel)ItemBO.Instance.FindByPrimaryKey(item);
                //        if (itemModel != null && itemModel.ID != 0)
                //        {
                //            ReservationItemInventoryModel reservationItemInventory = new ReservationItemInventoryModel();
                //            reservationItemInventory.ReservationID = (int)reservationID;
                //            reservationItemInventory.ItemID = itemModel.ID;
                //            reservationItemInventory.Code = itemModel.Code;
                //            reservationItemInventory.Name = itemModel.Name;
                //            reservationItemInventory.BeginDate = reservationModel.ArrivalDate;
                //            reservationItemInventory.EndDate = reservationModel.DepartureDate;
                //            reservationItemInventory.Quantity = 1;
                //            reservationItemInventory.RateCode = "";
                //            reservationItemInventory.PackageID = reservationModel.PackageId;
                //            reservationItemInventory.Package = reservationModel.Packages;
                //            reservationItemInventory.ReservationFixedChargeID = 0;
                //            reservationItemInventory.UserInsertID = reservationItemInventory.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                //            reservationItemInventory.CreateDate = reservationItemInventory.UpdateDate = DateTime.Now;
                //            ReservationItemInventoryBO.Instance.Insert(reservationItemInventory);
                //        }

                //    }
                //}
                #endregion
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Update reservation created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVp __  Reservation: Cancel
        [HttpGet]
        public ActionResult FindCancelReservation(int reservationID)
        {
            try
            {
                SqlParameter[] param = [
                        new SqlParameter("@ReservationID", reservationID ),
                    ];
                DataTable dataTable = DataTableHelper.getTableData("spReservationCancellationHistory", param);
                var result = (from d in dataTable.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col =>
                                      {
                                          var value = d[col.ColumnName];
                                          if (value == DBNull.Value) return null;

                                          // CreatedDate: KHÔNG ToString
                                          if (col.ColumnName == "CreatedDate" || col.ColumnName == "UpdatedDate")
                                              return value;

                                          // Các field khác: ToString
                                          return value.ToString();
                                      }
                                  )).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }

        // [HttpPost]
        // public ActionResult CancelReservation()
        // {
        //     ProcessTransactions pt = new ProcessTransactions();
        //     try
        //     {
        //         pt.OpenConnection();
        //         pt.BeginTransaction();
        //         //validate form cancel
        //         if (string.IsNullOrEmpty(Request.Form["reasonCancellation"].ToString()))
        //         {
        //             return Json(new { code = 1, msg = "Please choose reason cancel" });

        //         }
        //         ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
        //         if (rsv == null)
        //         {
        //             return Json(new { code = 1, msg = "Can not find reservation" });
        //         }
        //         #region  check xem Reservation có deposit không
        //         var deposit = DepositPaymentBO.Instance.FindByAttribute("ReservationID", rsv.ID);
        //         if (deposit.Count > 0)
        //         {
        //             return Json(new { code = 1, msg = "Payment in advance exist on the reservation. You must balance the amount paid before" });

        //         }
        //         #endregion

        //         if (rsv.MainGuest == true)
        //         {
        //             // neu la main guest thi update status cac row co conformation no giong no thanh cancel
        //             List<ReservationModel> listRsv = PropertyUtils.ConvertToList<ReservationModel>(ReservationBO.Instance.FindByAttribute("ConfirmationNo", rsv.ConfirmationNo));
        //             foreach (var item in listRsv)
        //             {
        //                 item.UpdateDate = rsv.SpecialUpdateDate = DateTime.Now;
        //                 item.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
        //                 item.UpdateBy = rsv.SpecialUpdateBy = Request.Form["userName"].ToString();
        //                 ReservationBO.Instance.Update(item);

        //                 #region insert vào  bảng ActivityLog
        //                 string status = "";
        //                 if (item.Status == 0)
        //                 {
        //                     status = "RESERVED";
        //                 }
        //                 if (item.Status == 5)
        //                 {
        //                     status = "DUE IN";
        //                 }
        //                 item.Status = 3;
        //                 ActivityLogModel activityLog = new ActivityLogModel();
        //                 activityLog.TableName = "Reservation";
        //                 activityLog.ObjectID = item.ID;
        //                 activityLog.UserID = int.Parse(Request.Form["userID"].ToString());
        //                 activityLog.UserName = Request.Form["userName"].ToString();
        //                 activityLog.ChangeDate = DateTime.Now;
        //                 activityLog.Change = "Status";
        //                 activityLog.NewValue = "CANCEL";
        //                 activityLog.OldValue = status;
        //                 activityLog.Description = "";
        //                 ActivityLogBO.Instance.Insert(activityLog);
        //                 #endregion

        //                 #region insert ReservationCancellation 
        //                 string cancellationNo = ReservationCancellationBO.GetTopCancellatioNo();
        //                 ReservationCancellationModel reservationCancellation = new ReservationCancellationModel();
        //                 reservationCancellation.ReservationID = item.ID;
        //                 reservationCancellation.CancellationDate = DateTime.Now;
        //                 reservationCancellation.CancellationNo = !string.IsNullOrEmpty(cancellationNo) ? cancellationNo : "0";
        //                 reservationCancellation.ReasonCancellation = Request.Form["reasonCancellation"].ToString();
        //                 reservationCancellation.Description = Request.Form["description"].ToString();
        //                 reservationCancellation.CreateDate = reservationCancellation.UpdateDate = DateTime.Now;
        //                 reservationCancellation.UserInsertID = reservationCancellation.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
        //                 ReservationCancellationBO.Instance.Insert(reservationCancellation);
        //                 #endregion
        //             }
        //         }
        //         else
        //         {
        //             // neu la room sharer thi chi update row do thanh cancel
        //             rsv.UpdateDate = rsv.SpecialUpdateDate = DateTime.Now;
        //             rsv.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
        //             rsv.UpdateBy = rsv.SpecialUpdateBy = Request.Form["userName"].ToString();
        //             ReservationBO.Instance.Update(rsv);

        //             #region Insert ActivityLog
        //             string status = "";
        //             if (rsv.Status == 0)
        //             {
        //                 status = "RESERVED";
        //             }
        //             if (rsv.Status == 5)
        //             {
        //                 status = "DUE IN";
        //             }
        //             rsv.Status = 3;
        //             ActivityLogModel activityLog = new ActivityLogModel();
        //             activityLog.TableName = "Reservation";
        //             activityLog.ObjectID = rsv.ID;
        //             activityLog.UserID = int.Parse(Request.Form["userID"].ToString());
        //             activityLog.UserName = Request.Form["userName"].ToString();
        //             activityLog.ChangeDate = DateTime.Now;
        //             activityLog.Change = "Status";
        //             activityLog.NewValue = "CANCEL";
        //             activityLog.OldValue = status;
        //             activityLog.Description = "";
        //             ActivityLogBO.Instance.Insert(activityLog);
        //             #endregion

        //             #region insert ReservationCancellation 
        //             string cancellationNo = ReservationCancellationBO.GetTopCancellatioNo();
        //             ReservationCancellationModel reservationCancellation = new ReservationCancellationModel();
        //             reservationCancellation.ReservationID = rsv.ID;
        //             reservationCancellation.CancellationDate = DateTime.Now;
        //             reservationCancellation.CancellationNo = !string.IsNullOrEmpty(cancellationNo) ? cancellationNo : "0";
        //             reservationCancellation.ReasonCancellation = Request.Form["reasonCancellation"].ToString();
        //             reservationCancellation.Description = Request.Form["description"].ToString();
        //             reservationCancellation.CreateDate = reservationCancellation.UpdateDate = DateTime.Now;
        //             reservationCancellation.UserInsertID = reservationCancellation.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
        //             ReservationCancellationBO.Instance.Insert(reservationCancellation);
        //             #endregion
        //         }

        //         pt.CommitTransaction();
        //         return Json(new { code = 0, msg = "Cancel reservation successfully" });

        //     }
        //     catch (Exception ex)
        //     {
        //         pt.RollBack();
        //         return Json(new { code = 1, msg = ex.Message });
        //     }
        //     finally
        //     {
        //         pt.CloseConnection();

        //     }
        // }
        // #endregion

        [HttpPost]
        public ActionResult CancelReservation()
        {
            var pt = new ProcessTransactions();

            try
            {
                if (!int.TryParse(Request.Form["rsvID"], out int reservationId))
                    return Json(new { code = 1, msg = "Invalid reservation id." });

                if (!int.TryParse(Request.Form["userID"], out int userId))
                    return Json(new { code = 1, msg = "Invalid user id." });

                string userName = Request.Form["userName"].ToString();
                string reasonCancellation = Request.Form["reasonCancellation"].ToString();
                string description = Request.Form["description"].ToString();
                string selectedIdsRaw = Request.Form["selectedReservationIDs"].ToString();

                bool changeRoomToDirty = string.Equals(
                    Request.Form["changeRoomToDirty"],
                    "true",
                    StringComparison.OrdinalIgnoreCase);

                ReservationModel rsv =
                    (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationId);

                if (rsv == null)
                    return Json(new { code = 1, msg = "Cannot find reservation." });

                pt.OpenConnection();
                pt.BeginTransaction();

                if (CancelReservationService.IsPreStayCancelableStatus(rsv.Status))
                {
                    var result = _cancelReservation.ProcessProStayCancel(
                        pt,
                        rsv,
                        selectedIdsRaw,
                        userId,
                        userName,
                        reasonCancellation,
                        description);

                    if (!result.Success)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = result.Message });
                    }

                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = result.Message });
                }
                else if (rsv.Status == 1) // CheckedIn
                {
                    var result = _cancelReservation.ProcessCheckedInReinstates(
                        pt,
                        rsv,
                        userId,
                        userName,
                        changeRoomToDirty);

                    if (!result.Success)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = result.Message });
                    }

                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = result.Message });
                }
                else
                {
                    pt.RollBack();
                    return Json(new
                    {
                        code = 1,
                        msg = $"Reservation status {rsv.Status} is not allowed for cancel/reinstate."
                    });
                }
            }
            catch (Exception ex)
            {
                try { pt.RollBack(); } catch { }
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                try { pt.CloseConnection(); } catch { }
            }
        }

        #region DatVP __ registration card
        [HttpGet]
        public async Task<IActionResult> GetRegistrationCard()
        {
            try
            {
                // The web supports Vietnamese (0) and English (1) registration cards only.
                List<RegistrationCardModel> result = RegistrationCardBO.GetRegistrationCard()
                    .Where(template => template.Status == 0 || template.Status == 1)
                    .ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Reservation: Accompanying
        [HttpGet]
        public async Task<IActionResult> GetReservationAccompanyingByReservationID(int reservationID)
        {
            try
            {

                var result = ReservationAccompanyBO.GetReservationAccompanyByReservationID(reservationID);

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult AttachAccompanying()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                if (string.IsNullOrEmpty(Request.Form["profileAgentID"].ToString()))
                {
                    return Json(new { code = 1, msg = "Could not find profile attached" });
                }
                if (string.IsNullOrEmpty(Request.Form["rsvID"].ToString()))
                {
                    return Json(new { code = 1, msg = "Please choose booking" });
                }
                var checkReservationAccompany = ReservationAccompanyBO.GetReservationAccompany(int.Parse(Request.Form["rsvID"].ToString()), int.Parse(Request.Form["profileAgentID"].ToString()));
                if (checkReservationAccompany.Count > 0)
                {
                    return Json(new { code = 1, msg = "This profile has been attached, please choose another profile" });

                }
                ReservationAccompanyModel model = new ReservationAccompanyModel();
                model.ReservationID = int.Parse(Request.Form["rsvID"].ToString());
                model.ProfileIndividualID = int.Parse(Request.Form["profileAgentID"].ToString());
                model.UserInsertID = model.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                model.UpdateDate = model.CreateDate = DateTime.Now;
                ReservationAccompanyBO.Instance.Insert(model);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Profile was attached successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpPost]
        public ActionResult DettachAccompanying(int id)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                if (id == 0)
                {
                    return Json(new { code = 1, msg = "Please choose profile dettach" });
                }


                ReservationAccompanyBO.Instance.Delete(id);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Profile was dettached successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region Reservation : CheckIn
        [HttpPost]
        public IActionResult CheckInBooking()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                int rsvID = int.Parse(Request.Form["rsvID"].ToString());
                string userName = Request.Form["userName"].ToString();
                int userID = int.Parse(Request.Form["userID"].ToString());

                pt.OpenConnection();
                pt.BeginTransaction();

                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(rsvID);
                if (reservation == null) return Json(new { code = 1, msg = "Reservation not found." });

                DateTime businessDate = TextUtils.GetBusinessDate();
                if (reservation.ArrivalDate.Date != businessDate.Date)
                {
                    return Json(new { code = 1, msg = $"Arrival Date must be equal to Business Date ({businessDate:dd/MM/yyyy})." });
                }

                //  VALIDATION: Trạng thái  0:Reservation hoặc 5:Due In được Check-in
                if (reservation.Status == 1) return Json(new { code = 1, msg = "Guest is already Checked-in." });
                int[] blockStatus = { 2, 3, 7 }; // CO, Cancel, NoShow
                if (blockStatus.Contains(reservation.Status))
                {
                    return Json(new { code = 1, msg = "Invalid status for Check-in." });
                }

                // VALIDATION: Số phòng
                if (reservation.RoomId <= 0)
                {
                    return Json(new { code = 1, msg = "Please assign a room before Check-in." });
                }

                if (reservation.NoOfRoom > 1)
                {
                    return Json(new { code = 1, msg = "Split first reservation. Please!" });
                }

                // VALIDATION: Share Room 
                if (reservation.ShareRoom > 0 && !reservation.MainGuest)
                {
                    string sqlCheckMG = $@"SELECT COUNT(*) FROM Reservation 
                                   WHERE RoomId = {reservation.RoomId} 
                                   AND MainGuest = 1 AND Status = 1";

                    DataTable dtMG = TextUtils.Select(sqlCheckMG);
                    int countMG = (dtMG.Rows.Count > 0) ? Convert.ToInt32(dtMG.Rows[0][0]) : 0;

                    if (countMG <= 0)
                    {
                        return Json(new { code = 1, msg = "Main guest must be checked in before room sharer." });
                    }
                }

                // VALIDATION: Tình trạng phòng thực tế 
                var room = (RoomModel)RoomBO.Instance.FindByPrimaryKey(reservation.RoomId);
                if (room != null)
                {
                    // Occupied: kiểm tra khách in-house thật trên phòng (khác nhóm share), không tin riêng FOStatus
                    // (FOStatus có thể còn = 1 sau khi Reinstate check-in; room sharer vào sau main guest vẫn hợp lệ).
                    string sqlOcc = $@"SELECT COUNT(*) FROM Reservation WITH (NOLOCK)
                                        WHERE RoomID = {reservation.RoomId} AND Status IN (1, 6) AND ID <> {reservation.ID}
                                          AND (ISNULL(ShareRoom, 0) = 0 OR ISNULL(ShareRoom, 0) <> {reservation.ShareRoom})";
                    DataTable dtOcc = TextUtils.Select(sqlOcc);
                    int occupiedBy = dtOcc.Rows.Count > 0 ? Convert.ToInt32(dtOcc.Rows[0][0]) : 0;
                    // RSV070: người cùng phòng (cùng ShareRoom) đã in-house → phòng của chính nhóm này,
                    // room sharer check-in sau không cần phòng sạch (HKStatus đã đổi sau khi main guest check-in)
                    int sameGroupInHouse = 0;
                    if (reservation.ShareRoom > 0)
                    {
                        DataTable dtSame = TextUtils.Select($@"SELECT COUNT(*) FROM Reservation WITH (NOLOCK)
                                        WHERE RoomID = {reservation.RoomId} AND Status IN (1, 6) AND ID <> {reservation.ID}
                                          AND ShareRoom = {reservation.ShareRoom}");
                        sameGroupInHouse = dtSame.Rows.Count > 0 ? Convert.ToInt32(dtSame.Rows[0][0]) : 0;
                    }
                    // Chỉ phòng VC (Vacant + HKStatusID 4 = Clean Checked) mới được check-in
                    if (occupiedBy > 0 || (sameGroupInHouse == 0 && room.HKStatusID != 4))
                        return Json(new { code = 1, msg = "Please check room status, to make sure is clean or inspected" });
                }

                ReservationModel oldData = (ReservationModel)reservation.Snapshot();

                reservation.Status = 1; // Checked-In
                reservation.CheckInDate = DateTime.Now;
                reservation.UpdateBy = userName;
                reservation.UserUpdateId = userID;
                reservation.UpdateDate = DateTime.Now;
                reservation.SpecialUpdateBy = userName;
                reservation.SpecialUpdateDate = DateTime.Now;
                ReservationBO.Instance.Update(reservation);

                #region sinh folio cho main guest
                if (reservation.MainGuest == true)
                {
                    string checkSql = $"SELECT COUNT(*) FROM Folio WHERE ReservationID = {reservation.ID}";
                    int countFolio = Convert.ToInt32(TextUtils.Select(checkSql).Rows[0][0]);

                    if (countFolio == 0)
                    {
                        // --- TẠO GUEST FOLIO (Window 1) ---
                        FolioModel guestFolio = new FolioModel
                        {
                            ReservationID = reservation.ID,
                            FolioDate = businessDate,
                            FolioNo = 1,
                            ProfileID = reservation.ProfileIndividualId,
                            AccountName = $"{reservation.LastName} {reservation.FirstName}",
                            ConfirmationNo = reservation.ConfirmationNo,
                            Status = false,
                            IsMasterFolio = false,
                            CreateDate = DateTime.Now,
                            UpdateDate = DateTime.Now,
                            UserInsertID = userID,
                            UserUpdateID = userID
                        };
                        FolioBO.Instance.Insert(guestFolio);

                        // if (reservation.ProfileCompanyId > 0 || reservation.ProfileAgentId > 0 || reservation.ProfileGroupId > 0)
                        // {
                        //     int masterProfileID = reservation.ProfileCompanyId > 0 ? reservation.ProfileCompanyId : (reservation.ProfileAgentId > 0 ? reservation.ProfileAgentId : reservation.ProfileGroupId);
                        //     string accName = "";
                        //     DataTable dtAcc = TextUtils.Select($"SELECT Account FROM Profile WHERE ID = {masterProfileID}");
                        //     if (dtAcc.Rows.Count > 0) accName = dtAcc.Rows[0]["Account"].ToString();

                        //     FolioModel masterFolio = new FolioModel
                        //     {
                        //         ReservationID = reservation.ID,
                        //         FolioDate = businessDate,
                        //         FolioNo = -1,
                        //         ProfileID = masterProfileID,
                        //         AccountName = accName,
                        //         ConfirmationNo = reservation.ConfirmationNo,
                        //         Status = false,
                        //         IsMasterFolio = true,
                        //         CreateDate = DateTime.Now,
                        //         UpdateDate = DateTime.Now,
                        //         UserInsertID = userID,
                        //         UserUpdateID = userID
                        //     };
                        //     FolioBO.Instance.Insert(masterFolio);
                        // }
                    }
                }
                #endregion

                if (room != null)
                {
                    room.FOStatus = 1;         // Occupied
                    room.CurrResvStatus = 1;   // Đánh dấu phòng có khách In-house
                    room.UserUpdateID = userID;
                    room.UpdateDate = DateTime.Now;
                    RoomBO.Instance.Update(room);
                }

                // KHỞI TẠO OPTIONS (ReservationOptions)
                ReservationOptionsModel option = new ReservationOptionsModel
                {
                    ReservationID = reservation.ID,
                    Billing = true, // Sau CI vào Billing luôn
                                    // Các trường khác mặc định false
                    Accompany = false,
                    AddOn = false,
                    AgentCompany = false,
                    Alerts = false,
                    CallerInfo = false,
                    Cancel = false,
                    Changes = false,
                    Confirmation = false,
                    CreditCards = false,
                    Del = false,
                    DepositCancelation = false,
                    History = false,
                    HouseKeeping = false,
                    Messages = false,
                    Shares = false,
                    Traces = false
                };
                // Như WinForm: booking đã có dòng ReservationOptions (Shares, Deposit...) thì chỉ bật Billing,
                // không chèn dòng mới (trùng dòng → màn hình đọc dòng đầu, mất nút Billing)
                int existingOptionID = ReservationBO.GetReservationOptionID(reservation.ID);
                if (existingOptionID > 0 && ReservationOptionsBO.Instance.FindByPrimaryKey(existingOptionID) is ReservationOptionsModel existingOption && existingOption.ID > 0)
                {
                    existingOption.Billing = true;
                    ReservationOptionsBO.Instance.Update(existingOption);
                }
                else
                {
                    ReservationOptionsBO.Instance.Insert(option);
                }

                //  GHI LOG 
                ActivityLogModel activityLog = new ActivityLogModel
                {
                    TableName = "Reservation",
                    ObjectID = reservation.ID,
                    UserID = userID,
                    UserName = userName,
                    ChangeDate = DateTime.Now,
                    Change = "Check-In",
                    Description = $"Check-in guest: {reservation.LastName} {reservation.FirstName} - Room: {reservation.RoomNo} | Auto generate folio no 1"
                };

                TextUtils.FillValues(activityLog, oldData, reservation);
                ActivityLogBO.Instance.Insert(activityLog);
                ReservationUtil.IF_GI(reservation, reservation.ID, pt);

                #region chuyển deposit vào billing (giống check-in đoàn và WinForms)
                try
                {
                    string depositError = "";
                    CasheringUtils.TranferDeposit(pt, reservation.ConfirmationNo, reservation.ID,
                        reservation.ProfileIndividualId, reservation.LastName, ref depositError, userID);

                    // Booking công ty / đại lý: folio tổng (master) và deposit đóng trên master
                    if (reservation.MainGuest && (reservation.ProfileAgentId > 0 || reservation.ProfileCompanyId > 0))
                        CheckInUtil.CheckInMasterFolio(reservation.ConfirmationNo, pt, userID);

                    pt.CommitTransaction();
                }
                catch (Exception ex)
                {
                    // Khách đã check-in rồi, chỉ phần chuyển deposit bị hủy: phải báo rõ để xử lý
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Checked in, but the deposit was NOT transferred to billing: " + ex.Message });
                }
                #endregion

                return Json(new { code = 0, msg = $"Check-in success! Room: {room?.RoomNo}" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = "System Error: " + ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }

        [HttpPost]
        public ActionResult PrintRegistrationCard(int id, int templateId = 0)
        {
            // Chỉ đọc dữ liệu → không mở transaction (trước đây catch gọi RollBack trên transaction đã huỷ → lỗi 500 lộ stack trace)
            try
            {
                // Mẫu được chọn trên lưới — như WinForm frmRegistrationCardScreen.CallReport theo RegistrationCard.Status:
                // 0 = Vietnamese (V_), 1 = English (E_). Các mẫu khác chưa có trên web → báo rõ, không in nhầm mẫu.
                int tplStatus = 0;
                if (templateId > 0)
                {
                    var tpl = (RegistrationCardModel)RegistrationCardBO.Instance.FindByPrimaryKey(templateId);
                    if (tpl != null)
                    {
                        tplStatus = tpl.Status;
                        if (tplStatus != 0 && tplStatus != 1)
                            return Json(new { code = 1, msg = $"Template \"{tpl.Description}\" is not available on web yet." });
                    }
                }

                string url = "";
                // Dữ liệu như WinForm: spRegistrationCardPrint @Type = 0; bố cục theo mẫu V_/E_sample_registration_card
                DataTable dtRC = TextUtils.getTable("spRegistrationCardPrint",
                    new SqlParameter("@ReservationID", SqlDbType.Int) { Value = id },
                    new SqlParameter("@Type", SqlDbType.Int) { Value = 0 });
                DataRow rcRow = dtRC.Rows.Count > 0 ? dtRC.Rows[0] : null;
                if (rcRow == null)
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }
                var branding = PrintBranding.Load(_configuration);
                string logoPath = PrintBranding.LogoPath(_environment.WebRootPath);
                XtraReport report = new WebApp.Templates.RegistrationCard.RegistrationCardReport(rcRow, tplStatus == 1, logoPath, branding);

                report.CreateDocument();

                using (MemoryStream msPdf = new MemoryStream())
                {
                    report.ExportToPdf(msPdf);
                    string base64Pdf = Convert.ToBase64String(msPdf.ToArray());
                    url = $"data:application/pdf;base64,{base64Pdf}";

                }
                return Json(url);
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = "Cannot print registration card: " + ex.Message });
            }
        }
        #endregion

        #region DatVP __ reservation billing
        [HttpGet]
        public async Task<IActionResult> GetFolioDetailByFolioID(int mode, int folioNo)
        {
            try
            {
                DataTable myData = _iFolioDetailService.GetFolioDetailByFolioID(folioNo, mode);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  Select = d["Select"].ToString(),
                                  Date = d["Date"].ToString(),

                                  CodePrefix = d["CodePrefix"].ToString(),
                                  Code = d["Code"].ToString(),
                                  Description = d["Description"].ToString(),

                                  Amount = d["Amount"] != DBNull.Value ? Convert.ToDecimal(d["Amount"]) : (decimal)0,
                                  Currency = d["Currency"].ToString(),
                                  Supplement = d["Supplement"].ToString(),
                                  Reference = d["Reference"].ToString(),
                                  UserName = d["UserName"].ToString(),
                                  Time = d["Time"].ToString(),
                                  GroupCode = d["GroupCode"].ToString(),
                                  SubgroupCode = d["SubgroupCode"].ToString(),
                                  PostType = d["PostType"].ToString(),
                                  RowState = d["RowState"].ToString(),
                                  IsSplit = d["IsSplit"].ToString(),
                                  InvoiceNo = d["InvoiceNo"].ToString(),
                                  TransactionNo = d["TransactionNo"].ToString(),

                                  ID = d["ID"].ToString(),
                                  FolioID = d["FolioID"].ToString(),
                                  GroupType = d["GroupType"].ToString(),
                                  ShiftID = d["ShiftID"].ToString(),
                                  ProfitCenterID = d["ProfitCenterID"].ToString(),
                                  ProfitCenterCode = d["ProfitCenterCode"].ToString(),
                                  RoomTypeID = d["RoomTypeID"].ToString(),
                                  RoomType = d["RoomType"].ToString(),
                                  Property = d["Property"].ToString(),
                                  CheckNo = d["CheckNo"].ToString(),


                              }).ToList();


                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        #endregion

        #region DatVP __ Reservation: fixed charges
        [HttpGet]
        public async Task<IActionResult> GetFixedChargesByReservationID(int reservationID)
        {
            try
            {

                var list = PropertyUtils.ConvertToList<ReservationFixedChargeModel>(ReservationFixedChargeBO.Instance.FindByAttribute("ReservationID", reservationID));
                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);

                // Tên user tạo / sửa (footer Create By / Update By như WinForm)
                var userIds = list.SelectMany(x => new[] { x.UserInsertID, x.UserUpdateID }).Where(x => x > 0).Distinct().ToList();
                var userNames = new Dictionary<int, string>();
                if (userIds.Count > 0)
                {
                    var dtU = TextUtils.Select($"SELECT ID, LoginName FROM Users WITH (NOLOCK) WHERE ID IN ({string.Join(",", userIds)})");
                    foreach (DataRow r in dtU.Rows) userNames[Convert.ToInt32(r["ID"])] = r["LoginName"]?.ToString() ?? "";
                }
                string U(int id) => userNames.TryGetValue(id, out var n) ? n : "";

                var result = list.OrderBy(x => x.ID).Select(x => new
                {
                    id = x.ID,
                    transactionCode = x.TransactionCode,
                    description = x.Description,
                    quantity = x.Quantity,
                    amount = x.Amount,
                    amountAfterTax = x.AmountAfterTax,
                    currencyID = x.CurrencyID,
                    postingRhythmID = x.PostingRhythmID,
                    beginDate = x.BeginDate.ToString("yyyy-MM-dd"),
                    endDate = x.EndDate.ToString("yyyy-MM-dd"),
                    postingDate = x.PostingDate.Year > 1900 ? x.PostingDate.ToString("yyyy-MM-dd") : "",
                    postingDay = x.PostingDay ?? "",
                    articlesCode = x.ArticlesCode ?? "",
                    createBy = U(x.UserInsertID),
                    createDate = x.CreateDate.ToString("dd/MM/yyyy HH:mm"),
                    updateBy = U(x.UserUpdateID),
                    updateDate = x.UpdateDate.ToString("dd/MM/yyyy HH:mm")
                }).ToList();
                return Json(new
                {
                    reservationFixedCharge = result,
                    reservation = reservation
                });

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> CaculateNetFixedCharge(string transactionCode, decimal price)
        {
            try
            {

                decimal net = _iReservationService.CalculateNetFixedCharge(transactionCode, price);

                return Json(net);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult SaveReservationFixedCharge()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                string transCode = Request.Form["transCode"].ToString();
                if (string.IsNullOrWhiteSpace(transCode) || transCode == "0")
                    return Json(new { code = 1, msg = "Please select a transcode." });
                var trans = TransactionsBO.Instance.FindByAttribute("Code", transCode);
                if (trans == null || trans.Count == 0) return Json(new { code = 1, msg = "Transaction not found" });
                TransactionsModel tran = (TransactionsModel)trans[0];

                int rsvId = int.Parse(Request.Form["rsvID"].ToString());
                ReservationModel rsvFc = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(rsvId);
                if (rsvFc == null || rsvFc.ID == 0) return Json(new { code = 1, msg = "Reservation not found" });
                int.TryParse(Request.Form["id"].ToString(), out int fcId);
                int.TryParse(Request.Form["userID"].ToString(), out int fcUserId);
                int.TryParse(Request.Form["postingRhythmlID"].ToString(), out int rhythm);
                if (rhythm < 1 || rhythm > 5) rhythm = 1;
                int.TryParse(Request.Form["quantity"].ToString(), out int qty);
                if (qty <= 0) return Json(new { code = 1, msg = "Quantity must be greater than 0" });

                // Khoảng ngày theo Posting Rhythm (như dữ liệu WinForm):
                // 1 Everyday / 3 Day: Begin–End nhập trên form; 2 Date: ngày chọn → +1;
                // 4 At Check In: ngày đến → +1; 5 At Check Out: đêm cuối (ngày đi - 1) → ngày đi
                DateTime begin, end;
                DateTime ParseD(string key) => DateTime.Parse(Request.Form[key].ToString());
                switch (rhythm)
                {
                    case 2: begin = ParseD("postDate").Date; end = begin.AddDays(1); break;
                    case 4: begin = rsvFc.ArrivalDate.Date; end = begin.AddDays(1); break;
                    case 5: end = rsvFc.DepartureDate.Date; begin = end > rsvFc.ArrivalDate.Date ? end.AddDays(-1) : end; break;
                    default: begin = ParseD("beignDate").Date; end = ParseD("endDate").Date; break;
                }
                if (end < begin) return Json(new { code = 1, msg = "End Date must be on or after Begin Date" });

                ReservationFixedChargeModel reservationFixedCharge;
                if (fcId > 0)
                {
                    reservationFixedCharge = (ReservationFixedChargeModel)ReservationFixedChargeBO.Instance.FindByPrimaryKey(fcId);
                    if (reservationFixedCharge == null || reservationFixedCharge.ID == 0)
                        return Json(new { code = 1, msg = "Fixed charge not found" });
                }
                else
                {
                    reservationFixedCharge = new ReservationFixedChargeModel
                    {
                        ReservationID = rsvId,
                        ArticlesCode = "",
                        ProfitCenterID = 0,
                        IsTaxInclude = false,
                        UserInsertID = fcUserId,
                        CreateDate = DateTime.Now
                    };
                }
                reservationFixedCharge.TransactionCode = tran.Code;
                reservationFixedCharge.Description = tran.Description;
                reservationFixedCharge.BeginDate = begin;
                reservationFixedCharge.EndDate = end;
                reservationFixedCharge.Quantity = qty;
                reservationFixedCharge.Amount = ParseReservationMoney(Request.Form["amount"].ToString());
                reservationFixedCharge.AmountAfterTax = ParseReservationMoney(Request.Form["net"].ToString());
                reservationFixedCharge.CurrencyID = string.IsNullOrWhiteSpace(Request.Form["currency"]) ? "VND" : Request.Form["currency"].ToString();
                reservationFixedCharge.PostingRhythmID = rhythm;
                reservationFixedCharge.PostingDate = rhythm == 1 || rhythm == 3 ? businessDate[0].BusinessDate : begin;
                reservationFixedCharge.PostingDay = rhythm == 3 ? Request.Form["postingDay"].ToString() : "";
                reservationFixedCharge.UserUpdateID = fcUserId;
                reservationFixedCharge.UpdateDate = DateTime.Now;

                if (fcId > 0) ReservationFixedChargeBO.Instance.Update(reservationFixedCharge);
                else ReservationFixedChargeBO.Instance.Insert(reservationFixedCharge);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = fcId > 0 ? "Reservation fixed charge updated successfully" : "New reservation fixed charge created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpPost]
        public IActionResult DeleteReservationFixedCharge(int id)
        {
            try
            {
                var fc = (ReservationFixedChargeModel)ReservationFixedChargeBO.Instance.FindByPrimaryKey(id);
                if (fc == null || fc.ID == 0) return Json(new { code = 1, msg = "Fixed charge not found" });
                ReservationFixedChargeBO.Instance.Delete(id);
                return Json(new { code = 0, msg = "Fixed charge was deleted successfully" });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        [HttpPost]
        public ActionResult SaveReservationFixedChargeDefault(string keyName, int reservationID)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                ConfigSystemModel config = (ConfigSystemModel)ConfigSystemBO.Instance.FindByAttribute("KeyName", keyName)[0];
                TransactionsModel tran = (TransactionsModel)TransactionsBO.Instance.FindByAttribute("Code", config.KeyValue)[0];
                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                ReservationFixedChargeModel reservationFixedCharge = new ReservationFixedChargeModel();
                reservationFixedCharge.ReservationID = reservationID;
                reservationFixedCharge.TransactionCode = tran.Code;
                reservationFixedCharge.ArticlesCode = "";
                reservationFixedCharge.BeginDate = reservation.ArrivalDate;
                reservationFixedCharge.EndDate = reservation.DepartureDate;
                reservationFixedCharge.Quantity = 1;
                reservationFixedCharge.Amount = 0;
                reservationFixedCharge.AmountAfterTax = 0;
                reservationFixedCharge.CurrencyID = "VND";
                reservationFixedCharge.PostingRhythmID = 1;
                reservationFixedCharge.PostingDate = businessDate[0].BusinessDate;
                reservationFixedCharge.PostingDay = "";
                reservationFixedCharge.ProfitCenterID = 0;
                reservationFixedCharge.Description = tran.Description;
                reservationFixedCharge.IsTaxInclude = false;
                reservationFixedCharge.UserInsertID = reservationFixedCharge.UserUpdateID = reservation.UserInsertId;
                reservationFixedCharge.UpdateDate = reservationFixedCharge.CreateDate = DateTime.Now;
                ReservationFixedChargeBO.Instance.Insert(reservationFixedCharge);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "New reservation fixed charge created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVP __ Reservation: deposit
        [HttpGet]
        public async Task<IActionResult> GetDepositRequestByReservationID(int reservationID)
        {
            try
            {

                DataTable myData = _iDepositService.SearchDepositRequest(reservationID);
                DataTable myData2 = _iDepositService.SearchDepositPayment(reservationID, 0);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  ResqID = d["RsqID"].ToString(),
                                  DueDate = d["DueDate"].ToString(),
                                  ReservationID = d["ReservationID"].ToString(),
                                  Percentage = d["Percentage"].ToString(),
                                  Request = d["Request"].ToString(),
                                  Type = d["Type"].ToString(),
                                  DueAmount = d["DueAmount"].ToString(),
                                  PaidAmount = d["PaidAmount"].ToString(),
                                  Currency = d["Currency"].ToString(),
                                  Comment = d["Comment"].ToString(),
                                  RuleCode = d["RuleCode"].ToString(),
                                  CurrencyID = d["CurrencyID"].ToString(),
                                  CreateDate = d["CreateDate"].ToString(),
                              }).ToList();

                var result2 = (from d in myData2.AsEnumerable()

                               select new
                               {
                                   PaymentID = d["PaymentID"].ToString(),
                                   TransactionDate = d["TransactionDate"].ToString(),
                                   Code = d["Code"].ToString(),
                                   Description = d["Description"].ToString(),
                                   Reference = d["Reference"].ToString(),
                                   Supplement = d["Supplement"].ToString(),
                                   ReceiptNo = d["ReceiptNo"].ToString(),
                                   Amount = d["Amount"].ToString(),
                                   CurrencyID = d["CurrencyID"].ToString(),
                                   AmountUSD = d["AmountUSD"].ToString(),
                                   AmountVND = d["AmountVND"].ToString(),
                                   IsProcess = d["IsProcess"].ToString(),
                                   ShiftID = d["ShiftID"].ToString(),
                                   CreateDate = d["CreateDate"].ToString(),
                                   CreateBy = d["CreatedBy"].ToString(),

                               }).ToList();
                return Json(new
                {
                    request = result,
                    payment = result2
                });

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }


        [HttpGet]
        public async Task<IActionResult> GetDepositRule()
        {
            try
            {
                List<DepositRuleModel> depositRules = PropertyUtils.ConvertToList<DepositRuleModel>(DepositRuleBO.Instance.FindAll());

                return Json(depositRules);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetDepositRuleByID(int id)
        {
            try
            {
                DepositRuleModel deposit = (DepositRuleModel)DepositRuleBO.Instance.FindByPrimaryKey(id);

                return Json(deposit);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult SaveDepositRequest()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                if (decimal.Parse(Request.Form["amount"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Deposit amount must not be 0" });
                }

                #region Edit: chỉ sửa khi request chưa được thanh toán lần nào
                int.TryParse(Request.Form["rsqID"].ToString(), out int editRsqID);
                if (editRsqID > 0)
                {
                    DepositRsqModel old = DepositRsqBO.Instance.FindByPrimaryKey(editRsqID) as DepositRsqModel;
                    if (old == null || old.ID == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Deposit request not found." });
                    }
                    if (old.PaidAmount != 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Cannot edit: this request already has paid amount." });
                    }
                    decimal newAmount = decimal.Parse(Request.Form["amount"].ToString());
                    old.ChargeType = int.Parse(Request.Form["chargeType"].ToString());
                    old.DepositRuleID = int.Parse(Request.Form["depositeRuleID"].ToString());
                    old.DueDate = DateTime.Parse(Request.Form["dueDate"].ToString());
                    old.Amount = old.AmountMaster = newAmount;
                    old.CurrencyID = old.CurrencyMaster = Request.Form["curencyID"].ToString();
                    old.DueAmount = newAmount - old.PaidAmount;
                    old.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                    old.UpdateDate = DateTime.Now;
                    DepositRsqBO.Instance.Update(old);
                    DepositUpdateRequestInfo(old.ReservationID, int.Parse(Request.Form["userID"].ToString()));
                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = "Deposit request was updated successfully" });
                }
                #endregion

                DepositRsqModel depositRsq = new DepositRsqModel();
                depositRsq.ReservationID = int.Parse(Request.Form["rsvID"].ToString());
                depositRsq.RequestDate = businessDate[0].BusinessDate;
                depositRsq.ChargeType = int.Parse(Request.Form["chargeType"].ToString());
                depositRsq.DepositRuleID = int.Parse(Request.Form["depositeRuleID"].ToString());
                depositRsq.DueDate = DateTime.Parse(Request.Form["dueDate"].ToString());
                depositRsq.Amount = decimal.Parse(Request.Form["amount"].ToString());
                depositRsq.AmountMaster = decimal.Parse(Request.Form["amount"].ToString());
                depositRsq.CurrencyID = depositRsq.CurrencyMaster = Request.Form["curencyID"].ToString();
                depositRsq.IsMasterFolio = false;
                depositRsq.UserInsertID = depositRsq.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                depositRsq.UpdateDate = depositRsq.CreateDate = DateTime.Now;
                depositRsq.IsAuto = false;
                depositRsq.RequestType = int.Parse(Request.Form["requestType"].ToString());
                depositRsq.PaidAmount = 0;
                depositRsq.DueAmount = decimal.Parse(Request.Form["amount"].ToString());
                DepositRsqBO.Instance.Insert(depositRsq);
                // WinForm DepositUtils.InsertRequest → UpdateRequestInfo: payment đã có được phân bổ vào request mới
                DepositUpdateRequestInfo(depositRsq.ReservationID, depositRsq.UserInsertID);
                DepositEnableReservationOption(depositRsq.ReservationID);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Deposit Request was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        #region Deposit - tính lại Paid / Due (WinForm DepositUtils.UpdateRequestInfo)
        /// <summary>
        /// Tính lại từ đầu Paid/Due của các Deposit Request (dựa trên WinForm DepositUtils.UpdateRequestInfo).
        /// 1. Xoá các dòng Unallocated (RequestType = 0), đặt lại Paid = 0, Due = Amount cho mọi request.
        /// 2. Theo từng loại tiền: lần lượt từng payment (theo ngày, ID; bỏ dòng mã DEPOSIT — payment lưu số âm) trả vào các
        ///    request RequestType = 1 cùng loại tiền theo CreateDate.
        /// 3. Phần thừa của MỖI payment → 1 dòng Unallocated riêng (Request = 0, Paid = Due = số tiền thừa, âm).
        ///    Khác WinForm (WinForm gộp tổng thành 1 dòng) — theo yêu cầu: payment 2 lần thì hiện 2 dòng.
        /// Paid của request lưu số âm, Due = Amount + Paid (như WinForm _UpdateBalanceUnallocate).
        /// </summary>
        private static void DepositUpdateRequestInfo(int reservationID, int userID)
        {
            if (reservationID <= 0) return;
            string codeDeposit = "";
            DataTable dtCfg = TextUtils.Select("SELECT TOP 1 KeyValue FROM dbo.ConfigSystem WITH (NOLOCK) WHERE KeyName = 'DEPOSIT'");
            if (dtCfg.Rows.Count > 0) codeDeposit = dtCfg.Rows[0]["KeyValue"].ToString().Replace("'", "''");

            DataTable tblPayment = TextUtils.Select("SELECT ID, Amount, CurrencyID FROM dbo.DepositPayment WITH (NOLOCK) " +
                "WHERE ReservationID = " + reservationID + " AND TransactionCode <> '" + codeDeposit + "' ORDER BY TransactionDate, ID");

            // Xoá Unallocated + đặt lại request (cả khi không còn payment)
            TextUtils.UpdateDataBase("DELETE dbo.DepositRsq WHERE RequestType = 0 AND ReservationID = " + reservationID);
            TextUtils.UpdateDataBase("UPDATE dbo.DepositRsq SET PaidAmount = 0, DueAmount = Amount WHERE ReservationID = " + reservationID);
            if (tblPayment.Rows.Count == 0) return;

            DateTime busDate = DateTime.Today;
            try
            {
                var bd = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                if (bd.Count > 0) busDate = bd[0].BusinessDate;
            }
            catch { }

            var currencies = tblPayment.AsEnumerable().Select(r => r["CurrencyID"]?.ToString() ?? "").Distinct().ToList();
            foreach (string cur in currencies)
            {
                // Request cùng loại tiền, theo thứ tự tạo
                DataTable tblRequest = TextUtils.Select("SELECT ID, Amount FROM dbo.DepositRsq WITH (NOLOCK) WHERE ReservationID = " + reservationID +
                    " AND CurrencyID = '" + cur.Replace("'", "''") + "' AND RequestType = 1 ORDER BY CreateDate, ID");
                var reqIds = new List<int>();
                var reqAmount = new List<decimal>();
                var reqPaid = new List<decimal>();   // số đã trả (dương)
                foreach (DataRow rq in tblRequest.Rows)
                {
                    reqIds.Add(Convert.ToInt32(rq["ID"]));
                    reqAmount.Add(rq["Amount"] == DBNull.Value ? 0 : Convert.ToDecimal(rq["Amount"]));
                    reqPaid.Add(0);
                }

                foreach (DataRow pay in tblPayment.Rows)
                {
                    if ((pay["CurrencyID"]?.ToString() ?? "") != cur) continue;
                    decimal left = -1 * (pay["Amount"] == DBNull.Value ? 0 : Convert.ToDecimal(pay["Amount"]));   // tiền khách trả (dương)
                    for (int i = 0; i < reqIds.Count && left > 0; i++)
                    {
                        decimal due = reqAmount[i] - reqPaid[i];
                        if (due <= 0) continue;
                        decimal take = Math.Min(due, left);
                        reqPaid[i] += take;
                        left -= take;
                    }
                    // Phần thừa (hoặc khoản hoàn tiền) của payment này → 1 dòng Unallocated riêng
                    if (left != 0) DepositCreateUnallocate(reservationID, cur, -1 * left, userID, busDate);
                }

                for (int i = 0; i < reqIds.Count; i++)
                {
                    if (reqPaid[i] == 0) continue;
                    if (!(DepositRsqBO.Instance.FindByPrimaryKey(reqIds[i]) is DepositRsqModel mDRq) || mDRq.ID == 0) continue;
                    mDRq.PaidAmount = -1 * reqPaid[i];
                    mDRq.DueAmount = mDRq.Amount - reqPaid[i];
                    DepositRsqBO.Instance.Update(mDRq);
                }
            }
        }

        private static void DepositCreateUnallocate(int reservationID, string currency, decimal amount, int userID, DateTime busDate)
        {
            var m = new DepositRsqModel
            {
                ReservationID = reservationID,
                RequestDate = busDate,
                DueDate = busDate,
                Description = "",
                Amount = 0,
                AmountMaster = 0,
                CurrencyID = currency,
                CurrencyMaster = "",
                UserInsertID = userID,
                UserUpdateID = userID,
                CreateDate = DateTime.Now,
                UpdateDate = DateTime.Now,
                RequestType = 0,
                PaidAmount = amount,
                DueAmount = amount
            };
            DepositRsqBO.Instance.Insert(m);
        }

        /// <summary>WinForm DepositUtils.CreateOrUpdateReservationOptions: bật nút DepositCancelation cho booking</summary>
        private static void DepositEnableReservationOption(int reservationID)
        {
            if (reservationID <= 0) return;
            TextUtils.UpdateDataBase("IF EXISTS (SELECT 1 FROM dbo.ReservationOptions WHERE ReservationID = " + reservationID + ") " +
                "UPDATE dbo.ReservationOptions SET DepositCancelation = 1 WHERE ReservationID = " + reservationID);
        }
        #endregion

        [HttpPost]
        public ActionResult SaveDepositPayment()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                if (int.Parse(Request.Form["transCode"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Please choose transaction type" });
                }
                if (decimal.Parse(Request.Form["amount"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Payment amount must not be 0" });
                }
                #region lấy user
                UsersModel userLogin = (UsersModel)UsersBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["userID"].ToString()));
                #endregion
                #region lấy transaction code thanh toán
                TransactionsModel trans = (TransactionsModel)TransactionsBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["transCode"].ToString()));
                #endregion
                #region insert deposit payment 
                DepositPaymentModel payment = new DepositPaymentModel();
                payment.ReservationID = int.Parse(Request.Form["rsvID"].ToString());
                payment.DepositRsqID = 0;
                payment.TransactionDate = DateTime.Parse(Request.Form["dueDate"].ToString());
                payment.TransactionCode = trans.Code;
                payment.Reference = Request.Form["reference"].ToString();
                payment.Description = trans.Description;
                payment.Supplement = Request.Form["supplement"].ToString();
                payment.Amount = 0 - decimal.Parse(Request.Form["amount"].ToString());
                payment.CurrencyID = Request.Form["curencyID"].ToString();
                payment.AmountMaster = 0 - decimal.Parse(Request.Form["amount"].ToString());
                payment.CurrencyMaster = Request.Form["curencyID"].ToString();
                payment.IsProcess = false;
                payment.ReceiptNo = "";
                payment.IsMasterFolio = false;
                payment.UserID = int.Parse(Request.Form["userID"].ToString());
                payment.UserName = Request.Form["userName"].ToString();
                payment.CashierNo = userLogin.CashierNo.ToString();
                payment.ShiftID = int.Parse(Request.Form["shiftID"].ToString());
                payment.UserInsertID = int.Parse(Request.Form["userID"].ToString());
                payment.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                payment.CreateDate = DateTime.Now;
                payment.UpdateDate = DateTime.Now;
                payment.ReservationTypeID = 2;
                payment.PaymentCode = trans.Code;
                long paymentID = DepositPaymentBO.Instance.Insert(payment);
                #endregion

                #region update lại ReceiptNo của deposit payment  vừa insert
                DepositPaymentModel paymentModel = (DepositPaymentModel)DepositPaymentBO.Instance.FindByPrimaryKey((int)paymentID);
                paymentModel.ReceiptNo = paymentModel.ID.ToString();
                DepositPaymentBO.Instance.Update(paymentModel);
                #endregion

                #region insert deposit payment default
                ConfigSystemModel config = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindByAttribute("KeyName", "DEPOSIT")).FirstOrDefault();
                DepositPaymentModel paymentDefault = new DepositPaymentModel();
                paymentDefault.ReservationID = int.Parse(Request.Form["rsvID"].ToString());
                paymentDefault.DepositRsqID = 0;
                paymentDefault.TransactionDate = DateTime.Parse(Request.Form["dueDate"].ToString());
                paymentDefault.TransactionCode = config.KeyValue;
                paymentDefault.Reference = Request.Form["reference"].ToString();
                paymentDefault.Description = trans.Description;
                paymentDefault.Supplement = Request.Form["supplement"].ToString();
                paymentDefault.Amount = decimal.Parse(Request.Form["amount"].ToString());
                paymentDefault.CurrencyID = Request.Form["curencyID"].ToString();
                paymentDefault.AmountMaster = decimal.Parse(Request.Form["amount"].ToString());
                paymentDefault.CurrencyMaster = Request.Form["curencyID"].ToString();
                paymentDefault.IsProcess = false;
                paymentDefault.ReceiptNo = paymentID.ToString();
                paymentDefault.IsMasterFolio = false;
                paymentDefault.UserID = int.Parse(Request.Form["userID"].ToString());
                paymentDefault.UserName = Request.Form["userName"].ToString();
                paymentDefault.CashierNo = userLogin.CashierNo.ToString();
                paymentDefault.ShiftID = int.Parse(Request.Form["shiftID"].ToString());
                paymentDefault.UserInsertID = int.Parse(Request.Form["userID"].ToString());
                paymentDefault.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                paymentDefault.CreateDate = DateTime.Now;
                paymentDefault.UpdateDate = DateTime.Now;
                paymentDefault.ReservationTypeID = 2;
                paymentDefault.PaymentCode = trans.Code;
                DepositPaymentBO.Instance.Insert(paymentDefault);
                #endregion



                #region tính lại Paid / Due của các request (WinForm DepositUtils.InsertPayment → UpdateRequestInfo)
                DepositUpdateRequestInfo(paymentModel.ReservationID, int.Parse(Request.Form["userID"].ToString()));
                DepositEnableReservationOption(paymentModel.ReservationID);
                #endregion
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Deposit Payment was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        /// <summary>Lấy 1 deposit request để sửa (nút Edit)</summary>
        [HttpGet]
        public IActionResult GetDepositRequestForEdit(int id)
        {
            try
            {
                var r = DepositRsqBO.Instance.FindByPrimaryKey(id) as DepositRsqModel;
                if (r == null || r.ID == 0)
                    return Json(new { code = 1, msg = "Deposit request not found." });
                return Json(new
                {
                    code = 0,
                    id = r.ID,
                    chargeType = r.ChargeType,
                    depositRuleID = r.DepositRuleID,
                    dueDate = r.DueDate.ToString("yyyy-MM-dd"),
                    amount = r.Amount,
                    currencyID = r.CurrencyID,
                    paidAmount = r.PaidAmount
                });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        [HttpPost]
        public ActionResult DeleteDepositRequest(int id)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                if (id <= 0)
                    return Json(new { code = 1, msg = "Invalid request id." });

                var existing = DepositRsqBO.Instance.FindByPrimaryKey(id) as DepositRsqModel;
                if (existing == null || existing.ID == 0)
                    return Json(new { code = 1, msg = "Deposit request not found." });

                // Prevent deleting a request that already has payment applied
                if (existing.PaidAmount != 0)
                    return Json(new { code = 1, msg = "Cannot delete: this request already has paid amount." });

                pt.OpenConnection();
                pt.BeginTransaction();

                DepositRsqBO.Instance.Delete(id);
                // WinForm DepositUtils.DeleteRequest → UpdateRequestInfo
                DepositUpdateRequestInfo(existing.ReservationID, existing.UserUpdateID);

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Deleted successfully." });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }

        /// <summary>
        /// Tên khách trên phiếu thu. Reservation.LastName đã là tên đầy đủ dạng "Họ, Tên" (vd "Nguyễn Tiến, Hai"),
        /// nên không ghép thêm FirstName (tránh "Nguyễn Tiến, Hai Hai"); bỏ dấu phẩy -> "Nguyễn Tiến Hai".
        /// </summary>
        private static string FormatReceiptGuestName(string? lastName, string? firstName)
        {
            string last = (lastName ?? "").Trim();
            string first = (firstName ?? "").Trim();
            int comma = last.IndexOf(',');
            if (comma >= 0)
            {
                string family = last.Substring(0, comma).Trim();
                string given = last.Substring(comma + 1).Trim();
                return System.Text.RegularExpressions.Regex.Replace($"{family} {given}", @"\s+", " ").Trim();
            }
            // Chưa có tên riêng trong LastName -> ghép FirstName (nếu chưa có sẵn)
            if (first.Length > 0 && !last.EndsWith(first, StringComparison.OrdinalIgnoreCase))
                return $"{last} {first}".Trim();
            return last;
        }

        [HttpPost]
        public ActionResult PrintReceipt(int id, string userName)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                string url = "";
                DepositPaymentModel deposit = (DepositPaymentModel)DepositPaymentBO.Instance.FindByPrimaryKey(id);
                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(deposit.ReservationID);

                XtraReport report = new Templates.DepositReceipt.Report1();
                report.Parameters["Date"].Value = deposit.TransactionDate.ToString("dd/MM/yyyy");
                report.Parameters["GuestName"].Value = FormatReceiptGuestName(reservation.LastName, reservation.FirstName);
                // In trên 1 dòng: gộp các dòng xuống hàng (nếu có) thành dấu cách
                report.Parameters["PaymentMethod"].Value = System.Text.RegularExpressions.Regex
                    .Replace(deposit.Description?.ToString() ?? "", @"\s*[\r\n]+\s*", " ").Trim();
                report.Parameters["ReceiptNo"].Value = deposit.ReceiptNo.ToString();
                report.Parameters["ReceiptReason"].Value = $"Deposit Res.No {deposit.ReservationID}";
                report.Parameters["RoomNo"].Value = reservation.RoomNo.ToString();
                // Not required to print time on receipt
                report.Parameters["Time"].Value = "";
                report.Parameters["User"].Value = userName;
                report.Parameters["TotalAmount"].Value =
          Math.Abs(deposit.AmountMaster)
              .ToString("#,##0.00", new System.Globalization.CultureInfo("vi-VN"));

                report.Parameters["ConfNo"].Value = reservation.ConfirmationNo;
                report.Parameters["ArrDate"].Value = reservation.ArrivalDate.ToString("dd/MM/yyyy");
                report.Parameters["DepDate"].Value = reservation.DepartureDate.ToString("dd/MM/yyyy");
                report.Parameters["CurrencyID"].Value = reservation.CurrencyId;
                ReportPrintBranding.Apply(report, _configuration, HttpContext.RequestServices);
                report.CreateDocument();

                using (MemoryStream msPdf = new MemoryStream())
                {
                    report.ExportToPdf(msPdf);
                    string base64Pdf = Convert.ToBase64String(msPdf.ToArray());
                    url = $"data:application/pdf;base64,{base64Pdf}";

                }
                pt.CommitTransaction();
                return Json(url);
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVP __ Reservation: routing
        [HttpGet]
        public async Task<IActionResult> SearchRouting(string reservationID, string confirmationNo)
        {
            try
            {

                int.TryParse(reservationID, out int rid);
                // Conf.No không gửi lên (biến client cũ) → lấy theo booking, tránh SP báo thiếu tham số
                if (string.IsNullOrWhiteSpace(confirmationNo) && rid > 0)
                {
                    var rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(rid);
                    confirmationNo = rsv?.ConfirmationNo ?? "";
                }
                DataTable myData = _iRoutingService.SearchRouting(rid.ToString(), confirmationNo ?? "");

                static string D(object v) => v == null || v == DBNull.Value ? "" : Convert.ToDateTime(v).ToString("dd/MM/yyyy");
                static string S(object v) => v == null || v == DBNull.Value ? "" : v.ToString();

                var result = (from d in myData.AsEnumerable()
                              select new
                              {
                                  AccountName = S(d["AccountName"]),
                                  TransactionCodes = S(d["TransactionCodes"]),
                                  FromDate = D(d["FromDate"]),
                                  ToDate = D(d["ToDate"]),
                                  RoomNo = S(d["RoomNo"]),
                                  ToFolioNo = S(d["ToFolioNo"]),
                                  Limit = S(d["Limit"]),
                                  IsMasterFolio = S(d["IsMasterFolio"]),
                                  UserInsertID = S(d["UserInsertID"]),
                                  CreateDate = D(d["CreateDate"]),
                                  UserUpdateID = S(d["UserUpdateID"]),
                                  UpdateDate = D(d["UpdateDate"]),
                                  ID = S(d["ID"]),
                                  ToReservationID = S(d["ToReservationID"]),
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                // Không trả string: dxDataGrid hiểu string là URL → hiện "Not Found"
                Response.StatusCode = 500;
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>Master Folio của Conf.No (booking ReservationNo = 0) cho mục Name khi chọn Master Folio.</summary>
        [HttpGet]
        public IActionResult GetRoutingMasters(int reservationID)
        {
            try
            {
                var rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                var list = RoutingUtil.GetMasters(rsv?.ConfirmationNo ?? "");
                return Json(list.Select(m => new { id = m.ReservationID, profileID = m.ProfileID, name = m.Name, address = m.Address }));
            }
            catch (Exception ex)
            {
                Response.StatusCode = 500;
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>Địa chỉ profile (ô Address trên form Routing).</summary>
        [HttpGet]
        public IActionResult GetRoutingProfileAddress(int profileID)
        {
            try
            {
                var p = profileID > 0 ? (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(profileID) : null;
                return Json(new { address = p?.Address ?? "" });
            }
            catch
            {
                return Json(new { address = "" });
            }
        }

        [HttpGet]
        public IActionResult GetRoutingByID(int id)
        {
            try
            {
                RoutingModel r = (RoutingModel)RoutingBO.Instance.FindByPrimaryKey(id);
                if (r == null || r.ID == 0) return Json(new { code = 1, msg = "Routing not found" });
                return Json(new { code = 0, routing = r });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>Port btnDelete_Click của WinForm frmRoutingInstructions.</summary>
        [HttpPost]
        public IActionResult DeleteRouting(int id, int fromReservationID, int userID, string userName)
        {
            try
            {
                RoutingModel r = (RoutingModel)RoutingBO.Instance.FindByPrimaryKey(id);
                if (r == null || r.ID == 0) return Json(new { code = 1, msg = "Routing not found" });

                var rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(fromReservationID);
                string conf = rsv?.ConfirmationNo ?? "";
                string code = r.TransactionCodes ?? "";

                void Log(int objectId) => ActivityLogBO.Instance.Insert(new ActivityLogModel
                {
                    TableName = "Reservation",
                    UserID = userID,
                    UserName = userName ?? "",
                    ChangeDate = DateTime.Now,
                    Change = "Routing",
                    ObjectID = objectId,
                    OldValue = code,
                    NewValue = "",
                    Description = "Delete"
                });

                if (r.ToFolioNo == -1 && conf != "")
                {
                    // Routing Master Folio áp dụng cho cả Conf.No → tắt nút Routing của booking nào chỉ còn routing này
                    foreach (int rid in RoutingUtil.GetReservationIdsByConfirmation(conf))
                    {
                        if (RoutingUtil.CountRouting(rid, conf) == 1) RoutingUtil.SetRoutingFlag(rid, false);
                        Log(rid);
                    }
                }
                else
                {
                    Log(fromReservationID);
                }

                RoutingBO.Instance.Delete(id);

                if (RoutingUtil.CountRouting(fromReservationID, conf) == 0)
                    RoutingUtil.SetRoutingFlag(fromReservationID, false);

                return Json(new { code = 0, msg = "Routing was deleted successfully" });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }


        [HttpPost]
        public ActionResult SaveRouting()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                string transCodeRouting = Request.Form["transactionCodes"].ToString();
                if (string.IsNullOrEmpty(transCodeRouting) || transCodeRouting == "0")
                {
                    return Json(new { code = 1, msg = "Please choose transaction" });
                }
                int rsvId = int.Parse(Request.Form["rsvID"].ToString());
                int.TryParse(Request.Form["id"].ToString(), out int routingId);
                int.TryParse(Request.Form["transactionRouting"].ToString(), out int routingType);
                int.TryParse(Request.Form["toFolioNo"].ToString(), out int toFolioNo);
                int.TryParse(Request.Form["toRoom"].ToString(), out int toReservationId);
                int.TryParse(Request.Form["userID"].ToString(), out int routingUserId);

                ReservationModel res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(rsvId);
                if (res == null || res.ID == 0) return Json(new { code = 1, msg = "Reservation not found" });

                // Có ID → Edit (UPDATE), không tạo dòng mới
                RoutingModel routing;
                string oldCodes = "";
                if (routingId > 0)
                {
                    routing = (RoutingModel)RoutingBO.Instance.FindByPrimaryKey(routingId);
                    if (routing == null || routing.ID == 0) return Json(new { code = 1, msg = "Routing not found" });
                    oldCodes = routing.TransactionCodes ?? "";
                }
                else
                {
                    routing = new RoutingModel
                    {
                        FromReservationID = rsvId,
                        ConfirmationNo = res.ConfirmationNo,
                        UserInsertID = routingUserId,
                        CreateDate = DateTime.Now,
                        IsDefault = false,
                        IsMasterFolio = false,
                        Percents = 0
                    };
                }

                // Type theo WinForm: 2 = Master Folio, 1 = Window, 0 = Room
                routing.Type = routingType;
                if (routingType == 2)
                {
                    // Master Folio: áp dụng cho cả Conf.No → chuyển sang booking Master (ReservationNo = 0)
                    int.TryParse(Request.Form["masterID"].ToString(), out int masterId);
                    var master = RoutingUtil.GetMasters(res.ConfirmationNo).Find(m => m.ReservationID == masterId);
                    if (master == null) return Json(new { code = 1, msg = "Please choose master folio" });
                    routing.FromReservationID = 0;
                    routing.ToReservationID = master.ReservationID;
                    routing.ToRoomID = 0;
                    routing.ToFolioNo = -1;
                    routing.IsMasterFolio = true;
                    routing.ProfileID = master.ProfileID;
                    routing.AccountName = master.Name;
                    routing.ConfirmationNo = res.ConfirmationNo;
                }
                else if (routingType == 0)
                {
                    // Room: chuyển sang folio (window 1) của phòng (booking) được chọn
                    if (toReservationId <= 0) return Json(new { code = 1, msg = "Please choose room" });
                    ReservationModel toRes = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(toReservationId);
                    if (toRes == null || toRes.ID == 0) return Json(new { code = 1, msg = "Room not found" });
                    routing.FromReservationID = rsvId;
                    routing.ToReservationID = toRes.ID;
                    routing.ToRoomID = toRes.RoomId;
                    routing.ToFolioNo = 1;
                    routing.IsMasterFolio = false;
                    routing.ProfileID = toRes.ProfileIndividualId;
                    routing.AccountName = toRes.LastName;
                }
                else
                {
                    // Window: chuyển sang window khác của chính booking (Name có thể chọn profile khác)
                    if (toFolioNo < 2) return Json(new { code = 1, msg = "Please choose window" });
                    int.TryParse(Request.Form["profileID"].ToString(), out int winProfileId);
                    string winName = Request.Form["accountName"].ToString();
                    routing.FromReservationID = rsvId;
                    routing.ToReservationID = rsvId;
                    routing.ToRoomID = 0;
                    routing.ToFolioNo = toFolioNo;
                    routing.IsMasterFolio = false;
                    routing.ProfileID = winProfileId > 0 ? winProfileId : res.ProfileIndividualId;
                    routing.AccountName = !string.IsNullOrWhiteSpace(winName) ? winName.Trim() : res.LastName;
                }
                // Nhiều mã giao dịch, định dạng như WinForm: "1002, 1104, 2010, "
                var codeList = transCodeRouting.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Where(c => c != "0").Distinct().ToList();
                if (codeList.Count == 0) return Json(new { code = 1, msg = "Please choose transaction" });
                routing.TransactionCodes = string.Join(", ", codeList) + ", ";
                string limitText = (Request.Form["limit"].ToString() ?? "").Trim().Replace(".", "").Replace(",", ".");
                routing.Limit = decimal.TryParse(limitText, System.Globalization.NumberStyles.Any,
                    System.Globalization.CultureInfo.InvariantCulture, out decimal parsedLimit) ? parsedLimit : 0;
                routing.EntireDate = Request.Form["entireDate"].ToString() == "1";
                if (routing.EntireDate)
                {
                    routing.FromDate = res.ArrivalDate.Date;
                    routing.ToDate = res.DepartureDate.Date;
                }
                else
                {
                    routing.FromDate = DateTime.Parse(Request.Form["fromDate"].ToString());
                    routing.ToDate = DateTime.Parse(Request.Form["toDate"].ToString());
                    if (routing.ToDate < routing.FromDate)
                        return Json(new { code = 1, msg = "End date must be after begin date" });
                }
                routing.UserUpdateID = routingUserId;
                routing.UpdateDate = DateTime.Now;

                if (routingId > 0) RoutingBO.Instance.Update(routing);
                else RoutingBO.Instance.Insert(routing);

                // Nút Routing sáng trên booking (WinForm: ReservationOptions.Routing = 1)
                RoutingUtil.SetRoutingFlag(rsvId, true);
                if (routingType == 2)
                    foreach (int confRsvId in RoutingUtil.GetReservationIdsByConfirmation(res.ConfirmationNo))
                        RoutingUtil.SetRoutingFlag(confRsvId, true);

                ActivityLogBO.Instance.Insert(new ActivityLogModel
                {
                    TableName = "Reservation",
                    UserID = routingUserId,
                    UserName = Request.Form["userName"].ToString(),
                    ChangeDate = DateTime.Now,
                    Change = "Routing",
                    ObjectID = rsvId,
                    OldValue = oldCodes,
                    NewValue = routing.TransactionCodes,
                    Description = routingId > 0 ? "Update" : "New"
                });
                pt.CommitTransaction();
                return Json(new { code = 0, msg = routingId > 0 ? "Routing transaction was updated successfully" : "Routing transaction was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpGet]
        public async Task<IActionResult> SearchReservationMaster(int reservationID)
        {
            try
            {
                List<ReservationModel> reservations = ReservationBO.GetReservationMaster(reservationID);

                return Json(reservations.Count);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> SearchRoomRouting(int reservationID = 0)
        {
            try
            {
                string sqlCommand = "SELECT dbo.Reservation.RoomID, dbo.Room.RoomNo, dbo.Reservation.FirstName, dbo.Reservation.LastName, dbo.Reservation.ArrivalDate,   dbo.Reservation.DepartureDate, dbo.Reservation.ID  FROM dbo.Reservation WITH (NOLOCK) INNER JOIN dbo.Room WITH (NOLOCK) ON dbo.Reservation.RoomID = dbo.Room.ID  WHERE (dbo.Reservation.Status =1 OR dbo.Reservation.Status =6) And  MainGuest = 1  And Reservation.ID <> " + reservationID + " ORDER BY dbo.Room.RoomNo";
                DataTable myData = _iRoutingService.SearchAllForTrans(sqlCommand);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  RoomID = d["RoomID"].ToString(),
                                  RoomNo = d["RoomNo"].ToString(),
                                  FirstName = d["FirstName"].ToString(),
                                  LastName = d["LastName"].ToString(),
                                  ArrivalDate = d["ArrivalDate"].ToString(),
                                  DepartureDate = d["DepartureDate"].ToString(),
                                  ID = d["ID"].ToString(),

                              }).ToList();

                return Json(result);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Group Reservation
        [HttpGet]
        public async Task<IActionResult> SearchGroupReservation(DateTime fromDate, DateTime toDate, int noOfNight)
        {
            try
            {
                DataTable myData = _iGroupReservationService.GetGroupReservation(fromDate, toDate, noOfNight);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  ConfirmationNo = d["ConfirmationNo"].ToString(),
                                  CRSNo = d["CRSNo"].ToString(),
                                  ReservationTypeCode = d["ReservationTypeCode"].ToString(),
                                  TotalRoom = d["TotalRoom"].ToString(),
                                  ArrivalDate = d.Field<DateTime?>("ArrivalDate"),
                                  Nights = d["Nights"].ToString(),
                                  DepartureDate = d.Field<DateTime?>("DepartureDate"),
                                  GroupCode = d["GroupCode"].ToString(),
                                  ReservationHolder = d["ReservationHolder"].ToString(),
                                  SaleInCharge = d["SaleInCharge"].ToString(),
                                  RoomNight = d["RoomNight"].ToString(),
                                  Persons = d["Persons"].ToString(),
                                  RoomOccupancy = d["RoomOccupancy"].ToString(),
                                  PersonRoom = d["PersonRoom"].ToString(),
                                  MarketCode = d["MarketCode"].ToString(),
                                  SourceCode = d["SourceCode"].ToString(),
                                  ReservationDate = d.Field<DateTime?>("ReservationDate"),
                                  Price = d["Price"].ToString(),
                                  AmountBeforTax = d["AmountBeforTax"].ToString(),
                                  AmountAfterTax = d["AmountAfterTax"].ToString(),
                                  CurrencyID = d["CurrencyID"].ToString(),
                                  OptionDate = d["OptionDate"].ToString(),
                                  OptionDateDesc = d["OptionDateDesc"].ToString(),
                              }).ToList();


                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        public async Task<IActionResult> SearchGroupReservationTest(DateTime fromDate, DateTime toDate, int noOfRoom, int skip = 0, int take = 20)
        {
            try
            {

                (DataTable myData, int totalCount) = _iGroupReservationService.GetGroupReservationTest(fromDate, toDate, noOfRoom, skip, take);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  ConfirmationNo = d["ConfirmationNo"].ToString(),
                                  CRSNo = d["CRSNo"].ToString(),
                                  ReservationTypeCode = d["ReservationTypeCode"].ToString(),
                                  TotalRoom = d["TotalRoom"].ToString(),
                                  ArrivalDate = d.Field<DateTime?>("ArrivalDate"),
                                  Nights = d["Nights"].ToString(),
                                  DepartureDate = d.Field<DateTime?>("DepartureDate"),
                                  GroupCode = d["GroupCode"].ToString(),
                                  ReservationHolder = d["ReservationHolder"].ToString(),
                                  SaleInCharge = d["SaleInCharge"].ToString(),
                                  Persons = d["Persons"].ToString(),
                                  RoomOccupancy = d["RoomOccupancy"].ToString(),
                                  MarketCode = d["MarketCode"].ToString(),
                                  SourceCode = d["SourceCode"].ToString(),
                                  ReservationDate = d.Field<DateTime?>("ReservationDate"),
                                  Price = d["Price"].ToString(),
                                  AmountBeforTax = d["AmountBeforTax"].ToString(),
                                  AmountAfterTax = d["AmountAfterTax"].ToString(),
                                  CurrencyID = d["CurrencyID"].ToString(),
                                  OptionDate = d["OptionDate"].ToString(),
                                  OptionDateDesc = d["OptionDateDesc"].ToString(),
                                  PersonRoom = d.Table.Columns.Contains("PersonRoom") ? d["PersonRoom"].ToString() : "0",
                                  RoomNight = d.Table.Columns.Contains("RoomNight") ? d["RoomNight"].ToString() : "0",
                              }).ToList();


                return Json(new { data = result, totalCount = totalCount });
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }


        [HttpGet]
        public async Task<IActionResult> GetRoomAvailable(DateTime fromDate, DateTime toDate)
        {
            try
            {
                SqlParameter[] param = new SqlParameter[]
                {
                    new SqlParameter("@FromDate", fromDate),
                    new SqlParameter("@ToDate", toDate),
                };
                DataTable data = DataTableHelper.getTableData("spAvailableRoomDetailfromtodate ", param);
                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col =>
                                      {
                                          var value = d[col.ColumnName];
                                          if (value == DBNull.Value) return null;

                                          // CreatedDate: KHÔNG ToString
                                          if (col.ColumnName == "CreatedDate" || col.ColumnName == "UpdatedDate")
                                              return value;

                                          // Các field khác: ToString
                                          return value.ToString();
                                      }
                                  )).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        public class GetInfoRoom
        {
            public int ID { get; set; }
            public string RoomTypeCode { get; set; }
            public int NumberOfRoom { get; set; }
            public decimal RateCode { get; set; }
        }

        [HttpPost]
        public ActionResult SaveGroupReservation()
        {
            ProcessTransactions pt = new ProcessTransactions();

            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                var rawGridData = Request.Form["gridData"];
                var gridData = JsonConvert.DeserializeObject<List<Dictionary<string, object>>>(rawGridData);
                List<GetInfoRoom> listRoom = new List<GetInfoRoom>();
                if (int.Parse(Request.Form["profileIndividualID"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Please choose profile" });

                }
                if (int.Parse(Request.Form["resType"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Please choose Reservation Type" });

                }
                if (int.Parse(Request.Form["market"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Please choose market" });

                }
                foreach (var row in gridData)
                {
                    int NumofRoom = 0;
                    if (row.ContainsKey("NumofRoom")) int.TryParse(row["NumofRoom"]?.ToString(), out NumofRoom);
                    if (NumofRoom == 0)
                    {
                        continue;
                    }
                    int roomTyeID = 0;
                    // spAvailableRoomDetailfromtodate trả ID của Room Type ở cột "ID"
                    if (row.ContainsKey("RoomTypeID")) int.TryParse(row["RoomTypeID"]?.ToString(), out roomTyeID);
                    else if (row.ContainsKey("ID")) int.TryParse(row["ID"]?.ToString(), out roomTyeID);
                    var roomTypeCode = row.ContainsKey("RoomType") ? row["RoomType"]?.ToString() : "";
                    decimal rateCode = 0;
                    if (row.ContainsKey("RateCode")) decimal.TryParse(row["RateCode"]?.ToString(), System.Globalization.NumberStyles.Any, System.Globalization.CultureInfo.InvariantCulture, out rateCode);
                    GetInfoRoom room = new GetInfoRoom();
                    room.ID = roomTyeID;
                    room.RoomTypeCode = roomTypeCode;
                    room.NumberOfRoom = NumofRoom;
                    room.RateCode = rateCode;
                    listRoom.Add(room);
                    //// Xử lý các cột là ngày
                    //foreach (var key in row.Keys)
                    //{
                    //    if (DateTime.TryParse(key, out DateTime date))
                    //    {
                    //        var value = Convert.ToInt32(row[key]); // số phòng còn
                    //                                                // TODO: Lưu ngày, số lượng phòng theo từng ngày
                    //    }
                    //}
                }

                if (listRoom.Count > 0)
                {
                    List<BusinessDateModel> businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                    string transactionCode = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindAll()).
                    Where(x => x.KeyName == "RoomCharge").ToList()[0].KeyValue;
                    var confomationNo = (ReservationBO.GetTopConfirmationNo() + 1).ToString();
                    foreach (var room in listRoom)
                    {

                        #region tạo reservation
                        ReservationModel reservationModel = new ReservationModel();
                        reservationModel.ConfirmationNo = confomationNo;
                        reservationModel.ReservationNo = (ReservationBO.GetTopID() + 1).ToString();
                        reservationModel.ReservationDate = businessDate[0].BusinessDate;
                        reservationModel.ProfileAgentId = 0;
                        reservationModel.AgentName = "";
                        reservationModel.ProfileCompanyId = 0;
                        reservationModel.CompanyName = "";
                        reservationModel.ProfileSourceId = 0;
                        reservationModel.SourceName = "";
                        reservationModel.ProfileGroupId = 0;
                        reservationModel.GroupCode = "";
                        reservationModel.GroupName = "";
                        reservationModel.ProfileContactId = 0;
                        reservationModel.ContactName = "";
                        reservationModel.ContactPhone = "";
                        reservationModel.ProfileComment = "";
                        reservationModel.ProfileIndividualId = int.Parse(Request.Form["profileIndividualID"].ToString());
                        reservationModel.LastName = Request.Form["lastName"].ToString();
                        reservationModel.FirstName = Request.Form["lastName"].ToString();
                        reservationModel.Title = "";
                        reservationModel.Phone = "";
                        reservationModel.Email = "";
                        reservationModel.MemberType = "";
                        reservationModel.MemberLevel = "";
                        reservationModel.MemberNo = "";
                        reservationModel.VipId = 0;
                        reservationModel.Vip = "";
                        reservationModel.Address = "";
                        reservationModel.City = "";
                        reservationModel.Zip = "";
                        reservationModel.State = "";
                        reservationModel.Country = "";
                        reservationModel.Language = "";
                        reservationModel.ArrivalDate = DateTime.Parse(Request.Form["arrivalDate"].ToString());
                        reservationModel.OriginalArrivalDate = DateTime.Parse(Request.Form["arrivalDate"].ToString());
                        reservationModel.NoOfNight = int.Parse(Request.Form["noOfNight"].ToString());
                        reservationModel.DepartureDate = DateTime.Parse(Request.Form["departureDate"].ToString());
                        reservationModel.OriginalDepartureDate = DateTime.Parse(Request.Form["departureDate"].ToString());
                        reservationModel.NoOfAdult = 2;
                        reservationModel.NoOfChild = 0;
                        reservationModel.NoOfChild1 = 0;
                        reservationModel.NoOfChild2 = 0;
                        reservationModel.NoOfRoom = room.NumberOfRoom;
                        reservationModel.RoomTypeId = room.ID;
                        reservationModel.RoomType = room.RoomTypeCode;
                        reservationModel.RtcId = room.ID;
                        reservationModel.RoomId = 0;
                        reservationModel.RoomNo = "";
                        reservationModel.BusinessBlockId = 0;
                        reservationModel.BusinessBlockCode = "";
                        reservationModel.Eta = "14:00";
                        reservationModel.CheckInDate = DateTime.Parse(Request.Form["arrivalDate"].ToString());
                        reservationModel.Etd = "12:00";
                        reservationModel.CheckOutDate = DateTime.Parse(Request.Form["arrivalDate"].ToString());
                        reservationModel.ReservationTypeId = int.Parse(Request.Form["resType"].ToString());
                        reservationModel.ReservationTypeCode = Request.Form["resTypeCode"].ToString();
                        reservationModel.MarketId = int.Parse(Request.Form["market"].ToString());
                        reservationModel.MarketCode = Request.Form["marketCode"].ToString();
                        reservationModel.SourceId = 0;
                        reservationModel.SourceCode = "";
                        reservationModel.OriginId = 0;
                        reservationModel.OriginCode = "";
                        reservationModel.CCHolder = "";
                        reservationModel.BookerId = 0;
                        reservationModel.BookerName = "";
                        reservationModel.BookerDetails = "";
                        reservationModel.NoPost = false;
                        reservationModel.PrintRate = true;
                        reservationModel.ConfirmationStatus = true;
                        reservationModel.VideoCheckOutStatus = false;
                        reservationModel.CRSNo = "";
                        reservationModel.DiscountAmount = 0;
                        reservationModel.DiscountRate = 0;
                        reservationModel.Comment = "";
                        reservationModel.BalanceUSD = 0;
                        reservationModel.BalanceVND = 0;
                        reservationModel.ApprovalCode = "";
                        reservationModel.ApprovalAmount = 0;
                        reservationModel.SuiteWith = "";
                        reservationModel.PaymentMethod = "";
                        reservationModel.CreditCardNo = "";
                        reservationModel.ExpirationDate = DateTime.Now;
                        reservationModel.TaxTypeId = 0;
                        reservationModel.ExemptNumber = "";
                        reservationModel.PickupReqdId = 0;
                        reservationModel.PickupTransportType = "";
                        reservationModel.PickupStationCode = "";
                        reservationModel.PickupCarrierCode = "";
                        reservationModel.PickupTime = Request.Form["arrivalDate"].ToString();
                        reservationModel.PickupTransportNo = "";
                        reservationModel.PickupDescription = "";
                        reservationModel.DropOffReqdId = 0;
                        reservationModel.DropOffTransportType = "";
                        reservationModel.DropOffStationCode = "";
                        reservationModel.DropOffCarrierCode = "";
                        reservationModel.DropOffTime = "";
                        reservationModel.DropOffTransportNo = "";
                        reservationModel.DropOffDepartureDate = DateTime.Parse(Request.Form["arrivalDate"].ToString());
                        reservationModel.DropOffDescription = "";
                        reservationModel.PackageId = int.Parse(Request.Form["package"].ToString());
                        reservationModel.Packages = PackageCodeOnly(Request.Form["packageCode"].ToString());
                        reservationModel.Relationship = ReservationBO.GetTopID() + 1;
                        reservationModel.Status = DateTime.Parse(Request.Form["arrivalDate"].ToString()) == businessDate[0].BusinessDate ? 5 : 0;
                        reservationModel.PostingMaster = false;
                        reservationModel.MainGuest = true;
                        reservationModel.RateCodeId = 0;
                        reservationModel.RateCode = "";

                        reservationModel.Rate = _iGroupReservationService.CalculatePriceFromNet(room.RateCode, transactionCode);
                        reservationModel.RateAfterTax = room.RateCode;
                        reservationModel.FixedRate = false;
                        reservationModel.TotalAmount = room.RateCode;
                        reservationModel.CurrencyId = "VND";
                        reservationModel.Party = "";
                        reservationModel.PartyGuest = "";
                        reservationModel.IsPasserBy = false;
                        reservationModel.Color = "";
                        reservationModel.ARNo = "";
                        reservationModel.ItemInventory = "";
                        reservationModel.Specials = "";
                        reservationModel.ShareRoom = ReservationBO.GetTopID() + 1;
                        reservationModel.NoShowStatus = false;
                        reservationModel.ShareRoomName = "";
                        reservationModel.AccompanyName = "";
                        reservationModel.RoutingTransaction = "";
                        reservationModel.RoutingToProfile = "";
                        reservationModel.FixedCharge = "";
                        reservationModel.CommentGroup = "";
                        reservationModel.IsWalkIn = false;
                        reservationModel.UserInsertId = int.Parse(Request.Form["userID"].ToString());
                        reservationModel.CreateDate = DateTime.Now;
                        reservationModel.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
                        reservationModel.UpdateDate = DateTime.Now;
                        reservationModel.CreateBy = Request.Form["userName"].ToString();
                        reservationModel.UpdateBy = Request.Form["userName"].ToString();
                        reservationModel.SpecialUpdateBy = Request.Form["userName"].ToString();
                        reservationModel.SpecialUpdateDate = DateTime.Now;
                        reservationModel.IsAdvanceBill = false;
                        reservationModel.AllotmentId = 0;
                        reservationModel.AllotmentCode = "";

                        reservationModel.PinCode = (ReservationBO.GetTopID() + 1).ToString();
                        reservationModel.PersonInChargeId = 0;
                        reservationModel.RoomNight = 1;
                        reservationModel.CardId = "";
                        reservationModel.Breakfast = false;
                        reservationModel.Dinner = false;
                        reservationModel.Lunch = false;
                        reservationModel.FixedMeal = false;
                        reservationModel.VoucherId = "";
                        int newRsvId = (int)ReservationBO.Instance.Insert(reservationModel);
                        #endregion

                        #region lưu reservation rate: mỗi đêm một dòng giá
                        string rateTransCode = PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindByAttribute("KeyName", "RoomChargeVND")).FirstOrDefault()?.KeyValue ?? "";
                        NightlyRateSync.Create(reservationModel, newRsvId, rateTransCode, reservationModel.UserInsertId);
                        #endregion

                        #region tạo folio detail
                        FolioModel folioModel = new FolioModel();
                        folioModel.ARNo = "";
                        folioModel.FolioDate = reservationModel.ReservationDate;
                        folioModel.FolioNo = 1;
                        folioModel.ReservationID = reservationModel.ID;
                        folioModel.ProfileID = reservationModel.ProfileIndividualId;
                        folioModel.AccountName = reservationModel.LastName;
                        folioModel.Status = true;
                        folioModel.ConfirmationNo = reservationModel.ConfirmationNo;
                        folioModel.BalanceUSD = folioModel.BalanceVND = 0;
                        folioModel.CreateDate = folioModel.UpdateDate = DateTime.Now;
                        folioModel.UserInsertID = folioModel.UserUpdateID = reservationModel.UserInsertId;
                        FolioBO.Instance.Insert(folioModel);
                        #endregion

                    }
                    // Trước đây return trước CommitTransaction → transaction bị huỷ, booking không được lưu
                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = "Group reservation was created successfully" });

                }
                else
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Please type value of number of room" });

                }


            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }



            // Xử lý lưu
        }
        #endregion

        #region DatVP __ Reservation: Message
        [HttpGet]
        public async Task<IActionResult> SearchMessage(string Name, string ReservationHolder, string ConfirmationNo, string CRSNo, string RoomNo, string Zone, string Status, string Receive, string Print)
        {
            try
            {
                // Kiểm tra và gán giá trị rỗng nếu tham số là null
                if (string.IsNullOrEmpty(Name))
                {
                    Name = "";
                }
                if (string.IsNullOrEmpty(ReservationHolder))
                {
                    ReservationHolder = "";
                }
                if (string.IsNullOrEmpty(ConfirmationNo))
                {
                    ConfirmationNo = "";
                }
                if (string.IsNullOrEmpty(CRSNo))
                {
                    CRSNo = "";
                }
                if (string.IsNullOrEmpty(RoomNo))
                {
                    RoomNo = "";
                }
                if (string.IsNullOrEmpty(Zone))
                {
                    Zone = "";
                }
                if (!string.IsNullOrEmpty(Status))
                {
                    // Từ "0,5,1,6,2" => "0','5','1','6','2"
                    Status = string.Join("','", Status.Split(',').Select(s => s.Trim()));
                }
                if (!string.IsNullOrEmpty(Print))
                {
                    if (Print == "0")
                    {
                        // Nếu chỉ là 0 thì gán thành "0','1"
                        Print = "0','1";
                    }
                    else
                    {
                        // Nếu là chuỗi khác, ví dụ "0,2" thì tách như bình thường
                        Print = string.Join("','", Print.Split(',').Select(s => s.Trim()));
                    }
                }


                var data = _iMessageService.SearchMessage(Name, ReservationHolder, ConfirmationNo, CRSNo, RoomNo, Zone, Status, Receive, Print);

                // Ngày theo định dạng dd/MM/yyyy (CreateDate/UpdateDate kèm giờ), năm <= 1900 coi như trống
                static string FormatMessageCell(DataRow row, DataColumn col)
                {
                    var v = row[col];
                    if (v == null || v == DBNull.Value) return "";
                    if (v is DateTime dt)
                    {
                        if (dt.Year <= 1900) return "";
                        bool withTime = col.ColumnName == "CreateDate" || col.ColumnName == "UpdateDate";
                        return dt.ToString(withTime ? "dd/MM/yyyy HH:mm" : "dd/MM/yyyy");
                    }
                    // Received / Printed / TextMessage: SP trả "dd.MM.yyyy HH:mm:ss" → đổi sang dd/MM/yyyy HH:mm
                    if (col.ColumnName == "Received" || col.ColumnName == "Printed" || col.ColumnName == "TextMessage")
                    {
                        var s = v.ToString();
                        if (DateTime.TryParseExact(s, "dd.MM.yyyy HH:mm:ss", System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var p))
                            return p.ToString("dd/MM/yyyy HH:mm");
                        return s;
                    }
                    return v.ToString();
                }

                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col => FormatMessageCell(d, col)
                                  )).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Reservation: Delete
        [HttpPost]
        public ActionResult DeleteReservation()
        {
            try
            {

                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["reservationID"].ToString()));
                if (reservation == null || reservation.ID == 0)
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });

                }
                ReservationBO.Instance.Delete(int.Parse(Request.Form["reservationID"].ToString()));
                return Json(new { code = 0, msg = "Delete reservation was successfully" });

            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }

        }
        #endregion

        #region DatVP __ Reservation: Share
        [HttpGet]
        public async Task<IActionResult> SearchShare(int reservationID)
        {
            try
            {

                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                if (reservation == null || reservation.ID == 0)
                {
                    return Json(new
                    {
                        code = 1,
                        msg = "Can not find reservation"
                    });
                }
                var dataRateDetail = _iShareService.ShareRateDetail(reservationID);
                var dataRoomDetail = _iShareService.ShareRoomDetail(reservationID);
                var dataReservationDetail = _iShareService.ShareReservationDetail(reservationID, reservation.ShareRoom);

                // Ngày dd/MM/yyyy, năm <= 1900 coi như trống
                static string FormatShareCell(object v)
                {
                    if (v == null || v == DBNull.Value) return "";
                    if (v is DateTime dt) return dt.Year <= 1900 ? "" : dt.ToString("dd/MM/yyyy");
                    return v.ToString();
                }

                var resultRateDetail = (from d in dataRateDetail.AsEnumerable()
                                        select d.Table.Columns.Cast<DataColumn>()
                                            .ToDictionary(
                                                col => col.ColumnName,
                                                col => FormatShareCell(d[col])
                                            )).ToList();
                var resultRoomDetail = (from d in dataRoomDetail.AsEnumerable()
                                        select d.Table.Columns.Cast<DataColumn>()
                                            .ToDictionary(
                                                col => col.ColumnName,
                                                col => FormatShareCell(d[col])
                                            )).ToList();
                var resultReservationDetail = (from d in dataReservationDetail.AsEnumerable()
                                               select d.Table.Columns.Cast<DataColumn>()
                                                   .ToDictionary(
                                                       col => col.ColumnName,
                                                       col => FormatShareCell(d[col])
                                                   )).ToList();
                return Json(new
                {
                    code = 0,
                    msg = "Succesfully",
                    resultRateDetail = resultRateDetail,
                    resultRoomDetail = resultRoomDetail,
                    resultReservationDetail = resultReservationDetail,
                    confirmationNo = reservation.ConfirmationNo
                });
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        /// <summary>
        /// Share: nút Entire (type 1) / Split (type 2) — port WinForm frmShare.LoadCheckRoomRate.
        /// Entire: dồn toàn bộ tiền phòng về khách được chọn, các khách còn lại = 0.
        /// Split: chia đều tiền phòng cho các khách không FixedRate trong phòng.
        /// </summary>
        [HttpPost]
        public IActionResult ShareRateAction(int reservationID, int type)
        {
            if (type != 1 && type != 2) return Json(new { code = 1, msg = "Invalid action." });
            var inv = System.Globalization.CultureInfo.InvariantCulture;
            ProcessTransactions pt = new ProcessTransactions();
            pt.OpenConnection();
            pt.BeginTransaction();
            try
            {
                bool fixedRateDiff = false, rateCodeDiff = false, currencyDiff = false;
                decimal totalRate = 0, totalRateNoFixRate = 0;

                ReservationModel m = (ReservationModel)pt.FindByPK("Reservation", reservationID);
                if (m == null || m.ID == 0) { pt.RollBack(); return Json(new { code = 1, msg = "Can not find reservation" }); }

                DataTable tbR = pt.getTable("spShareRoomRate", "tbRmsR", new SqlParameter("@ShareRoom", m.ShareRoom.ToString()));
                bool changed = false;
                if (tbR.Rows.Count > 0)
                {
                    for (int i = 0; i < tbR.Rows.Count; i++)
                    {
                        decimal rate = Convert.ToDecimal(tbR.Rows[i]["Rate"]);
                        if (tbR.Rows[0]["FixedRate"].ToString() != tbR.Rows[i]["FixedRate"].ToString()) fixedRateDiff = true;
                        else totalRateNoFixRate += rate;
                        if (tbR.Rows[0]["RateCodeID"].ToString() != tbR.Rows[i]["RateCodeID"].ToString()) rateCodeDiff = true;
                        if (tbR.Rows[0]["CurrencyID"].ToString() != tbR.Rows[i]["CurrencyID"].ToString()) currencyDiff = true;
                        else totalRate += rate;
                    }

                    // Entire
                    if (type == 1 && !rateCodeDiff && !currencyDiff && !fixedRateDiff && m.NoOfNight > 0)
                    {
                        decimal entireRate = totalRate / m.NoOfNight;
                        for (int e = 0; e < tbR.Rows.Count; e++)
                        {
                            pt.UpdateCommand($"UPDATE ReservationRate SET Rate = 0, ChangeRateStatus = 1 WHERE ID = {Convert.ToInt32(tbR.Rows[e]["ID"])}");
                            pt.UpdateCommand($"UPDATE Reservation SET Rate = 0 WHERE ID = {Convert.ToInt32(tbR.Rows[e]["ReservationID"])}");
                        }
                        pt.UpdateCommand($"UPDATE ReservationRate SET Rate = {entireRate.ToString(inv)} WHERE ReservationID = {reservationID}");
                        pt.UpdateCommand($"UPDATE Reservation SET Rate = {entireRate.ToString(inv)} WHERE ID = {reservationID}");
                        changed = true;
                    }

                    // Split
                    if (type == 2 && !rateCodeDiff && !currencyDiff)
                    {
                        Expression eRsv = new Expression("ShareRoom", m.ShareRoom, "=");
                        eRsv = eRsv.And(new Expression("FixedRate", 0, "="));
                        ArrayList aRsv = pt.FindByExpression("Reservation", eRsv);
                        if (aRsv.Count > 0)
                        {
                            decimal splitRate = totalRateNoFixRate / aRsv.Count;
                            foreach (ReservationModel r in aRsv)
                            {
                                if (r.NoOfNight <= 0) continue;
                                string rate = (splitRate / r.NoOfNight).ToString(inv);
                                pt.UpdateCommand($"UPDATE ReservationRate SET Rate = {rate}, ChangeRateStatus = 1 WHERE ReservationID = {r.ID}");
                                pt.UpdateCommand($"UPDATE Reservation SET Rate = {rate} WHERE ID = {r.ID}");
                            }
                            changed = true;
                        }
                    }
                }
                pt.CommitTransaction();
                if (!changed)
                    return Json(new { code = 1, msg = "Rate code, currency or fixed rate of the sharing guests are different. Rate was not changed." });
                return Json(new { code = 0, msg = "Successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }

        /// <summary>
        /// Share: nút Combine — port WinForm frmShareCombine.GeneralInsert.
        /// from = "profile": tạo room sharer mới từ Profile (chọn sẵn hoặc nhập tên "LastName MiddleName, FirstName, Mr.").
        /// from = "reservation": ghép 1 booking có sẵn (fromReservationID) vào phòng share.
        /// </summary>
        [HttpPost]
        public IActionResult ShareCombine(int reservationID, string from, int profileID, string name,
            int adults, int child, int child1, int child2, int fromReservationID, int userID, string userName)
        {
            name = (name ?? "").Trim();
            ReservationModel mOR = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
            if (mOR == null || mOR.ID == 0) return Json(new { code = 1, msg = "Can not find reservation" });
            if (name == "") return Json(new { code = 1, msg = "Choose first Guest" });

            bool fromProfile = !string.Equals(from, "reservation", StringComparison.OrdinalIgnoreCase);
            if (fromProfile && ReservationUtil.CheckShareRoom(mOR.ShareRoom) >= ReservationUtil.CheckShareRoomTotal(mOR.ShareRoom))
                return Json(new { code = 1, msg = "RoomSharer exceed number person" });
            if (!fromProfile && mOR.NoOfRoom > 1)
                return Json(new { code = 1, msg = "Number Of Room not > 1" });

            string[] account = null;
            if (fromProfile)
            {
                account = ReservationBO.SplitStringStandard(name, 0);
                if (account[0] == null)
                    return Json(new { code = 1, msg = "Input Name fail. eg: FirstName, LastName MiddleName, Mr. OR FirstName, LastName MiddleName" });
            }
            else if (fromReservationID <= 0)
                return Json(new { code = 1, msg = "Choose first Guest" });

            DateTime busDate = TextUtils.GetBusinessDateTime();
            int pID = mOR.ID;
            DateTime pArrival = mOR.ArrivalDate;
            int shareRoom = mOR.ShareRoom;

            ProcessTransactions pt = new ProcessTransactions();
            pt.OpenConnection();
            pt.BeginTransaction();
            try
            {
                if (fromProfile)
                {
                    #region Tạo Profile mới cho Room Sharer (khi nhập tên, chưa chọn Profile)
                    if (profileID == 0)
                    {
                        profileID = ReservationUtil.CreateProfile(mOR.ProfileIndividualId, userID, pt);
                        ProfileModel mP = (ProfileModel)pt.FindByPK("Profile", profileID);
                        mP.Account = account[3];
                        mP.Firstname = account[0];
                        mP.LastName = account[1];
                        mP.MiddleName = account[2];
                        mP.TitleID = int.TryParse(account[4], out int tid) ? tid : 0;
                        pt.Update(mP);
                    }
                    #endregion

                    #region Tạo booking Room Sharer (copy từ booking đang chọn)
                    ReservationModel mN = (ReservationModel)pt.FindByPK("Reservation", pID);
                    mN.UserInsertId = mN.UserUpdateId = userID;
                    mN.CreateDate = mN.UpdateDate = mN.SpecialUpdateDate = DateTime.Now;
                    mN.CreateBy = mN.UpdateBy = mN.SpecialUpdateBy = userName ?? "";
                    mN.ReservationDate = busDate;
                    if (TextUtils.CompareDate(mN.ArrivalDate, busDate) == 0)
                    { if (mN.Status != 3 && mN.Status != 4) mN.Status = 5; }
                    else
                    { if (mN.Status != 3 && mN.Status != 4) mN.Status = 0; }
                    if (TextUtils.CompareDate(mN.ArrivalDate, busDate) == -1)
                    {
                        mN.ArrivalDate = busDate;
                        if (mN.Status != 3 && mN.Status != 4) mN.Status = 5;
                        mN.NoOfNight = TextUtils.NumberOfDay("d", mN.DepartureDate, mN.ArrivalDate);
                    }
                    mN.PostingMaster = false;
                    mN.NoOfRoom = 0;
                    mN.Packages = mN.FixedCharge = mN.ItemInventory = mN.AccompanyName = mN.Specials = "";
                    mN.RoutingTransaction = mN.RoutingToProfile = "";
                    mN.MainGuest = false;
                    mN.RateCodeId = 0;
                    mN.Rate = mN.RateAfterTax = mN.TotalAmount = 0;
                    mN.BalanceUSD = mN.BalanceVND = 0;
                    mN.NoOfAdult = adults;
                    mN.NoOfChild = child;
                    mN.NoOfChild1 = child1;
                    mN.NoOfChild2 = child2;
                    mN.ProfileIndividualId = profileID;
                    mN.LastName = account[3];
                    mN.FirstName = account[0];
                    int newID = (int)pt.Insert(mN);
                    mN.ID = newID;
                    mN.ReservationNo = newID.ToString();
                    pt.Update(mN);
                    #endregion

                    #region ReservationRate cho Room Sharer (giá = 0)
                    if (TextUtils.CompareDate(pArrival, busDate) >= 0)
                    {
                        DataTable crr = pt.getTable("spCheckReservationRate", "tbRsvR", new SqlParameter("@ReservationID", pID));
                        for (int i = 0; i < crr.Rows.Count; i++)
                        {
                            ReservationRateModel mRr = (ReservationRateModel)pt.FindByPK("ReservationRate", TextUtils.ToInt(crr.Rows[i]["ID"].ToString()));
                            mRr.ReservationID = newID;
                            mRr.RateCodeID = 0;
                            mRr.Rate = mRr.RateAfterTax = 0;
                            mRr.DiscountRate = mRr.DiscountAmount = 0;
                            mRr.RoomRevenueBeforeTax = mRr.RoomRevenueAfterTax = 0;
                            mRr.UserInsertID = mRr.UserUpdateID = userID;
                            mRr.CreateDate = mRr.UpdateDate = DateTime.Now;
                            pt.Insert(mRr);
                        }
                    }
                    else
                    {
                        for (int i = 0; i < mN.NoOfNight; i++)
                        {
                            ReservationRateModel mRr = new ReservationRateModel();
                            mRr.ReservationID = newID;
                            mRr.RateCodeID = 0;
                            mRr.RateDate = mN.ArrivalDate.Date.AddDays(i);
                            mRr.Rate = 0;
                            mRr.RoomID = mN.RoomId;
                            mRr.RoomNo = mN.RoomNo;
                            mRr.RoomTypeID = mN.RoomTypeId;
                            mRr.RoomType = mN.RoomType;
                            mRr.CurrencyID = TextUtils.GetMasterCurrency();
                            mRr.UserInsertID = mRr.UserUpdateID = userID;
                            mRr.CreateDate = mRr.UpdateDate = DateTime.Now;
                            pt.Insert(mRr);
                        }
                    }
                    #endregion
                }
                else
                {
                    #region Ghép booking có sẵn vào phòng share
                    ReservationModel mpR = (ReservationModel)pt.FindByPK("Reservation", fromReservationID);
                    int fromRoomID = mpR.RoomId;
                    mpR.ConfirmationNo = mOR.ConfirmationNo;
                    mpR.ShareRoom = shareRoom;
                    mpR.MainGuest = false;
                    mpR.NoOfRoom = 0;
                    mpR.RoomId = mOR.RoomId;
                    mpR.RoomNo = mOR.RoomNo;
                    mpR.TotalAmount = mpR.Rate = mpR.RateAfterTax = 0;
                    mpR.RateCodeId = 0;
                    mpR.RateCode = "";
                    mpR.RoomTypeId = mOR.RoomTypeId;
                    mpR.RoomType = mOR.RoomType;
                    mpR.RtcId = mOR.RtcId;
                    pt.Update(mpR);

                    // ReservationRate từ business date trở đi theo phòng của booking gốc
                    pt.UpdateCommand(
                        $"UPDATE ReservationRate SET Rate = 0, RateCodeID = 0, RoomID = {mOR.RoomId}, " +
                        $"RoomNo = N'{(mOR.RoomNo ?? "").Replace("'", "''")}', RoomTypeID = {mOR.RoomTypeId}, " +
                        $"RoomType = N'{(mOR.RoomType ?? "").Replace("'", "''")}' " +
                        $"WHERE ReservationID = {fromReservationID} AND DATEDIFF(day, RateDate, '{busDate:yyyy/MM/dd}') <= 0");
                    pt.UpdateCommand($"UPDATE Routing SET ToRoomID = {mOR.RoomId} WHERE FromReservationID = {fromReservationID}");
                    if (fromRoomID > 0 && (mpR.Status == 1 || mpR.Status == 6))
                        pt.UpdateCommand($"UPDATE Room SET FOStatus = 0, HKFOStatus = 0 WHERE ID = {fromRoomID}");
                    #endregion
                }

                #region ReservationOptions.Shares = 1 cho booking gốc
                int roID = ReservationBO.GetReservationOptionID(pID, pt);
                if (roID == 0)
                {
                    ReservationOptionsModel mRO = new ReservationOptionsModel { ReservationID = pID, Shares = true };
                    if (mOR.ProfileGroupId > 0) mRO.GroupOptions = true;
                    pt.Insert(mRO);
                }
                else
                {
                    ReservationOptionsModel mRO = (ReservationOptionsModel)pt.FindByPK("ReservationOptions", roID);
                    mRO.ID = roID;
                    mRO.Shares = true;
                    if (mOR.ProfileGroupId > 0) mRO.GroupOptions = true;
                    pt.Update(mRO);
                }
                #endregion

                // Cập nhật lại tên khách ở cùng phòng (ShareRoomName)
                ReservationUtil.GetRoomShareName(shareRoom, pt);

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }

        /// <summary>
        /// Share: nút Break Shr — port WinForm frmShare.btnBreakShare_Click (trường hợp Reserved / Due In, không phải Main Guest).
        /// Khách đã Check In (1/6) phải Room Move sang phòng mới (xử lý phía giao diện).
        /// </summary>
        [HttpPost]
        public IActionResult BreakShare(int reservationID, bool confirmed = false)
        {
            ReservationModel mR = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
            if (mR == null || mR.ID == 0) return Json(new { code = 1, msg = "Can not find reservation" });
            if (mR.MainGuest) return Json(new { code = 1, msg = "Can not break share for main guest." });
            if (mR.Status == 1 || mR.Status == 6) return Json(new { code = 2, msg = "Room move required" });
            if (mR.Status != 0 && mR.Status != 5) return Json(new { code = 1, msg = "Can not break share for this reservation status." });
            if (!confirmed) return Json(new { code = 3, msg = "Confirm" });

            ProcessTransactions pt = new ProcessTransactions();
            pt.OpenConnection();
            pt.BeginTransaction();
            try
            {
                pt.UpdateCommand($"UPDATE Reservation SET MainGuest = 1, ShareRoom = '{reservationID}', RoomID = 0, RoomNo = '', NoOfRoom = 1, NoOfAdult = 1, ShareRoomName = '' WHERE ID = {reservationID}");
                pt.UpdateCommand($"UPDATE ReservationRate SET RoomID = 0, RoomNo = '' WHERE ReservationID = {reservationID}");
                // Cập nhật lại tên khách ở cùng phòng (ShareRoomName) cho phòng cũ
                ReservationUtil.GetRoomShareName(mR.ShareRoom, pt);
                // Clear Shares trong ReservationOptions
                pt.UpdateCommand($"UPDATE ReservationOptions WITH (ROWLOCK) SET Shares = 0 WHERE ReservationID = {reservationID}");
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVp __ Reservation: Reinstate
        [HttpPost]
        public ActionResult ReinstateReservation()
        {
            ProcessTransactions pt = new ProcessTransactions();

            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                int reservationId = int.Parse(Request.Form["reservationID"].ToString());
                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationId);
                if (reservation == null || reservation.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                // Dùng trạng thái trong DB (int), không phụ thuộc chuỗi Status từ grid — tránh lệch định dạng vẫn báo thành công.
                // 1 = Checked In, 2 = Checked Out, 3 = Cancel (khớp RESV_STATUS trên SearchReservation).
                int dbStatus = reservation.Status;
                if (dbStatus != 1 && dbStatus != 2 && dbStatus != 3)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Reinstate is not allowed for the current reservation status." });
                }

                string userName = Request.Form["userName"].ToString();
                int userId = int.Parse(Request.Form["userID"].ToString());

                #region Reinstate booking với đang ở trạng thái cancel -> booking trở về trạng thái reservation và clear room
                if (dbStatus == 3)
                {
                    #region update reservation
                    reservation.Status = 0;
                    reservation.RoomId = 0;
                    reservation.RoomNo = "";
                    reservation.UpdateBy = userName;
                    reservation.UpdateDate = DateTime.Now;
                    reservation.UserUpdateId = userId;
                    ReservationBO.Instance.Update(reservation);
                    #endregion
                    #region insert log actitvity
                    ActivityLogModel activityLogModel = new ActivityLogModel();
                    activityLogModel.TableName = "Reservation";
                    activityLogModel.ObjectID = reservation.ID;
                    activityLogModel.UserID = userId;
                    activityLogModel.UserName = userName;
                    activityLogModel.ChangeDate = DateTime.Now;
                    activityLogModel.Change = "Status";
                    activityLogModel.OldValue = "3";
                    activityLogModel.NewValue = "0";
                    activityLogModel.Description = "";
                    ActivityLogBO.Instance.Insert(activityLogModel);
                    #endregion
                }
                #endregion


                #region Reinstate booking với đang ở trạng thái check out -> booking trở về trạng thái due out
                else if (dbStatus == 2)
                {
                    #region update reservation
                    reservation.Status = 6;
                    reservation.UpdateBy = userName;
                    reservation.UpdateDate = DateTime.Now;
                    reservation.UserUpdateId = userId;
                    ReservationBO.Instance.Update(reservation);
                    #endregion
                    #region insert log actitvity
                    ActivityLogModel activityLogModel = new ActivityLogModel();
                    activityLogModel.TableName = "Reservation";
                    activityLogModel.ObjectID = reservation.ID;
                    activityLogModel.UserID = userId;
                    activityLogModel.UserName = userName;
                    activityLogModel.ChangeDate = DateTime.Now;
                    activityLogModel.Change = "Status";
                    activityLogModel.OldValue = "2";
                    activityLogModel.NewValue = "6";
                    activityLogModel.Description = "";
                    ActivityLogBO.Instance.Insert(activityLogModel);
                    #endregion
                    try
                    {
                        ReservationUtil.IF_RICO(reservation.ID, reservation.ProfileIndividualId, reservation.RoomNo ?? "");
                    }
                    catch { }
                }
                #endregion

                #region booking đang ở trạng thái check in -> booking trở về trạng thái due in
                else if (dbStatus == 1)
                {
                    #region check xem đã có trong folio detail hay chưa, nếu có dịch vụ rồi thì không cho reinstate
                    List<FolioDetailModel> folioDetails = PropertyUtils.ConvertToList<FolioDetailModel>(FolioDetailBO.Instance.FindByAttribute("ReservationID", reservation.ID));
                    if (folioDetails.Count > 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Can not reinstate" });
                    }
                    #endregion

                    #region update reservation
                    reservation.Status = 5;
                    reservation.UpdateBy = userName;
                    reservation.UpdateDate = DateTime.Now;
                    reservation.UserUpdateId = userId;
                    ReservationBO.Instance.Update(reservation);
                    #endregion
                    // Main guest hủy check-in → phòng về Vacant nếu không còn khách in-house nào khác
                    // (giống CancelReservationService: UpdateRoomFrontOfficeStatus(roomId, 0, 0)); trước đây phòng bị kẹt OC.
                    if (reservation.MainGuest && reservation.RoomId > 0)
                    {
                        DataTable dtIn = TextUtils.Select($@"SELECT COUNT(*) FROM Reservation WITH (NOLOCK)
                                                             WHERE RoomID = {reservation.RoomId} AND Status IN (1, 6) AND ID <> {reservation.ID}");
                        if (dtIn.Rows.Count > 0 && Convert.ToInt32(dtIn.Rows[0][0]) == 0)
                            pt.UpdateCommand($"UPDATE Room WITH (ROWLOCK) SET FOStatus = 0, HKFOStatus = 0 WHERE ID = {reservation.RoomId}");
                    }
                    #region insert log actitvity
                    ActivityLogModel activityLogModel = new ActivityLogModel();
                    activityLogModel.TableName = "Reservation";
                    activityLogModel.ObjectID = reservation.ID;
                    activityLogModel.UserID = userId;
                    activityLogModel.UserName = userName;
                    activityLogModel.ChangeDate = DateTime.Now;
                    activityLogModel.Change = "Status";
                    activityLogModel.OldValue = "1";
                    activityLogModel.NewValue = "5";
                    activityLogModel.Description = "";
                    ActivityLogBO.Instance.Insert(activityLogModel);
                    #endregion
                    try
                    {
                        ReservationUtil.IF_RICI(reservation.ID, reservation.ProfileIndividualId, reservation.RoomNo ?? "");
                    }
                    catch { }
                }
                #endregion

                pt.CommitTransaction();

                return Json(new { code = 0, msg = "Reinstate was successfully!" });

            }
            catch (Exception ex)
            {
                pt.RollBack();

                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVp __ Reservation: Split . Modified:3/2026 by TuanDB
        [HttpPost]
        public ActionResult SplitReservation()
        {
            try
            {
                int reservationID = int.Parse(Request.Form["reservationID"].ToString());
                int pNoOfRoom = int.Parse(Request.Form["noOfRoom"].ToString());
                int userID = int.Parse(Request.Form["userID"].ToString());
                string userName = Request.Form["userName"].ToString();
                string partyGuest = Request.Form["partyGuest"].ToString() ?? "";
                int roomID = 0;

                int newReservationID = _iReservationService.Split(
                    reservationID,
                    pNoOfRoom,
                    userID,
                    partyGuest,
                    roomID
                );

                return Json(new
                {
                    code = 0,
                    msg = "Split was successfully!",
                    reservationGuestID = newReservationID
                });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }
        [HttpPost]
        public ActionResult SplitAllReservation()
        {
            // Hiện chỉ Fe chỉ nhận select single , dự phòng cho multislect 1 mảng ids

            try
            {
                string ids = Request.Form["reservationID"].ToString();
                string userIdText = Request.Form["userID"].ToString();
                string userName = Request.Form["userName"].ToString();
                string partyGuest = Request.Form["partyGuest"].ToString() ?? "";

                if (string.IsNullOrWhiteSpace(ids))
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                if (!int.TryParse(userIdText, out int userId))
                {
                    return Json(new { code = 1, msg = "Invalid userID" });
                }

                List<int> idList = ids
                    .Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries)
                    .Select(x => int.Parse(x.Trim()))
                    .Distinct()
                    .ToList();

                if (idList.Count == 0)
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                List<int> successIds = new List<int>();
                List<string> errorMessages = new List<string>();

                foreach (int reservationId in idList)
                {
                    try
                    {
                        ReservationModel reservation =
                            (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationId);

                        if (reservation == null || reservation.ID == 0)
                        {
                            errorMessages.Add($"Reservation {reservationId}: Can not find reservation");
                            continue;
                        }

                        if (reservation.NoOfRoom <= 1)
                        {
                            errorMessages.Add($"Reservation {reservationId}: NoOfRoom must be greater than 1");
                            continue;
                        }

                        _iReservationService.SplitAll(
                            reservation.ID,
                            reservation.NoOfRoom,
                            userId,
                            userName,
                            partyGuest
                        );

                        successIds.Add(reservationId);
                    }
                    catch (Exception ex)
                    {
                        errorMessages.Add($"Reservation {reservationId}: {ex.Message}");
                    }
                }

                if (successIds.Count == 0)
                {
                    return Json(new
                    {
                        code = 1,
                        msg = "Split failed",
                        successReservationIds = successIds,
                        errors = errorMessages
                    });
                }

                return Json(new
                {
                    code = 0,
                    msg = errorMessages.Count == 0
                        ? "Split all was successfully!"
                        : "Split completed with some errors",
                    successReservationIds = successIds,
                    errors = errorMessages
                });
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    code = 1,
                    msg = ex.Message
                });
            }
        }

        [HttpPost]
        public ActionResult SplitSpecialReservation()
        {
            try
            {
                int reservationID = int.Parse(Request.Form["reservationID"].ToString());
                int pNoOfRoom = int.Parse(Request.Form["noOfRoom"].ToString());
                int userID = int.Parse(Request.Form["userID"].ToString());
                string userName = Request.Form["userName"].ToString();
                string partyGuest = Request.Form["partyGuest"].ToString() ?? "";

                int newReservationID = _iReservationService.SplitSpecial(
                    reservationID,
                    pNoOfRoom,
                    userID,
                    partyGuest


                );

                return Json(new
                {
                    code = 0,
                    msg = "Split Special was successfully!",
                    reservationGuestID = newReservationID
                });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }

        }

        [HttpPost]
        public ActionResult SplitSpecialAllReservation()
        {
            // Hiện chỉ Fe chỉ nhận select single , dự phòng cho multislect 1 mảng ids
            try
            {
                string ids = Request.Form["reservationID"].ToString();
                string userIdText = Request.Form["userID"].ToString();
                string userName = Request.Form["userName"].ToString();
                string partyGuest = Request.Form["partyGuest"].ToString() ?? "";

                if (string.IsNullOrWhiteSpace(ids))
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                if (!int.TryParse(userIdText, out int userId))
                {
                    return Json(new { code = 1, msg = "Invalid userID" });
                }

                List<int> idList = [.. ids
                    .Split([','], StringSplitOptions.RemoveEmptyEntries)
                    .Select(x => int.Parse(x.Trim()))
                    .Distinct()];

                if (idList.Count == 0)
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                List<int> successIds = [];
                List<string> errorMessages = [];

                foreach (int reservationId in idList)
                {
                    try
                    {
                        ReservationModel reservation =
                            (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationId);

                        if (reservation == null || reservation.ID == 0)
                        {
                            errorMessages.Add($"Reservation {reservationId}: Can not find reservation");
                            continue;
                        }

                        if (reservation.NoOfRoom <= 1)
                        {
                            errorMessages.Add($"Reservation {reservationId}: NoOfRoom must be greater than 1");
                            continue;
                        }

                        _iReservationService.SplitAllSpecial(
                            reservation.ID,
                            reservation.NoOfRoom,
                            userId,
                            partyGuest
                        );

                        successIds.Add(reservationId);
                    }
                    catch (Exception ex)
                    {
                        errorMessages.Add($"Reservation {reservationId}: {ex.Message}");
                    }
                }

                if (successIds.Count == 0)
                {
                    return Json(new
                    {
                        code = 1,
                        msg = errorMessages.Count > 0 ? string.Join("; ", errorMessages) : "No reservations were split successfully.",
                        successReservationIds = successIds,
                        errors = errorMessages
                    });
                }

                return Json(new
                {
                    code = 0,
                    msg = errorMessages.Count == 0
                        ? "Split all special was successfully!"
                        : "Split completed with some errors",
                    successReservationIds = successIds,
                    errors = errorMessages
                });
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    code = 1,
                    msg = ex.Message
                });
            }
        }

        [HttpGet]
        public ActionResult GenSearchMultipleSelect(int confirmationNo)
        {
            try
            {

                DataTable dataTable = _iReservationService.ResConfNoList(confirmationNo);

                var result = (from d in dataTable.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col =>
                                      {
                                          var value = d[col.ColumnName];
                                          if (value == DBNull.Value) return null;

                                          // CreatedDate: KHÔNG ToString
                                          if (col.ColumnName == "Arrival" || col.ColumnName == "Departure" || col.ColumnName == "IsShow" || col.ColumnName == "Inactive")
                                              return value;

                                          // Các field khác: ToString
                                          return value.ToString();
                                      }
                                  )).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return BadRequest(ex.Message);
            }

        }

        public ActionResult SplitAllRoomShare()
        {
            try
            {
                string ids = Request.Form["reservationID"].ToString() ?? "";
                string userIdText = Request.Form["userID"].ToString() ?? "";

                if (string.IsNullOrWhiteSpace(ids))
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                if (!int.TryParse(userIdText, out int userId))
                {
                    return Json(new { code = 1, msg = "Invalid userID" });
                }

                List<int> idList = ids
                    .Split([','], StringSplitOptions.RemoveEmptyEntries)
                    .Select(x => x.Trim())
                    .Where(x => int.TryParse(x, out _))
                    .Select(int.Parse)
                    .Distinct()
                    .ToList();
                if (idList.Count == 0)
                {
                    return Json(new { code = 1, msg = "Can not find reservation" });
                }

                _iReservationService.SplitAllRoomSharer(idList, userId);

                return Json(new
                {
                    code = 0,
                    msg = "Room sharers processed successfully."
                });
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    code = 1,
                    msg = ex.Message
                });
            }
        }


        #endregion

        #region DatVP __ Reserrvation: Room Assign
        /// <summary>
        /// Main guest và room sharer (cùng ShareRoom) ở chung 1 phòng: gắn / bỏ phòng cho 1 người thì áp luôn cho cả nhóm
        /// (các booking còn Reservation / Due In), kể cả dòng giá từng ngày (ReservationRate) từ business date trở đi.
        /// </summary>
        private void ApplyRoomToShareGroup(int reservationID, int roomID, string roomNo, int userID, string userName)
        {
            if (reservationID <= 0) return;
            DataTable dt = TextUtils.Select($"SELECT ISNULL(ShareRoom, 0) FROM Reservation WITH (NOLOCK) WHERE ID = {reservationID}");
            int shareRoom = dt.Rows.Count > 0 ? Convert.ToInt32(dt.Rows[0][0]) : 0;
            if (shareRoom <= 0) shareRoom = reservationID;
            string rn = (roomNo ?? "").Replace("'", "''");
            string un = (userName ?? "").Replace("'", "''");
            string bus = TextUtils.GetBusinessDate().ToString("yyyy-MM-dd");

            // Loại phòng theo phòng được gắn (bỏ phòng thì giữ nguyên loại phòng)
            string roomTypeSet = "";
            if (roomID > 0)
            {
                DataTable rt = TextUtils.Select($@"SELECT r.RoomTypeID, ISNULL(t.Code, '') FROM Room r WITH (NOLOCK)
                    LEFT JOIN RoomType t WITH (NOLOCK) ON t.ID = r.RoomTypeID WHERE r.ID = {roomID}");
                if (rt.Rows.Count > 0 && Convert.ToInt32(rt.Rows[0][0]) > 0)
                    roomTypeSet = $", RoomTypeID = {Convert.ToInt32(rt.Rows[0][0])}, RoomType = '{rt.Rows[0][1].ToString().Replace("'", "''")}'";
            }

            string groupIds = $"SELECT ID FROM Reservation WITH (NOLOCK) WHERE (ShareRoom = {shareRoom} OR ID = {shareRoom}) AND Status IN (0, 5)";
            ProcessTransactions pt = new ProcessTransactions();
            pt.OpenConnection();
            pt.BeginTransaction();
            try
            {
                pt.UpdateCommand($@"UPDATE Reservation SET RoomID = {roomID}, RoomNo = '{rn}'{roomTypeSet},
                        UpdateBy = N'{un}', UserUpdateID = {userID}, UpdateDate = GETDATE()
                    WHERE ID IN ({groupIds}) AND ID <> {reservationID}");
                pt.UpdateCommand($@"UPDATE ReservationRate SET RoomID = {roomID}, RoomNo = '{rn}'{roomTypeSet}
                    WHERE ReservationID IN ({groupIds}) AND RateDate >= '{bus}'");
                pt.CommitTransaction();
            }
            catch
            {
                pt.RollBack();
                throw;
            }
            finally
            {
                pt.CloseConnection();
            }
        }

        [HttpPost]
        public ActionResult AssignRoom()
        {
            ProcessTransactions pt = new ProcessTransactions();

            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
                if (reservation == null || reservation.ID == 0)
                {
                    return Json(new { code = 0, msg = "Can not find Reservation!" });

                }
                #region update lại room Reservation
                reservation.RoomId = int.Parse(Request.Form["roomID"].ToString());
                reservation.RoomNo = Request.Form["roomNo"].ToString();
                reservation.UpdateBy = Request.Form["userName"].ToString();
                reservation.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
                reservation.UpdateDate = DateTime.Now;
                ReservationBO.Instance.Update(reservation);
                #endregion

                #region update lại room sharer
                // Gắn từ main hay từ sharer đều áp cho cả nhóm ShareRoom
                ApplyRoomToShareGroup(reservation.ID, reservation.RoomId, reservation.RoomNo ?? "", int.Parse(Request.Form["userID"].ToString()), Request.Form["userName"].ToString());
                #endregion
                pt.CommitTransaction();

                return Json(new { code = 0, msg = "Assign Room was successfully!" });

            }
            catch (Exception ex)
            {
                pt.RollBack();

                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }


        [HttpPost]
        public ActionResult UnAssignRoom()
        {
            ProcessTransactions pt = new ProcessTransactions();

            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                ReservationModel reservation = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
                if (reservation == null || reservation.ID == 0)
                {
                    return Json(new { code = 1, msg = "Can not find Reservation!" });

                }
                if (reservation.Status != 0 && reservation.Status != 5)
                {
                    return Json(new { code = 1, msg = "Only Reservation or Due In status can be assigned/unassigned." });
                }
                #region update lại room Reservation
                reservation.RoomId = 0;
                reservation.RoomNo = "";
                reservation.UpdateBy = Request.Form["userName"].ToString();
                reservation.UserUpdateId = int.Parse(Request.Form["userID"].ToString());
                reservation.UpdateDate = DateTime.Now;
                ReservationBO.Instance.Update(reservation);
                #endregion

                #region update lại room sharer
                // Bỏ phòng cho cả nhóm ShareRoom (main + sharer)
                ApplyRoomToShareGroup(reservation.ID, 0, "", int.Parse(Request.Form["userID"].ToString()), Request.Form["userName"].ToString());
                #endregion
                pt.CommitTransaction();

                return Json(new { code = 0, msg = "Unassign Room was successfully!" });

            }
            catch (Exception ex)
            {
                pt.RollBack();

                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region  Tuan __ Reservation: Group Admin
        [HttpGet]
        public async Task<IActionResult> SearchGroupAdmin(string confirmationNo = "", int sorting = 0, string displayStattus = "10", string name = "", string roomNo = "")
        {
            try
            {
                var data = _iGroupAdminService.SearchGroupAdmin2(confirmationNo, sorting, displayStattus, name, roomNo);
                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                       col =>
                                       {
                                           var value = d[col.ColumnName];
                                           if (value == DBNull.Value) return null;

                                           // CreatedDate: KHÔNG ToString
                                           if (col.ColumnName == "CreatedDate" || col.ColumnName == "UpdatedDate"
                                           || col.ColumnName == "Arrival" || col.ColumnName == "Departure")
                                               return value;

                                           // Các field khác: ToString
                                           return value.ToString();
                                       })).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        #endregion

        #region Group Check-In
        [HttpGet]
        public async Task<IActionResult> SearchGroupCheckInRoom(string confirmationNo, int type, string name, string roomNo)
        {
            try
            {
                string @Inspected = "", @Clean = "", @AllRooms = "", @CleanAndInspected = "";
                if (confirmationNo == null || string.IsNullOrEmpty(confirmationNo))
                {
                    return Json(new List<object>());
                }
                if (type == 1)
                {
                    @Inspected = confirmationNo;
                }
                else if (type == 2)
                {
                    @Clean = confirmationNo;
                }
                else if (type == 3)
                {
                    @AllRooms = confirmationNo;
                }
                else
                {
                    @CleanAndInspected = confirmationNo;
                }

                var data = GroupCheckInCandidates.Load(confirmationNo, type);
                // var data = _iGroupAdminService.SearchGroupAdmin(confirmationNo, type.ToString(), name, roomNo);
                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                    col => col.ColumnName,
                                    col =>
                                      {
                                          var value = d[col.ColumnName];
                                          if (value == DBNull.Value) return null;

                                          // CreatedDate: KHÔNG ToString
                                          if (col.ColumnName == "Departure" || col.ColumnName == "Arrival")
                                              return value;

                                          // Các field khác: ToString
                                          return value.ToString();
                                      })).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpPost]
        public ActionResult GroupCheckIn([FromBody] CheckInGroupDTO.CheckInRequest request)
        {
            try
            {
                if (request == null)
                {
                    return Json(new { code = 1, msg = "Request is null." });
                }

                if (request.UserId <= 0)
                {
                    request.UserId = HttpContext.Session.GetInt32("UserID") ?? 0;
                }

                // UI modal hiện đang dùng:
                // 1 = Clean Rooms Only
                // 2 = Clean Non-checked Rooms Only
                // 3 = All Rooms
                // 4 = Clean Non-checked or Clean Rooms
                //
                // GroupCheckInService dùng:
                // 1 = InspectedOnly
                // 2 = CleanOnly
                // 3 = CleanOrInspected
                // 4 = All
                if (request.FilterType == 3)
                {
                    request.FilterType = 4;
                }
                else if (request.FilterType == 4)
                {
                    request.FilterType = 3;
                }

                CheckInGroupDTO.CheckInResult result = _iGroupCheckInService.CheckIn(request);

                return Json(new
                {
                    code = result.Success ? 0 : 1,
                    msg = result.Message,
                    result
                });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        #endregion

        #region DatVP __ Reservation: View Profile
        [HttpGet]
        public async Task<IActionResult> ViewProfileByID(int profileID)
        {
            try
            {
                ProfileModel profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(profileID);
                return Json(profile);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Resserrvation: Add On
        #endregion

        #region DatVP __ Reservation: Traces
        [HttpGet]
        public async Task<IActionResult> GetDepartmentTraces()
        {
            try
            {

                List<DepartmentModel> result = PropertyUtils.ConvertToList<DepartmentModel>(DepartmentBO.Instance.FindAll());
                return Json(result);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> SearchTrace(string departmentID, string resolved, DateTime date, string name, string reservationID)
        {
            try
            {

                var data = _iReservationService.SearchTrace(departmentID ?? "", resolved ?? "", date, name ?? "", reservationID);
                // spReservationTracesSearch không trả nội dung trace → bổ sung cột TracesText theo ID
                if (data != null && data.Columns.Contains("ID") && !data.Columns.Contains("TracesText"))
                {
                    data.Columns.Add("TracesText", typeof(string));
                    var ids = data.AsEnumerable().Select(r => r["ID"]?.ToString()).Where(x => int.TryParse(x, out _)).Distinct().ToList();
                    if (ids.Count > 0)
                    {
                        DataTable dtText = TextUtils.Select("SELECT ID, TracesText FROM dbo.ReservationTraces WITH (NOLOCK) WHERE ID IN (" + string.Join(",", ids) + ")");
                        var map = dtText.AsEnumerable().ToDictionary(r => r["ID"].ToString(), r => r["TracesText"]?.ToString() ?? "");
                        foreach (DataRow r in data.Rows)
                            r["TracesText"] = map.TryGetValue(r["ID"]?.ToString() ?? "", out var t) ? t : "";
                    }
                }

                // Ngày theo định dạng chuẩn: From/To Date = dd/MM/yyyy; ngày tạo / sửa / resolve = dd/MM/yyyy HH:mm
                static string Fmt(DataColumn col, object v)
                {
                    if (v == null || v == DBNull.Value) return "";
                    if (v is DateTime dt)
                    {
                        if (dt.Year <= 1900) return "";
                        bool dateOnly = col.ColumnName.Equals("FromDate", StringComparison.OrdinalIgnoreCase)
                                     || col.ColumnName.Equals("ToDate", StringComparison.OrdinalIgnoreCase);
                        return dt.ToString(dateOnly ? "dd/MM/yyyy" : "dd/MM/yyyy HH:mm");
                    }
                    return v.ToString();
                }
                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col => Fmt(col, d[col.ColumnName])
                                  )).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        /// <summary>Lưới khách trên màn New Trace (giống WinForm): booking hiện tại + room sharer cùng phòng.</summary>
        [HttpGet]
        public IActionResult GetTraceGuests(int reservationID)
        {
            try
            {
                var dt = TextUtils.Select($@"
                    SELECT r.ID, r.LastName, ISNULL(r.RoomNo, '') AS RoomNo, r.ArrivalDate, r.DepartureDate, r.Status,
                           CASE WHEN r.ID = {reservationID} THEN 0 ELSE 1 END AS Ord
                      FROM Reservation r WITH (NOLOCK)
                     WHERE r.ID = {reservationID}
                        OR (r.ShareRoom > 0 AND r.ShareRoom = (SELECT ShareRoom FROM Reservation WITH (NOLOCK) WHERE ID = {reservationID})
                            AND r.Status NOT IN (3, 7))
                     ORDER BY Ord, r.ID");
                string StatusText(int s) => s switch
                {
                    0 => "RESERVED", 1 => "CHECKED IN", 2 => "CHECKED OUT", 3 => "CANCEL", 4 => "WAITLIST",
                    5 => "DUE IN", 6 => "DUE OUT", 7 => "NO SHOW", 8 => "DAY USE", _ => s.ToString()
                };
                var rows = dt.AsEnumerable().Select(d => new
                {
                    id = Convert.ToInt32(d["ID"]),
                    name = d["LastName"]?.ToString() ?? "",
                    roomNo = d["RoomNo"]?.ToString() ?? "",
                    arrival = d["ArrivalDate"] == DBNull.Value ? "" : Convert.ToDateTime(d["ArrivalDate"]).ToString("yyyy-MM-dd"),
                    departure = d["DepartureDate"] == DBNull.Value ? "" : Convert.ToDateTime(d["DepartureDate"]).ToString("yyyy-MM-dd"),
                    status = StatusText(d["Status"] == DBNull.Value ? 0 : Convert.ToInt32(d["Status"]))
                }).ToList();
                return Json(rows);
            }
            catch (Exception ex)
            {
                Response.StatusCode = 500;
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        [HttpPost]
        public ActionResult SaveTrace()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();

                if (string.IsNullOrEmpty(Request.Form["department"].ToString()))
                {
                    return Json(new { code = 1, msg = $"Please choose department" });

                }
                if (string.IsNullOrEmpty(Request.Form["traceText"].ToString()))
                {
                    return Json(new { code = 1, msg = $"Trace text cant not be blank" });

                }
                DateTime fromDate = DateTime.Parse(Request.Form["fromDate"].ToString());
                DateTime toDate = DateTime.Parse(Request.Form["toDate"].ToString());
                if (toDate.Date < fromDate.Date)
                    return Json(new { code = 1, msg = "To Date must be on or after From Date" });

                // Các booking được chọn trên lưới (WinForm: chọn khách để tạo trace); không có thì dùng booking hiện tại
                var rsvIds = Request.Form["reservationIDs"].ToString()
                    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Select(s => int.TryParse(s, out int v) ? v : 0).Where(v => v > 0).Distinct().ToList();
                if (rsvIds.Count == 0 && int.TryParse(Request.Form["reservationID"].ToString(), out int oneRsv) && oneRsv > 0)
                    rsvIds.Add(oneRsv);
                if (rsvIds.Count == 0)
                    return Json(new { code = 1, msg = "Please choose guest" });

                int.TryParse(Request.Form["userID"].ToString(), out int traceUserId);
                int created = 0;
                foreach (int rid in rsvIds)
                {
                    var rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(rid);
                    if (rsv == null || rsv.ID == 0) continue;

                    ReservationTracesModel trace = new ReservationTracesModel();
                    trace.FromDate = fromDate;
                    trace.ToDate = toDate;
                    trace.TracesTime = Request.Form["time"].ToString();
                    trace.DepartmentID = int.Parse(Request.Form["department"].ToString());
                    trace.Resolved = 0;
                    trace.TracesText = Request.Form["traceText"].ToString();
                    // Profile lấy theo booking (không tin profileID client gửi — có thể là của dòng chọn trước)
                    trace.ProfileID = rsv.ProfileIndividualId;
                    trace.ReservationID = rsv.ID;
                    trace.UserInsertID = trace.UserUpdateID = traceUserId;
                    trace.CreateDate = trace.UpdateDate = DateTime.Now;
                    trace.ResolvedBy = "";
                    trace.IsDelete = false;
                    long id = ReservationTracesBO.Instance.Insert(trace);

                    ActivityLogModel activityLog = new ActivityLogModel();
                    activityLog.TableName = "Reservation";
                    activityLog.UserID = traceUserId;
                    activityLog.UserName = Request.Form["userName"].ToString();
                    activityLog.ChangeDate = DateTime.Now;
                    activityLog.Change = "ReservationTraces";
                    activityLog.ObjectID = (int)id;
                    activityLog.OldValue = "";
                    activityLog.NewValue = $"[FromDate]{trace.FromDate},[ToDate]{trace.ToDate},[TraceTime]{trace.TracesTime},[DepartmentID]{trace.DepartmentID},[TraceText]{trace.TracesText},[Resolved]{trace.Resolved}";
                    activityLog.Description = "";
                    ActivityLogBO.Instance.Insert(activityLog);
                    created++;
                }
                pt.CommitTransaction();
                if (created == 0) return Json(new { code = 1, msg = "Reservation not found" });
                return Json(new { code = 0, msg = created > 1 ? $"{created} traces were created successfully" : "Trace was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpPost]
        public ActionResult ResolveTraces(int userID, string userName, List<int> selectedIds)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                if (selectedIds.Count <= 0)
                {
                    return Json(new { code = 1, msg = $"Please choose at least 1 traces" });
                }
                for (int i = 0; i < selectedIds.Count; i++)
                {
                    ReservationTracesModel traces = (ReservationTracesModel)ReservationTracesBO.Instance.FindByPrimaryKey(selectedIds[i]);
                    if (traces.ID == 0 || traces == null)
                    {
                        return Json(new { code = 1, msg = $"Could not trace in trace list" });

                    }
                }
                for (int i = 0; i < selectedIds.Count; i++)
                {
                    ReservationTracesModel traces = (ReservationTracesModel)ReservationTracesBO.Instance.FindByPrimaryKey(selectedIds[i]);
                    if (traces.Resolved == 1)
                    {
                        continue;
                    }
                    traces.Resolved = 1;
                    traces.ResolvedBy = userName;
                    traces.ResolvedDate = DateTime.Now;
                    traces.UserUpdateID = userID;
                    traces.UpdateDate = DateTime.Now;
                    ReservationTracesBO.Instance.Update(traces);
                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = $"Trace was resolved successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVP __ Reservation: Alerts
        #region Rate Daily Element (WinForm frmRateDailyElement)
        private static string RdeSql(string s) => (s ?? "").Replace("'", "''");
        private static decimal RdeDec(object v) => decimal.TryParse(Convert.ToString(v, System.Globalization.CultureInfo.InvariantCulture), System.Globalization.NumberStyles.Any, System.Globalization.CultureInfo.InvariantCulture, out var d) ? d : 0m;
        private static int RdeInt(object v) => int.TryParse(Convert.ToString(v), out var i) ? i : 0;
        private static string RdeNum(decimal d) => d.ToString(System.Globalization.CultureInfo.InvariantCulture);

        /// <summary>WinForm frmReservation._GetAmountRateCode: giá theo số người lớn/trẻ em từ dòng rate code</summary>
        private static decimal[] RdeAmountRateCode(DataTable rbd, int row, int adults, int child, int child1, int child2)
        {
            var r = rbd.Rows[row];
            decimal Col(string c) => rbd.Columns.Contains(c) ? RdeDec(r[c]) : 0m;
            decimal[] rc = new decimal[2];
            // WinForm: 6 người lớn lấy cột A7, 7 người lớn lấy cột A6 (giữ nguyên như WinForm)
            int col = adults == 6 ? 7 : adults == 7 ? 6 : adults;
            if (col >= 1 && col <= 15)
            {
                rc[0] = Col($"A{col}BeforeTax");
                rc[1] = Col($"A{col}AfterTax");
            }
            if (rc[1] == 0)
            {
                for (int a = 15; a >= 2; a--)
                {
                    if (rc[1] == 0 && Col($"A{a}AfterTax") > 0)
                    {
                        rc[0] = Col($"A{a}BeforeTax");
                        rc[1] = Col($"A{a}AfterTax");
                    }
                }
                if (rc[1] == 0 && Col("A1AfterTax") >= 0)
                {
                    rc[0] = Col("A1BeforeTax");
                    rc[1] = Col("A1AfterTax");
                }
            }
            if (child > 0) { rc[0] += Col("CBeforeTax") * child; rc[1] += Col("CAfterTax") * child; }
            if (child1 > 0) { rc[0] += Col("C1BeforeTax") * child1; rc[1] += Col("C1AfterTax") * child1; }
            if (child2 > 0) { rc[0] += Col("C2BeforeTax") * child2; rc[1] += Col("C2AfterTax") * child2; }
            return rc;
        }

        /// <summary>WinForm BindInforAfter: từ Rate (++) hoặc Rate Net tính ra cặp (Rate, RateNet)</summary>
        private static decimal[] RdeBind(string transactionCode, decimal rate, decimal rateNet, bool taxInclude)
        {
            decimal d1 = 0, d2 = 0;
            ReservationBO.GetAmountSource(transactionCode ?? "", taxInclude ? rateNet : rate, taxInclude, ref d1, ref d2);
            return new[] { d1, d2 };
        }

        /// <summary>spReservationGetRateQuery theo MinLOS/MaxLOS, không đủ số đêm thì lấy mặc định (@Day = 0)</summary>
        private DataTable RdeRateQuery(DateTime from, DateTime through, string currency, int rateCodeID, int rtcID, int packageID, out int nights)
        {
            nights = (through.Date - from.Date).Days + 1;
            if (nights <= 0) nights = 1;
            DataTable dt = _iReservationService.ReservationGetRateQueryDetail(from.Date, through.Date.AddDays(1), rateCodeID, rtcID, currency, packageID, nights);
            if (dt.Rows.Count != nights)
                dt = _iReservationService.ReservationGetRateQueryDetail(from.Date, through.Date.AddDays(1), rateCodeID, rtcID, currency, packageID, 0);
            return dt;
        }

        [HttpGet]
        public IActionResult GetRateDailyElement(int reservationID, int reservationRateID, string userName)
        {
            try
            {
                DataTable dtRR = TextUtils.Select($"SELECT * FROM ReservationRate WITH (NOLOCK) WHERE ID = {reservationRateID} AND ReservationID = {reservationID}");
                DataTable dtR = TextUtils.Select($"SELECT ID, DepartureDate, PackageID, Status FROM Reservation WITH (NOLOCK) WHERE ID = {reservationID}");
                if (dtRR.Rows.Count == 0 || dtR.Rows.Count == 0)
                    return Json(new { code = 1, msg = "Reservation rate not found." });
                DataRow rr = dtRR.Rows[0], r = dtR.Rows[0];
                string Scalar(string sql) { var t = TextUtils.Select(sql); return t.Rows.Count > 0 ? t.Rows[0][0]?.ToString() ?? "" : ""; }

                string currency = rr["CurrencyID"]?.ToString() ?? "";
                decimal rate = RdeDec(rr["Rate"]), rateNet = RdeDec(rr["RateAfterTax"]);
                decimal discRate = RdeDec(rr["DiscountRate"]), discAmount = RdeDec(rr["DiscountAmount"]);
                string tranCode = rr["TransactionCode"]?.ToString() ?? "";
                // Rate sau giảm giá (WinForm LoadInfoSearch)
                decimal rateDis = rate, rateNetDis = rateNet;
                if (discRate != 0 || discAmount != 0)
                {
                    decimal d1 = 0, d2 = 0;
                    if (discAmount > 0) ReservationBO.GetAmountSource(tranCode, discAmount, true, ref d1, ref d2);
                    if (discRate != 0)
                    {
                        rateDis = rate - (rate * discRate / 100) - d1;
                        rateNetDis = rateNet - (rateNet * discRate / 100) - discAmount;
                    }
                    else
                    {
                        rateDis = rate - d1;
                        rateNetDis = rateNet - discAmount;
                    }
                }

                int roomTypeID = RdeInt(rr["RoomTypeID"]), rtcID = RdeInt(rr["RTCID"]), roomID = RdeInt(rr["RoomID"]);
                int rateCodeID = RdeInt(rr["RateCodeID"]), marketID = RdeInt(rr["MarketID"]), sourceID = RdeInt(rr["SourceID"]);
                int allotmentID = RdeInt(rr["AllotmentID"]);
                DateTime rateDate = Convert.ToDateTime(rr["RateDate"]);
                bool fixedRate = rr["FixedRate"] != DBNull.Value && Convert.ToBoolean(rr["FixedRate"]);
                bool rateCodeModify = rateCodeID == 0 || Scalar($"SELECT CAST(ISNULL(IsModify,0) AS INT) FROM RateCode WITH (NOLOCK) WHERE ID = {rateCodeID}") == "1";
                bool packageIncludeRate = TextUtils.Select($@"SELECT TOP 1 1 FROM ReservationPackage rp WITH (NOLOCK)
                        JOIN Package p WITH (NOLOCK) ON p.ID = rp.PackageID
                        WHERE rp.ReservationID = {reservationID} AND ISNULL(p.IncludedInRate, 0) = 1").Rows.Count > 0;

                return Json(new
                {
                    code = 0,
                    data = new
                    {
                        reservationID,
                        reservationRateID,
                        rateDate = rateDate.ToString("yyyy-MM-dd"),
                        departureDate = Convert.ToDateTime(r["DepartureDate"]).ToString("yyyy-MM-dd"),
                        businessDate = TextUtils.GetBusinessDate().ToString("yyyy-MM-dd"),
                        isPastDate = TextUtils.GetBusinessDate().Date > rateDate.Date,
                        packageID = RdeInt(r["PackageID"]),
                        adults = RdeInt(rr["NoOfAdult"]),
                        child = RdeInt(rr["NoOfChild"]),
                        child1 = RdeInt(rr["NoOfChild1"]),
                        child2 = RdeInt(rr["NoOfChild2"]),
                        roomTypeID, rtcID, roomID,
                        roomType = roomTypeID > 0 ? Scalar($"SELECT Code FROM RoomType WITH (NOLOCK) WHERE ID = {roomTypeID}") : "",
                        rtc = rtcID > 0 ? Scalar($"SELECT Code FROM RoomType WITH (NOLOCK) WHERE ID = {rtcID}") : "",
                        roomNo = roomID > 0 ? Scalar($"SELECT RoomNo FROM Room WITH (NOLOCK) WHERE ID = {roomID}") : "",
                        rateCodeID,
                        rateCode = rateCodeID > 0 ? Scalar($"SELECT RateCode FROM RateCode WITH (NOLOCK) WHERE ID = {rateCodeID}") : "",
                        rateCodeModify,
                        rate, rateNet, rateDis, rateNetDis,
                        taxInclude = rr["IsTaxInclude"] != DBNull.Value && Convert.ToBoolean(rr["IsTaxInclude"]),
                        transactionCode = tranCode,
                        currency,
                        discRate, discAmount,
                        discReason = rr["DiscountReason"]?.ToString() ?? "",
                        fixedRate,
                        fixedRateByUser = rr["FixedRateByUser"]?.ToString() ?? "",
                        allotmentID,
                        allotment = allotmentID > 0 ? Scalar($"SELECT Code FROM Allotment WITH (NOLOCK) WHERE ID = {allotmentID}") : "",
                        allotmentName = allotmentID > 0 ? Scalar($"SELECT Name FROM Allotment WITH (NOLOCK) WHERE ID = {allotmentID}") : "",
                        marketID, sourceID,
                        upgradeBy = rr["UpgradeBy"]?.ToString() ?? "",
                        upgradeWhy = rr["UpgradeWhy"]?.ToString() ?? "",
                        packageIncludeRate
                    },
                    lists = new
                    {
                        roomTypes = TextUtils.Select("SELECT ID, Code FROM RoomType WITH (NOLOCK) ORDER BY Code").AsEnumerable()
                            .Select(x => new { id = RdeInt(x["ID"]), code = x["Code"]?.ToString() }).ToList(),
                        markets = TextUtils.Select("SELECT ID, Code, Name FROM Market WITH (NOLOCK) WHERE ISNULL(Inactive,0) = 0 ORDER BY Code").AsEnumerable()
                            .Select(x => new { id = RdeInt(x["ID"]), code = x["Code"]?.ToString(), name = x["Name"]?.ToString() }).ToList(),
                        sources = TextUtils.Select("SELECT ID, Code, Name FROM Source WITH (NOLOCK) WHERE ISNULL(Inactive,0) = 0 ORDER BY Code").AsEnumerable()
                            .Select(x => new { id = RdeInt(x["ID"]), code = x["Code"]?.ToString(), name = x["Name"]?.ToString() }).ToList(),
                        currencies = TextUtils.Select("SELECT ID FROM Currency WITH (NOLOCK) WHERE ISNULL(Inactive,0) = 0 ORDER BY ID").AsEnumerable()
                            .Select(x => x["ID"]?.ToString()).ToList(),
                        approvedBy = TextUtils.Select("SELECT Code, Name FROM Approvedby WITH (NOLOCK) WHERE ISNULL(Inactive,0) = 0 ORDER BY Name").AsEnumerable()
                            .Select(x => new { code = x["Code"]?.ToString(), name = x["Name"]?.ToString() }).ToList(),
                        roomChargeVND = Scalar("SELECT KeyValue FROM ConfigSystem WITH (NOLOCK) WHERE KeyName = 'RoomChargeFITVND'"),
                        roomChargeUSD = Scalar("SELECT KeyValue FROM ConfigSystem WITH (NOLOCK) WHERE KeyName = 'RoomChargeFITUSD'")
                    }
                });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>WinForm BindInforAfter: tính Rate (++) / Rate Net theo Transaction Code</summary>
        [HttpGet]
        public IActionResult CalcRateDailyAmount(string transactionCode, decimal rate, decimal rateNet, bool taxInclude)
        {
            try
            {
                var v = RdeBind(transactionCode, rate, rateNet, taxInclude);
                return Json(new { code = 0, rate = v[0], rateNet = v[1] });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>WinForm txtRateCode Enter → _LoadRateCode: lấy giá theo rate code cho ngày đầu</summary>
        [HttpGet]
        public IActionResult LoadRateDailyRateCode(string rateCode, int rtcID, string currency, int packageID, DateTime fromDate, DateTime throughDate,
            int adults, int child, int child1, int child2)
        {
            try
            {
                var t = TextUtils.Select($"SELECT ID FROM RateCode WITH (NOLOCK) WHERE RateCode = '{RdeSql((rateCode ?? "").Trim())}'");
                int rcID = t.Rows.Count > 0 ? RdeInt(t.Rows[0][0]) : 0;
                if (rcID == 0) return Json(new { code = 2, msg = "Ratecode is not exits. Pls input other ratecode." });
                if (rtcID == 0 || string.IsNullOrEmpty(currency)) return Json(new { code = 0, rateCodeID = rcID, noRate = true });

                DataTable rbd = RdeRateQuery(fromDate, throughDate, currency, rcID, rtcID, packageID, out _);
                if (rbd.Rows.Count == 0) return Json(new { code = 1, msg = "Ratecode not available for your requests" });

                string tranCode = rbd.Rows[0]["TransactionCode"]?.ToString() ?? "";
                var rc = RdeAmountRateCode(rbd, 0, adults, child, child1, child2);
                var v = RdeBind(tranCode, 0, rc[1], true);
                bool isModify = rbd.Columns.Contains("IsModify") && rbd.Rows[0]["IsModify"] != DBNull.Value && Convert.ToBoolean(rbd.Rows[0]["IsModify"]);
                return Json(new { code = 0, rateCodeID = rcID, transactionCode = tranCode, taxInclude = true, rate = v[0], rateNet = v[1], isModify });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        /// <summary>WinForm frmRateDailyElement.btnOK_Click</summary>
        [HttpPost]
        public IActionResult SaveRateDailyElement()
        {
            var f = Request.Form;
            string S(string k) => f[k].ToString();
            DateTime D(string k) => DateTime.Parse(S(k), System.Globalization.CultureInfo.InvariantCulture);
            bool B(string k) => S(k) == "true" || S(k) == "1";

            int reservationID = RdeInt(S("reservationID"));
            int reservationRateID = RdeInt(S("reservationRateID"));
            int userID = RdeInt(S("userID"));
            string userName = S("userName");
            DateTime fromDate, throughDate;
            try { fromDate = D("fromDate"); throughDate = D("throughDate"); }
            catch { return Json(new { code = 1, msg = "Invalid date." }); }

            DataTable dtRR = TextUtils.Select($"SELECT * FROM ReservationRate WITH (NOLOCK) WHERE ID = {reservationRateID} AND ReservationID = {reservationID}");
            DataTable dtR = TextUtils.Select($"SELECT ID, DepartureDate, ConfirmationNo, Status FROM Reservation WITH (NOLOCK) WHERE ID = {reservationID}");
            if (dtRR.Rows.Count == 0 || dtR.Rows.Count == 0) return Json(new { code = 1, msg = "Reservation rate not found." });
            DataRow old = dtRR.Rows[0];
            DateTime rateDate = Convert.ToDateTime(old["RateDate"]);
            DateTime departure = Convert.ToDateTime(dtR.Rows[0]["DepartureDate"]);
            DateTime busDate = TextUtils.GetBusinessDate().Date;
            if (busDate > rateDate.Date) return Json(new { code = 1, msg = "Can not change rate of the date before business date." });

            // CheckUpdate
            string err = "";
            if (throughDate.Date < fromDate.Date) err += "Update Through >= Reservation Date\n";
            if (throughDate.Date > departure.Date.AddDays(-1)) err += "Update Through < Departure Date\n";
            if (err != "") return Json(new { code = 1, msg = err.Trim() });

            int adults = RdeInt(S("adults")), child = RdeInt(S("child")), child1 = RdeInt(S("child1")), child2 = RdeInt(S("child2"));
            int roomTypeID = RdeInt(S("roomTypeID")), rtcID = RdeInt(S("rtcID")), roomID = RdeInt(S("roomID"));
            int marketID = RdeInt(S("marketID")), sourceID = RdeInt(S("sourceID")), allotmentID = RdeInt(S("allotmentID"));
            int packageID = RdeInt(S("packageID"));
            string currency = S("currency").Trim();
            string tranCode = S("transactionCode");
            bool taxInclude = B("taxInclude");
            bool fixedRate = B("fixedRate");
            bool isFirstDate = B("isFirstDate");
            decimal rate = RdeDec(S("rate")), rateNet = RdeDec(S("rateNet"));
            decimal discRate = RdeDec(S("discRate")), discAmount = RdeDec(S("discAmount"));
            string discReason = S("discReason").Trim(), approvalBy = S("approvalBy").Trim(), approvalWhy = S("approvalWhy").Trim();
            string rateCode = S("rateCode").Trim();
            string Scalar(string sql) { var t = TextUtils.Select(sql); return t.Rows.Count > 0 ? t.Rows[0][0]?.ToString() ?? "" : ""; }
            string roomTypeCode = roomTypeID > 0 ? Scalar($"SELECT Code FROM RoomType WITH (NOLOCK) WHERE ID = {roomTypeID}") : "";
            string roomNo = roomID > 0 ? Scalar($"SELECT RoomNo FROM Room WITH (NOLOCK) WHERE ID = {roomID}") : "";

            // Rate code
            int rateCodeID = 0;
            DataTable dtRCQ = null;
            if (rateCode != "")
            {
                rateCodeID = RdeInt(Scalar($"SELECT ID FROM RateCode WITH (NOLOCK) WHERE RateCode = '{RdeSql(rateCode)}'"));
                if (rateCodeID == 0) return Json(new { code = 1, msg = "Ratecode is not exits. Pls input other ratecode." });
            }
            if (rateCodeID > 0)
            {
                // CheckRateCode
                dtRCQ = RdeRateQuery(fromDate, throughDate, currency, rateCodeID, rtcID, packageID, out int nights);
                if (dtRCQ.Rows.Count == 0 || dtRCQ.Rows.Count != nights)
                    return Json(new { code = 1, msg = "Ratecode not available for your requests" });
                if (!Convert.ToBoolean(dtRCQ.Rows[0]["IsModify"]))
                {
                    var rc = RdeAmountRateCode(dtRCQ, 0, adults, child, child1, child2);
                    taxInclude = true;
                    var v = RdeBind(tranCode, 0, rc[1], true);
                    rate = v[0]; rateNet = v[1];
                }
                else
                {
                    var v = RdeBind(tranCode, rate, rateNet, taxInclude);
                    rate = v[0]; rateNet = v[1];
                }
            }
            else
            {
                var v = RdeBind(tranCode, rate, rateNet, taxInclude);
                rate = v[0]; rateNet = v[1];
            }

            // Fixed rate by user
            bool oldFixed = old["FixedRate"] != DBNull.Value && Convert.ToBoolean(old["FixedRate"]);
            string fixedRateByUser = old["FixedRateByUser"]?.ToString() ?? "";
            if (!oldFixed) { if (fixedRate) fixedRateByUser = userName; }
            else if (!fixedRate) fixedRateByUser = "";

            decimal oldRate = RdeDec(old["Rate"]);
            string now = DateTime.Now.ToString("yyyy/MM/dd");
            string SetCommon(decimal r1, decimal r2) =>
                $"RTCID = {rtcID}, RoomTypeID = {roomTypeID}, RoomType = '{RdeSql(roomTypeCode)}', RoomID = {roomID}, RoomNo = '{RdeSql(roomNo)}', " +
                $"RateCodeID = {rateCodeID}, Rate = {RdeNum(r1)}, RateAfterTax = {RdeNum(r2)}, DiscountRate = {RdeNum(discRate)}, DiscountAmount = {RdeNum(discAmount)}, " +
                $"CurrencyID = '{RdeSql(currency)}', FixedRate = {(fixedRate ? 1 : 0)}, FixedRateByUser = '{RdeSql(fixedRateByUser)}', UserUpdateID = {userID}, " +
                $"UpdateDate = CONVERT(DATETIME, '{now}'), ChangeRateStatus = 1, NoOfAdult = {adults}, NoOfChild = {child}, NoOfChild1 = {child1}, NoOfChild2 = {child2}, " +
                $"TransactionCode = '{RdeSql(tranCode)}', AllotmentID = {allotmentID}, MarketID = {marketID}, SourceID = {sourceID}, " +
                $"UpgradeBy = N'{RdeSql(approvalBy)}', UpgradeWhy = N'{RdeSql(approvalWhy)}', DiscountReason = N'{RdeSql(discReason)}', IsTaxInclude = {(taxInclude ? 1 : 0)} ";

            ProcessTransactions pt = new ProcessTransactions();
            pt.OpenConnection();
            pt.BeginTransaction();
            try
            {
                // R.1 Ngày sửa = ngày BB hoặc dòng đầu → cập nhật bảng Reservation
                if (rateDate.Date == busDate || isFirstDate)
                {
                    pt.UpdateCommand($@"UPDATE Reservation WITH (ROWLOCK) SET RoomTypeID = {roomTypeID}, RoomType = '{RdeSql(roomTypeCode)}', RTCID = {rtcID},
                        RoomID = {roomID}, RoomNo = '{RdeSql(roomNo)}', RateCodeID = {rateCodeID}, RateCode = '{RdeSql(rateCode)}', PackageID = {packageID},
                        Rate = {RdeNum(rate)}, RateAfterTax = {RdeNum(rateNet)}, NoOfAdult = {adults}, NoOfChild = {child}, NoOfChild1 = {child1}, NoOfChild2 = {child2},
                        DiscountReason = N'{RdeSql(discReason)}' WHERE ID = {reservationID}");
                }

                if (rateCodeID == 0)
                {
                    // 1. Nhập giá trực tiếp: áp cho cả khoảng Reservation Date → Update Through
                    pt.UpdateCommand("UPDATE ReservationRate WITH (ROWLOCK) SET " + SetCommon(rate, rateNet) +
                        $"WHERE ReservationID = {reservationID} AND DATEDIFF(day, RateDate, '{fromDate:yyyy/MM/dd}') <= 0 AND DATEDIFF(day, RateDate, '{throughDate:yyyy/MM/dd}') >= 0");
                }
                else
                {
                    // 2. Theo Rate code: từng ngày lấy giá của ngày đó
                    for (int i = 0; i < dtRCQ.Rows.Count; i++)
                    {
                        decimal[] rc;
                        if (!Convert.ToBoolean(dtRCQ.Rows[i]["IsModify"]))
                            rc = RdeAmountRateCode(dtRCQ, i, adults, child, child1, child2);
                        else
                            rc = new[] { rate, rateNet };
                        DateTime d = Convert.ToDateTime(dtRCQ.Rows[i]["RateDate"]);
                        pt.UpdateCommand("UPDATE ReservationRate WITH (ROWLOCK) SET " + SetCommon(rc[0], rc[1]) +
                            $"WHERE ReservationID = {reservationID} AND DATEDIFF(day, RateDate, '{d:yyyy/MM/dd}') = 0");
                    }
                }

                // Tính lại tổng tiền theo loại tiền + group
                pt.DeleteByAttribute("ReservationAmountByCurrency", "ReservationID", reservationID.ToString());
                ReservationBO.GetAmountByCurrency(reservationID, userID, pt);
                ReservationUtil.CreateReservationGroup(reservationID, dtR.Rows[0]["ConfirmationNo"]?.ToString() ?? "", userID, "", pt);
                // RoomRevenue từng ngày
                if (oldRate != rate)
                    ReservationBO.GetRoomRevenue(reservationID, pt);

                pt.CommitTransaction();
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }

            // Activity log (như WinForm)
            try
            {
                string date = fromDate.Date != throughDate.Date
                    ? $" - On. {fromDate:dd/MM/yyyy} - {throughDate:dd/MM/yyyy}"
                    : $" - On. {throughDate:dd/MM/yyyy}";
                string oldCur = old["CurrencyID"]?.ToString() ?? "";
                string Fmt(decimal v, string cur) => cur == "VND" ? v.ToString("#,##0") : v.ToString("#,##0.00");
                void Log(string change, string ov, string nv)
                {
                    ActivityLogBO.Instance.Insert(new ActivityLogModel
                    {
                        TableName = "Reservation",
                        ObjectID = reservationID,
                        UserID = userID,
                        UserName = userName,
                        ChangeDate = DateTime.Now,
                        Change = change,
                        OldValue = ov,
                        NewValue = nv,
                        Description = "ReservationRate"
                    });
                }
                if (RdeInt(old["NoOfAdult"]) != adults) Log("Adults", old["NoOfAdult"].ToString(), adults + date);
                if (RdeInt(old["NoOfChild"]) != child) Log("Child", old["NoOfChild"].ToString(), child + date);
                if (RdeInt(old["NoOfChild1"]) != child1) Log("Child1", old["NoOfChild1"].ToString(), child1 + date);
                if (RdeInt(old["NoOfChild2"]) != child2) Log("Child2", old["NoOfChild2"].ToString(), child2 + date);
                if (RdeDec(old["RateAfterTax"]) != rateNet) Log("RateNet", Fmt(RdeDec(old["RateAfterTax"]), oldCur), Fmt(rateNet, currency) + date);
                if (oldCur != currency) Log("Curr", oldCur, currency + date);
                if (RdeDec(old["DiscountAmount"]) != discAmount) Log("Disc.Amount", Fmt(RdeDec(old["DiscountAmount"]), oldCur), Fmt(discAmount, currency) + date);
                if (RdeDec(old["DiscountRate"]) != discRate) Log("Disc.Rate", RdeDec(old["DiscountRate"]).ToString(), discRate + date);
                int oldRc = RdeInt(old["RateCodeID"]);
                if (oldRc != rateCodeID)
                    Log("Rate Code", oldRc > 0 ? Scalar($"SELECT RateCode FROM RateCode WITH (NOLOCK) WHERE ID = {oldRc}") : "", rateCode);
            }
            catch { /* log lỗi không chặn kết quả lưu */ }

            return Json(new { code = 0, msg = "Rate was updated successfully", rateCodeID, rate, rateNet, currency });
        }
        #endregion

        // Theo WinForm frmRateMultipleRateCode: giá từng ngày của booking (spRateMultipleRateCode).
        // Các cột ID (RateCode, Market, Source, Allotment, RTC) đổi sang tên như repository lookup của WinForm.
        [HttpGet]
        public IActionResult GetMultipleRateCode(int reservationID)
        {
            try
            {
                if (reservationID <= 0) return Json(new List<object>());
                DataTable dt = DataTableHelper.getTableData("spRateMultipleRateCode",
                    new SqlParameter[] { new SqlParameter("@ReservationID", reservationID) });

                Dictionary<string, string> Lookup(string sql)
                {
                    var d = new Dictionary<string, string>();
                    foreach (DataRow r in TextUtils.Select(sql).Rows) d[r[0].ToString()] = r[1]?.ToString() ?? "";
                    return d;
                }
                var rateCodes = Lookup("SELECT ID, RateCode FROM RateCode WITH (NOLOCK)");
                var markets = Lookup("SELECT ID, Name FROM Market WITH (NOLOCK)");
                var sources = Lookup("SELECT ID, Name FROM Source WITH (NOLOCK)");
                var allotments = Lookup("SELECT ID, Code FROM Allotment WITH (NOLOCK)");
                var roomTypes = Lookup("SELECT ID, Code FROM RoomType WITH (NOLOCK)");
                string Map(Dictionary<string, string> d, object v) { var k = v?.ToString() ?? ""; return d.TryGetValue(k, out var s) ? s : ""; }

                var result = dt.AsEnumerable().Select(d =>
                {
                    var row = dt.Columns.Cast<DataColumn>().ToDictionary(c => c.ColumnName, c => d[c] == DBNull.Value ? null : d[c]);
                    row["RateCodeName"] = Map(rateCodes, d["RateCode"]);
                    row["MarketName"] = Map(markets, d["MarketID"]);
                    row["SourceName"] = Map(sources, d["SourceID"]);
                    row["AllotmentName"] = Map(allotments, d["AllotmentID"]);
                    row["RTCName"] = Map(roomTypes, d["RTCID"]);
                    return row;
                }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        // RSV073: theo WinForm frmReservationAlertDisplay — lấy các alert của booking theo Area
        // (Check-In / Check-Out / Billing / Reservation) để hiện popup "Alert - Code"
        [HttpGet]
        public IActionResult GetReservationAlertsByArea(int reservationID, string area)
        {
            try
            {
                string[] allowAreas = { "Reservation", "Check-In", "Check-Out", "Billing" };
                if (reservationID <= 0 || !allowAreas.Contains(area ?? ""))
                    return Json(new List<object>());

                DataTable dt = TextUtils.Select($@"SELECT a.ID, a.Code, a.Area, a.Description,
                        ISNULL(u.LoginName, '') AS UserName, ISNULL(r.LastName, '') AS GuestName
                    FROM ReservationAlerts a WITH (NOLOCK)
                    LEFT JOIN Users u WITH (NOLOCK) ON u.ID = a.UserUpdateID
                    LEFT JOIN Reservation r WITH (NOLOCK) ON r.ID = a.ReservationID
                    WHERE a.ReservationID = {reservationID} AND a.Area = '{area}' AND ISNULL(a.IsActive, 1) = 1
                    ORDER BY a.ID");
                var result = dt.AsEnumerable().Select(d => new
                {
                    ID = d["ID"]?.ToString(),
                    Code = d["Code"]?.ToString(),
                    Area = d["Area"]?.ToString(),
                    Description = d["Description"]?.ToString(),
                    UserName = d["UserName"]?.ToString(),
                    GuestName = d["GuestName"]?.ToString()
                }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetAlertsByReservationID(int reservationID)
        {
            try
            {

                var data = _iReservationService.SearchReservationAlerts(reservationID);

                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col => d[col.ColumnName]?.ToString()
                                  )).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetSetUpAlert()
        {
            try
            {

                List<AlertsSetupModel> result = PropertyUtils.ConvertToList<AlertsSetupModel>(AlertsSetupBO.Instance.FindAll());
                return Json(result);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult SaveAlert()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();

                if (string.IsNullOrEmpty(Request.Form["code"].ToString()))
                {
                    return Json(new { code = 1, msg = $"Please chose code alert" });

                }
                int.TryParse(Request.Form["userID"].ToString(), out int alertUserId);
                int.TryParse(Request.Form["warningDay"].ToString(), out int alertWarningDay);
                int.TryParse(Request.Form["actice"].ToString(), out int alertActive);
                int.TryParse(Request.Form["id"].ToString(), out int alertEditId);
                bool includeRoomsharer = Request.Form["includeRoomsharer"].ToString() == "1";

                // Có ID → sửa alert cũ (UPDATE), không tạo dòng mới
                if (alertEditId > 0)
                {
                    ReservationAlertsModel old = (ReservationAlertsModel)ReservationAlertsBO.Instance.FindByPrimaryKey(alertEditId);
                    if (old == null || old.ID == 0)
                        return Json(new { code = 1, msg = "Alert not found" });

                    string oldValue = $"[Code]{old.Code},[Area]{old.Area},[Description]{old.Description},[WarningDay]{old.WarningDay},[IsActive]{old.IsActive},";
                    old.Code = Request.Form["code"].ToString();
                    old.Description = Request.Form["description"].ToString();
                    old.Area = Request.Form["area"].ToString();
                    old.WarningDay = alertWarningDay;
                    old.IsActive = alertActive == 1 ? 1 : 0;
                    old.UserUpdateID = alertUserId;
                    old.UpdateDate = DateTime.Now;
                    ReservationAlertsBO.Instance.Update(old);

                    // Alert gốc: đồng bộ sang các bản chép ở roomsharer; tick Include Roomsharer thì chép thêm cho sharer chưa có
                    if (old.OriginAlertID == 0 || old.OriginAlertID == old.ID)
                    {
                        ReservationAlertUtil.UpdateCopies(old.ID);
                        if (includeRoomsharer) ReservationAlertUtil.CopyToRoomSharers(old.ID);
                    }

                    ActivityLogBO.Instance.Insert(new ActivityLogModel
                    {
                        TableName = "Reservation",
                        UserID = alertUserId,
                        UserName = Request.Form["userName"].ToString(),
                        ChangeDate = DateTime.Now,
                        Change = "ReservationAlerts",
                        ObjectID = old.ID,
                        OldValue = oldValue,
                        NewValue = $"[Code]{old.Code},[Area]{old.Area},[Description]{old.Description},[WarningDay]{old.WarningDay},[IsActive]{old.IsActive},",
                        Description = "Update alert"
                    });
                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = "Alert was updated successfully" });
                }

                ReservationAlertsModel alert = new ReservationAlertsModel();
                alert.ReservationID = int.Parse(Request.Form["reservationID"].ToString());
                alert.Code = Request.Form["code"].ToString();
                alert.Description = Request.Form["description"].ToString();
                alert.Area = Request.Form["area"].ToString();
                alert.UserInsertID = alert.UserUpdateID = alertUserId;
                alert.CreateDate = alert.UpdateDate = DateTime.Now;
                alert.WarningDay = alertWarningDay;
                alert.IsActive = alertActive == 1 ? 1 : 0;
                long id = ReservationAlertsBO.Instance.Insert(alert);
                ReservationAlertsModel alertUpdate = (ReservationAlertsModel)ReservationAlertsBO.Instance.FindByPrimaryKey((int)id);
                alertUpdate.OriginAlertID = (int)id;
                ReservationAlertsBO.Instance.Update(alertUpdate);
                if (includeRoomsharer) ReservationAlertUtil.CopyToRoomSharers((int)id);

                ActivityLogModel activityLog = new ActivityLogModel();
                activityLog.TableName = "Reservation";
                activityLog.UserID = int.Parse(Request.Form["userID"].ToString());
                activityLog.UserName = Request.Form["userName"].ToString();
                activityLog.ChangeDate = DateTime.Now;
                activityLog.Change = "ReservationAlerts";
                activityLog.ObjectID = (int)id;
                activityLog.OldValue = "";
                activityLog.NewValue = $"[Code]{alert.Code},[Area]{alert.Area},[Description]{alert.Description},";
                activityLog.Description = "";
                ActivityLogBO.Instance.Insert(activityLog);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = $"Alert was created successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpGet]
        public IActionResult GetAlertByID(int id)
        {
            try
            {
                ReservationAlertsModel alert = (ReservationAlertsModel)ReservationAlertsBO.Instance.FindByPrimaryKey(id);
                if (alert == null || alert.ID == 0)
                    return Json(new { code = 1, msg = "Alert not found" });
                bool isOrigin = alert.OriginAlertID == 0 || alert.OriginAlertID == alert.ID;
                bool includeRoomsharer = isOrigin && ReservationAlertUtil.HasCopies(alert.ID);
                return Json(new { code = 0, alert, includeRoomsharer });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }

        [HttpPost]
        public IActionResult DeleteAlert(int id, int userID, string userName)
        {
            try
            {
                ReservationAlertsModel alert = (ReservationAlertsModel)ReservationAlertsBO.Instance.FindByPrimaryKey(id);
                if (alert == null || alert.ID == 0)
                    return Json(new { code = 1, msg = "Alert not found" });

                ReservationAlertsBO.Instance.Delete(id);
                // Xóa alert gốc thì xóa luôn các bản đã chép sang roomsharer
                if (alert.OriginAlertID == 0 || alert.OriginAlertID == alert.ID)
                    ReservationAlertUtil.DeleteCopies(id);

                ActivityLogBO.Instance.Insert(new ActivityLogModel
                {
                    TableName = "Reservation",
                    UserID = userID,
                    UserName = userName ?? "",
                    ChangeDate = DateTime.Now,
                    Change = "ReservationAlerts",
                    ObjectID = id,
                    OldValue = $"[Code]{alert.Code},[Area]{alert.Area},[Description]{alert.Description},",
                    NewValue = "",
                    Description = "Delete alert"
                });
                return Json(new { code = 0, msg = "Alert was deleted successfully" });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }
        #endregion

        #region DatVP __ Reservation: Changes
        [HttpGet]
        public IActionResult SearchChanges(int objectId)
        {
            try
            {
                SqlParameter[] param =
                [
                    new SqlParameter("@sqlCommand", $@"
                    SELECT 
                        UserName,
                        CONVERT(varchar, ChangeDate, 108) AS [Time],
                        ChangeDate AS [Date],
                        Change,
                        OldValue,
                        NewValue,
                        Description
                    FROM ActivityLog WITH (NOLOCK)
                    WHERE TableName = 'Reservation'
                    AND ObjectID = {objectId}
                    ORDER BY ChangeDate")];

                DataTable data = DataTableHelper.getTableData("spSearchAllForTrans", param);

                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  //.Where(col => col.ColumnName != "AllotmentStageID" && col.ColumnName != "flag" && col.ColumnName != "Total")
                                  .ToDictionary(
                                      col => col.ColumnName,
                                      col =>
                                      {
                                          var value = d[col.ColumnName];
                                          if (value == DBNull.Value) return null;

                                          // CreatedDate: KHÔNG ToString
                                          if (col.ColumnName == "CreatedDate" || col.ColumnName == "UpdatedDate" || col.ColumnName == "IsShow" || col.ColumnName == "Inactive")
                                              return value;

                                          // Các field khác: ToString
                                          return value.ToString();
                                      }
                                  )).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __  Wait List
        [HttpGet]
        public async Task<IActionResult> SearchWaitList(string name, string priority, string market, string roomType, string reason, string rateCode, string phone, string date)
        {
            try
            {
                DateTime parsedDate;
                if (!string.IsNullOrEmpty(date) && DateTime.TryParse(date, out parsedDate))
                {
                    var data = _iReservationService.SearchWaitlist(name, priority, market, roomType, reason, rateCode, phone, parsedDate);
                    var result = (from d in data.AsEnumerable()
                                  select d.Table.Columns.Cast<DataColumn>()
                                      .ToDictionary(
                                          col => col.ColumnName,
                                          col => d[col.ColumnName]?.ToString()
                                      )).ToList();
                    return Json(result);
                }
                else
                {
                    return BadRequest("Invalid date format");
                }
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult SaveWaitList()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
                if (rsv == null || rsv.ID == 0)
                {
                    return Json(new { code = 1, msg = "Could not find Reservation" });

                }
                #region update status của reservation về trạng thái wait list
                rsv.Status = 4;
                rsv.UserInsertId = int.Parse(Request.Form["userID"].ToString());
                rsv.UpdateBy = rsv.SpecialUpdateBy = Request.Form["userName"].ToString();
                rsv.UpdateDate = rsv.SpecialUpdateDate = DateTime.Now;
                ReservationBO.Instance.Update(rsv);
                #endregion

                #region insert vào bảng wait list
                WaitListModel waitList = new WaitListModel();
                waitList.ReservationID = rsv.ID;
                waitList.ReasonID = int.Parse(Request.Form["reasoneID"].ToString());
                waitList.PriorityID = int.Parse(Request.Form["priorityID"].ToString());
                waitList.TelephoneNumber = Request.Form["telephone"].ToString();
                waitList.Description = Request.Form["description"].ToString();
                waitList.UserUpdateID = waitList.UserInsertID = int.Parse(Request.Form["userID"].ToString());
                waitList.CreateDate = waitList.UpdateDate = DateTime.Now;
                WaitListBO.Instance.Insert(waitList);
                #endregion

                #region ghi log activity log
                ActivityLogModel activityLog = new ActivityLogModel();
                activityLog.TableName = "Reservation";
                activityLog.ObjectID = rsv.ID;
                activityLog.UserID = int.Parse(Request.Form["userID"].ToString());
                activityLog.UserName = Request.Form["userName"].ToString();
                activityLog.ChangeDate = DateTime.Now;
                activityLog.Change = "WaitList";
                activityLog.OldValue = "";
                activityLog.NewValue = $"[ReasonID]{waitList.ReasonID}[PriorityID]{waitList.PriorityID}[TelephoneNumber]{waitList.TelephoneNumber}[Description]{waitList.Description}";
                activityLog.Description = "";
                ActivityLogBO.Instance.Insert(activityLog);
                #endregion
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "New wait list was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }

        [HttpGet]
        public async Task<IActionResult> GetWaitListByID(int waitListID)
        {
            try
            {
                WaitListModel waitList = (WaitListModel)WaitListBO.Instance.FindByPrimaryKey(waitListID);
                return Json(waitList);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult WaitListAcceptRes()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                WaitListModel waitList = (WaitListModel)WaitListBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["waitListID"].ToString()));
                if (waitList == null || waitList.ID == 0)
                {
                    return Json(new { code = 1, msg = "Could not find wait list. Please another waitlist or refresh " });

                }
                ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(waitList.ReservationID);
                if (rsv == null || rsv.ID == 0)
                {
                    return Json(new { code = 1, msg = "Could not find reservation in this waitlist " });

                }
                rsv.Status = 0;
                ReservationBO.Instance.Update(rsv);

                WaitListBO.Instance.Delete(waitList.ID);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "New wait list was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region TuanDB Renew __ OverBooking: Search
        [HttpGet]
        public IActionResult SearchOverBooking(DateTime date)
        {
            try
            {
                string sqlCommand = $@"
            SELECT
                    [Date],
                    RoomType,
                    Quantity,
                    OverBookLevel AS [NotoSell],
                    CASE WHEN [Type] = 0 THEN (OverBookLevel - Quantity)
                         ELSE CASE WHEN Quantity > 0 THEN CAST(ROUND((OverBookLevel - Quantity) * 100.0 / Quantity, 0) AS int) ELSE 0 END
                    END AS Overbooking,
                    CASE 
                        WHEN [Type] = 0 THEN 'Number'
                        ELSE 'Percentage'
                    END AS [Type],
                    CreateBy,
                    CreateDate,
                    UpdateBy,
                    UpdateDate,
                    ID,
                    RoomTypeID
                FROM OverBooking WITH (NOLOCK)
                WHERE [Date] >= CONVERT(date, '{date:yyyyMMdd}')
                ORDER BY [Date]";

                var data = _iReservationService.SearchOverBooking(sqlCommand);
                var result = (from d in data
                .AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>().ToDictionary(
                              col => col.ColumnName,
                              col =>
                              {
                                  var value = d[col.ColumnName];
                                  if (value == DBNull.Value) return null;

                                  // CreatedDate: KHÔNG ToString
                                  if (col.ColumnName == "CreateDate" || col.ColumnName == "UpdateDate" || col.ColumnName == "Date")
                                      return value;

                                  // Các field khác: ToString
                                  return value.ToString();
                              }
                          )).ToList();
                return Json(result);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ OverBooking: New
        [HttpGet]
        public async Task<IActionResult> GetCNumberOfRoom(int roomTypeID)
        {
            try
            {
                var result = RoomBO.GetNumberOfRoom(roomTypeID);
                return Json(result);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult SaveOverBooking()
        {
            ProcessTransactions pt = new ProcessTransactions();

            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();

                List<BusinessDateModel> businessDates = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                // ===== GET FORM DATA =====
                int id = int.TryParse(Request.Form["id"], out var tmpId) ? tmpId : 0;

                var daysJson = Request.Form["days"].ToString();
                if (string.IsNullOrEmpty(daysJson))
                    return Json(new { code = 1, msg = "No days selected" });

                List<string> days = System.Text.Json.JsonSerializer.Deserialize<List<string>>(daysJson) ?? new List<string>();
                if (days == null || days.Count == 0)
                    return Json(new { code = 1, msg = "Please select valid days" });

                var fromDateStr = Request.Form["fromDate"];
                var toDateStr = Request.Form["toDate"];
                var roomTypeStr = Request.Form["roomType"];
                var obLevelStr = Request.Form["obLevel"].ToString();
                var quantityStr = Request.Form["quantity"].ToString();
                var type = Request.Form["type"];
                var userName = Request.Form["userName"].ToString();
                var userIDStr = Request.Form["userID"].ToString();

                if (!DateTime.TryParse(fromDateStr, out DateTime fromDate) ||
                    !DateTime.TryParse(toDateStr, out DateTime toDate))
                    return Json(new { code = 1, msg = "Invalid date format" });

                int quantity = int.Parse(quantityStr);
                int obLevel = string.IsNullOrEmpty(obLevelStr) ? 0 : int.Parse(obLevelStr);
                int userID = int.Parse(userIDStr);
                bool isNumber = type == "Number";
                // Percentage: mức vượt là % trên số phòng của loại phòng (50% của 20 phòng = 10 phòng), không cộng thẳng
                int obRooms = isNumber ? obLevel : (int)Math.Round(quantity * obLevel / 100m, MidpointRounding.AwayFromZero);
                string obText = isNumber ? obLevel.ToString() : obLevel + "%";

                if (string.IsNullOrWhiteSpace(roomTypeStr) || !int.TryParse(roomTypeStr, out int roomTypeId) || roomTypeId <= 0)
                    return Json(new { code = 1, msg = "Please select a valid room type" });

                RoomTypeModel? roomTypeModel = RoomTypeBO.Instance.FindByPrimaryKey(roomTypeId) as RoomTypeModel;

                if (roomTypeModel == null)
                    return Json(new { code = 1, msg = "Room type not found" });
                // ===== UPDATE (id > 0) =====
                if (id > 0)
                {
                    OverbookingModel? overBooking =
                        OverbookingBO.Instance.FindByPrimaryKey(id) as OverbookingModel;

                    if (overBooking == null)
                        return Json(new { code = 1, msg = "Overbooking not found" });

                    string oldLog = $"Ro.Type: {overBooking.RoomType} - Qty: {overBooking.Quantity} - Overbook: {overBooking.OverbookLevel - overBooking.Quantity} - Type: {(overBooking.Type == 0 ? "Number" : "Percentage")} - No To Sell: {overBooking.OverbookLevel}";
                    overBooking.RoomTypeID = roomTypeModel?.ID ?? 0;
                    overBooking.RoomType = roomTypeModel?.Code ?? "";
                    overBooking.Quantity = quantity;
                    overBooking.OverbookLevel = quantity + obRooms;
                    overBooking.Type = isNumber ? 0 : 1;
                    overBooking.UpdateBy = userName;
                    overBooking.UpdateDate = DateTime.Now;

                    OverbookingBO.Instance.Update(overBooking);

                    ActivityLogBO.Instance.Insert(new ActivityLogModel
                    {
                        TableName = "Overbooking",
                        ObjectID = id,
                        UserID = userID,
                        UserName = userName,
                        ChangeDate = DateTime.Now,
                        Change = "Update",
                        OldValue = oldLog,
                        NewValue = $"Ro.Type: {roomTypeModel?.Code} - Qty: {quantity} - Overbook: {obText} ({obRooms}) - Type: {type} - No To Sell: {overBooking.OverbookLevel} - On: {overBooking.Date:dd/MM/yyyy}"
                    });

                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = "Over Booking updated successfully" });
                }

                // ===== INSERT (id == 0) =====
                var dayNames = new List<string> { "sun", "mon", "tue", "wed", "thu", "fri", "sat" };
                DateTime currentDate = fromDate.Date;
                int insertedCount = 0, existedCount = 0;

                while (currentDate <= toDate.Date)
                {
                    string dayName = dayNames[(int)currentDate.DayOfWeek];

                    if (days.Contains(dayName))
                    {
                        if (OverbookingBO.CheckOverBooking(roomTypeId, currentDate) == 0)
                        {
                            OverbookingModel overBooking = new OverbookingModel
                            {
                                RoomTypeID = roomTypeModel?.ID ?? 0,
                                RoomType = roomTypeModel?.Code ?? "",
                                Quantity = quantity,
                                Date = currentDate,
                                OverbookLevel = quantity + obRooms,
                                Type = isNumber ? 0 : 1,
                                CreateBy = userName,
                                UpdateBy = userName,
                                CreateDate = DateTime.Now,
                                UpdateDate = DateTime.Now
                            };

                            OverbookingBO.Instance.Insert(overBooking);
                            insertedCount++;
                        }
                        else existedCount++;
                    }

                    currentDate = currentDate.AddDays(1);
                }

                // Không lưu được ngày nào → báo lỗi thay vì báo thành công
                if (insertedCount == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = existedCount > 0
                        ? "Over booking already exists for this room type on the selected date(s)."
                        : "No date in the selected range matches the selected days." });
                }

                ActivityLogBO.Instance.Insert(new ActivityLogModel
                {
                    TableName = "Overbooking",
                    ObjectID = 0,
                    UserID = userID,
                    UserName = userName,
                    ChangeDate = DateTime.Now,
                    Change = "Insert",
                    OldValue = "",
                    NewValue = $"Ro.Type: {roomTypeModel?.Code} - Qty: {quantity} - Overbook: {obText} ({obRooms}) - Type: {type} - No To Sell: {quantity + obRooms} - From: {fromDate:dd/MM/yyyy} - To: {toDate:dd/MM/yyyy}"
                });

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Over Booking created successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ OverBooking: Activity Log
        [HttpGet]
        public async Task<IActionResult> GetActivityLogOverBooking()
        {
            try
            {

                string sqlCommand = $"SELECT UserName,  Convert(varchar,ChangeDate, 108) Time, ChangeDate Date, Change, OldValue, NewValue, Description FROM ActivityLog WITH (NOLOCK) WHERE TableName = 'Overbooking' ORDER BY ChangeDate DESC";
                var data = _iReservationService.ActivityLogOverbooking(sqlCommand);
                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
                                  .ToDictionary(
                                    col => col.ColumnName,
                                    col =>
                                    {
                                        var value = d[col.ColumnName];
                                        if (value == DBNull.Value) return null;

                                        // CreatedDate: KHÔNG ToString
                                        if (col.ColumnName == "CreateDate" || col.ColumnName == "UpdateDate" || col.ColumnName == "Date")
                                            return value;

                                        // Các field khác: ToString
                                        return value.ToString();
                                    }
                          )).ToList();
                return Json(result);

            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Reservation: CheckOutAll/Zero

        [HttpPost]
        public ActionResult CheckOutAll(List<CheckOutDTO> listItem, int userID, string userName)
        {
            if (listItem == null || listItem.Count == 0)
            {
                return Json(new { code = 1, msg = "No bookings selected for check out.", data = listItem });
            }

            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                if (listItem.Count > 0)
                {
                    foreach (var item in listItem)
                    {
                        ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(item.id));

                        if (rsv.Status != 6)
                        {
                            item.coStatus = "Not OK";
                            item.message = rsv.Status == 2 ? "Already checked out" : "Reservation status is not DUE OUT";
                            continue;
                        }
                        List<FolioModel> folios = GetCheckoutFolios(rsv);
                        if (rsv.BalanceVND != 0m || rsv.BalanceUSD != 0m)
                        {
                            item.coStatus = "Not OK";
                            item.message = "Outstanding balance. Please make payment before checkout.";
                            continue;
                        }

                        var foliosOk = true;
                        if (folios.Count > 0)
                        {
                            foreach (var folio in folios)
                            {
                                if (folio.BalanceVND != 0m || folio.BalanceUSD != 0m)
                                {
                                    item.coStatus = "Not OK";
                                    item.message = "Outstanding balance. Please make payment before checkout.";
                                    foliosOk = false;
                                    break;
                                }
                            }
                        }
                        if (!foliosOk)
                        {
                            continue;
                        }
                        item.coStatus = "OK";
                        item.message = "Checked Out";

                        rsv.Status = 2;
                        ReservationBO.Instance.Update(rsv);
                        CheckOutReleaseRoom(rsv, userID, userName);
                        try
                        {
                            ReservationUtil.IF_GO(rsv.ID, rsv.ProfileIndividualId, rsv.RoomNo ?? "", rsv.MainGuest);
                        }
                        catch { }

                        #region thêm log activity log
                        ActivityLogModel activityLog = new ActivityLogModel();
                        activityLog.TableName = "Reservation";
                        activityLog.ObjectID = rsv.ID;
                        activityLog.UserID = userID;
                        activityLog.UserName = userName;
                        activityLog.ChangeDate = DateTime.Now;
                        activityLog.Change = "Status";
                        activityLog.OldValue = "DUE OUT";
                        activityLog.NewValue = "CHECKED OUT";
                        activityLog.Description = "";
                        ActivityLogBO.Instance.Insert(activityLog);
                        #endregion
                    }
                }
                pt.CommitTransaction();

                int failCount = listItem.Count(x => x.coStatus == "Not OK");
                if (failCount > 0 && failCount == listItem.Count)
                {
                    return Json(new { code = 1, msg = "Check out failed for all selected bookings.", data = listItem });
                }
                else if (failCount > 0)
                {
                    return Json(new { code = 2, msg = $"Check out completed: {listItem.Count - failCount} successful, {failCount} failed.", data = listItem });
                }

                return Json(new { code = 0, msg = "Check out all was successfully", data = listItem });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ Reservation: CheckOutAll

        [HttpPost]
        /// <summary>
        /// Sau khi check out: nếu phòng không còn booking nào đang ở (In-house / Due Out) thì chuyển Vacant Dirty
        /// và ghi RoomStatusHistory — giống Settlement trong Billing.
        /// </summary>
        private static void CheckOutReleaseRoom(ReservationModel rsv, int userID, string userName)
        {
            if (rsv == null || rsv.RoomId <= 0) return;
            DataTable stay = TextUtils.Select("SELECT TOP 1 ID FROM dbo.Reservation WITH (NOLOCK) WHERE RoomID = " + rsv.RoomId +
                " AND ID <> " + rsv.ID + " AND Status IN (1, 6)");
            if (stay.Rows.Count > 0) return;
            DataTable room = TextUtils.Select("SELECT HKStatusID, RoomNo FROM dbo.Room WITH (NOLOCK) WHERE ID = " + rsv.RoomId);
            TextUtils.UpdateDataBase("UPDATE dbo.Room SET FOStatus = 0, HKFOStatus = 0, RoomStatus = 2, HKStatusID = 2, CurrResvStatus = 0, " +
                "UserUpdateID = " + userID + ", UpdateDate = GETDATE() WHERE ID = " + rsv.RoomId);
            if (room.Rows.Count > 0)
            {
                try
                {
                    RoomStatusHistoryBO.Instance.Insert(new RoomStatusHistoryModel
                    {
                        ObjectID = rsv.RoomId,
                        TableName = "Room",
                        ChangeDate = DateTime.Now,
                        OldValue = room.Rows[0]["HKStatusID"].ToString(),
                        NewValue = "2",
                        RoomNo = room.Rows[0]["RoomNo"].ToString(),
                        ComputerName = System.Net.Dns.GetHostName(),
                        UserName = userName ?? "",
                        Action = "Check Out"
                    });
                }
                catch { }
            }
        }

        private static List<FolioModel> GetCheckoutFolios(ReservationModel reservation)
        {
            var folios = PropertyUtils.ConvertToList<FolioModel>(
                FolioBO.Instance.FindByAttribute("ReservationID", reservation.ID));
            // Cached balances can survive a transfer or a room-sharer copy. Validate
            // the current ledger, including payments, before allowing checkout.
            var balances = DataTableHelper.ExecuteQuery(
                "SELECT ID, ISNULL(dbo.getBalanceOfFolio(ID,'VND'),0) AS VND, " +
                "ISNULL(dbo.getBalanceOfFolio(ID,'USD'),0) AS USD FROM Folio WHERE ReservationID=@id",
                new[] { new SqlParameter("@id", reservation.ID) });
            foreach (DataRow row in balances.Rows)
            {
                var folio = folios.First(f => f.ID == Convert.ToInt32(row["ID"]));
                folio.BalanceVND = Convert.ToDecimal(row["VND"]);
                folio.BalanceUSD = Convert.ToDecimal(row["USD"]);
            }
            reservation.BalanceVND = folios.Sum(f => f.BalanceVND);
            reservation.BalanceUSD = folios.Sum(f => f.BalanceUSD);
            return folios;
        }

        public ActionResult CheckOut(int userID, string userName, int reservationID)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                if (rsv == null || rsv.ID == 0)
                {
                    return Json(new { code = 1, msg = "Could not find Reservation" });
                }
                if (rsv.Status != 6)
                {
                    return Json(new { code = 1, msg = rsv.Status == 2 ? "This booking has already been checked out." : "Reservation status is not DUE OUT." });
                }
                List<FolioModel> folios = GetCheckoutFolios(rsv);
                if (rsv.BalanceVND != 0m || rsv.BalanceUSD != 0m)
                {
                    return Json(new { code = 1, msg = "Reservation has outstanding balance. Balance must be zero before check out." });
                }

                if (folios.Count > 0)
                {
                    for (int i = 0; i < folios.Count; i++)
                    {
                        if (folios[i].BalanceVND != 0m || folios[i].BalanceUSD != 0m)
                        {
                            return Json(new { code = 1, msg = "Folio not balanced. Balance must be zero before check out." });
                        }
                    }
                }
                rsv.Status = 2;
                ReservationBO.Instance.Update(rsv);
                CheckOutReleaseRoom(rsv, userID, userName);
                try
                {
                    ReservationUtil.IF_GO(rsv.ID, rsv.ProfileIndividualId, rsv.RoomNo ?? "", rsv.MainGuest);
                }
                catch { }

                #region thêm log activity log
                ActivityLogModel activityLog = new ActivityLogModel();
                activityLog.TableName = "Reservation";
                activityLog.ObjectID = rsv.ID;
                activityLog.UserID = userID;
                activityLog.UserName = userName;
                activityLog.ChangeDate = DateTime.Now;
                activityLog.Change = "Status";
                activityLog.OldValue = "DUE OUT";
                activityLog.NewValue = "CHECKED OUT";
                activityLog.Description = "";
                ActivityLogBO.Instance.Insert(activityLog);
                #endregion
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Check out was successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ Group Admin: Room Sharer
        [HttpPost]
        public ActionResult RoomSharer()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                int reservationID = int.Parse(Request.Form["rsvID"].ToString());
                ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                if (rsv == null || rsv.ID == 0)
                {
                    return Json(new { code = 1, msg = " Could not find Reservation" });

                }
                if (rsv.MainGuest == false)
                {
                    return Json(new { code = 1, msg = " This selected is not main guest reservation" });

                }
                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                ReservationModel rsvRoomSharer = (ReservationModel)rsv.Clone();
                foreach (var prop in typeof(ReservationModel).GetProperties())
                {
                    if (prop.CanWrite && prop.Name != "ID")
                    {
                        prop.SetValue(rsvRoomSharer, prop.GetValue(rsv));
                    }
                }
                long idRoomSharer = ReservationBO.Instance.Insert(rsvRoomSharer);
                ReservationModel rsvUpdate = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(idRoomSharer);
                rsvUpdate.ReservationNo = rsvUpdate.PinCode = rsvUpdate.ID.ToString();
                rsvUpdate.ReservationDate = businessDateModel[0].BusinessDate;
                rsvUpdate.NoOfAdult = rsvUpdate.NoOfChild = rsvUpdate.NoOfChild1 = rsvUpdate.NoOfChild2 = rsvUpdate.NoOfRoom = 0;
                rsvUpdate.DiscountAmount = rsvUpdate.DiscountRate = 0;
                rsvUpdate.PackageId = 0;
                rsvUpdate.Packages = "";
                rsvUpdate.MainGuest = false;
                rsvUpdate.RateCodeId = 0;
                rsvUpdate.Rate = rsvUpdate.RateAfterTax = rsvUpdate.TotalAmount = 0;
                rsvUpdate.RoutingToProfile = "";
                ReservationBO.Instance.Update(rsvUpdate);
                #region thêm log activity log
                ActivityLogModel activityLog = new ActivityLogModel();
                activityLog.TableName = "Reservation";
                activityLog.ObjectID = rsvUpdate.ID;
                activityLog.UserID = int.Parse(Request.Form["userID"].ToString());
                activityLog.UserName = Request.Form["userName"].ToString();
                activityLog.ChangeDate = DateTime.Now;
                activityLog.Change = "Insert";
                activityLog.OldValue = activityLog.NewValue = activityLog.Description = "";
                ActivityLogBO.Instance.Insert(activityLog);

                List<Dictionary<string, object>> reservations = new List<Dictionary<string, object>>();
                if (rsvUpdate.ConfirmationNo != "")
                {
                    DataTable reservationTable = _iGroupAdminService.spReservationSearchByConfirmationNo(rsvUpdate.ConfirmationNo);
                    reservations = reservationTable.AsEnumerable().Select(row =>
                        reservationTable.Columns.Cast<DataColumn>()
                            .ToDictionary(
                                column => column.ColumnName,
                                column => row[column] is DBNull ? null : row[column]
                            )
                    ).ToList();
                }
                #endregion
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Room Sharer was successfully", reservations = reservations });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ Group Admin: AutoRoomAssign
        [HttpGet]
        public async Task<IActionResult> SearchRoomAssign(string smoking, string floor, DateTime arrivalDate, DateTime departureDate,
            string confirmationNo, string roomTypeID, string hkStatus)
        {
            try
            {
                string hk = "";
                if (string.IsNullOrEmpty(hkStatus))
                {
                    hk = "";
                }
                else
                {
                    hk = string.Join("','", hkStatus.Split(','));
                }

                DataTable myData = _iReservationService.ReservationAutoRoomAssignment(1, "", "", smoking ?? "", floor ?? "", "", arrivalDate, departureDate,
                    hk, confirmationNo, roomTypeID, "");
                var result = (from d in myData.AsEnumerable()
                              select new
                              {
                                  RoomNo = d["RoomNo"].ToString(),
                                  RoomType = d["RoomType"].ToString(),
                                  HKStatus = d["HKStatus"].ToString(),
                                  FO = d["FO"].ToString(),
                                  HKStatusID = d["HKStatusID"].ToString(),
                                  RoomClass = d["RoomClass"].ToString(),
                                  Floor = d["Floor"].ToString(),
                                  BackToBack = d["back-to-back"].ToString(),
                                  Balcony = d["Balcony"].ToString(),
                                  Connecting = d["Connecting"].ToString(),

                                  Description = d["Description"].ToString(),
                                  RoomID = d["RoomID"].ToString(),
                                  RoomTypeID = d["RoomTypeID"].ToString(),
                                  ID = d["ID"].ToString(),

                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult AssignAutoRoom(List<int> listRsvID, List<string> listRoom)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                string roomSelected = "";
                // Check if listRsvID is empty
                if (listRsvID.Count < 1)
                {
                    return Json(new { code = 1, msg = "Must be at least 1 booking" });
                }
                if (listRoom.Count < 1)
                {
                    return Json(new { code = 1, msg = "Must be at least 1 room" });
                }
                // Check if listRoom has enough elements to match listRsvID
                if (listRoom.Count < listRsvID.Count)
                {
                    return Json(new { code = 1, msg = "Not enough room numbers provided for all bookings" });
                }

                for (int i = 0; i < listRsvID.Count; i++)
                {
                    ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(listRsvID[i]);
                    if (rsv != null)
                    {
                        rsv.RoomNo = listRoom[i];
                        RoomModel room = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindByAttribute("RoomNo", listRoom[i])).FirstOrDefault();
                        rsv.RoomId = room.ID;
                        RoomTypeModel roomType = (RoomTypeModel)RoomTypeBO.Instance.FindByPrimaryKey(room.RoomTypeID);
                        rsv.RoomType = roomType.Code;
                        rsv.RoomTypeId = roomType.ID;
                        ReservationBO.Instance.Update(rsv);
                        roomSelected += $"{listRoom[i]} - {roomType.Code} - {rsv.LastName} - Assign successfull \n";
                    }
                    else
                    {
                        // Handle case where reservation is not found
                        pt.RollBack();
                        return Json(new { code = 1, msg = $"Reservation with ID {listRsvID[i]} not found" });
                    }
                }

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Rooms assigned auto successfully", roomSelected = roomSelected });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ Rate Code Author
        [HttpGet]
        public async Task<IActionResult> SearchRateCodeAutho(int user, int rateCode)
        {
            try
            {
                List<UserRateCodePermissionModel> result = PropertyUtils.ConvertToList<UserRateCodePermissionModel>(UserRateCodePermissionBO.Instance.FindAll())
                    .Where(x => (user == 0 || x.UserID == user) && (rateCode == 0 || x.RateCodeID == rateCode))
                    .ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpPost]
        public ActionResult SaveRateCodeAuthor()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                if (int.Parse(Request.Form["userID"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Please choose user" });

                }
                if (int.Parse(Request.Form["rateCodeID"].ToString()) == 0)
                {
                    return Json(new { code = 1, msg = "Please choose rate code" });

                }
                List<UserRateCodePermissionModel> result = PropertyUtils.ConvertToList<UserRateCodePermissionModel>(UserRateCodePermissionBO.Instance.FindAll())
                .Where(x => x.UserID == int.Parse(Request.Form["userID"].ToString()) && x.RateCodeID == int.Parse(Request.Form["rateCodeID"].ToString()))
                .ToList();
                if (result.Count > 0)
                {
                    return Json(new { code = 1, msg = "User - Rate Code Permisson was invalid" });

                }
                UserRateCodePermissionModel model = new UserRateCodePermissionModel();
                model.UserID = int.Parse(Request.Form["userID"].ToString());
                UsersModel user = (UsersModel)UsersBO.Instance.FindByPrimaryKey(model.UserID);
                model.UserName = user.LoginName;
                model.RateCodeID = int.Parse(Request.Form["rateCodeID"].ToString());
                RateCodeModel rateCode = (RateCodeModel)RateCodeBO.Instance.FindByPrimaryKey(model.RateCodeID);
                model.RateCode = rateCode.RateCode;
                model.CreatedBy = model.UpdatedBy = Request.Form["userName"].ToString();
                model.CreatedDate = model.UpdatedDate = DateTime.Now;
                UserRateCodePermissionBO.Instance.Insert(model);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "User - Rate Code Permisson was created successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }


        [HttpPost]
        public ActionResult DeleteRateCodeAuthor()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();


                UserRateCodePermissionModel model = (UserRateCodePermissionModel)UserRateCodePermissionBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["id"].ToString()));
                if (model == null || model.ID == 0)
                {
                    return Json(new { code = 1, msg = "Can't not find User - Rate Code Permisson" });

                }
                UserRateCodePermissionBO.Instance.Delete(model.ID);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "User - Rate Code Permisson was deleted successfully" });

            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();

            }
        }
        #endregion

        #region DatVP __ Reservation: Confirmation letter
        [HttpGet]
        public async Task<IActionResult> ReadDoc(int id)
        {
            try
            {
                // Kiểm tra ID hợp lệ
                if (id <= 0)
                {
                    return Json(new { error = "Invalid ID." });
                }

                // Đường dẫn tệp gốc
                string filePath = Path.Combine(_environment.WebRootPath, "templates", "confirmation_letter.docx");

                // Kiểm tra sự tồn tại của tệp gốc
                if (!System.IO.File.Exists(filePath))
                {
                    return Json(new { error = $"The source file does not exist at: {filePath}" });
                }

                // Lấy thông tin reservation
                ReservationModel reservationModel = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(id);
                if (reservationModel == null)
                {
                    return Json(new { error = "No reservation was found with the supplied ID." });
                }
                ProfileModel profile = (ProfileModel)ProfileBO.Instance.FindByPrimaryKey(reservationModel.ProfileIndividualId);
                var printBranding = PrintBranding.Load(_configuration);
                // Tạo thư mục tạm nếu chưa tồn tại
                string tempFolder = Path.Combine(Path.GetTempPath(), "PMSH-confirmations");
                if (!Directory.Exists(tempFolder))
                {
                    Directory.CreateDirectory(tempFolder);
                }

                // Tạo tên tệp tạm duy nhất
                string tempFileName = $"confirmation_letter_{Guid.NewGuid()}.docx";
                string tempFilePath = Path.Combine(tempFolder, tempFileName);

                // Sao chép tệp gốc sang tệp tạm
                try
                {
                    System.IO.File.Copy(filePath, tempFilePath, true);
                }
                catch (IOException ex)
                {
                    return Json(new { error = $"Error copying the file: {ex.Message}" });
                }

                // Hạn thanh toán: Due Date sớm nhất của Deposit Request còn chưa trả đủ; không có thì để trống
                DateTime? dueDate = PropertyUtils.ConvertToList<DepositRsqModel>(DepositRsqBO.Instance.FindByAttribute("ReservationID", id))
                    .Where(x => x.Amount > 0 && x.Amount > x.PaidAmount)
                    .OrderBy(x => x.DueDate)
                    .Select(x => (DateTime?)x.DueDate)
                    .FirstOrDefault();

                // Tạo từ điển các placeholder và giá trị thay thế
                var replacements = new Dictionary<string, string>
                {
                    { "«Export.Company»", profile.Company ?? "" },
                    { "«Export.LastName»", reservationModel.LastName ?? "" },
                    { "«Export.SystemDate»", DateTime.Now.ToString() },
                    { "«Export.HandPhone»", profile.HandPhone ?? "" },
                    { "«Export.Email»", profile.Email ?? "" },

                    { "«Export.DueDate»", dueDate?.ToString("dd/MM/yyyy", System.Globalization.CultureInfo.InvariantCulture) ?? new string(' ', 12) },
                    { "«Export.ConfirmationNo»", reservationModel.ConfirmationNo ?? "" },
                    { "«Export.RoomType»", reservationModel.RoomType ?? "" },
                    { "«Export.ArrivalDate»", reservationModel.ArrivalDate.ToString("dd/MM/yyyy") ?? "" },
                    { "«Export.DepartureDate»", reservationModel.DepartureDate.ToString("dd/MM/yyyy") ?? "" },
                    { "«Export.RateNet»", reservationModel.RateAfterTax.ToString("0", System.Globalization.CultureInfo.InvariantCulture) } // số liền, không có dấu . ,

                };

                // Thay thế các placeholder trong tài liệu
                try
                {
                    // Cột số bằng 0 thì không hiển thị
                    if (Math.Round(reservationModel.RateAfterTax) == 0)
                    {
                        RemoveWordTableColumn(tempFilePath, "«Export.RateNet»");
                    }
                    ReplacePlaceholdersInWordDocument(tempFilePath, replacements);
                    Reservation.Commons.Helpers.ConfirmationLetterBranding.Apply(tempFilePath,
                        printBranding, PrintBranding.LogoPath(_environment.WebRootPath));
                }
                catch (Exception ex)
                {
                    try { System.IO.File.Delete(tempFilePath); } catch (IOException) { }
                    return Json(new { error = $"Error replacing text: {ex.Message}" });
                }

                // Đọc tệp đã chỉnh sửa vào luồng
                byte[] fileBytes;
                try
                {
                    fileBytes = System.IO.File.ReadAllBytes(tempFilePath);
                }
                catch (Exception ex)
                {
                    return Json(new { error = $"Error reading the temporary file: {ex.Message}" });
                }
                finally
                {
                    // Xóa tệp tạm
                    try
                    {
                        if (System.IO.File.Exists(tempFilePath))
                        {
                            System.IO.File.Delete(tempFilePath);
                        }
                    }
                    catch (Exception ex)
                    {
                        Console.WriteLine($"Error deleting the temporary file: {ex.Message}");
                    }
                }
                // Trả về tệp dưới dạng tải xuống
                return File(fileBytes, "application/vnd.openxmlformats-officedocument.wordprocessingml.document", $"confirmation_letter_{id}.docx");
            }
            catch (Exception ex)
            {
                return Json(new { error = $"Processing error: {ex.Message}" });
            }
        }

        // Xóa cả cột (tiêu đề + dữ liệu) của bảng chứa placeholder, chia lại độ rộng cho các cột còn lại
        private void RemoveWordTableColumn(string filePath, string placeholder)
        {
            using (WordprocessingDocument wordDoc = WordprocessingDocument.Open(filePath, true))
            {
                var body = wordDoc.MainDocumentPart.Document.Body;
                var cell = body.Descendants<DocumentFormat.OpenXml.Wordprocessing.TableCell>()
                    .FirstOrDefault(c => c.InnerText.Contains(placeholder));
                if (cell == null) return;

                var row = (DocumentFormat.OpenXml.Wordprocessing.TableRow)cell.Parent;
                var table = (DocumentFormat.OpenXml.Wordprocessing.Table)row.Parent;
                int index = row.Elements<DocumentFormat.OpenXml.Wordprocessing.TableCell>().ToList().IndexOf(cell);

                var columns = table.GetFirstChild<DocumentFormat.OpenXml.Wordprocessing.TableGrid>()
                    .Elements<DocumentFormat.OpenXml.Wordprocessing.GridColumn>().ToList();
                int total = columns.Sum(c => int.Parse(c.Width.Value));
                int remain = total - int.Parse(columns[index].Width.Value);
                columns[index].Remove();
                columns.RemoveAt(index);
                var widths = columns.Select(c => int.Parse(c.Width.Value) * total / remain).ToList();
                for (int i = 0; i < columns.Count; i++) columns[i].Width = widths[i].ToString();

                foreach (var tableRow in table.Elements<DocumentFormat.OpenXml.Wordprocessing.TableRow>())
                {
                    var cells = tableRow.Elements<DocumentFormat.OpenXml.Wordprocessing.TableCell>().ToList();
                    if (index >= cells.Count) continue;
                    cells[index].Remove();
                    cells.RemoveAt(index);
                    for (int i = 0; i < cells.Count && i < widths.Count; i++)
                    {
                        var cellWidth = cells[i].TableCellProperties?.TableCellWidth;
                        if (cellWidth != null) cellWidth.Width = widths[i].ToString();
                    }
                }

                wordDoc.MainDocumentPart.Document.Save();
            }
        }

        private void ReplacePlaceholdersInWordDocument(string filePath, Dictionary<string, string> replacements)
        {
            try
            {
                // Mở tài liệu Word
                using (WordprocessingDocument wordDoc = WordprocessingDocument.Open(filePath, true))
                {
                    // Duyệt qua tất cả các phần tử văn bản trong tài liệu
                    foreach (var text in wordDoc.MainDocumentPart.Document.Descendants<Text>())
                    {
                        string currentText = text.Text;
                        bool modified = false;

                        // Thay thế từng placeholder
                        foreach (var replacement in replacements)
                        {
                            if (currentText.Contains(replacement.Key))
                            {
                                currentText = currentText.Replace(replacement.Key, replacement.Value);
                                modified = true;
                            }
                        }

                        // Cập nhật văn bản nếu có thay đổi
                        if (modified)
                        {
                            text.Text = currentText;
                        }
                    }

                    // Lưu thay đổi
                    wordDoc.MainDocumentPart.Document.Save();
                }
            }
            catch (Exception ex)
            {
                throw new Exception($"Error replacing text in the document: {ex.Message}");
            }
        }
        #endregion

        #region DatVP __ Reservation: Room Move
        [HttpPost]
        public ActionResult RoomMove()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();

                ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["rsvID"].ToString()));
                if (rsv == null || rsv.ID == 0)
                {
                    return Json(new { code = 1, msg = " Could not find Reservation" });
                }
                if (string.IsNullOrEmpty(Request.Form["reason"].ToString()) || Request.Form["reason"].ToString() == "0")
                {
                    return Json(new { code = 1, msg = " Please choose reason" });
                }
                if (string.IsNullOrEmpty(Request.Form["moveRoomMove"].ToString()))
                {
                    return Json(new { code = 1, msg = " Please choose new room" });
                }

                RoomModel roomCurrent = (RoomModel)RoomBO.Instance.FindByPrimaryKey(rsv.RoomId);
                if (roomCurrent == null || roomCurrent.ID == 0)
                {
                    return Json(new { code = 1, msg = " Could not find current room" });
                }
                var roomNew = PropertyUtils.ConvertToList<RoomModel>(RoomBO.Instance.FindByAttribute("RoomNo", Request.Form["moveRoomMove"].ToString()));
                if (roomNew.Count < 1)
                {
                    return Json(new { code = 1, msg = " Could not find new room" });
                }
                if (roomCurrent.ID == roomNew[0].ID)
                {
                    return Json(new { code = 1, msg = " Room was choosen to move have not to equal room current" });

                }
                ReasonModel reason = (ReasonModel)ReasonBO.Instance.FindByPrimaryKey(int.Parse(Request.Form["reason"].ToString()));
                if (reason == null || reason.ID == 0)
                {
                    return Json(new { code = 1, msg = " Could not find reason" });
                }

                #region Phòng mới đang có / sẽ có booking khác (không phải room sharer) trong thời gian ở → chặn
                DateTime moveFrom = DateTime.TryParse(Request.Form["moveDate"].ToString(), out DateTime mvd) ? mvd.Date : rsv.ArrivalDate.Date;
                if (moveFrom < rsv.ArrivalDate.Date) moveFrom = rsv.ArrivalDate.Date;
                DataTable dtBusy = pt.Select(
                    "SELECT TOP 1 ConfirmationNo, Status FROM dbo.Reservation WITH (NOLOCK) " +
                    "WHERE RoomID = " + roomNew[0].ID + " AND ID <> " + rsv.ID + " AND ShareRoom <> " + rsv.ShareRoom + " " +
                    "AND (Status IN (1,6) OR (Status IN (0,5) AND ArrivalDate < '" + rsv.DepartureDate.ToString("yyyy/MM/dd") + "' " +
                    "AND DepartureDate > '" + moveFrom.ToString("yyyy/MM/dd") + "'))");
                if (dtBusy.Rows.Count > 0)
                {
                    string inHouse = dtBusy.Rows[0]["Status"].ToString() is "1" or "6" ? "occupied by" : "assigned to";
                    return Json(new { code = 1, msg = " Room " + roomNew[0].RoomNo + " is " + inHouse + " Conf.No " + dtBusy.Rows[0]["ConfirmationNo"] + ". Please choose another room or use Share." });
                }
                #endregion
                if (rsv.Status != 1 && rsv.Status != 6)
                    return Json(new { code = 1, msg = "Please select a checked-in reservation." });

                // Limit legacy share groups to guests in the same confirmation and current room.
                var group = new List<ReservationModel> { rsv };
                if (rsv.ShareRoom > 0)
                {
                    var members = pt.FindByExpression("Reservation", new Expression("ShareRoom", rsv.ShareRoom, "="));
                    foreach (ReservationModel member in members)
                    {
                        if (member.ID != rsv.ID && member.ConfirmationNo == rsv.ConfirmationNo
                            && member.RoomId == roomCurrent.ID
                            && (member.Status == 0 || member.Status == 5 || member.Status == 1 || member.Status == 6))
                            group.Add(member);
                    }
                }
                int moveUserID = int.Parse(Request.Form["userID"].ToString());
                DateTime movedAt = DateTime.Now;
                foreach (var member in group)
                {
                    pt.Insert(new RoomMoveModel
                    {
                        ReservationID = member.ID,
                        FromRoomID = roomCurrent.ID,
                        FromStatus = roomCurrent.HKStatusID,
                        ToRoomID = roomNew[0].ID,
                        ToStatus = roomNew[0].HKStatusID,
                        MoveDate = moveFrom,
                        Reason = reason.Description,
                        CreateDate = movedAt,
                        UpdateDate = movedAt,
                        UserInsertID = moveUserID,
                        UserUpdateID = moveUserID
                    });
                    member.RoomId = roomNew[0].ID;
                    member.RoomNo = roomNew[0].RoomNo;
                    member.UserUpdateId = moveUserID;
                    member.UpdateDate = movedAt;
                    pt.Update(member);
                    pt.UpdateCommand("UPDATE ReservationRate SET RoomID = " + roomNew[0].ID
                        + ", RoomNo = N'" + roomNew[0].RoomNo.Replace("'", "''")
                        + "', UserUpdateID = " + moveUserID
                        + ", UpdateDate = GETDATE() WHERE ReservationID = " + member.ID
                        + " AND RateDate >= '" + moveFrom.ToString("yyyyMMdd") + "'");
                    pt.Insert(new ActivityLogModel
                    {
                        TableName = "Reservation",
                        ObjectID = member.ID,
                        UserID = moveUserID,
                        UserName = Request.Form["userName"].ToString(),
                        ChangeDate = movedAt,
                        Change = "Room Move",
                        OldValue = roomCurrent.RoomNo,
                        NewValue = roomNew[0].RoomNo,
                        Description = "Room Move: " + roomCurrent.RoomNo + " -> " + roomNew[0].RoomNo
                            + "; Reason: " + reason.Description
                    });
                }
                pt.UpdateCommand(RoomMoveRoomStatus.BuildUpdateSql(roomCurrent.ID, roomNew[0].ID, moveUserID));
                var updatedSourceRoom = (RoomModel)pt.FindByPK("Room", roomCurrent.ID);
                if (updatedSourceRoom.HKStatusID != roomCurrent.HKStatusID)
                {
                    pt.Insert(new RoomStatusHistoryModel
                    {
                        ObjectID = roomCurrent.ID,
                        TableName = "Room",
                        UserName = Request.Form["userName"].ToString(),
                        ChangeDate = movedAt,
                        OldValue = roomCurrent.HKStatusID.ToString(),
                        NewValue = updatedSourceRoom.HKStatusID.ToString(),
                        Action = "Room Move",
                        RoomNo = roomCurrent.RoomNo,
                        ComputerName = Environment.MachineName
                    });
                }
                ReservationBO.UpdateReservationStatus(pt, roomCurrent.ID);
                ReservationBO.UpdateReservationStatus(pt, roomNew[0].ID);
                pt.CommitTransaction();
                foreach (var member in group)
                {
                    try
                    {
                        ReservationUtil.IF_RR(member.ID, roomNew[0].RoomNo, roomCurrent.RoomNo,
                            member.ProfileIndividualId, member.MainGuest);
                    }
                    catch { }
                }

                return Json(new { code = 0, msg = "Room Move was successfully" });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ Reservation: Reservation Item Inventory
        [HttpGet]
        public async Task<IActionResult> GetReservationItemByResevationID(int reservationID)
        {
            try
            {
                List<ReservationItemInventoryModel> result = PropertyUtils.ConvertToList<ReservationItemInventoryModel>(
                    ReservationItemInventoryBO.Instance.FindByAttribute("ReservationID", reservationID));

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        #endregion

        #region  Nam_Packages Tuan_Renew
        [HttpGet]
        public IActionResult GetPackageByReservationID(
            DateTime? beginDate,
            DateTime? endDate,
            int type = 0,
            int reservationID = 0,
            int packageID = 0,
            int rateCodeID = 0)
        {
            try
            {
                if (reservationID <= 0)
                    return Json(new { success = false, message = "ReservationID is required" });

                var businessDates = PropertyUtils
                    .ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                if (businessDates == null || businessDates.Count == 0)
                    return Json(new { success = false, message = "Business date not available" });

                var businessDate = businessDates[0].BusinessDate;
                beginDate ??= businessDate;
                endDate ??= businessDate;
                /* ========= PHASE 0 : type = 0 ========= */

                if (type == 0)
                {
                    var phase0 = _iReservationService.SearchReservationPackages(reservationID, packageID, type, beginDate.Value, endDate.Value, rateCodeID);
                    if (phase0 == null || phase0.Rows.Count == 0)
                        return Json(new { success = true, message = "No packages detail found for this reservation package." });

                    var phaseResult = phase0.AsEnumerable()
                        .Select(r => phase0.Columns.Cast<DataColumn>()
                            .ToDictionary(
                                c => c.ColumnName,
                                c => r[c] == DBNull.Value ? null : r[c]
                            ))
                        .ToList();
                    return Json(new
                    {
                        success = true,
                        detailsPackage = phaseResult
                    });

                }

                /* ========= PHASE 1 : type = 1 ========= */
                var phase1 = _iReservationService.SearchReservationPackages(
                    reservationID,
                    packageID,
                    type: 1,
                    beginDate.Value,
                    endDate.Value,
                    rateCodeID
                );

                if (phase1 == null || phase1.Rows.Count == 0)
                {
                    var direct = _iReservationService.GetReservationPackagesByReservationId(reservationID);
                    if (direct != null && direct.Count > 0)
                    {
                        return Json(new
                        {
                            success = true,
                            summary = new List<Dictionary<string, object?>>(),
                            details = direct
                        });
                    }
                    return Json(new { success = true, message = "No packages found for this reservation." });
                }

                var phase1Result = phase1.AsEnumerable()
                    .Select(r => phase1.Columns.Cast<DataColumn>()
                        .ToDictionary(
                            c => c.ColumnName,
                            c => r[c] == DBNull.Value ? null : r[c]
                        ))
                    .ToList();

                /* ========= PHASE 2 : type = 2 (FLAT) ========= */

                var phase2Results = new List<ReservationPackageSummary>();

                foreach (DataRow row in phase1.Rows)
                {
                    int packageId = 0;
                    if (row.Table.Columns.Contains("ID") && row["ID"] != DBNull.Value)
                        packageId = Convert.ToInt32(row["ID"]);
                    else if (row.Table.Columns.Contains("PackageID") && row["PackageID"] != DBNull.Value)
                        packageId = Convert.ToInt32(row["PackageID"]);

                    if (packageId <= 0)
                        continue;

                    DateTime rowBeginDate = beginDate.Value;
                    if (row.Table.Columns.Contains("Begin Date") && row["Begin Date"] != DBNull.Value)
                        rowBeginDate = Convert.ToDateTime(row["Begin Date"]);
                    else if (row.Table.Columns.Contains("BeginDate") && row["BeginDate"] != DBNull.Value)
                        rowBeginDate = Convert.ToDateTime(row["BeginDate"]);

                    DateTime rowEndDate = endDate.Value;
                    if (row.Table.Columns.Contains("End Date") && row["End Date"] != DBNull.Value)
                        rowEndDate = Convert.ToDateTime(row["End Date"]);
                    else if (row.Table.Columns.Contains("EndDate") && row["EndDate"] != DBNull.Value)
                        rowEndDate = Convert.ToDateTime(row["EndDate"]);

                    // Client thường không gửi rateCodeID → 0 làm phase2 không khớp; lấy từ dòng phase1 nếu có
                    int effectiveRateCodeId = rateCodeID;
                    if (effectiveRateCodeId <= 0)
                    {
                        foreach (var col in new[] { "RateCodeID", "Rate Code ID", "RateCode Id" })
                        {
                            if (row.Table.Columns.Contains(col) && row[col] != DBNull.Value)
                            {
                                effectiveRateCodeId = Convert.ToInt32(row[col]);
                                break;
                            }
                        }
                    }

                    var items = _iReservationService.GetReservationPackagePhase2(
                        reservationID,
                        packageId,
                        rowBeginDate,
                        rowEndDate,
                        effectiveRateCodeId
                    );

                    if (items != null && items.Count > 0)
                        phase2Results.AddRange(items);
                }
                if (phase2Results.Count == 0)
                {
                    var direct = _iReservationService.GetReservationPackagesByReservationId(reservationID);
                    if (direct != null && direct.Count > 0)
                        phase2Results = direct;
                }
                return Json(new
                {
                    success = true,
                    summary = phase1Result,
                    details = phase2Results
                });
            }
            catch (Exception ex)
            {
                return StatusCode(500, ex.Message);
            }
        }



        #endregion

        //#region Nam__Group Admin: CheckinGroup
        //[HttpPost]
        //public ActionResult CheckinGroup()
        //{
        //    ProcessTransactions pt = new ProcessTransactions();
        //    try
        //    {
        //        pt.OpenConnection();
        //        pt.BeginTransaction();
        //        int _RoomID = int.Parse(Request.Form["rsvID"].ToString());
        //        int reservationID = int.Parse(Request.Form["roomID"].ToString());
        //        int shareRoom = int.Parse(Request.Form["shareRoom"].ToString());
        //        int isPseudo = int.Parse(Request.Form["isPseudo"].ToString());
        //        int _Status = int.Parse(Request.Form["reservationStatus"].ToString());
        //        int _NoOfRoom = int.Parse(Request.Form["noOfRoom"].ToString());
        //        int userID = int.Parse(Request.Form["userID"].ToString());
        //        DateTime  arivalDate = DateTime.Parse(Request.Form["arivalDate"].ToString());
        //        string mg = Request.Form["mg"].ToString(); // Lấy giá trị mg từ form
        //        List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
        //        if (reservationID > 0)
        //        {
        //            bool _MainGuest = false;

        //            if (mg.Equals("X", StringComparison.OrdinalIgnoreCase))
        //                _MainGuest = true;
        //            else
        //                _MainGuest = false;

        //            #region 1.CI MG trước
        //            if (_MainGuest == false && ReservationBO.CheckCheckIn(shareRoom) == 1)
        //            {
        //                return Json(new { code = 1, msg = "Main guest must be check in before Room sharer." });

        //            }
        //            #endregion

        //            #region 2.Kiểm tra thông tin Alert nếu có
        //            ArrayList arrAlert = ReservationBO.GetReservationAlerts(reservationID);
        //            if (arrAlert.Count > 0)
        //            {
        //                for (int i = 0; i < arrAlert.Count; i++)
        //                {
        //                    if (((ReservationAlertsModel)arrAlert[i]).Area == "Check-In")
        //                    {
        //                        //frmReservationAlertDisplay objRAS = new frmReservationAlertDisplay();
        //                        //objRAS.ReservationAlertID = ((ReservationAlertsModel)arrAlert[i]).ID;
        //                        //objRAS.ShowDialog();
        //                    }
        //                }
        //            }
        //            #endregion

        //            #region 3.Kiểm tra nếu ngày đến = BusinessDate thì cho CI - Khách đã CI không cho CI nữa
        //            int a = TextUtils.CompareDate(businessDateModel[0].BusinessDate, arivalDate);
        //            if (a != 0)
        //            {
        //                return Json(new { code = 1, msg = "Arrival Date must be equal Business Date" });
        //            }
        //            //Khách đã CI không ch2o CI nữa
        //            if (_Status == 1 || _Status == 2 || _Status == 3 || _Status == 4 || _Status == 6 || _Status == 7)
        //            {
        //                return Json(new { code = 1, msg = "This room checked in, checked out or cancelled. Not check in" });

        //            }
        //            #endregion

        //            #region 4.Trường hợp chưa có số phòng Ass trước CI sau
        //            if (_MainGuest == true && _RoomID == 0)
        //            {
        //                if (_NoOfRoom == 1)
        //                {
        //                    ReservationModel mOR = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
        //                    //frmRoomAvailableSearch objR = new frmRoomAvailableSearch(true);
        //                    //objR.RoomTypeID = mOR.RoomTypeID;
        //                    //objR.ArrivalDate = mOR.ArrivalDate;
        //                    //objR.DepartureDate = mOR.DepartureDate;
        //                    //objR.RateCodeID = mOR.RateCodeID;
        //                    //objR.ShowDialog();
        //                    if (mOR.RoomId > 0)
        //                    {
        //                        //Assign phòng
        //                        ReservationBO.RoomAssignment(mOR, reservationID, mOR.RoomId, userID, shareRoom == 1);
        //                        //Clear biến nhớ
        //                        mOR = null;
        //                        //Gan gia tri
        //                        _RoomID = mOR.RoomId;
        //                    }
        //                }
        //                else
        //                {
        //                    return Json(new { code = 1, msg = "Split first reservation. Please!" });


        //                }
        //            }
        //            #endregion

        //            #region 5.Trường hợp đã có số phòng
        //            //Chỉ check trạng thái phòng đối với MG
        //            if (_MainGuest == true && _RoomID > 0)
        //            {
        //                //Nếu phòng bẩn không cho CI. Chỉ có phòng sạch mới cho CI
        //                if (ReservationBO.GetFOStatus(_RoomID) == 0 && (ReservationBO.GetHKStatusID(_RoomID) == 4 || isPseudo == 1))
        //                {
        //                    //Hỏi trước khi CI
        //                    if (MessageBox.Show("Are you sure you want to check in this Room?", SQLCommands.Caption_confirm, MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
        //                    {
        //                        ClassReservation.CreateCheckIn(ReservationID, _RoomID, _NoOfRoom, UserID, 0);

        //                        #region Update lại trạng thái CurrResvStatus trong bảng Room
        //                        if (_RoomID > 0)
        //                            ClassReservation.UpdateReservationStatus(null, _RoomID);
        //                        #endregion

        //                        #region Open, close phone - Bỏ đi
        //                        //if (_MainGuest == true)
        //                        //{
        //                        //    TelephoneSwitchBO.insertToTelephoneSwitch(grvGrid.GetRowCellValue(grvGrid.FocusedRowHandle, "RoomNo").ToString(), grvGrid.GetRowCellValue(grvGrid.FocusedRowHandle, "GuestName").ToString(), true, _SysDate);
        //                        //}
        //                        #endregion

        //                        LoadInfoSearch();
        //                        //Focus con trỏ chuột tại dòng đã select khi load lai dữ liệu
        //                        if (grvGrid.RowCount > 0)
        //                        {
        //                            if (CurrenRowIndex >= grvGrid.RowCount)
        //                                CurrenRowIndex = 0;
        //                            grvGrid.FocusedRowHandle = CurrenRowIndex;
        //                        }
        //                    }
        //                }
        //                // Hiển thị thông báo nếu ko CI được
        //                else
        //                {
        //                    if (ClassReservation.GetFOStatus(_RoomID) == 1)
        //                        MessageBox.Show("Room is Occupied. Not Check In", TextUtils.Caption_Message);
        //                    else if (ClassReservation.GetHKStatusID(_RoomID) == 1)
        //                        MessageBox.Show("Room is Clean Non-checked. Not Check In", TextUtils.Caption_Message);
        //                    else if (ClassReservation.GetHKStatusID(_RoomID) == 2)
        //                        MessageBox.Show("Room is Dirty. Not Check In", TextUtils.Caption_Message);
        //                    else if (ClassReservation.GetHKStatusID(_RoomID) == 3)
        //                        MessageBox.Show("Room is Pickup. Not Check In", TextUtils.Caption_Message);
        //                    else if (ClassReservation.GetHKStatusID(_RoomID) == 5)
        //                        MessageBox.Show("Room is Out Of Order. Not Check In", TextUtils.Caption_Message);
        //                    else if (ClassReservation.GetHKStatusID(_RoomID) == 6)
        //                        //if(Global.HotelID!=2) //FLC OOS vẫn cho checkin
        //                        MessageBox.Show("Room is Out Of Service. Not Check In", TextUtils.Caption_Message);
        //                }
        //            }
        //            //Đối với RS không cần check trạng thái phòng
        //            else if (_MainGuest == false && _RoomID > 0)
        //            {
        //                //Hỏi trước khi CI
        //                if (MessageBox.Show("Are you sure you want to check in this Room?", SQLCommands.Caption_confirm, MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes)
        //                {
        //                    ClassReservation.CreateCheckIn(ReservationID, _RoomID, _NoOfRoom, UserID, 0);
        //                    LoadInfoSearch();
        //                    //Focus con trỏ chuột tại dòng đã select khi load lai dữ liệu
        //                    if (grvGrid.RowCount > 0)
        //                    {
        //                        if (CurrenRowIndex >= grvGrid.RowCount)
        //                            CurrenRowIndex = 0;
        //                        grvGrid.FocusedRowHandle = CurrenRowIndex;
        //                    }
        //                }
        //            }
        //            #endregion


        //        }
        //        ReservationModel rsv = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);

        //        pt.CommitTransaction();
        //        return Json(new { code = 0, msg = "Room Sharer was successfully" });
        //    }
        //    catch (Exception ex)
        //    {
        //        pt.RollBack();
        //        return Json(new { code = 1, msg = ex.Message });
        //    }
        //    finally
        //    {
        //        pt.CloseConnection();
        //    }
        //}

        //#endregion

        #region Reservation Package: New / Edit / Delete (WinForm frmReservationPackage + frmReservationPackageScreen)
        private static DateTime PkgBusinessDate()
        {
            try
            {
                var bd = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                if (bd.Count > 0) return bd[0].BusinessDate.Date;
            }
            catch { }
            return DateTime.Today;
        }

        // Tiền tệ dùng để chọn package (WinForm frmReservationPackage.LoadInfoSearch: theo booking, có package VND thì VND)
        private static string PkgCurrency(ReservationModel mR)
        {
            string cur = mR?.CurrencyId ?? "";
            DataTable dt = TextUtils.Select("SELECT TOP 1 1 FROM dbo.ReservationPackage WITH (NOLOCK) WHERE ReservationID = " + mR.ID + " AND CurrencyID = 'VND'");
            if (dt.Rows.Count > 0) cur = "VND";
            return string.IsNullOrEmpty(cur) ? "VND" : cur;
        }

        private static DataTable PkgScreen(DateTime begin, DateTime end, int packageID, ProcessTransactions pt = null)
        {
            var ps = new[]
            {
                new SqlParameter("@ArrivalDate", begin),
                new SqlParameter("@DepartureDate", end),
                new SqlParameter("@PackageID", packageID)
            };
            return pt != null ? pt.getTable("spReservationPackageScreen", "dtRPC", ps) : TextUtils.getTable("spReservationPackageScreen", ps);
        }

        private static void PkgActivityLog(int reservationID, int userID, string userName, string change, string oldValue, string newValue)
        {
            try
            {
                ActivityLogBO.Instance.Insert(new ActivityLogModel
                {
                    TableName = "Reservation",
                    ObjectID = reservationID,
                    UserID = userID,
                    UserName = userName ?? "",
                    ChangeDate = DateTime.Now,
                    Change = change,
                    OldValue = oldValue ?? "",
                    NewValue = newValue ?? "",
                    Description = "Package"
                });
            }
            catch { }
        }

        // WinForm ClassReservation.UpdatePackageToReservation: ghi danh sách mã package vào Reservation.Packages; hết package thì tắt nút PackageOption
        private static void PkgUpdatePackagesColumn(int reservationID, ProcessTransactions pt)
        {
            DataTable dtRP = pt.Select("SELECT b.Code FROM ReservationPackage a WITH (NOLOCK), Package b WITH (NOLOCK) " +
                                       "WHERE a.PackageID = b.ID AND a.ReservationID = " + reservationID + " GROUP BY b.Code");
            string codes = string.Join(",", dtRP.AsEnumerable().Select(r => r["Code"].ToString()));
            if (codes.Length > 80) codes = codes.Substring(0, 80);   // cột Packages nvarchar(80)
            pt.UpdateCommand("UPDATE dbo.Reservation SET Packages = N'" + codes.Replace("'", "''") + "' WHERE ID = " + reservationID);
            if (codes == "")
                pt.UpdateCommand("UPDATE dbo.ReservationOptions SET PackageOption = 0 WHERE ReservationID = " + reservationID);
        }

        // WinForm: booking chưa CI (Status 0/5) có Deposit Request (DepositUtils._CheckDepositRequest) → hỏi có sửa deposit request không
        private static bool PkgAskDeposit(ReservationModel mR)
        {
            if (mR.Status != 0 && mR.Status != 5) return false;
            DataTable dt = TextUtils.Select("SELECT TOP 1 a.ID FROM dbo.DepositRsq a WITH (NOLOCK) WHERE a.RequestType = 1 AND a.ReservationID = " + mR.ID);
            return dt.Rows.Count > 0;
        }

        // Các bước tính lại sau khi thêm / sửa / xoá package (WinForm GeneralInserUpdate / btnDelete_Click)
        private static void PkgRecalculate(ReservationModel mR, int userID, bool isDelete, ProcessTransactions pt)
        {
            pt.DeleteByAttribute("ReservationAmountByCurrency", "ReservationID", mR.ID.ToString());
            ReservationBO.GetAmountByCurrency(mR.ID, userID, pt);
            ReservationUtil.CreateReservationGroup(mR.ID, mR.ConfirmationNo, userID, "", pt);
            PkgUpdatePackagesColumn(mR.ID, pt);
            ReservationUtil.ProcessMeal(pt, mR, isDelete);
            ReservationUtil.IF_Process_SMC(mR, pt);
        }

        /// <summary>Danh sách package đang Active để chọn (WinForm frmGenSearch "Package", Active = 1)</summary>
        [HttpGet]
        public IActionResult SearchActivePackage()
        {
            try
            {
                DataTable dt = TextUtils.Select("SELECT ID, Code, Description FROM dbo.Package WITH (NOLOCK) WHERE Active = 1 ORDER BY Code");
                return Json(dt.AsEnumerable().Select(r => new { id = Convert.ToInt32(r["ID"]), code = r["Code"].ToString(), description = r["Description"].ToString() }).ToList());
            }
            catch (Exception ex) { return Json(new { error = ex.Message }); }
        }

        /// <summary>Thông tin form Add/Edit Package khi mở (WinForm frmReservationPackageScreen_Load)</summary>
        [HttpGet]
        public IActionResult GetReservationPackageScreen(int reservationID, int packageID = 0, int rateCodeID = 0, DateTime? beginDate = null, DateTime? endDate = null)
        {
            try
            {
                if (!(ReservationBO.Instance.FindByPrimaryKey(reservationID) is ReservationModel mR) || mR.ID == 0)
                    return Json(new { code = 1, msg = "Reservation not found" });
                var result = new Dictionary<string, object>
                {
                    ["status"] = mR.Status,
                    ["arrival"] = mR.ArrivalDate.ToString("yyyy-MM-dd"),
                    ["departure"] = mR.DepartureDate.ToString("yyyy-MM-dd"),
                    ["businessDate"] = PkgBusinessDate().ToString("yyyy-MM-dd"),
                    ["currency"] = PkgCurrency(mR)
                };
                if (packageID > 0 && beginDate.HasValue && endDate.HasValue)
                {
                    DataTable dt = TextUtils.Select("SELECT TOP 1 PostingRhythmID, Quantity FROM ReservationPackage WITH (NOLOCK) " +
                        "WHERE ReservationID = " + reservationID + " AND PackageID = " + packageID + " AND RateCodeID = " + rateCodeID + " " +
                        "AND DATEDIFF(day,BeginDate,'" + beginDate.Value.ToString("yyyy/MM/dd") + "') = 0 " +
                        "AND DATEDIFF(day,EndDate,'" + endDate.Value.ToString("yyyy/MM/dd") + "') = 0");
                    if (dt.Rows.Count == 0) return Json(new { code = 1, msg = "Package not found" });
                    int rhythmID = dt.Rows[0]["PostingRhythmID"] == DBNull.Value ? 0 : Convert.ToInt32(dt.Rows[0]["PostingRhythmID"]);
                    string rhythm = "";
                    if (rhythmID > 0)
                    {
                        DataTable dtR = TextUtils.Select("SELECT Name FROM dbo.RhythmPosting WITH (NOLOCK) WHERE ID = " + rhythmID);
                        if (dtR.Rows.Count > 0) rhythm = dtR.Rows[0]["Name"].ToString();
                    }
                    DataTable dtP = TextUtils.Select("SELECT Code FROM dbo.Package WITH (NOLOCK) WHERE ID = " + packageID);
                    result["packageCode"] = dtP.Rows.Count > 0 ? dtP.Rows[0]["Code"].ToString() : "";
                    result["postingRhythm"] = rhythm;
                    result["quantity"] = dt.Rows[0]["Quantity"];
                    // Gói do Rate Code tạo → hỏi trước khi sửa (WinForm ClassReservation._CheckPck_RC)
                    DataTable dtRC = TextUtils.Select("SELECT TOP 1 ID FROM dbo.ReservationPackage WITH (NOLOCK) WHERE RateCodeID > 0 AND PackageID = " + packageID + " AND ReservationID = " + reservationID);
                    result["createdByRateCode"] = dtRC.Rows.Count > 0;
                }
                result["code"] = 0;
                return Json(result);
            }
            catch (Exception ex) { return Json(new { code = 1, msg = ex.Message }); }
        }

        /// <summary>Chọn package trên form (WinForm btnPackage_Click)</summary>
        [HttpGet]
        public IActionResult PickReservationPackage(int reservationID, int packageID, DateTime beginDate, DateTime endDate)
        {
            try
            {
                if (!(ReservationBO.Instance.FindByPrimaryKey(reservationID) is ReservationModel mR) || mR.ID == 0)
                    return Json(new { code = 1, msg = "Reservation not found" });
                DataTable dt = PkgScreen(beginDate, endDate, packageID);
                DataTable dtP = TextUtils.Select("SELECT Code FROM dbo.Package WITH (NOLOCK) WHERE ID = " + packageID);
                string code = dtP.Rows.Count > 0 ? dtP.Rows[0]["Code"].ToString() : "";
                if (dt.Rows.Count == 0)
                    return Json(new { code = 1, msg = "The package " + code + " is out of date" });
                string currency = PkgCurrency(mR);
                if (dt.Rows[0]["CurrencyID"].ToString() != currency)
                    return Json(new { code = 1, msg = "Choose package  " + currency + "." });
                return Json(new
                {
                    code = 0,
                    packageID = Convert.ToInt32(dt.Rows[0]["PackageID"]),
                    packageCode = dt.Rows[0]["Code"].ToString(),
                    postingRhythm = dt.Rows[0]["Name"].ToString()
                });
            }
            catch (Exception ex) { return Json(new { code = 1, msg = ex.Message }); }
        }

        /// <summary>OK trên form Add/Edit Package (WinForm frmReservationPackageScreen.GeneralInserUpdate)</summary>
        [HttpPost]
        public IActionResult SaveReservationPackage()
        {
            int reservationID = int.TryParse(Request.Form["reservationID"], out var a1) ? a1 : 0;
            int packageID = int.TryParse(Request.Form["packageID"], out var a2) ? a2 : 0;
            int rateCodeID = int.TryParse(Request.Form["rateCodeID"], out var a3) ? a3 : 0;
            int userID = int.TryParse(Request.Form["userID"], out var a4) ? a4 : 0;
            string userName = Request.Form["userName"].ToString();
            bool isEdit = Request.Form["isEdit"].ToString() == "1";
            string qtyText = Request.Form["quantity"].ToString().Trim();
            DateTime begin = DateTime.Parse(Request.Form["beginDate"].ToString()).Date;
            DateTime end = DateTime.Parse(Request.Form["endDate"].ToString()).Date;
            DateTime oldBegin = isEdit ? DateTime.Parse(Request.Form["oldBeginDate"].ToString()).Date : begin;
            DateTime oldEnd = isEdit ? DateTime.Parse(Request.Form["oldEndDate"].ToString()).Date : end;

            if (!(ReservationBO.Instance.FindByPrimaryKey(reservationID) is ReservationModel mR) || mR.ID == 0)
                return Json(new { code = 1, msg = "Reservation not found" });
            if (mR.Status == 2) return Json(new { code = 1, msg = "Reservation checked out." });
            DateTime busDate = PkgBusinessDate();
            DateTime arr = mR.ArrivalDate.Date, dep = mR.DepartureDate.Date;

            #region Kiểm tra (WinForm CheckInsert / CheckUpdate)
            var msg = new List<string>();
            if (packageID == 0) msg.Add("Chooice first Package");
            if (qtyText == "") msg.Add("Quantity not blank");
            if (!isEdit)
            {
                if (begin < busDate) msg.Add("Begin Date >= Business Date");
                if (end < begin) msg.Add("End Date >= Begin Date");
            }
            else
            {
                if (end < busDate) msg.Add("End Date >= Business Date");
                if (begin > end) msg.Add("End Date >= Begin Date");
            }
            if (begin < arr) msg.Add("Begin Date >= Arrival Date");
            if (begin > dep) msg.Add("Begin Date <= Departure Date");
            if (end > dep) msg.Add("End Date <= Departure Date");
            if (isEdit && oldBegin == busDate && begin < busDate) msg.Add("Begin Date <= Business Date");
            if (isEdit && msg.Count == 0 && PkgScreen(begin, end, packageID).Rows.Count == 0)
            {
                DataTable dtP = TextUtils.Select("SELECT Code FROM dbo.Package WITH (NOLOCK) WHERE ID = " + packageID);
                msg.Add("The package " + (dtP.Rows.Count > 0 ? dtP.Rows[0]["Code"].ToString() : "") + " is out of date");
            }
            if (msg.Count > 0) return Json(new { code = 1, msg = string.Join("\n", msg) });
            int qty = int.TryParse(qtyText, out var q) ? q : 0;
            #endregion

            ProcessTransactions pt = new ProcessTransactions();
            bool ok = false;
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                DateTime now = DateTime.Now;
                if (isEdit)
                {
                    DataTable dtPck = pt.Select("SELECT ID FROM ReservationPackage WITH (NOLOCK) WHERE ReservationID = " + reservationID +
                        " AND PackageID = " + packageID + " AND RateCodeID = " + rateCodeID +
                        " AND DATEDIFF(day,BeginDate,'" + oldBegin.ToString("yyyy/MM/dd") + "') = 0" +
                        " AND DATEDIFF(day,EndDate,'" + oldEnd.ToString("yyyy/MM/dd") + "') = 0");
                    int oldQty = -1;
                    foreach (DataRow r in dtPck.Rows)
                    {
                        int id = Convert.ToInt32(r["ID"]);
                        if (!(pt.FindByPK("ReservationPackage", id) is ReservationPackageModel mRP)) continue;
                        if (oldQty < 0) oldQty = mRP.Quantity;
                        mRP.BeginDate = begin;
                        mRP.EndDate = end;
                        mRP.Quantity = qty;
                        mRP.UserUpdateID = userID;
                        mRP.UpdateDate = now;
                        mRP.ID = id;
                        pt.Update(mRP);
                        ok = true;
                    }
                    if (ok)
                    {
                        if (oldQty != qty) PkgActivityLog(reservationID, userID, userName, "Qty", oldQty.ToString(), qty.ToString());
                        if (oldBegin != begin) PkgActivityLog(reservationID, userID, userName, "Begin Date", oldBegin.ToString("dd/MM/yyyy"), begin.ToString("dd/MM/yyyy"));
                        if (oldEnd != end) PkgActivityLog(reservationID, userID, userName, "End Date", oldEnd.ToString("dd/MM/yyyy"), end.ToString("dd/MM/yyyy"));
                    }
                }
                else
                {
                    DataTable dtRPC = PkgScreen(begin, end, packageID, pt);
                    string pkgCode = "";
                    foreach (DataRow r in dtRPC.Rows)
                    {
                        pkgCode = r["Code"].ToString();
                        string trans = r["TransCode"].ToString();
                        bool taxInclude = r["IsTaxInclude"] != DBNull.Value && Convert.ToBoolean(r["IsTaxInclude"]);
                        decimal price = r["Price"] == DBNull.Value ? 0 : Convert.ToDecimal(r["Price"]);
                        decimal priceAfterTax = r["PriceAfterTax"] == DBNull.Value ? 0 : Convert.ToDecimal(r["PriceAfterTax"]);
                        decimal d1 = 0, d2 = 0;
                        ReservationBO.GetAmountSource(trans, taxInclude ? priceAfterTax : price, taxInclude, ref d1, ref d2);
                        string desc = "";
                        DataTable dtT = pt.Select("SELECT TOP 1 Description FROM dbo.Transactions WITH (NOLOCK) WHERE Code = '" + trans.Replace("'", "''") + "'");
                        if (dtT.Rows.Count > 0) desc = dtT.Rows[0]["Description"].ToString();
                        var mRP = new ReservationPackageModel
                        {
                            ReservationID = reservationID,
                            PackageID = Convert.ToInt32(r["PackageID"]),
                            PackageDetailID = r["PackageDetailID"] == DBNull.Value ? 0 : Convert.ToInt32(r["PackageDetailID"]),
                            RateCodeID = 0,
                            TransactionCode = trans,
                            ArticlesCode = r["ArticlesCode"].ToString(),
                            Description = desc,
                            Quantity = qty,
                            Price = d1,
                            PriceAfterTax = d2,
                            IsTaxInclude = taxInclude,
                            Excluded = 0,
                            CurrencyID = r["CurrencyID"].ToString(),
                            BeginDate = begin,
                            EndDate = end,
                            PostingRhythmID = r["PostingRhythmID"] == DBNull.Value ? 0 : Convert.ToInt32(r["PostingRhythmID"]),
                            PostingDate = r["PostingDate"] == DBNull.Value ? now : Convert.ToDateTime(r["PostingDate"]),
                            PostingDay = r["PostingDay"].ToString(),
                            CalculationRuleID = r["CalculationRuleID"] == DBNull.Value ? 0 : Convert.ToInt32(r["CalculationRuleID"]),
                            UserInsertID = userID,
                            UserUpdateID = userID,
                            CreateDate = now,
                            UpdateDate = now
                        };
                        pt.Insert(mRP);
                        ok = true;
                    }
                    if (!ok)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "The package is out of date" });
                    }

                    // Bật nút PackageOption cho booking
                    int roID = ReservationBO.GetReservationOptionID(reservationID, pt);
                    if (roID == 0) pt.Insert(new ReservationOptionsModel { ReservationID = reservationID, PackageOption = true });
                    else
                    {
                        var mRO = (ReservationOptionsModel)pt.FindByPK("ReservationOptions", roID);
                        mRO.ID = roID;
                        mRO.PackageOption = true;
                        pt.Update(mRO);
                    }
                    PkgActivityLog(reservationID, userID, userName, "New", "",
                        "Pck:" + pkgCode + "; Qty: " + qty + "; From:" + begin.ToString("dd/MM/yyyy") + "; To:" + end.ToString("dd/MM/yyyy"));
                }

                if (ok) PkgRecalculate(mR, userID, false, pt);
                pt.CommitTransaction();
            }
            catch (Exception ex)
            {
                try { pt.RollBack(); } catch { }
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }

            if (ok)
            {
                try { ReservationService.GetRoomRevenue(reservationID); } catch { }
            }
            return Json(new { code = ok ? 0 : 1, msg = ok ? "Saved successfully." : "Nothing was saved.", askDeposit = ok && PkgAskDeposit(mR) });
        }

        /// <summary>Delete package (WinForm frmReservationPackage.btnDelete_Click)</summary>
        [HttpPost]
        public IActionResult DeleteReservationPackage()
        {
            int reservationID = int.TryParse(Request.Form["reservationID"], out var a1) ? a1 : 0;
            int packageID = int.TryParse(Request.Form["packageID"], out var a2) ? a2 : 0;
            int userID = int.TryParse(Request.Form["userID"], out var a4) ? a4 : 0;
            string userName = Request.Form["userName"].ToString();
            string pkgCode = Request.Form["packageCode"].ToString();
            DateTime begin = DateTime.Parse(Request.Form["beginDate"].ToString()).Date;
            DateTime end = DateTime.Parse(Request.Form["endDate"].ToString()).Date;

            if (!(ReservationBO.Instance.FindByPrimaryKey(reservationID) is ReservationModel mR) || mR.ID == 0 || packageID <= 0)
                return Json(new { code = 1, msg = "Please select a package" });
            // Đã CI hoặc BeginDate < ngày BB thì không cho xoá
            if (begin < PkgBusinessDate())
                return Json(new { code = 1, msg = "Ro.No " + mR.RoomNo + "  checked in not delete" });

            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                pt.UpdateCommand("DELETE ReservationPackage WITH (ROWLOCK) WHERE ID IN (SELECT ID FROM ReservationPackage WITH (NOLOCK) " +
                    "WHERE ReservationID = " + reservationID + " AND PackageID = " + packageID +
                    " AND DATEDIFF(day,BeginDate,'" + begin.ToString("yyyy/MM/dd") + "') = 0" +
                    " AND DATEDIFF(day,EndDate,'" + end.ToString("yyyy/MM/dd") + "') = 0)");
                PkgRecalculate(mR, userID, true, pt);
                pt.CommitTransaction();
            }
            catch (Exception ex)
            {
                try { pt.RollBack(); } catch { }
                return Json(new { code = 1, msg = ex.Message });
            }
            finally
            {
                pt.CloseConnection();
            }
            PkgActivityLog(reservationID, userID, userName, "Delete", "Pck:" + pkgCode + " ", "");
            try { ReservationService.GetRoomRevenue(reservationID); } catch { }
            return Json(new { code = 0, msg = "Deleted successfully.", askDeposit = PkgAskDeposit(mR) });
        }
        #endregion

        #region Tuan_GetSetUpPackage
        [HttpGet]
        public IActionResult GetSetUpPackage(string searchKey = "")
        {
            try
            {
                DataTable table = _iReservationService.GetSetUpPackage(searchKey);
                var result = (from d in table.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>().ToDictionary(
                              col => col.ColumnName,
                              col =>
                              {
                                  var value = d[col.ColumnName];
                                  if (value == DBNull.Value) return null;

                                  // CreatedDate: KHÔNG ToString
                                  if (col.ColumnName == "CreatedDate" || col.ColumnName == "UpdatedDate")
                                      return value;

                                  // Các field khác: ToString
                                  return value.ToString();
                              }
                          )).ToList();
                return Json(result);

            }
            catch (Exception ex)
            {

                return Json(ex.Message);
            }
        }
        #endregion

        #region
        public IActionResult RateQuery()
        {
            List<RateCodeModel> listRateCode = PropertyUtils.ConvertToList<RateCodeModel>(RateCodeBO.Instance.FindAll());
            List<RateCategoryModel> listRateCate = PropertyUtils.ConvertToList<RateCategoryModel>(RateCategoryBO.Instance.FindAll());
            List<RateClassModel> listRateClass = PropertyUtils.ConvertToList<RateClassModel>(RateClassBO.Instance.FindAll());
            ViewBag.RateCodeList = listRateCode;
            ViewBag.RateCateList = listRateCate;
            ViewBag.RateClass = listRateClass;
            List<RoomTypeModel> listrt = PropertyUtils.ConvertToList<RoomTypeModel>(RoomTypeBO.Instance.FindAll());
            ViewBag.RoomTypeList = listrt;
            List<PackageModel> listPackage = PropertyUtils.ConvertToList<PackageModel>(PackageBO.Instance.FindAll());
            ViewBag.PackageList = listPackage;
            return View();
        }
        #endregion

        #region showbutton New Reservation
        [HttpGet]
        public IActionResult ReservationOptions(int id)
        {
            try
            {
                var rows = ReservationOptionsBO.Instance
                    .FindByAttribute("ReservationID", id)?
                    .Cast<object>()
                    .OfType<ReservationOptionsModel>()
                    .ToList() ?? new List<ReservationOptionsModel>();

                if (rows.Count == 0)
                {
                    return Json(null);
                }
                // Dữ liệu cũ có thể có nhiều dòng cho 1 booking (Check In từng chèn thêm dòng) → gộp: cờ nào bật ở dòng nào cũng tính
                var model = rows[0];
                foreach (var prop in typeof(ReservationOptionsModel).GetProperties())
                {
                    if (prop.PropertyType != typeof(bool) || !prop.CanWrite) continue;
                    if (rows.Any(r => (bool)(prop.GetValue(r) ?? false))) prop.SetValue(model, true);
                }
                return Json(model);
            }
            catch (Exception ex)
            {

                return Json(ex.Message);
            }
        }
        #endregion

        #region Recalculate Room Revenue
        [HttpGet]
        [RequireFunction("tool_RecanculateRoomRevenue")]
        public IActionResult GetRecalculateRoomRevenueList(DateTime fromDate, DateTime toDate, bool rateOnly)
        {
            try
            {
                DataTable table = _iReservationService.GetRecalculateRoomRevenueSource(fromDate, toDate, rateOnly);
                if (table == null)
                    return Json(new { success = false, message = "Load info error" });

                var ids = table.AsEnumerable()
                    .Select(r => TextUtils.ToInt(r["ReservationID"]?.ToString() ?? "0"))
                    .Where(id => id > 0)
                    .ToList();
                return Json(new { success = true, ids });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }

        [HttpPost]
        [RequireFunction("tool_RecanculateRoomRevenue")]
        public IActionResult RecalculateRoomRevenueItem(int reservationId)
        {
            try
            {
                _iReservationService.RecalculateRoomRevenue(reservationId);
                return Json(new { success = true });
            }
            catch (Exception ex)
            {
                return Json(new { success = false, message = ex.Message });
            }
        }
        #endregion

        #endregion

    }
}
