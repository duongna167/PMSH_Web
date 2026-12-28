using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Billing.Dto;
using Billing.Services.Implements;
using Billing.Services.Interfaces;
using DevExpress.Office.Utils;
using DevExpress.Web;
using DevExpress.Web.Internal;
using DevExpress.XtraReports.Design;
using DevExpress.XtraReports.UI;
using DevExpress.XtraRichEdit.Fields;
using DevExpress.XtraRichEdit.Model;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using System;
using System.Collections;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Data;
using System.Globalization;
using System.Linq;
using System.Security.Cryptography.Xml;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Transactions;
using static System.Runtime.CompilerServices.RuntimeHelpers;

namespace Billing.Controllers
{
    public partial class BillingController : Controller
    {
        /// <summary>Serialize PostPayment per reservation to avoid duplicate folio lines from double-submit / parallel requests.</summary>
        private static readonly ConcurrentDictionary<int, object> _postPaymentLocks = new();

        private const string SplitTransactionProcedureName = "spSplitTransactionByDev";
        private readonly IConfiguration _configuration;
        private readonly ILogger<BillingController> _logger;
        private readonly IMemoryCache _cache;
        private readonly IPostService _iPostService;
        private readonly ITransferTransactionService _iTransferTransactionService;
        private readonly ICrashierService _iCrashierService;
        private readonly IInvoicingService _invoicingService;
        private readonly IAdjustTransactionService _iAdjustTransactionService;
        private readonly IPostingInvoiceService _iPostingInvoiceService;
        public BillingController(ILogger<BillingController> logger,
                IMemoryCache cache, IConfiguration configuration, IPostService iPostService, ITransferTransactionService transferTransactionService, ICrashierService iCrashierService, IInvoicingService invoicingService, IAdjustTransactionService adjustTransaction, IPostingInvoiceService postingInvoiceService)
        {
            _cache = cache;
            _logger = logger;
            _configuration = configuration;
            _iPostService = iPostService;
            _iTransferTransactionService = transferTransactionService;
            _iCrashierService = iCrashierService;
            _invoicingService = invoicingService;
            _iAdjustTransactionService = adjustTransaction;
            _iPostingInvoiceService = postingInvoiceService;
        }

        #region DatVP __ Billing: Print
        [HttpPost]
        public ActionResult PrintBilling(string arrivalDate, string departureDate, string folioNo, string confirmationNo, string roomNo, List<DataBillingRecord> dataBilling, string customerName)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                string url = "";
                DataTable myData = _invoicingService.GetPreviewBillingAmount(int.Parse(confirmationNo), int.Parse(folioNo));
                Thread.CurrentThread.CurrentCulture = new CultureInfo("vi-VN");
                Thread.CurrentThread.CurrentUICulture = new CultureInfo("vi-VN");
                XtraReport report = new Billing.Templates.Preview.PreviewBilling();
                decimal total = Convert.ToDecimal(myData.Rows[0]["Total"] ?? 0);
                decimal net = Convert.ToDecimal(myData.Rows[0]["Net"] ?? 0);
                decimal svc = Convert.ToDecimal(myData.Rows[0]["Svc"] ?? 0);
                decimal vat = Convert.ToDecimal(myData.Rows[0]["Tax"] ?? 0);
                report.Parameters["arrival_date"].Value = arrivalDate;
                report.Parameters["departure_date"].Value = departureDate;
                report.Parameters["folio_no"].Value = folioNo;
                report.Parameters["confirmation_no"].Value = confirmationNo;
                report.Parameters["room_no"].Value = roomNo;
                report.Parameters["name_customer"].Value = customerName;
                report.Parameters["company_name"].Value = "";
                report.Parameters["total_amount"].Value = total.ToString();
                report.Parameters["net_amount"].Value = net.ToString();
                report.Parameters["svc_amount"].Value = svc.ToString();
                report.Parameters["vat_amount"].Value = vat.ToString();
                report.Parameters["balance_amount"].Value = "";

                report.DataSource = dataBilling;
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

        #region DatVP __ Billing: Common
        [HttpGet]
        public async Task<IActionResult> GetInforService()
        {
            try
            {
                var groupTransaction = TransactionGroupBO.GetList();
                var groupSubTransaction = TransactionSubGroupBO.GetList();
                var transactions = TransactionsBO.GetList();
                var articles = ArticleBO.GetList();

                return Json(new
                {
                    groupTransaction = groupTransaction,
                    groupSubTransaction = groupSubTransaction,
                    transactions = transactions,
                    articles = articles
                });
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetAllUser()
        {
            try
            {

                List<UsersModel> users = PropertyUtils.ConvertToList<UsersModel>(UsersBO.Instance.FindAll());

                return Json(users);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetFolioNo(int reservationID)
        {
            try
            {

                var result = FolioBO.GetFolioNo(reservationID);
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpGet]
        public async Task<IActionResult> GetReasonAdjustmentTransaction()
        {
            try
            {

                return Json(_iAdjustTransactionService.GetReasonAdjust());
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Billing: Post
        [HttpPost]
        public ActionResult PostArticle()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                int postType = int.Parse(Request.Form["postType"].ToString());
                string listItemJson = Request.Form["listItem"];

                if (string.IsNullOrEmpty(listItemJson))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find Transaction!" });
                }
                var itemList = JsonSerializer.Deserialize<List<ItemPost>>(listItemJson);
                if (itemList.Count < 1)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find Transaction!" });
                }

                // tìm invoice lớn nhất 
                string invoiceNo = (FolioDetailBO.GetTopInvoiceNo() + 1).ToString();
                int shiftID = int.Parse(Request.Form["shiftID"].ToString());
                string shiftName = Request.Form["shiftName"].ToString();
                foreach (var itemTrans in itemList)
                {
                    string transactionNo = (FolioDetailBO.GetTopTransactioNo()).ToString();

                    string tranCode = itemTrans.transCode;
                    if (string.IsNullOrEmpty(tranCode))
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Please choose Transaction/Article!" });

                    }
                    if (string.Equals(tranCode, _configuration["SmcPayment:PaymentCode"] ?? "9402", StringComparison.OrdinalIgnoreCase))
                        throw new InvalidOperationException("Use Card Payment so SMC can confirm the wallet debit.");
                    List<TransactionsModel> trans = PropertyUtils.ConvertToList<TransactionsModel>(TransactionsBO.Instance.FindByAttribute("Code", tranCode));
                    if (trans.Count < 1)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Could not find Transaction!" });

                    }


                    // tìm folio của reservation
                    List<FolioModel> folio = PropertyUtils.ConvertToList<FolioModel>(FolioBO.Instance.FindByAttribute("ReservationID", int.Parse(Request.Form["rsvID"].ToString())))
                        .Where(x => x.FolioNo == int.Parse(Request.Form["window"].ToString())).ToList();
                    if (folio.Count < 1)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = $"Could not find Folio. Please check Folio" });

                    }

                    if (folio[0].Status == true)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = $"Can not post. Folio has been being locked" });

                    }

                    #region lưu transaction chính vào folio detail
                    // kiểm tra xem transaction chọn để post có article không
                    string articleCode = itemTrans.articleCode;
                    FolioDetailModel folioArticle = new FolioDetailModel();
                    folioArticle.UserID = int.Parse(Request.Form["userID"].ToString());
                    folioArticle.ShiftID = shiftID;
                    folioArticle.UserName = Request.Form["userName"].ToString();
                    folioArticle.CashierNo = shiftName;
                    folioArticle.ReservationID = folioArticle.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                    folioArticle.FolioID = folioArticle.OriginFolioID = folio[0].ID;
                    folioArticle.InvoiceNo = invoiceNo;
                    folioArticle.TransactionNo = transactionNo;
                    folioArticle.ReceiptNo = "";
                    folioArticle.TransactionDate = businessDateModel[0].BusinessDate;
                    folioArticle.ProfitCenterID = 2;
                    folioArticle.ProfitCenterCode = "0";
                    folioArticle.TransactionGroupID = trans[0].TransactionGroupID;
                    folioArticle.TransactionSubgroupID = trans[0].TransactionSubGroupID;
                    folioArticle.GroupCode = trans[0].GroupCode;
                    folioArticle.SubgroupCode = trans[0].SubgroupCode;
                    folioArticle.GroupType = trans[0].GroupType;
                    folioArticle.TransactionCode = tranCode;
                    if (!string.IsNullOrEmpty(articleCode))
                    {
                        folioArticle.ArticleCode = articleCode;
                        string articleName = !string.IsNullOrEmpty(itemTrans.articleName) ? itemTrans.articleName : string.Empty;
                        folioArticle.Reference = $"A[{articleCode}]-{articleName}";
                    }
                    else
                    {
                        folioArticle.ArticleCode = "";
                    }
                    if (!string.IsNullOrEmpty(Request.Form["referencePost"].ToString()))
                    {
                        folioArticle.Reference = Request.Form["referencePost"].ToString();

                    }
                    folioArticle.Status = false;
                    if (postType == 1)
                    {
                        folioArticle.RowState = 1;
                        folioArticle.PostType = 2;
                    }
                    else
                    {
                        folioArticle.RowState = 2;
                        folioArticle.PostType = 3;
                    }
                    folioArticle.IsSplit = true;
                    folioArticle.Quantity = int.Parse(!string.IsNullOrEmpty(itemTrans.quantity) ? itemTrans.quantity : "0");
                    folioArticle.Price = decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0");
                    folioArticle.Amount = decimal.Parse(!string.IsNullOrEmpty(itemTrans.amountNet) ? itemTrans.amountNet : "0");
                    folioArticle.CurrencyID = folioArticle.CurrencyMaster = "VND";
                    folioArticle.AmountMaster = decimal.Parse(!string.IsNullOrEmpty(itemTrans.amountNet) ? itemTrans.amountNet : "0");
                    folioArticle.Description = trans[0].Description;
                    folioArticle.AmountBeforeTax = folioArticle.AmountMasterBeforeTax = decimal.Parse(!string.IsNullOrEmpty(itemTrans.amount) ? itemTrans.amount : "0");
                    folioArticle.AmountGross = folioArticle.AmountMasterGross = decimal.Parse(!string.IsNullOrEmpty(itemTrans.amountNet) ? itemTrans.amountNet : "0"); ;
                    folioArticle.RoomType = "";
                    folioArticle.RoomTypeID = 0;
                    folioArticle.UserInsertID = folioArticle.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                    folioArticle.CreateDate = folioArticle.UpdateDate = DateTime.Now;
                    folioArticle.RoomID = int.Parse(Request.Form["roomID"].ToString());
                    folioArticle.Property = folioArticle.CheckNo = folioArticle.OriginARNo = "";
                    folioArticle.IsPostedAR = false;
                    folioArticle.ARTransID = 0;
                    folioArticle.IsTransfer = false;
                    FolioDetailBO.Instance.Insert(folioArticle);
                    #endregion

                    #region lưu transaction từ generate transaction và folio detail
                    List<GenerateTransactionModel> generateTransaction = PropertyUtils.ConvertToList<GenerateTransactionModel>(GenerateTransactionBO.Instance.FindByAttribute("TransactionCode", tranCode));
                    if (generateTransaction.Count > 0)
                    {
                        bool isVat = false;
                        bool isSvc = false;
                        int indexVat = -1;
                        int indexSvc = -1;
                        // Kiểm tra xem generate transaction có Tax không
                        for (int i = 0; i < generateTransaction.Count; i++)
                        {
                            if (string.Equals(generateTransaction[i].GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(generateTransaction[i].SubgroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                            {
                                isVat = true;
                                indexVat = i;
                                break;
                            }
                        }
                        // Kiểm tra xem generate transaction có Svc không
                        for (int i = 0; i < generateTransaction.Count; i++)
                        {
                            if (string.Equals(generateTransaction[i].GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(generateTransaction[i].SubgroupCode, "SVC", StringComparison.OrdinalIgnoreCase))
                            {
                                isSvc = true;
                                indexSvc = i;
                                break;
                            }
                        }
                        foreach (var item in generateTransaction)
                        {
                            if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.SubgroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                            {
                                FolioDetailModel folioSub = new FolioDetailModel();
                                folioSub.UserID = int.Parse(Request.Form["userID"].ToString());
                                folioSub.ShiftID = shiftID;
                                folioSub.UserName = Request.Form["userName"].ToString();
                                folioSub.CashierNo = shiftName;
                                folioSub.ReservationID = folioSub.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                                folioSub.FolioID = folioSub.OriginFolioID = folio[0].ID;
                                folioSub.InvoiceNo = invoiceNo;
                                folioSub.TransactionNo = transactionNo;
                                folioSub.ReceiptNo = "";
                                folioSub.TransactionDate = businessDateModel[0].BusinessDate;
                                folioSub.ProfitCenterID = 2;
                                folioSub.ProfitCenterCode = "0";
                                folioSub.TransactionGroupID = item.TransactionGroupID;
                                folioSub.TransactionSubgroupID = item.TransactionSubGroupID;
                                folioSub.GroupCode = item.GroupCode;
                                folioSub.SubgroupCode = item.SubgroupCode;
                                folioSub.GroupType = item.GroupType;
                                folioSub.TransactionCode = item.TransactionCodeDetail;
                                folioSub.ArticleCode = "";
                                folioSub.Status = false;
                                if (postType == 1)
                                {
                                    folioSub.RowState = 2;
                                    folioSub.PostType = 2;
                                }
                                else
                                {
                                    folioSub.RowState = 3;
                                    folioSub.PostType = 3;
                                }
                                folioSub.IsSplit = false;
                                folioSub.Quantity = int.Parse(!string.IsNullOrEmpty(itemTrans.quantity) ? itemTrans.quantity : "0"); ;
                                if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                                {
                                    folioSub.Price = decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") * (item.Percentage / 100) / (1 + (item.Percentage / 100));
                                }
                                folioSub.Amount = folioSub.AmountMaster = folioSub.AmountBeforeTax = folioSub.AmountMasterBeforeTax = folioSub.AmountGross = folioSub.AmountMasterGross = folioSub.Price * folioSub.Quantity;
                                folioSub.CurrencyID = folioSub.CurrencyMaster = "VND";
                                folioSub.Description = item.Description;
                                folioSub.Reference = "";
                                folioSub.RoomType = "";
                                folioSub.RoomTypeID = 0;
                                folioSub.UserInsertID = folioSub.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                                folioSub.CreateDate = folioSub.UpdateDate = DateTime.Now;
                                folioSub.RoomID = int.Parse(Request.Form["roomID"].ToString());
                                folioSub.Property = folioSub.CheckNo = folioSub.OriginARNo = "";
                                folioSub.IsPostedAR = false;
                                folioSub.ARTransID = 0;
                                folioSub.IsTransfer = false;
                                FolioDetailBO.Instance.Insert(folioSub);
                            }

                            else if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.SubgroupCode, "SVC", StringComparison.OrdinalIgnoreCase))
                            {
                                decimal priceVat = 0;
                                if (isVat == true)
                                {
                                    decimal percent = generateTransaction.Where(x => string.Equals(x.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(x.SubgroupCode, "Tax", StringComparison.OrdinalIgnoreCase)).FirstOrDefault().Percentage;
                                    priceVat = decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") * (percent / 100) / (1 + (percent / 100));

                                }
                                FolioDetailModel folioSub = new FolioDetailModel();
                                folioSub.UserID = int.Parse(Request.Form["userID"].ToString());
                                folioSub.ShiftID = shiftID;
                                folioSub.UserName = Request.Form["userName"].ToString();
                                folioSub.CashierNo = shiftName;
                                folioSub.ReservationID = folioSub.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                                folioSub.FolioID = folioSub.OriginFolioID = folio[0].ID;
                                folioSub.InvoiceNo = invoiceNo;
                                folioSub.TransactionNo = transactionNo;
                                folioSub.ReceiptNo = "";
                                folioSub.TransactionDate = businessDateModel[0].BusinessDate;
                                folioSub.ProfitCenterID = 2;
                                folioSub.ProfitCenterCode = "0";
                                folioSub.TransactionGroupID = item.TransactionGroupID;
                                folioSub.TransactionSubgroupID = item.TransactionSubGroupID;
                                folioSub.GroupCode = item.GroupCode;
                                folioSub.SubgroupCode = item.SubgroupCode;
                                folioSub.GroupType = item.GroupType;
                                folioSub.TransactionCode = item.TransactionCodeDetail;
                                folioSub.ArticleCode = "";
                                folioSub.Status = false;
                                if (postType == 1)
                                {
                                    folioSub.RowState = 2;
                                    folioSub.PostType = 2;
                                }
                                else
                                {
                                    folioSub.RowState = 3;
                                    folioSub.PostType = 3;
                                }
                                folioSub.IsSplit = false;
                                folioSub.Quantity = int.Parse(!string.IsNullOrEmpty(itemTrans.quantity) ? itemTrans.quantity : "0");
                                if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                                {
                                    folioSub.Price = (decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") - priceVat) * (item.Percentage / 100) / (1 + (item.Percentage / 100));
                                }
                                folioSub.Amount = folioSub.AmountMaster = folioSub.AmountBeforeTax = folioSub.AmountMasterBeforeTax = folioSub.AmountGross = folioSub.AmountMasterGross = folioSub.Price * folioSub.Quantity;
                                folioSub.CurrencyID = folioSub.CurrencyMaster = "VND";
                                folioSub.Description = item.Description;
                                folioSub.Reference = "";
                                folioSub.RoomType = "";
                                folioSub.RoomTypeID = 0;
                                folioSub.UserInsertID = folioSub.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                                folioSub.CreateDate = folioSub.UpdateDate = DateTime.Now;
                                folioSub.RoomID = int.Parse(Request.Form["roomID"].ToString());
                                folioSub.Property = folioSub.CheckNo = folioSub.OriginARNo = "";
                                folioSub.IsPostedAR = false;
                                folioSub.ARTransID = 0;
                                folioSub.IsTransfer = false;
                                FolioDetailBO.Instance.Insert(folioSub);
                            }
                            else
                            {
                                decimal priceVat = 0;
                                decimal priceSvc = 0;
                                if (isVat == true)
                                {
                                    decimal percent = generateTransaction[indexVat].Percentage;
                                    priceVat = decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") * (percent / 100) / (1 + (percent / 100));
                                }
                                if (isSvc == true)
                                {
                                    decimal percent = generateTransaction[indexSvc].Percentage;
                                    priceSvc = (decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") - priceVat) * (percent / 100) / (1 + (percent / 100));
                                }
                                FolioDetailModel folioSub = new FolioDetailModel();
                                folioSub.UserID = int.Parse(Request.Form["userID"].ToString());
                                folioSub.ShiftID = shiftID;
                                folioSub.UserName = Request.Form["userName"].ToString();
                                folioSub.CashierNo = shiftName;
                                folioSub.ReservationID = folioSub.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                                folioSub.FolioID = folioSub.OriginFolioID = folio[0].ID;
                                folioSub.InvoiceNo = invoiceNo;
                                folioSub.TransactionNo = transactionNo;
                                folioSub.ReceiptNo = "";
                                folioSub.TransactionDate = businessDateModel[0].BusinessDate;
                                folioSub.ProfitCenterID = 2;
                                folioSub.ProfitCenterCode = "0";
                                folioSub.TransactionGroupID = item.TransactionGroupID;
                                folioSub.TransactionSubgroupID = item.TransactionSubGroupID;
                                folioSub.GroupCode = item.GroupCode;
                                folioSub.SubgroupCode = item.SubgroupCode;
                                folioSub.GroupType = item.GroupType;
                                folioSub.TransactionCode = item.TransactionCodeDetail;
                                folioSub.ArticleCode = "";
                                folioSub.Status = false;
                                if (postType == 1)
                                {
                                    folioSub.RowState = 2;
                                    folioSub.PostType = 2;
                                }
                                else
                                {
                                    folioSub.RowState = 3;
                                    folioSub.PostType = 3;
                                }
                                folioSub.IsSplit = false;
                                folioSub.Quantity = int.Parse(!string.IsNullOrEmpty(itemTrans.quantity) ? itemTrans.quantity : "0");
                                if (isVat == false && isSvc == false)
                                {
                                    folioSub.Price = decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") - decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") * (item.Percentage / 100);

                                }
                                else
                                {
                                    folioSub.Price = decimal.Parse(!string.IsNullOrEmpty(itemTrans.priceNet) ? itemTrans.priceNet : "0") - priceVat - priceSvc;
                                }
                                folioSub.Amount = folioSub.AmountMaster = folioSub.AmountBeforeTax = folioSub.AmountMasterBeforeTax = folioSub.AmountGross = folioSub.AmountMasterGross = folioSub.Price * folioSub.Quantity;
                                folioSub.CurrencyID = folioSub.CurrencyMaster = "VND";
                                folioSub.Description = item.Description;
                                folioSub.Reference = "";
                                folioSub.RoomType = "";
                                folioSub.RoomTypeID = 0;
                                folioSub.UserInsertID = folioSub.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                                folioSub.CreateDate = folioSub.UpdateDate = DateTime.Now;
                                folioSub.RoomID = int.Parse(Request.Form["roomID"].ToString());
                                folioSub.Property = folioSub.CheckNo = folioSub.OriginARNo = "";
                                folioSub.IsPostedAR = false;
                                folioSub.ARTransID = 0;
                                folioSub.IsTransfer = false;
                                FolioDetailBO.Instance.Insert(folioSub);
                            }
                        }
                    }
                    #endregion

                    #region update lại balance VND của folio và reservation
                    int reservationID = int.Parse(Request.Form["rsvID"].ToString());
                    decimal balance = FolioDetailBO.CalculateBalance(reservationID);
                    folio[0].BalanceVND = balance;
                    FolioBO.Instance.Update(folio[0]);

                    // update balance reservation
                    ReservationModel res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                    res.BalanceVND = balance;
                    ReservationBO.Instance.Update(res);
                    #endregion

                    #region lưu posting history

                    PostingHistoryModel postingHistory = new PostingHistoryModel();
                    postingHistory.ActionType = 0;
                    postingHistory.ActionText = $"[POST_GEN] - {tranCode} - {trans[0].Description}";
                    postingHistory.ActionDate = DateTime.Now;
                    postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                    postingHistory.Amount = folioArticle.AmountMaster;
                    postingHistory.InvoiceNo = folioArticle.InvoiceNo;
                    postingHistory.Supplement = "";
                    postingHistory.Code = tranCode;
                    postingHistory.Description = trans[0].Description;
                    postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                    postingHistory.ReasonCode = "";
                    postingHistory.ReasonCode = "";
                    postingHistory.Terminal = "";
                    postingHistory.Machine = Environment.MachineName;
                    postingHistory.Action_FolioID = postingHistory.AfterAction_FolioID = folio[0].ID;
                    postingHistory.Property = "PMS";
                    PostingHistoryBO.Instance.Insert(postingHistory);
                    #endregion
                }

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Posting created successfully" });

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
        public async Task<IActionResult> CalculatePrice(string transactionCode, string price)
        {
            try
            {
                if (string.IsNullOrEmpty(transactionCode))
                {
                    price = "0";
                }
                decimal net = _iPostService.CalculatePrice(transactionCode, decimal.Parse(price));

                return Json(net);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> CalculateNet(string transactionCode, string price)
        {
            try
            {
                if (string.IsNullOrEmpty(transactionCode))
                {
                    price = "0";
                }
                decimal net = _iPostService.CalculateNet(transactionCode, decimal.Parse(price));

                return Json(net);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        #endregion

        #region DatVP __ Billing: Edit Posting
        [HttpGet]
        public async Task<IActionResult> GetFolioDetailMaster(string transactionNo)
        {
            try
            {
                var result = FolioDetailBO.GetFolioDetailMaster(transactionNo);
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetFolioDetailMasterEdit(string invoiceNoPosting)
        {
            try
            {
                var result = FolioDetailBO.Instance.FindByAttribute("InvoiceNo", invoiceNoPosting).Cast<FolioDetailModel>()
                    .FirstOrDefault(x => x.RowState == 1 && !x.Status);
                if (result == null) return Json(new { code = 1, msg = "Could not find an active posting." });
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult EditPosting()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                var trans = pt.FindByAttribute("FolioDetail", "TransactionNo",
                    Request.Form["transactionNo"].ToString()).Cast<FolioDetailModel>().ToList();
                var masters = trans.Where(x => x.RowState == 1 && !x.Status).ToList();
                if (masters.Count != 1)
                    throw new InvalidOperationException("Please select one active posting to edit.");
                var master = masters[0];
                var details = trans.Where(x => x.RowState == 2 && !x.Status
                    && x.InvoiceNo == master.InvoiceNo && x.FolioID == master.FolioID).ToList();

                decimal amount = decimal.Parse(Request.Form["amount"].ToString(), CultureInfo.InvariantCulture);
                int quantity = int.Parse(Request.Form["quantity"].ToString(), CultureInfo.InvariantCulture);
                if (quantity <= 0 || amount < 0)
                    throw new InvalidOperationException("Please enter a valid amount and quantity.");
                DateTime transactionDate = DateTime.Parse(Request.Form["transactionDate"].ToString(),
                    CultureInfo.InvariantCulture);
                int.TryParse(Request.Form["userID"].ToString(), out int userID);

                // A metadata-only edit must preserve the original monetary breakdown exactly.
                if (amount != master.Amount)
                {
                    decimal exchangeRate = master.Amount != 0 ? master.AmountMaster / master.Amount
                        : TextUtils.ExchangeCurrency(transactionDate, master.CurrencyID, master.CurrencyMaster, 1);
                    if (details.Count > 0)
                    {
                        var configs = pt.FindByAttribute("GenerateTransaction", "TransactionCode",
                            master.TransactionCode).Cast<GenerateTransactionModel>().ToList();
                        if (configs.Count != details.Count)
                            throw new InvalidOperationException("Posting breakdown differs from its generate configuration. Cannot recalculate safely.");
                        var remaining = new List<FolioDetailModel>(details);
                        var ordered = new List<FolioDetailModel>();
                        foreach (var config in configs)
                        {
                            var detail = remaining.FirstOrDefault(x => x.TransactionCode == config.TransactionCodeDetail);
                            if (detail == null)
                                throw new InvalidOperationException("Cannot match the posting detail to its generate configuration.");
                            ordered.Add(detail);
                            remaining.Remove(detail);
                        }

                        // Use the same net-to-base and subtotal rules as initial Posting Save.
                        decimal baseAmount = CasheringUtils.GetAmount(new ArrayList(configs), amount);
                        decimal subtotal1 = 0, subtotal2 = 0, subtotal3 = 0, total = 0;
                        for (int i = 0; i < configs.Count; i++)
                        {
                            var config = configs[i];
                            decimal basis = config.BaseAmount == 0 ? baseAmount
                                : config.BaseAmount == 1 ? subtotal1
                                : config.BaseAmount == 2 ? subtotal2 : subtotal3;
                            decimal current = CasheringUtils.GetAmountFormat(config.Type == 1
                                ? config.Amount : basis * config.Percentage / 100);
                            if (config.Subtotal1)
                            {
                                subtotal1 += current;
                                if (config.Subtotal2) subtotal2 = current;
                                if (config.Subtotal3) subtotal3 = current;
                            }
                            var detail = ordered[i];
                            detail.Amount = i == configs.Count - 1 ? amount - total : current;
                            detail.AmountBeforeTax = detail.AmountGross = detail.Amount;
                            detail.AmountMaster = detail.Amount * exchangeRate;
                            detail.AmountMasterBeforeTax = detail.AmountMasterGross = detail.AmountMaster;
                            total += detail.Amount;
                        }
                        master.AmountBeforeTax = ordered[0].Amount;
                        master.AmountMasterBeforeTax = ordered[0].AmountMaster;
                    }
                    else
                    {
                        master.AmountBeforeTax = amount;
                        master.AmountMasterBeforeTax = amount * exchangeRate;
                    }
                    master.Amount = master.AmountGross = amount;
                    master.AmountMaster = master.AmountMasterGross = amount * exchangeRate;
                }

                foreach (var detail in details)
                {
                    detail.Quantity = quantity;
                    detail.Price = detail.Amount / quantity;
                    detail.TransactionDate = transactionDate;
                    detail.UserUpdateID = userID;
                    detail.UpdateDate = DateTime.Now;
                    pt.Update(detail);
                }
                master.Quantity = quantity;
                master.Price = master.Amount / quantity;
                master.TransactionDate = transactionDate;
                master.Supplement = Request.Form["supplement"].ToString();
                master.Reference = Request.Form["reference"].ToString();
                master.UserUpdateID = userID;
                master.UpdateDate = DateTime.Now;
                pt.Update(master);

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Edit Posting was successfully" });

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

        #region DatVP __ Billing: Payment
        [HttpGet]
        public async Task<IActionResult> GetPaymentFO()
        {
            try
            {
                List<TransactionsModel> list = new();
                if (_configuration.GetValue<bool>("SmcPayment:Enabled"))
                    list.Add(new TransactionsModel { ID = -1, Code = "SMC", Description = "Card payment" });
                return Json(list);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        [HttpPost]
        public ActionResult PostPayment()
        {
            if (Request.Form["paymentMethod"] != "SMC")
                return Json(new { code = 1, msg = "Only card payments are supported." });
            int reservationID;
            try
            {
                reservationID = int.Parse(Request.Form["rsvID"].ToString());
            }
            catch
            {
                return Json(new { code = 1, msg = "Invalid reservation." });
            }

            var gate = _postPaymentLocks.GetOrAdd(reservationID, _ => new object());
            lock (gate)
            {
                return PostPaymentCore();
            }
        }

        private ActionResult PostPaymentCore()
        {
            ProcessTransactions pt = new ProcessTransactions();
            string paymentStage = "ValidateRequest";
            string traceId = HttpContext.TraceIdentifier;
            Guid smcRequest = Guid.Empty;
            int reservationID = 0, folioID = 0, receiptID = 0;
            try
            {
                bool smcPayment = Request.Form["paymentMethod"] == "SMC";
                SmcPaymentService? smcService = smcPayment ? new SmcPaymentService(_configuration) : null;
                string smcCard = "";
                if (smcPayment)
                {
                    if (HttpContext.Session.GetInt32("UserID") is not > 0)
                        return Unauthorized();
                    smcCard = SmcPaymentService.Card(Request.Form["smcCardNo"]);
                    if (!Guid.TryParse(Request.Form["paymentRequestId"], out smcRequest) || smcRequest == Guid.Empty)
                        return Json(new { code = 1, msg = "Invalid payment request. Please reopen Payment." });
                }
                paymentStage = "OpenTransaction";
                pt.OpenConnection();
                pt.BeginTransaction();

                reservationID = int.Parse(Request.Form["rsvID"].ToString());
                int transID = int.Parse(Request.Form["transID"].ToString());
                folioID = int.Parse(Request.Form["folioNoID"].ToString());
                _logger.LogInformation("Card payment started. TraceId={TraceId}, RequestId={RequestId}, SqlServer={SqlServer}, Database={Database}, ReservationID={ReservationID}, FolioID={FolioID}",
                    traceId, smcRequest, pt.Connection.DataSource, pt.Connection.Database, reservationID, folioID);

                if (smcPayment)
                {
                    paymentStage = "CheckExistingReceipt";
                    SmcPaymentService.LockRequest(pt.Connection, pt.Transaction, smcRequest);
                    using var duplicate = new SqlCommand("SELECT FolioID,ReservationID,Amount,Reference,UserID FROM dbo.FolioDetail WHERE Reference LIKE @prefix", pt.Connection, pt.Transaction);
                    duplicate.Parameters.AddWithValue("@prefix", "SMC:" + smcRequest.ToString("N") + ":%");
                    using (var reader = duplicate.ExecuteReader())
                    {
                        if (reader.Read())
                        {
                            if (Convert.ToInt32(reader["FolioID"]) != folioID || Convert.ToInt32(reader["ReservationID"]) != reservationID ||
                                Convert.ToInt32(reader["UserID"]) != HttpContext.Session.GetInt32("UserID") ||
                                !Convert.ToString(reader["Reference"])!.StartsWith($"SMC:{smcRequest:N}:{smcCard}:", StringComparison.Ordinal))
                                throw new InvalidOperationException("This request ID has already been used for another payment.");
                            if (Request.Form["settleFolio"] != "1" && -Convert.ToDecimal(reader["Amount"]) != decimal.Parse(Request.Form["amount"].ToString(), System.Globalization.CultureInfo.InvariantCulture))
                                throw new InvalidOperationException("This payment was completed with a different amount. Reopen Payment to create a new request.");
                            decimal paidAmount = -Convert.ToDecimal(reader["Amount"]);
                            string paidReference = Convert.ToString(reader["Reference"])!;
                            reader.Close();
                            smcService!.EvaluateBenefit(pt.Connection, pt.Transaction, smcCard, folioID, reservationID, true, smcRequest, paidAmount, HttpContext.Session.GetString("LoginName") ?? "PMS");
                            int verifiedFolio = paidAmount == 0 ? 0 : smcService!.VerifyPayment(pt.Connection, pt.Transaction, smcCard, paidAmount,
                                folioID, reservationID, HttpContext.Session.GetString("LoginName") ?? "PMS", smcRequest);
                            if (paidReference != $"SMC:{smcRequest:N}:{smcCard}:{verifiedFolio}")
                                throw new InvalidOperationException("The PMS receipt does not match its SMC payment. Reconciliation is required.");
                            paymentStage = "CommitVerifiedReceipt";
                            pt.CommitTransaction();
                            _logger.LogInformation("Card payment retry verified. TraceId={TraceId}, RequestId={RequestId}, FolioID={FolioID}", traceId, smcRequest, folioID);
                            return Json(new { code = 0, msg = "This payment was already completed. The card has not been charged again." });
                        }
                    }
                    using var code = new SqlCommand("SELECT t.ID FROM dbo.Transactions t JOIN dbo.TransactionGroup g ON g.ID=t.TransactionGroupID WHERE t.Code=@code AND t.IsActive=1 AND g.Code='PAY'", pt.Connection, pt.Transaction);
                    code.Parameters.AddWithValue("@code", smcService!.PaymentCode);
                    var configuredId = code.ExecuteScalar();
                    if (configuredId == null) throw new InvalidOperationException("The card payment code has not been configured.");
                    transID = Convert.ToInt32(configuredId);
                }

                if (transID <= 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find payment code" });
                }
                List<FolioModel> folio = PropertyUtils.ConvertToList<FolioModel>(FolioBO.Instance.FindByAttribute("ReservationID", reservationID)).Where(x => x.ID == int.Parse(Request.Form["folioNoID"].ToString())).ToList();
                if (folio.Count < 1)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = $"Could not find Folio. Please check Folio" });

                }
                // Settlement (Interim Bill / Early Departure): server tự lấy đúng số dư folio làm số tiền
                // và không bắt đăng nhập ca; chưa có ca trên trình duyệt thì lấy ca đang mở của người dùng
                bool settleFolio = Request.Form["settleFolio"] == "1";
                int shiftID;
                string shiftName = Request.Form["shiftName"].ToString();
                decimal amount;
                if (settleFolio)
                {
                    if (!int.TryParse(Request.Form["shiftID"].ToString(), out shiftID) || shiftID <= 0)
                    {
                        int.TryParse(Request.Form["userID"].ToString(), out int shiftUserID);
                        if (smcPayment) shiftUserID = HttpContext.Session.GetInt32("UserID")!.Value;
                        DataTable openShift = TextUtils.Select(
                            $"SELECT TOP 1 ID, UserName FROM Shift WITH (NOLOCK) WHERE UserID = {shiftUserID} AND Status = 0 ORDER BY ID DESC");
                        shiftID = openShift.Rows.Count > 0 ? Convert.ToInt32(openShift.Rows[0]["ID"]) : 0;
                        shiftName = openShift.Rows.Count > 0 ? openShift.Rows[0]["UserName"].ToString() ?? "" : "";
                    }
                    DataTable due = TextUtils.Select($"SELECT ISNULL(dbo.getBalanceOfFolio({folio[0].ID}, 'VND'), 0)");
                    amount = Convert.ToDecimal(due.Rows[0][0]);
                    if (amount == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "This folio has no VND balance to settle." });
                    }
                }
                else
                {
                    shiftID = int.Parse(Request.Form["shiftID"].ToString());
                    amount = smcPayment
                        ? decimal.Parse(Request.Form["amount"].ToString(), System.Globalization.CultureInfo.InvariantCulture)
                        : decimal.Parse(Request.Form["amount"].ToString());
                }

                int smcFolioId = 0;
                if (smcPayment)
                {
                    if (shiftID <= 0) throw new InvalidOperationException("Please sign in to a cashier shift before making a payment.");
                    using var shift = new SqlCommand("SELECT COUNT(*) FROM dbo.Shift WITH(UPDLOCK,HOLDLOCK) WHERE ID=@id AND UserID=@user AND Status=0", pt.Connection, pt.Transaction);
                    shift.Parameters.AddWithValue("@id", shiftID);
                    shift.Parameters.AddWithValue("@user", HttpContext.Session.GetInt32("UserID")!.Value);
                    if (Convert.ToInt32(shift.ExecuteScalar()) != 1) throw new InvalidOperationException("The cashier shift is invalid or has been closed.");
                    var actor = HttpContext.Session.GetString("LoginName") ?? "PMS";
                    decimal expectedNet = decimal.Parse(Request.Form["benefitNet"].ToString(), CultureInfo.InvariantCulture);
                    paymentStage = "EvaluateBenefit";
                    var benefit = smcService!.EvaluateBenefit(pt.Connection, pt.Transaction, smcCard, folioID, reservationID, true, smcRequest, expectedNet, actor);
                    paymentStage = "PostBenefitAdjustments";
                    smcService.PostBenefitAdjustments(pt, benefit, folioID, reservationID, shiftID, HttpContext.Session.GetInt32("UserID")!.Value, actor, smcRequest);
                    amount = benefit.NetAmount;
                    paymentStage = "ReadWallet";
                    var card = smcService.Lookup(pt.Connection, pt.Transaction, smcCard);
                    paymentStage = "DebitWallet";
                    smcFolioId = amount == 0 ? 0 : smcService.Debit(pt.Connection, pt.Transaction, card, amount, folioID, reservationID, actor, smcRequest);
                    paymentStage = "AttachBenefit";
                    smcService.AttachBenefit(pt.Connection, pt.Transaction, smcRequest, smcFolioId);
                }

                paymentStage = "CreateReceipt";
                TransactionsModel trans = (TransactionsModel)TransactionsBO.Instance.FindByPrimaryKey(transID);
                // Benefits above have already inserted uncommitted FolioDetail rows.
                // The BO numbering helpers open a second connection and can wait on
                // this transaction's own locks. Use the new receipt ID, as posting does.

                #region insert vào folio detail
                FolioDetailModel folioDetail = new FolioDetailModel();
                folioDetail.UserID = smcPayment ? HttpContext.Session.GetInt32("UserID")!.Value : int.Parse(Request.Form["userID"].ToString());
                folioDetail.ShiftID = shiftID;
                folioDetail.UserName = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                folioDetail.CashierNo = shiftName;
                folioDetail.ReservationID = folioDetail.OriginReservationID = reservationID;
                folioDetail.FolioID = folioDetail.OriginFolioID = folio[0].ID;
                folioDetail.InvoiceNo = "0";
                folioDetail.TransactionNo = "0";
                folioDetail.ReceiptNo = "";
                folioDetail.TransactionDate = TextUtils.GetBusinessDateTime();
                folioDetail.ProfitCenterID = 2;
                folioDetail.ProfitCenterCode = "0";
                folioDetail.TransactionGroupID = trans.TransactionGroupID;
                folioDetail.TransactionSubgroupID = trans.TransactionSubGroupID;
                folioDetail.GroupCode = trans.GroupCode;
                folioDetail.SubgroupCode = trans.SubgroupCode;
                folioDetail.GroupType = trans.GroupType;
                folioDetail.TransactionCode = trans.Code;

                folioDetail.Reference = Request.Form["reference"].ToString();
                if (smcPayment)
                {
                    folioDetail.Reference = $"SMC:{smcRequest:N}:{smcCard}:{smcFolioId}";
                    folioDetail.Supplement = "SMC card " + smcCard + "; SMC Folio " + smcFolioId;
                    folioDetail.ReceiptNo = smcFolioId.ToString();
                }

                folioDetail.ArticleCode = "";

                folioDetail.Status = false;

                folioDetail.RowState = 1;
                folioDetail.PostType = 1;

                folioDetail.IsSplit = false;
                folioDetail.Quantity = 1;
                folioDetail.Price = 0 - amount;
                folioDetail.Amount = 0 - amount;
                folioDetail.CurrencyID = folioDetail.CurrencyMaster = "VND";
                folioDetail.AmountMaster = 0 - amount;
                folioDetail.Description = trans.Description;
                if (smcPayment) folioDetail.Description = "Internal card payment";
                folioDetail.AmountBeforeTax = folioDetail.AmountMasterBeforeTax = 0 - amount;
                folioDetail.AmountGross = folioDetail.AmountMasterGross = 0 - amount;
                folioDetail.RoomType = "";
                folioDetail.RoomTypeID = 0;
                folioDetail.UserInsertID = folioDetail.UserUpdateID = folioDetail.UserID;
                folioDetail.CreateDate = folioDetail.UpdateDate = DateTime.Now;
                folioDetail.RoomID = 0;
                folioDetail.Property = folioDetail.CheckNo = folioDetail.OriginARNo = "";
                folioDetail.IsPostedAR = false;
                folioDetail.ARTransID = 0;
                folioDetail.IsTransfer = false;
                folioDetail.ID = (int)pt.Insert(folioDetail);
                receiptID = folioDetail.ID;
                folioDetail.InvoiceNo = folioDetail.TransactionNo = folioDetail.ID.ToString(CultureInfo.InvariantCulture);
                pt.Update(folioDetail);
                InsertPostingHistory(pt, folioDetail, "[PAY]", 9);
                #endregion

                #region update lại balance của reservation và folio
                // Như WinForms: folio chỉ tính dòng của folio đó, booking chỉ tính các folio của chính nó
                string balanceError = "";
                paymentStage = "UpdateBalances";
                if (!CasheringUtils.UpdateBalance(reservationID, folio[0].ID, pt, ref balanceError))
                    throw new Exception(balanceError);
                #endregion
                using var balanceCommand = new SqlCommand("SELECT BalanceVND FROM dbo.Folio WHERE ID=@id", pt.Connection, pt.Transaction);
                balanceCommand.Parameters.AddWithValue("@id", folio[0].ID);
                decimal folioBalance = Convert.ToDecimal(balanceCommand.ExecuteScalar());
                paymentStage = "CommitPayment";
                pt.CommitTransaction();
                _logger.LogInformation("Card payment committed. TraceId={TraceId}, RequestId={RequestId}, ReservationID={ReservationID}, FolioID={FolioID}, ReceiptID={ReceiptID}, SmcFolioID={SmcFolioID}, Amount={Amount}, BalanceVND={BalanceVND}",
                    traceId, smcRequest, reservationID, folioID, receiptID, smcFolioId, amount, folioBalance);
                return Json(new { code = 0, msg = "Payment was posted successfully", balanceVND = folioBalance, receiptId = receiptID, paymentRequestId = smcRequest, traceId });

            }
            catch (Exception ex)
            {
                try { pt.RollBack(); } catch (InvalidOperationException) { } catch (NullReferenceException) { }
                _logger.LogError(ex, "Card payment failed. TraceId={TraceId}, RequestId={RequestId}, Stage={Stage}, ReservationID={ReservationID}, FolioID={FolioID}, ReceiptID={ReceiptID}",
                    traceId, smcRequest, paymentStage, reservationID, folioID, receiptID);
                return Json(new { code = 1, msg = ex.Message + " (Mã tra cứu: " + traceId + ")", traceId });
            }
            finally
            {
                pt.CloseConnection();
            }
        }

        /// <summary>
        /// Balance / Total trên đầu màn Billing = tổng các folio của booking đang mở (tab 1, 2...),
        /// không cộng folio master (M1) của booking Master.
        /// Đồng thời tính lại số dư lưu trong DB của từng folio đó, vì Check Out dựa vào số này.
        /// </summary>
        [HttpGet]
        public async Task<IActionResult> GetBalanceVND(int rsvID)
        {
            try
            {
                List<ReservationModel> posting = ReservationBO.GetBalanceVND(rsvID);
                if (posting != null && posting.Count > 0)
                {
                    List<FolioModel> tabs = FolioBO.GetFolioNo(rsvID);
                    decimal balance = 0, total = 0;
                    // Vẫn tính lại số dư cho mọi tab, kể cả M1
                    if (tabs.Count > 0) RefreshFolioBalances(tabs);

                    // M1 thuộc booking Master nên bị loại; nếu đang mở chính booking Master thì folio của nó vẫn được tính
                    List<FolioModel> ownFolios = tabs.Where(t => t.ReservationID == rsvID).ToList();
                    if (ownFolios.Count > 0)
                    {
                        string folioIds = string.Join(",", ownFolios.Select(t => t.ID));
                        // Cùng điều kiện với dbo.getBalanceOfFolio (công thức của WinForms)
                        DataTable sum = TextUtils.Select(
                            "SELECT ISNULL(SUM(Amount), 0), ISNULL(SUM(CASE WHEN Amount > 0 THEN Amount ELSE 0 END), 0) " +
                            "FROM FolioDetail WITH (READCOMMITTEDLOCK) " +
                            $"WHERE FolioID IN ({folioIds}) AND CurrencyID = 'VND' AND RowState = 1 AND Status = 0 " +
                            "AND TransactionCode <> ISNULL(dbo.fnGetConfigsystem('CheckedInDepositCode'), '')");
                        balance = Convert.ToDecimal(sum.Rows[0][0]);
                        total = Convert.ToDecimal(sum.Rows[0][1]);
                    }

                    // Chỉ gán vào dữ liệu trả về để hiển thị, không ghi tổng các tab vào booking
                    posting[0].BalanceVND = balance;
                    posting[0].TotalAmount = total;
                }
                return Json(posting);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        private static void RefreshReservationBalances(int reservationId, ProcessTransactions transaction)
        {
            var folios = PropertyUtils.ConvertToList<FolioModel>(FolioBO.Instance.FindByAttribute("ReservationID", reservationId));
            foreach (var folio in folios)
            {
                string error = "";
                if (!CasheringUtils.UpdateBalance(reservationId, folio.ID, transaction, ref error))
                    throw new Exception(error);
            }
        }

        private static void RefreshFolioBalances(List<FolioModel> folios)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                foreach (FolioModel folio in folios)
                {
                    string error = "";
                    if (!CasheringUtils.UpdateBalance(folio.ReservationID, folio.ID, pt, ref error))
                        throw new Exception(error);
                }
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
        #endregion

        #region Billing: Create Folio
        [HttpPost]
        public ActionResult CreateFolio([FromBody] FolioModel model)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();

                var res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(model.ReservationID);

                if (model.IsMasterFolio == true)
                {
                    var masterRes = ReservationBO.Instance.FindByAttribute("ConfirmationNo", res.ConfirmationNo)
                                                          .Cast<ReservationModel>()
                                                          .FirstOrDefault(r => r.PostingMaster == true);
                    if (masterRes != null)
                    {
                        model.ReservationID = masterRes.ID;
                        res = masterRes;
                    }
                }

                List<FolioModel> existingFolios;
                if (model.IsMasterFolio == true)
                    existingFolios = FolioBO.Instance.FindByAttribute("ConfirmationNo", res.ConfirmationNo).Cast<FolioModel>().ToList();
                else
                    existingFolios = FolioBO.Instance.FindByAttribute("ReservationID", model.ReservationID).Cast<FolioModel>().ToList();

                var usedFolioNos = existingFolios.Where(x => x.IsMasterFolio == model.IsMasterFolio)
                                                 .Select(x => x.FolioNo).ToList();

                if (usedFolioNos.Contains(model.FolioNo))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = $"Window {model.FolioNo} is already in use. Please select another window!" });
                }

                if (model.IsMasterFolio == true)
                {
                    if (model.ProfileID <= 0 || model.ProfileID == res.ProfileIndividualId)
                    {
                        model.ProfileID = res.ProfileCompanyId > 0 ? res.ProfileCompanyId : (res.ProfileAgentId > 0 ? res.ProfileAgentId : res.ProfileGroupId);
                        DataTable dtProfile = TextUtils.Select($"SELECT Account FROM Profile WHERE ID = {model.ProfileID}");
                        if (dtProfile.Rows.Count > 0) model.AccountName = dtProfile.Rows[0]["Account"].ToString();
                    }
                }

                model.IsPrintVAT = false;
                model.FolioDate = TextUtils.GetBusinessDate();
                model.CreateDate = model.UpdateDate = DateTime.Now;
                FolioBO.Instance.Insert(model);

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Folio created successfully", folioNo = model.FolioNo, profileName = model.AccountName });
            }
            catch (Exception ex)
            {
                pt.RollBack();
                return Json(new { code = 1, msg = ex.Message });
            }
            finally { pt.CloseConnection(); }
        }
        #endregion

        #region DatVP __ Billing: Delete Folio
        [HttpPost]
        public ActionResult DeleteFolio()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                string folioNoRaw = Request.Form["folioNo"];
                if (!int.TryParse(folioNoRaw, out int folioNo))
                {
                    return Json(new { code = 1, msg = "Invalid folio number." });
                }

                List<FolioDetailModel> folioDetail = PropertyUtils.ConvertToList<FolioDetailModel>(
                    FolioDetailBO.Instance.FindByAttribute("FolioID", folioNo)
                );
                if (folioDetail.Count > 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Can not delete this folio" });
                }
                FolioBO.Instance.Delete(folioNo);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Delete folio was created successfully" });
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

        #region DatVP __ Billing: Lock Folio
        [HttpPost]
        public ActionResult LockFolioOnly()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                int folioNo = int.Parse(Request.Form["folioNo"].ToString());
                FolioModel folioModel = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioNo);

                if (folioModel == null || folioModel.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio" });
                }
                folioModel.Status = true;
                FolioBO.Instance.Update(folioModel);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Folio was locked " });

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
        public ActionResult LockFolio()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                // Lấy chuỗi folioNo từ Request.Form
                string folioNo = Request.Form["folioNo"];

                // Kiểm tra dữ liệu
                if (string.IsNullOrEmpty(folioNo))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio" });
                }

                // Tách chuỗi thành mảng và chuyển thành List<int>
                List<int> folioIds;
                try
                {
                    folioIds = folioNo.Split(',')
                                     .Select(x => int.Parse(x.Trim()))
                                     .ToList();
                }
                catch (FormatException)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio" });
                }

                // Kiểm tra danh sách
                if (folioIds.Count == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Coud not find folio" });
                }
                foreach (var item in folioIds)
                {
                    FolioModel folioModel = (FolioModel)FolioBO.Instance.FindByPrimaryKey(item);

                    if (folioModel == null || folioModel.ID == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Could not find folio" });
                    }
                    folioModel.Status = true;
                    FolioBO.Instance.Update(folioModel);
                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Folio was locked " });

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

        #region DatVP __ Billing: UnLock Folio
        [HttpPost]
        public ActionResult UnLockFolioOnly()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                int folioNo = int.Parse(Request.Form["folioNo"].ToString());
                FolioModel folioModel = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioNo);

                if (folioModel == null || folioModel.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio" });
                }
                folioModel.Status = false;
                FolioBO.Instance.Update(folioModel);
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Folio was unlocked " });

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
        public ActionResult UnLockFolio()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                // Lấy chuỗi folioNo từ Request.Form
                string folioNo = Request.Form["folioNo"];

                // Kiểm tra dữ liệu
                if (string.IsNullOrEmpty(folioNo))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio" });
                }

                // Tách chuỗi thành mảng và chuyển thành List<int>
                List<int> folioIds;
                try
                {
                    folioIds = folioNo.Split(',')
                                     .Select(x => int.Parse(x.Trim()))
                                     .ToList();
                }
                catch (FormatException)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio" });
                }

                // Kiểm tra danh sách
                if (folioIds.Count == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Coud not find folio" });
                }
                foreach (var item in folioIds)
                {
                    FolioModel folioModel = (FolioModel)FolioBO.Instance.FindByPrimaryKey(item);

                    if (folioModel == null || folioModel.ID == 0)
                    {
                        pt.RollBack();
                        return Json(new { code = 1, msg = "Could not find folio" });
                    }
                    folioModel.Status = false;
                    FolioBO.Instance.Update(folioModel);
                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Folio was unlocked " });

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

        #region DatVP __ Billing: Posting History
        [HttpGet]
        public async Task<IActionResult> PostingHistory(int type, int invoiceNo, int folioID)
        {
            try
            {
                List<PostingHistoryModel> posting = new List<PostingHistoryModel>();
                if (type == 1)
                {
                    posting = PostingHistoryBO.GetPostingHistoryByFolio(folioID);
                }
                else
                {
                    posting = PostingHistoryBO.GetPostingHistoryByInvoiceNo(invoiceNo);
                }

                return Json(posting);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region DatVP __ Billing: Delete Transaction
        [HttpPost]
        public ActionResult DeleteTransaction(List<int> folioDetailID, string reasonCode, string reasonText)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                foreach (var item in folioDetailID)
                {
                    FolioDetailModel folioDetailModel = (FolioDetailModel)FolioDetailBO.Instance.FindByPrimaryKey(item);
                    if (folioDetailModel == null || folioDetailModel.ID == 0) continue;
                    List<FolioDetailModel> folioDetail = PropertyUtils.ConvertToList<FolioDetailModel>(FolioDetailBO.Instance.FindByAttribute("TransactionNo", folioDetailModel.TransactionNo));
                    if (folioDetail.Count > 0)
                    {
                        foreach (var folioItem in folioDetail)
                        {
                            folioItem.Status = true;
                            FolioDetailBO.Instance.Update(folioItem);

                            #region lưu posting history
                            List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                            if (folioItem.RowState == 1)
                            {
                                PostingHistoryModel postingHistory = new PostingHistoryModel();
                                postingHistory.ActionType = 8;
                                postingHistory.ActionText = $"[DELETED] - {folioItem.TransactionCode} - {folioItem.Description}";
                                postingHistory.ActionDate = DateTime.Now;
                                postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                                postingHistory.Amount = folioItem.AmountMaster;
                                postingHistory.InvoiceNo = folioItem.InvoiceNo;
                                postingHistory.Supplement = "";
                                postingHistory.Code = folioItem.TransactionCode;
                                postingHistory.Description = folioItem.Description;
                                postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                                postingHistory.ReasonCode = reasonCode;
                                postingHistory.ReasonText = reasonText;
                                postingHistory.Terminal = "";
                                postingHistory.Machine = Environment.MachineName;
                                postingHistory.Action_FolioID = postingHistory.AfterAction_FolioID = folioItem.FolioID;
                                postingHistory.Property = "PMS";
                                PostingHistoryBO.Instance.Insert(postingHistory);
                            }

                            #endregion
                        }
                    }
                    #region update lại balance VND của folio và reservation
                    int reservationID = folioDetailModel.ReservationID;
                    decimal balance = FolioDetailBO.CalculateBalance(reservationID);
                    FolioModel folio = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioDetailModel.FolioID);
                    folio.BalanceVND = balance;
                    FolioBO.Instance.Update(folio);

                    // update balance reservation
                    ReservationModel res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(reservationID);
                    res.BalanceVND = balance;
                    ReservationBO.Instance.Update(res);
                    #endregion
                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Delete Transaction was successfully " });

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
        public async Task<IActionResult> GetDeletionReason()
        {
            try
            {
                List<CommentModel> users = PropertyUtils.ConvertToList<CommentModel>(CommentBO.Instance.FindByAttribute("CommentTypeID", 8));

                return Json(users);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public async Task<IActionResult> GetDeletionReasonByCode(string code)
        {
            try
            {
                CommentModel users = PropertyUtils.ConvertToList<CommentModel>(CommentBO.Instance.FindByAttribute("Code", code)).FirstOrDefault();

                return Json(users);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        #endregion

        #region Billing: Split Transaction
        private ActionResult TrySplitTransactionByProcedure(SplitTransactionDto request)
        {
            SqlParameter[] parameters =
            {
                new SqlParameter("@FolioDetailID", SqlDbType.Int) { Value = request.FolioDetailID },
                new SqlParameter("@DiscountAmount", SqlDbType.Decimal) { Precision = 18, Scale = 4, Value = request.DiscountAmount },
                new SqlParameter("@DiscountPercent", SqlDbType.Decimal) { Precision = 18, Scale = 4, Value = request.DiscountPercent },
                new SqlParameter("@Amount", SqlDbType.Decimal) { Precision = 18, Scale = 4, Value = request.Amount },
                new SqlParameter("@UserName", SqlDbType.NVarChar, 255) { Value = request.UserName ?? string.Empty },
                new SqlParameter("@UserID", SqlDbType.Int) { Value = request.UserID },
                new SqlParameter("@ShiftID", SqlDbType.Int) { Value = request.ShiftID },
                new SqlParameter("@ShiftName", SqlDbType.NVarChar, 255) { Value = request.ShiftName ?? string.Empty }
            };

            try
            {
                DataTable result = DataTableHelper.getTableData(SplitTransactionProcedureName, parameters);
                if (result.Rows.Count < 1)
                {
                    return Json(new { code = 0, msg = "Split transaction was successfully " });
                }

                DataRow row = result.Rows[0];
                int code = result.Columns.Contains("Code") ? Convert.ToInt32(row["Code"]) : 0;
                string msg = result.Columns.Contains("Msg")
                    ? row["Msg"]?.ToString() ?? string.Empty
                    : (code == 0 ? "Split transaction was successfully " : "Split transaction failed");

                return Json(new { code, msg });
            }
            catch (Exception ex)
            {
                if (IsMissingStoredProcedure(ex, SplitTransactionProcedureName))
                {
                    return null;
                }

                return Json(new { code = 1, msg = ex.Message });
            }
        }

        private static bool IsMissingStoredProcedure(Exception ex, string procedureName)
        {
            if (ex == null)
            {
                return false;
            }

            string message = ex.Message ?? string.Empty;
            return message.IndexOf("Could not find stored procedure", StringComparison.OrdinalIgnoreCase) >= 0
                && message.IndexOf(procedureName, StringComparison.OrdinalIgnoreCase) >= 0;
        }

        [HttpPost]
        public ActionResult SplitTransaction([FromBody] SplitTransactionDto request)
        {
            if (request == null)
            {
                return Json(new { code = 1, msg = "Request Data Invalid Or NULL" });
            }

            ActionResult splitProcedureResult = TrySplitTransactionByProcedure(request);
            if (splitProcedureResult != null)
            {
                return splitProcedureResult;
            }

            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                FolioDetailModel folioDetail = (FolioDetailModel)FolioDetailBO.Instance.FindByPrimaryKey(request.FolioDetailID);
                if (folioDetail == null || folioDetail.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 0, msg = "Could not find transaction to split " });

                }

                bool splitWholeInvoice = folioDetail.PostType == 3
                    && folioDetail.RowState == 1
                    && folioDetail.IsSplit
                    && !string.IsNullOrWhiteSpace(folioDetail.InvoiceNo);

                List<FolioDetailModel> listFolioDetail = splitWholeInvoice
                    ? PropertyUtils.ConvertToList<FolioDetailModel>(FolioDetailBO.Instance.FindByAttribute("InvoiceNo", folioDetail.InvoiceNo))
                        .OrderBy(x => x.RowState)
                        .ThenBy(x => x.TransactionNo)
                        .ThenBy(x => x.ID)
                        .ToList()
                    : PropertyUtils.ConvertToList<FolioDetailModel>(FolioDetailBO.Instance.FindByAttribute("TransactionNo", folioDetail.TransactionNo))
                        .OrderBy(x => x.RowState)
                        .ThenBy(x => x.ID)
                        .ToList();
                // percentMain là tỉ lệ của transaction sẽ được thêm, percentSub là tỉ lệ của transaction sẽ được update
                decimal percentMain = request.DiscountPercent / 100;
                decimal percentSub = (100 - request.DiscountPercent) / 100;
                if (request.DiscountAmount > 0)
                {
                    percentMain = request.DiscountAmount / request.Amount;
                    percentSub = (request.Amount - request.DiscountAmount) / request.Amount;
                }
                if (listFolioDetail.Count > 0)
                {
                    string newInvoiceNo = (FolioDetailBO.GetTopInvoiceNo() + 1).ToString();
                    int nextTransactionSeed = FolioDetailBO.GetTopTransactioNo();
                    int transactionOffset = 1;
                    Dictionary<string, string> transactionMap = new Dictionary<string, string>();
                    List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                    int lastFolioDetailId = listFolioDetail.Last().ID;

                    foreach (string sourceTransactionNo in listFolioDetail
                        .Select(x => x.TransactionNo)
                        .Where(x => !string.IsNullOrWhiteSpace(x))
                        .Distinct())
                    {
                        transactionMap[sourceTransactionNo] = (nextTransactionSeed + transactionOffset).ToString();
                        transactionOffset++;
                    }

                    string fallbackTransactionNo = (nextTransactionSeed + transactionOffset).ToString();

                    foreach (var item in listFolioDetail)
                    {
                        #region Insert 1 transaction theo transaction split 
                        FolioDetailModel folioDetailMain = (FolioDetailModel)item.Clone();
                        string clonedTransactionNo = transactionMap.ContainsKey(item.TransactionNo)
                            ? transactionMap[item.TransactionNo]
                            : fallbackTransactionNo;

                        folioDetailMain.Price = Math.Round(item.Price * percentMain);
                        folioDetailMain.Amount = Math.Round(item.Amount * percentMain);
                        folioDetailMain.AmountMaster = Math.Round(item.AmountMaster * percentMain);
                        folioDetailMain.AmountBeforeTax = Math.Round(item.AmountBeforeTax * percentMain);
                        folioDetailMain.AmountMasterBeforeTax = Math.Round(item.AmountMasterBeforeTax * percentMain);
                        folioDetailMain.AmountGross = Math.Round(item.AmountGross * percentMain);
                        folioDetailMain.AmountMasterGross = Math.Round(item.AmountMasterGross * percentMain);
                        folioDetailMain.ShiftID = request.ShiftID;
                        folioDetailMain.CashierNo = request.ShiftName?.ToString() ?? "";
                        folioDetailMain.UserID = request.UserID;
                        folioDetailMain.UserName = request.UserName;
                        folioDetailMain.ReservationID = folioDetailMain.OriginReservationID = item.ReservationID;
                        folioDetailMain.FolioID = folioDetailMain.OriginFolioID = item.FolioID;
                        folioDetailMain.InvoiceNo = newInvoiceNo;
                        folioDetailMain.TransactionNo = clonedTransactionNo;
                        folioDetailMain.ReceiptNo = item.ReceiptNo;
                        folioDetailMain.TransactionDate = item.TransactionDate;
                        folioDetailMain.ProfitCenterID = item.ProfitCenterID;
                        folioDetailMain.ProfitCenterCode = item.ProfitCenterCode;
                        folioDetailMain.TransactionGroupID = item.TransactionGroupID;
                        folioDetailMain.TransactionSubgroupID = item.TransactionSubgroupID;
                        folioDetailMain.GroupCode = item.GroupCode;
                        folioDetailMain.SubgroupCode = item.SubgroupCode;
                        folioDetailMain.GroupType = item.GroupType;
                        folioDetailMain.TransactionCode = item.TransactionCode;
                        folioDetailMain.ArticleCode = item.ArticleCode;
                        folioDetailMain.Status = item.Status;
                        folioDetailMain.RowState = item.RowState;
                        folioDetailMain.PostType = item.PostType;

                        folioDetailMain.IsSplit = item.IsSplit;
                        folioDetailMain.Quantity = item.Quantity;
                        folioDetailMain.CurrencyID = folioDetailMain.CurrencyMaster = item.CurrencyID;
                        folioDetailMain.Description = item.Description;
                        folioDetailMain.RoomType = item.RoomType;
                        folioDetailMain.RoomTypeID = item.RoomTypeID;
                        folioDetailMain.UserInsertID = folioDetailMain.UserUpdateID = request.UserID;
                        folioDetailMain.CreateDate = folioDetailMain.UpdateDate = DateTime.Now;
                        folioDetailMain.RoomID = item.RoomID;
                        folioDetailMain.Property = folioDetailMain.CheckNo = folioDetailMain.OriginARNo = item.Property;
                        folioDetailMain.IsPostedAR = item.IsPostedAR;
                        folioDetailMain.ARTransID = item.ARTransID;
                        folioDetailMain.IsTransfer = item.IsTransfer;
                        if (item.IsSplit == true)
                        {
                            folioDetailMain.Reference = $"{item.AmountMaster} split in to {folioDetailMain.AmountGross}";
                        }
                        FolioDetailBO.Instance.Insert(folioDetailMain);


                        #endregion

                        #region update lại transaction split
                        if (item.IsSplit == true)
                        {
                            item.Reference = $"{item.AmountMaster} split in to {item.AmountGross - folioDetailMain.AmountGross}";
                        }
                        item.Price = item.Price - folioDetailMain.Price;
                        item.Amount = item.Amount - folioDetailMain.Amount;
                        item.AmountMaster = item.AmountMaster - folioDetailMain.AmountMaster;
                        item.AmountBeforeTax = item.AmountBeforeTax - folioDetailMain.AmountBeforeTax;
                        item.AmountMasterBeforeTax = item.AmountMasterBeforeTax - folioDetailMain.AmountMasterBeforeTax;
                        item.AmountGross = item.AmountGross - folioDetailMain.AmountGross;
                        item.AmountMasterGross = item.AmountMasterGross - folioDetailMain.AmountMasterGross;
                        item.UserUpdateID = request.UserID;
                        item.UpdateDate = DateTime.Now;
                        FolioDetailBO.Instance.Update(item);
                        #endregion

                        #region lưu posting history 
                        if (folioDetailMain.RowState == 1)
                        {
                            PostingHistoryModel postingHistory = new PostingHistoryModel();
                            postingHistory.ActionType = 6;
                            postingHistory.ActionText = $"[SPLIT_TRANSACTION] - {folioDetailMain.TransactionCode} from {folioDetailMain.Reference}";
                            postingHistory.ActionDate = DateTime.Now;
                            postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                            postingHistory.Amount = folioDetailMain.AmountMaster;
                            postingHistory.InvoiceNo = folioDetailMain.InvoiceNo;
                            postingHistory.Supplement = "";
                            postingHistory.Code = folioDetailMain.TransactionCode;
                            postingHistory.Description = folioDetailMain.Description;
                            postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                            postingHistory.ReasonCode = "";
                            postingHistory.ReasonCode = "";
                            postingHistory.Terminal = "";
                            postingHistory.Machine = Environment.MachineName;
                            postingHistory.Action_FolioID = postingHistory.AfterAction_FolioID = folioDetailMain.FolioID;
                            postingHistory.Property = "PMS";
                            PostingHistoryBO.Instance.Insert(postingHistory);
                        }

                        if (item.RowState == 1)
                        {
                            PostingHistoryModel postingHistory = new PostingHistoryModel();
                            postingHistory.ActionType = 6;
                            postingHistory.ActionText = $"[SPLIT_TRANSACTION] - {item.TransactionCode} from {item.Reference}";
                            postingHistory.ActionDate = DateTime.Now;
                            postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                            postingHistory.Amount = item.AmountMaster;
                            postingHistory.InvoiceNo = item.InvoiceNo;
                            postingHistory.Supplement = "";
                            postingHistory.Code = item.TransactionCode;
                            postingHistory.Description = item.Description;
                            postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                            postingHistory.ReasonCode = "";
                            postingHistory.ReasonCode = "";
                            postingHistory.Terminal = "";
                            postingHistory.Machine = Environment.MachineName;
                            postingHistory.Action_FolioID = postingHistory.AfterAction_FolioID = item.FolioID;
                            postingHistory.Property = "PMS";
                            PostingHistoryBO.Instance.Insert(postingHistory);
                        }
                        #endregion

                        #region update lại balance VND của folio và reservation
                        if (item.ID == lastFolioDetailId)
                        {
                            RefreshReservationBalances(folioDetail.ReservationID, pt);
                        }
                        #endregion
                    }
                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Split transaction was successfully " });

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

        #region DatVP __ Billing: Transfer To Window
        [HttpPost]
        public ActionResult TransferToWindow(string userName, int userID, List<int> folioDetailID, int folioMasterID, int folioID)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                foreach (var item in folioDetailID)
                {
                    #region transfer transaction
                    List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                    FolioDetailModel folioDetailModel = (FolioDetailModel)FolioDetailBO.Instance.FindByPrimaryKey(item);
                    if (folioDetailModel == null || folioDetailModel.ID == 0) continue;
                    List<FolioDetailModel> folioDetail = PropertyUtils.ConvertToList<FolioDetailModel>(FolioDetailBO.Instance.FindByAttribute("TransactionNo", folioDetailModel.TransactionNo));
                    ReservationModel res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(folioDetailModel.ReservationID);

                    if (folioDetail.Count > 0)
                    {
                        foreach (var itemFolioDetail in folioDetail)
                        {
                            itemFolioDetail.FolioID = folioID;
                            itemFolioDetail.UserUpdateID = userID;
                            itemFolioDetail.UpdateDate = DateTime.Now;
                            itemFolioDetail.Supplement = $"<<< {res.LastName}-F[{folioMasterID}]";
                            FolioDetailBO.Instance.Update(itemFolioDetail);

                            if (itemFolioDetail.RowState == 1)
                            {
                                #region lưu posting history

                                PostingHistoryModel postingHistory = new PostingHistoryModel();
                                postingHistory.ActionType = 7;
                                postingHistory.ActionText = $"[TRANFERRED] - {itemFolioDetail.TransactionCode} - {itemFolioDetail.Description}";
                                postingHistory.ActionDate = DateTime.Now;
                                postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                                postingHistory.Amount = itemFolioDetail.AmountMaster;
                                postingHistory.InvoiceNo = itemFolioDetail.InvoiceNo;
                                postingHistory.Supplement = "";
                                postingHistory.Code = itemFolioDetail.TransactionCode;
                                postingHistory.Description = itemFolioDetail.Description;
                                postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                                postingHistory.ReasonCode = "";
                                postingHistory.ReasonCode = "";
                                postingHistory.Terminal = "";
                                postingHistory.Machine = Environment.MachineName;
                                postingHistory.Action_FolioID = folioMasterID;
                                postingHistory.AfterAction_FolioID = folioID;
                                postingHistory.Property = "PMS";
                                PostingHistoryBO.Instance.Insert(postingHistory);
                                #endregion
                            }

                        }

                        #region update lại balance VND của folio và reservation
                        foreach (int affectedFolioId in new[] { folioMasterID, folioID }.Distinct())
                        {
                            var affected = (FolioModel)FolioBO.Instance.FindByPrimaryKey(affectedFolioId);
                            string error = "";
                            if (!CasheringUtils.UpdateBalance(affected.ReservationID, affected.ID, pt, ref error))
                                throw new Exception(error);
                        }
                        #endregion
                    }
                    #endregion





                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Transfer transaction to window was successfully " });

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

        #region DatVP __ Billing: Transfer Transaction

        [HttpGet]
        public async Task<IActionResult> SearchGuestInRoom(string room, string name)
        {
            try
            {
                if (string.IsNullOrEmpty(room))
                {
                    room = "";
                }
                if (string.IsNullOrEmpty(name))
                {
                    name = "";
                }
                DataTable myData = _iTransferTransactionService.SearchGuestInRoom(room, name);

                var result = (from d in myData.AsEnumerable()

                              select new
                              {
                                  ReservationID = d["ReservationID"].ToString(),
                                  FolioID = d["FolioID"].ToString(),
                                  Room = d["Room"].ToString(),
                                  Name = d["Name"].ToString(),
                                  Balance = d["Balance"].ToString(),
                                  MainGuest = d["MainGuest"].ToString(),
                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpPost]
        public ActionResult TransferTransaction(string userName, int userID, List<int> folioDetailID, int folioMasterID, int folioID)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                FolioModel folioMasterCheck = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioMasterID);
                if (folioMasterCheck == null || folioMasterCheck.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio transfer " });

                }
                if (folioMasterCheck.Status == true)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Folio transfer was locked " });

                }
                FolioModel folioTransferedCheck = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioID);

                if (folioTransferedCheck == null || folioTransferedCheck.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find folio transfered " });

                }
                if (folioTransferedCheck.Status == true)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Folio transfered was locked " });

                }
                foreach (var item in folioDetailID)
                {
                    #region transfer transaction
                    List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());

                    FolioDetailModel folioDetailModel = (FolioDetailModel)FolioDetailBO.Instance.FindByPrimaryKey(item);
                    if (folioDetailModel == null || folioDetailModel.ID == 0) continue;
                    List<FolioDetailModel> folioDetail = PropertyUtils.ConvertToList<FolioDetailModel>(FolioDetailBO.Instance.FindByAttribute("TransactionNo", folioDetailModel.TransactionNo));
                    ReservationModel res = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(folioDetailModel.ReservationID);

                    if (folioDetail.Count > 0)
                    {
                        foreach (var itemFolioDetail in folioDetail)
                        {
                            itemFolioDetail.FolioID = folioID;
                            itemFolioDetail.UserUpdateID = userID;
                            itemFolioDetail.UpdateDate = DateTime.Now;
                            if (itemFolioDetail.RowState == 1)
                            {
                                itemFolioDetail.Supplement = $"<<< #{res.RoomNo},{res.LastName}-F{folioMasterID}";

                            }
                            FolioDetailBO.Instance.Update(itemFolioDetail);

                            if (itemFolioDetail.RowState == 1)
                            {
                                #region lưu posting history

                                PostingHistoryModel postingHistory = new PostingHistoryModel();
                                postingHistory.ActionType = 7;
                                postingHistory.ActionText = $"[TRANFERRED] - {itemFolioDetail.TransactionCode} - {itemFolioDetail.Description}";
                                postingHistory.ActionDate = DateTime.Now;
                                postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                                postingHistory.Amount = itemFolioDetail.AmountMaster;
                                postingHistory.InvoiceNo = itemFolioDetail.InvoiceNo;
                                postingHistory.Supplement = "";
                                postingHistory.Code = itemFolioDetail.TransactionCode;
                                postingHistory.Description = itemFolioDetail.Description;
                                postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                                postingHistory.ReasonCode = "";
                                postingHistory.ReasonCode = "";
                                postingHistory.Terminal = "";
                                postingHistory.Machine = Environment.MachineName;
                                postingHistory.Action_FolioID = folioMasterID;
                                postingHistory.AfterAction_FolioID = folioID;
                                postingHistory.Property = "PMS";
                                PostingHistoryBO.Instance.Insert(postingHistory);
                                #endregion
                            }
                        }

                        #region update lại balance VND của folio và reservation
                        decimal balance = FolioDetailBO.CalculateBalance(folioDetailModel.ReservationID);

                        FolioModel folioMaster = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioMasterID);
                        folioMaster.BalanceVND = balance;
                        FolioBO.Instance.Update(folioMaster);

                        FolioModel folio = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioID);
                        folio.BalanceVND = balance;
                        FolioBO.Instance.Update(folio);
                        // update balance reservation
                        res.BalanceVND = balance;
                        ReservationBO.Instance.Update(res);
                        #endregion
                    }
                    #endregion





                }
                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Transfer transaction to window was successfully " });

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

        #region DatVP __ Billing: Adjust Transaction
        [HttpGet]
        public async Task<IActionResult> CheckAdjustCode(string invoiceNo)
        {
            try
            {
                SqlParameter[] param =
                [
                    new SqlParameter("@sqlCommand",
                    $@"  select   a.TransactionNo,
                            a.TransactionCode+' - '+a.Description as Infor,
                            a.Amount,
                            a.CurrencyID,
                            a.ProfitCenterID,
                            a.ProfitCenterCode,
                            a.RoomTypeID,
                            a.RoomType,
                            c.Code as AdjCode,
                            a.RowState,
                            a.PostType
                        from FolioDetail as a WITH (NOLOCK),
                            Transactions as b WITH (NOLOCK),
                            Transactions as c  WITH (NOLOCK) 
                        where a.TransactionCode=b.Code 
                            and b.AdjustmentCode=c.Code 
                            and a.InvoiceNo ='{invoiceNo}' order by a.ID")
                        ];
                DataTable dataTable = DataTableHelper.getTableData("spSearchAllForTrans", param);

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
                return BadRequest(ex.Message);
            }

        }

        [HttpPost]
        public ActionResult PostAdjustmentTransaction()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                decimal price = 0;
                decimal priceNet = 0;
                if (!int.TryParse(Request.Form["postType"].ToString(), out int postType)) postType = 1;
                if (!int.TryParse(Request.Form["folioDetailAdjustID"].ToString(), out int folioDetailAdjustID)) folioDetailAdjustID = 0;

                FolioDetailModel folioAdjust = (FolioDetailModel)FolioDetailBO.Instance.FindByPrimaryKey(folioDetailAdjustID);
                if (folioAdjust != null && string.Equals(folioAdjust.TransactionCode, _configuration["SmcPayment:PaymentCode"] ?? "9402", StringComparison.OrdinalIgnoreCase))
                {
                    int user = HttpContext.Session.GetInt32("UserID") ?? 0;
                    if (user <= 0) throw new InvalidOperationException("Please sign in again.");
                    string requestedRefundText = Request.Form["adjustNet"].ToString();
                    if (!decimal.TryParse(requestedRefundText, NumberStyles.Any, CultureInfo.InvariantCulture, out decimal requestedRefund)
                        || Math.Abs(requestedRefund) != Math.Abs(folioAdjust.AmountMaster))
                        throw new InvalidOperationException("For a card payment, enter the full payment amount to reverse money and benefits together. Partial card refunds require reconciliation.");
                    new SmcPaymentService(_configuration).ReverseBenefitPayment(pt, folioAdjust, user, HttpContext.Session.GetString("LoginName") ?? "PMS", requestedRefund);
                    string refundBalanceError = "";
                    if (!CasheringUtils.UpdateBalance(folioAdjust.ReservationID, folioAdjust.FolioID, pt, ref refundBalanceError)) throw new Exception(refundBalanceError);
                    pt.CommitTransaction();
                    return Json(new { code = 0, msg = "Card payment reversed. Money and benefit uses restored." });
                }
                if (folioAdjust != null && ((folioAdjust.Reference ?? "").StartsWith("SMCB:", StringComparison.Ordinal) || (folioAdjust.Reference ?? "").StartsWith("SMCBREV:", StringComparison.Ordinal)))
                    throw new InvalidOperationException("Automatic card benefits must be reversed together with the original card payment.");
                if (folioAdjust == null || folioAdjust.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 0, msg = "Could not find transaction" });

                }

                if (postType == 1)
                {
                    if (!decimal.TryParse(Request.Form["adjustAmount"].ToString(), out price)) price = 0;
                    if (!decimal.TryParse(Request.Form["adjustNet"].ToString(), out priceNet)) priceNet = 0;
                }
                else
                {
                    if (!decimal.TryParse(Request.Form["percentage"].ToString(), out decimal percentage)) percentage = 0;
                    // Adjust transaction phải bám theo số tiền giao dịch thực tế đang hiển thị trên Billing grid.
                    // AmountBeforeTax/AmountGross có thể khác semantics theo từng loại row, nên lấy trực tiếp Amount.
                    price = folioAdjust.Amount * (percentage / 100);
                    priceNet = folioAdjust.Amount * (percentage / 100);
                }
                
                // Adjustments decrease balance, so we make sure amount is negative
                price = -Math.Abs(price);
                priceNet = -Math.Abs(priceNet);
                // tìm invoice lớn nhất 
                string invoiceNo = (FolioDetailBO.GetTopInvoiceNo() + 1).ToString();

                string transactionNo = (FolioDetailBO.GetTopTransactioNo()).ToString();

                string tranCode = Request.Form["transCode"].ToString();
                if (string.IsNullOrEmpty(tranCode))
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Please choose Transaction/Article!" });

                }
                if (string.Equals(tranCode, _configuration["SmcPayment:PaymentCode"] ?? "9402", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Card payment adjustments must be reconciled through SMC.");
                List<TransactionsModel> transMain = PropertyUtils.ConvertToList<TransactionsModel>(TransactionsBO.Instance.FindByAttribute("Code", tranCode));
                if (transMain.Count > 0 && string.Equals(transMain[0].AdjustmentCode, _configuration["SmcPayment:PaymentCode"] ?? "9402", StringComparison.OrdinalIgnoreCase))
                    throw new InvalidOperationException("Use Card Payment so SMC can confirm the wallet debit.");
                List<TransactionsModel> trans = PropertyUtils.ConvertToList<TransactionsModel>(TransactionsBO.Instance.FindByAttribute("Code", transMain[0].AdjustmentCode));

                if (trans.Count < 1)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = "Could not find Transaction!" });

                }


                // tìm folio của reservation
                if (!int.TryParse(Request.Form["folioID"].ToString(), out int folioID)) folioID = 0;
                FolioModel folio = (FolioModel)FolioBO.Instance.FindByPrimaryKey(folioID);
                if (folio == null || folio.ID == 0)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = $"Could not find Folio. Please check Folio" });

                }

                if (folio.Status == true)
                {
                    pt.RollBack();
                    return Json(new { code = 1, msg = $"Can not post. Folio has been being locked" });

                }
                if (!int.TryParse(Request.Form["shiftID"].ToString(), out int shiftID)) shiftID = 0;
                string shiftName = Request.Form["shiftName"].ToString();
                #region lưu transaction chính vào folio detail
                // kiểm tra xem transaction chọn để post có article không
                FolioDetailModel folioArticle = new FolioDetailModel();
                if (!int.TryParse(Request.Form["userID"].ToString(), out int userID)) userID = 0;
                folioArticle.UserID = userID;
                folioArticle.ShiftID = shiftID;
                folioArticle.CashierNo = shiftName;
                folioArticle.UserName = Request.Form["userName"].ToString();
                if (!int.TryParse(Request.Form["rsvID"].ToString(), out int rsvID)) rsvID = 0;
                folioArticle.ReservationID = folioArticle.OriginReservationID = rsvID;
                folioArticle.FolioID = folioArticle.OriginFolioID = folio.ID;
                folioArticle.InvoiceNo = invoiceNo;
                folioArticle.TransactionNo = transactionNo;
                folioArticle.ReceiptNo = "";
                folioArticle.TransactionDate = businessDateModel[0].BusinessDate;
                folioArticle.ProfitCenterID = 2;
                folioArticle.ProfitCenterCode = "0";
                folioArticle.TransactionGroupID = trans[0].TransactionGroupID;
                folioArticle.TransactionSubgroupID = trans[0].TransactionSubGroupID;
                folioArticle.GroupCode = trans[0].GroupCode;
                folioArticle.SubgroupCode = trans[0].SubgroupCode;
                folioArticle.GroupType = trans[0].GroupType;
                folioArticle.TransactionCode = trans[0].Code;
                folioArticle.ArticleCode = "";
                folioArticle.Reference = Request.Form["reference"].ToString();

                folioArticle.Status = false;
                folioArticle.RowState = 1;
                folioArticle.PostType = 2;

                folioArticle.IsSplit = true;
                folioArticle.Quantity = 1;
                folioArticle.Price = priceNet;
                folioArticle.Amount = priceNet;
                folioArticle.CurrencyID = folioArticle.CurrencyMaster = "VND";
                folioArticle.AmountMaster = priceNet;
                folioArticle.Description = trans[0].Description;
                folioArticle.AmountBeforeTax = folioArticle.AmountMasterBeforeTax = price;
                folioArticle.AmountGross = folioArticle.AmountMasterGross = priceNet; ;
                folioArticle.RoomType = "";
                folioArticle.RoomTypeID = 0;
                folioArticle.UserInsertID = folioArticle.UserUpdateID = userID;
                folioArticle.CreateDate = folioArticle.UpdateDate = DateTime.Now;
                if (!int.TryParse(Request.Form["roomID"].ToString(), out int roomID)) roomID = 0;
                folioArticle.RoomID = roomID;
                folioArticle.Property = folioArticle.CheckNo = folioArticle.OriginARNo = "";
                folioArticle.IsPostedAR = false;
                folioArticle.ARTransID = 0;
                folioArticle.IsTransfer = false;
                FolioDetailBO.Instance.Insert(folioArticle);
                #endregion

                #region lưu transaction từ generate transaction và folio detail
                List<GenerateTransactionModel> generateTransaction = PropertyUtils.ConvertToList<GenerateTransactionModel>(GenerateTransactionBO.Instance.FindByAttribute("TransactionCode", tranCode));
                if (generateTransaction.Count > 0)
                {
                    bool isVat = false;
                    bool isSvc = false;
                    int indexVat = -1;
                    int indexSvc = -1;
                    // Kiểm tra xem generate transaction có Tax không
                    for (int i = 0; i < generateTransaction.Count; i++)
                    {
                        if (string.Equals(generateTransaction[i].GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(generateTransaction[i].SubgroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                        {
                            isVat = true;
                            indexVat = i;
                            break;
                        }
                    }
                    // Kiểm tra xem generate transaction có Svc không
                    for (int i = 0; i < generateTransaction.Count; i++)
                    {
                        if (string.Equals(generateTransaction[i].GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(generateTransaction[i].SubgroupCode, "SVC", StringComparison.OrdinalIgnoreCase))
                        {
                            isSvc = true;
                            indexSvc = i;
                            break;
                        }
                    }
                    foreach (var item in generateTransaction)
                    {
                        if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.SubgroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                        {
                            FolioDetailModel folioSub = new FolioDetailModel();
                            folioSub.UserID = int.Parse(Request.Form["userID"].ToString());
                            folioSub.UserName = Request.Form["userName"].ToString();
                            folioSub.ReservationID = folioSub.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                            folioSub.FolioID = folioSub.OriginFolioID = folio.ID;
                            folioSub.InvoiceNo = invoiceNo;
                            folioSub.ShiftID = shiftID;
                            folioSub.CashierNo = shiftName;
                            folioSub.TransactionNo = transactionNo;
                            folioSub.ReceiptNo = "";
                            folioSub.TransactionDate = businessDateModel[0].BusinessDate;
                            folioSub.ProfitCenterID = 2;
                            folioSub.ProfitCenterCode = "0";
                            folioSub.TransactionGroupID = item.TransactionGroupID;
                            folioSub.TransactionSubgroupID = item.TransactionSubGroupID;
                            folioSub.GroupCode = item.GroupCode;
                            folioSub.SubgroupCode = item.SubgroupCode;
                            folioSub.GroupType = item.GroupType;
                            folioSub.TransactionCode = item.TransactionCodeDetail;
                            folioSub.ArticleCode = "";
                            folioSub.Status = false;
                            folioSub.RowState = 2;
                            folioSub.PostType = 2;

                            folioSub.IsSplit = false;
                            folioSub.Quantity = 1;
                            if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                            {
                                folioSub.Price = priceNet * (item.Percentage / 100) / (1 + (item.Percentage / 100));
                            }
                            folioSub.Amount = folioSub.AmountMaster = folioSub.AmountBeforeTax = folioSub.AmountMasterBeforeTax = folioSub.AmountGross = folioSub.AmountMasterGross = folioSub.Price * folioSub.Quantity;
                            folioSub.CurrencyID = folioSub.CurrencyMaster = "VND";
                            folioSub.Description = item.Description;
                            folioSub.Reference = "";
                            folioSub.RoomType = "";
                            folioSub.RoomTypeID = 0;
                            folioSub.UserInsertID = folioSub.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                            folioSub.CreateDate = folioSub.UpdateDate = DateTime.Now;
                            folioSub.RoomID = int.Parse(Request.Form["roomID"].ToString());
                            folioSub.Property = folioSub.CheckNo = folioSub.OriginARNo = "";
                            folioSub.IsPostedAR = false;
                            folioSub.ARTransID = 0;
                            folioSub.IsTransfer = false;
                            FolioDetailBO.Instance.Insert(folioSub);
                        }

                        else if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.SubgroupCode, "SVC", StringComparison.OrdinalIgnoreCase))
                        {
                            decimal priceVat = 0;
                            if (isVat == true)
                            {
                                decimal percent = generateTransaction.Where(x => string.Equals(x.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(x.SubgroupCode, "Tax", StringComparison.OrdinalIgnoreCase)).FirstOrDefault().Percentage;
                                priceVat = priceNet * (percent / 100) / (1 + (percent / 100));

                            }
                            FolioDetailModel folioSub = new FolioDetailModel();
                            folioSub.UserID = int.Parse(Request.Form["userID"].ToString());
                            folioSub.UserName = Request.Form["userName"].ToString();
                            folioSub.ReservationID = folioSub.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                            folioSub.FolioID = folioSub.OriginFolioID = folio.ID;
                            folioSub.InvoiceNo = invoiceNo;
                            folioSub.ShiftID = shiftID;
                            folioSub.CashierNo = shiftName;
                            folioSub.TransactionNo = transactionNo;
                            folioSub.ReceiptNo = "";
                            folioSub.TransactionDate = businessDateModel[0].BusinessDate;
                            folioSub.ProfitCenterID = 2;
                            folioSub.ProfitCenterCode = "0";
                            folioSub.TransactionGroupID = item.TransactionGroupID;
                            folioSub.TransactionSubgroupID = item.TransactionSubGroupID;
                            folioSub.GroupCode = item.GroupCode;
                            folioSub.SubgroupCode = item.SubgroupCode;
                            folioSub.GroupType = item.GroupType;
                            folioSub.TransactionCode = item.TransactionCodeDetail;
                            folioSub.ArticleCode = "";
                            folioSub.Status = false;

                            folioSub.RowState = 2;
                            folioSub.PostType = 2;
                            folioSub.IsSplit = false;
                            folioSub.Quantity = 1;
                            if (string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase) && string.Equals(item.GroupCode, "Tax", StringComparison.OrdinalIgnoreCase))
                            {
                                folioSub.Price = (priceNet - priceVat) * (item.Percentage / 100) / (1 + (item.Percentage / 100));
                            }
                            folioSub.Amount = folioSub.AmountMaster = folioSub.AmountBeforeTax = folioSub.AmountMasterBeforeTax = folioSub.AmountGross = folioSub.AmountMasterGross = folioSub.Price * folioSub.Quantity;
                            folioSub.CurrencyID = folioSub.CurrencyMaster = "VND";
                            folioSub.Description = item.Description;
                            folioSub.Reference = "";
                            folioSub.RoomType = "";
                            folioSub.RoomTypeID = 0;
                            folioSub.UserInsertID = folioSub.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                            folioSub.CreateDate = folioSub.UpdateDate = DateTime.Now;
                            folioSub.RoomID = int.Parse(Request.Form["roomID"].ToString());
                            folioSub.Property = folioSub.CheckNo = folioSub.OriginARNo = "";
                            folioSub.IsPostedAR = false;
                            folioSub.ARTransID = 0;
                            folioSub.IsTransfer = false;
                            FolioDetailBO.Instance.Insert(folioSub);
                        }

                        else
                        {
                            decimal priceVat = 0;
                            decimal priceSvc = 0;
                            if (isVat == true)
                            {
                                decimal percent = generateTransaction[indexVat].Percentage;
                                priceVat = priceNet * (percent / 100) / (1 + (percent / 100));
                            }
                            if (isSvc == true)
                            {
                                decimal percent = generateTransaction[indexSvc].Percentage;
                                priceSvc = (priceNet - priceVat) * (percent / 100) / (1 + (percent / 100));
                            }
                            FolioDetailModel folioSub = new FolioDetailModel();
                            folioSub.UserID = int.Parse(Request.Form["userID"].ToString());
                            folioSub.UserName = Request.Form["userName"].ToString();
                            folioSub.ReservationID = folioSub.OriginReservationID = int.Parse(Request.Form["rsvID"].ToString());
                            folioSub.FolioID = folioSub.OriginFolioID = folio.ID;
                            folioSub.InvoiceNo = invoiceNo;
                            folioSub.ShiftID = shiftID;
                            folioSub.CashierNo = shiftName;
                            folioSub.TransactionNo = transactionNo;
                            folioSub.ReceiptNo = "";
                            folioSub.TransactionDate = businessDateModel[0].BusinessDate;
                            folioSub.ProfitCenterID = 2;
                            folioSub.ProfitCenterCode = "0";
                            folioSub.TransactionGroupID = item.TransactionGroupID;
                            folioSub.TransactionSubgroupID = item.TransactionSubGroupID;
                            folioSub.GroupCode = item.GroupCode;
                            folioSub.SubgroupCode = item.SubgroupCode;
                            folioSub.GroupType = item.GroupType;
                            folioSub.TransactionCode = item.TransactionCodeDetail;
                            folioSub.ArticleCode = "";
                            folioSub.Status = false;
                            folioSub.RowState = 2;
                            folioSub.PostType = 2;

                            folioSub.IsSplit = false;
                            folioSub.Quantity = 1;
                            if (isVat == false && isSvc == false)
                            {
                                folioSub.Price = priceNet - priceNet * (item.Percentage / 100);

                            }
                            else
                            {
                                folioSub.Price = priceNet - priceVat - priceSvc;
                            }
                            folioSub.Amount = folioSub.AmountMaster = folioSub.AmountBeforeTax = folioSub.AmountMasterBeforeTax = folioSub.AmountGross = folioSub.AmountMasterGross = folioSub.Price * folioSub.Quantity;
                            folioSub.CurrencyID = folioSub.CurrencyMaster = "VND";
                            folioSub.Description = item.Description;
                            folioSub.Reference = "";
                            folioSub.RoomType = "";
                            folioSub.RoomTypeID = 0;
                            folioSub.UserInsertID = folioSub.UserUpdateID = int.Parse(Request.Form["userID"].ToString());
                            folioSub.CreateDate = folioSub.UpdateDate = DateTime.Now;
                            folioSub.RoomID = int.Parse(Request.Form["roomID"].ToString());
                            folioSub.Property = folioSub.CheckNo = folioSub.OriginARNo = "";
                            folioSub.IsPostedAR = false;
                            folioSub.ARTransID = 0;
                            folioSub.IsTransfer = false;
                            FolioDetailBO.Instance.Insert(folioSub);
                        }
                    }
                }
                #endregion

                #region update lại balance VND của folio và reservation
                decimal balance = FolioDetailBO.CalculateBalance(rsvID);
                ReservationModel mainRes = (ReservationModel)ReservationBO.Instance.FindByPrimaryKey(rsvID);
                if (mainRes != null)
                {
                    var groupRes = PropertyUtils.ConvertToList<ReservationModel>(ReservationBO.Instance.FindByAttribute("ConfirmationNo", mainRes.ConfirmationNo.ToString()));
                    foreach (var gRes in groupRes)
                    {
                        gRes.BalanceVND = balance;
                        ReservationBO.Instance.Update(gRes);

                        var groupFolios = PropertyUtils.ConvertToList<FolioModel>(FolioBO.Instance.FindByAttribute("ReservationID", gRes.ID));
                        foreach (var gFolio in groupFolios)
                        {
                            gFolio.BalanceVND = balance;
                            FolioBO.Instance.Update(gFolio);
                        }
                    }
                }
                #endregion

                #region lưu posting history

                PostingHistoryModel postingHistory = new PostingHistoryModel();
                postingHistory.ActionType = 0;
                postingHistory.ActionText = $"[POST_GEN] - {tranCode} - {trans[0].Description}";
                postingHistory.ActionDate = DateTime.Now;
                postingHistory.ActionUser = HttpContext.Session.GetString("LoginName") ?? throw new InvalidOperationException("Please sign in again.");
                postingHistory.Amount = folioArticle.AmountMaster;
                postingHistory.InvoiceNo = folioArticle.InvoiceNo;
                postingHistory.Supplement = "";
                postingHistory.Code = tranCode;
                postingHistory.Description = trans[0].Description;
                postingHistory.TransactionDate = businessDateModel[0].BusinessDate;
                postingHistory.ReasonCode = "";
                postingHistory.ReasonCode = "";
                postingHistory.Terminal = "";
                postingHistory.Machine = Environment.MachineName;
                postingHistory.Action_FolioID = postingHistory.AfterAction_FolioID = folio.ID;
                postingHistory.Property = "PMS";
                PostingHistoryBO.Instance.Insert(postingHistory);
                #endregion

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Adjustment Transaction was successfully" });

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

        #region DatVP __ Billing: Shift Login
        [HttpPost]
        public async Task<IActionResult> ShiftLogin()
        {
            try
            {
                string loginName = Request.Form["LoginName"].ToString();
                string password = Request.Form["Password"].ToString();
                var model = _iCrashierService.Login(loginName, password);
                return Json(model);

            }
            catch (Exception ex)
            {
                return Json(new ShiftModel());
            }

        }

        /// <summary>
        /// Việt Anh - 03/12/2026: lấy ca thu ngân đang mở của người đang đăng nhập web (chưa có thì mở ca mới),
        /// để các màn Billing không phải đăng nhập thêm lần nữa. Người dùng lấy từ session, không nhận từ trình duyệt.
        /// </summary>
        [HttpPost]
        public IActionResult EnsureShift()
        {
            try
            {
                int userID = HttpContext.Session.GetInt32("UserID") ?? 0;
                string loginName = HttpContext.Session.GetString("LoginName") ?? "";
                if (userID <= 0 || string.IsNullOrWhiteSpace(loginName))
                    return Unauthorized(new { message = "Session expired. Please sign in again." });
                DateTime businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll())[0].BusinessDate;
                return Json(ShiftBO.GetOrCreateForUser(businessDate, userID, loginName));
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Unable to prepare cashier context for the signed-in user.");
                return StatusCode(500, new { message = "Unable to continue. Please try again." });
            }
        }

        [HttpPost]
        public async Task<IActionResult> GetCrashierInShift()
        {
            try
            {
                int userID = int.Parse(Request.Form["userID"].ToString());
                List<BusinessDateModel> businessDateModel = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                var model = ShiftBO.GetShiftByUser(businessDateModel[0].BusinessDate, userID);
                return Json(model);

            }
            catch (Exception ex)
            {
                return Json(new ShiftModel());
            }

        }
        [HttpPost]
        public async Task<IActionResult> GetInfoShift()
        {
            try
            {
                int shiftID = int.Parse(Request.Form["shiftID"].ToString());
                ShiftModel shift = (ShiftModel)ShiftBO.Instance.FindByPrimaryKey(shiftID);
                return Json(shift);

            }
            catch (Exception ex)
            {
                return Json(new ShiftModel());
            }

        }
        #endregion

        #region DatVP __ Invoicing: Billing
        [HttpGet]
        public async Task<IActionResult> SearchFolio(int guestStatus, int folioStatus, int folioType, string name, string room, string folioNo, string confirmationNo, string date)
        {
            try
            {
                // Kiểm tra và xử lý giá trị date
                DateTime? parsedDate = string.IsNullOrEmpty(date) ? (DateTime?)null : DateTime.TryParse(date, out DateTime tempDate) ? tempDate : (DateTime?)null;

                // Gọi dịch vụ với date đã xử lý
                var data = _invoicingService.SearchFolio(guestStatus, folioStatus, folioType, name, room, folioNo, confirmationNo, parsedDate?.ToString() ?? "");

                // Trả về dạng gọn { columns, rows } (tên cột chỉ gửi 1 lần, số giữ kiểu số)
                // để giảm dung lượng JSON khi có hàng trăm nghìn folio.
                var columns = data.Columns.Cast<DataColumn>().ToArray();
                var numericCols = columns.Select(c =>
                    c.DataType == typeof(decimal) || c.DataType == typeof(double) || c.DataType == typeof(float) ||
                    c.DataType == typeof(int) || c.DataType == typeof(long) || c.DataType == typeof(short) ||
                    c.DataType == typeof(byte)).ToArray();

                var rows = new List<object[]>(data.Rows.Count);
                foreach (DataRow r in data.Rows)
                {
                    var values = new object[columns.Length];
                    for (int i = 0; i < columns.Length; i++)
                    {
                        object v = r[i];
                        values[i] = v == DBNull.Value ? null : (numericCols[i] ? v : v.ToString());
                    }
                    rows.Add(values);
                }

                return Json(new { columns = columns.Select(c => c.ColumnName), rows });
            }
            catch (ArgumentException ex)
            {
                return Json(new { error = ex.Message });
            }
            catch (Exception)
            {
                // Không trả lỗi SQL ra trình duyệt
                return Json(new { error = "Search folio failed." });
            }
        }
        #endregion

        #region DatVP __ Billing: Select Option
        [HttpPost]
        public ActionResult GetTransactionBySelectOption()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                #region lưu reservation item inventory
                string itemInventoryString = Request.Form["users"].ToString();
                List<int> userIDs = new List<int>();

                if (!string.IsNullOrEmpty(itemInventoryString))
                {
                    userIDs = itemInventoryString.Split(',')
                                                    .Select(x => int.Parse(x)).Where(x => x != 0)
                                                    .ToList();
                }
                DateTime fromDate = DateTime.Parse(Request.Form["fromDate"].ToString());
                DateTime toDate = DateTime.Parse(Request.Form["toDate"].ToString());
                int groupID = int.Parse(Request.Form["group"].ToString());
                int subGroupID = int.Parse(Request.Form["subGroup"].ToString());
                string transCodeID = Request.Form["code"].ToString();
                string shiftNo = Request.Form["shiftNo"].ToString();
                string checkNo = Request.Form["checkNo"].ToString();
                int rsvID = int.Parse(Request.Form["rsvID"].ToString());
                var result = FolioDetailBO.GetTransactionCodeBySelectOption(fromDate, toDate, groupID, subGroupID, transCodeID, shiftNo, checkNo, rsvID, userIDs);
                #endregion
                pt.CommitTransaction();
                return Json(result);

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

        #region Billing: Posting
        [HttpGet]
        public IActionResult GetCurrencies()
        {
            try
            {
                string sql = "select ID from Currency";

                DataTable dt = TextUtils.Select(sql);

                var result = (from r in dt.AsEnumerable()
                              select new
                              {
                                  ID = r["ID"],
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        [HttpGet]
        public IActionResult GetTransactionGroups()
        {
            try
            {
                string sql = "select ID, Description from TransactionGroup where Description like N'%%' and Type != 1 order by Description";

                DataTable dt = TextUtils.Select(sql);

                var result = (from r in dt.AsEnumerable()
                              select new
                              {
                                  ID = r["ID"],
                                  Description = !string.IsNullOrEmpty(r["Description"].ToString()) ? r["Description"] : ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpGet]
        public IActionResult GetTransactionSubGroups(int groupId)
        {
            try
            {
                string sql = string.Format(@"select ID, Description from TransactionSubgroup where TransactionGroupID={0} 
                            and Description like N'%%' order by Description", groupId);

                DataTable dt = TextUtils.Select(sql);

                var result = (from r in dt.AsEnumerable()
                              select new
                              {
                                  ID = r["ID"],
                                  Description = !string.IsNullOrEmpty(r["Description"].ToString()) ? r["Description"] : ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        [HttpGet]
        public IActionResult GetTransactions(int groupId, int subGroupId)
        {
            try
            {
                string sql = string.Format(@"
            select Code, Description, DefaultPrice, TaxInclude
            from Transactions 
            where TransactionGroupID={0} 
              and TransactionSubGroupID={1} 
              and (Code like N'%%' or Description like N'%%') 
              and ((GroupType != 1) AND (ManualPosting = 1)) 
              and (IsActive = 1) 
            order by Code", groupId, subGroupId);


                DataTable dt = TextUtils.Select(sql);

                var result = (from r in dt.AsEnumerable()
                              select new
                              {
                                  Code = !string.IsNullOrEmpty(r["Code"].ToString()) ? r["Code"] : "",
                                  Description = !string.IsNullOrEmpty(r["Description"].ToString()) ? r["Description"] : "",
                                  DefaultPrice = dt.Columns.Contains("DefaultPrice") && r["DefaultPrice"] != DBNull.Value ? r["DefaultPrice"] : 0,
                                  TaxInclude = dt.Columns.Contains("TaxInclude") && r["TaxInclude"] != DBNull.Value && Convert.ToBoolean(r["TaxInclude"])
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        /// <summary>
        /// Trả về danh sách invoice code (GroupType = 2) để FE F3 chọn riêng như WinForm.
        /// </summary>
        [HttpGet]
        public IActionResult GetInvoiceTransactions()
        {
            try
            {
                string sql = @"
                    select Code, Description
                    from Transactions
                    where GroupType = 2
                      and IsActive = 1
                    order by Code";

                DataTable dt = TextUtils.Select(sql);

                var result = (from r in dt.AsEnumerable()
                              select new
                              {
                                  Code = !string.IsNullOrEmpty(r["Code"].ToString()) ? r["Code"] : "",
                                  Description = !string.IsNullOrEmpty(r["Description"].ToString()) ? r["Description"] : ""
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        /// <summary>
        /// Trả về invoice code mặc định từ ConfigSystem.CODE_INVOICE để F3 dùng ngầm như WinForm.
        /// </summary>
        [HttpGet]
        public IActionResult GetDefaultInvoiceTransaction()
        {
            try
            {
                string sql = @"
                    select top 1
                        cs.KeyValue as Code,
                        t.Description
                    from ConfigSystem cs
                    left join Transactions t on t.Code = cs.KeyValue
                    where cs.KeyName = 'CODE_INVOICE'";

                DataTable dt = TextUtils.Select(sql);
                if (dt.Rows.Count == 0)
                {
                    return Json(new { error = "Config CODE_INVOICE not found." });
                }

                string code = dt.Rows[0]["Code"]?.ToString() ?? string.Empty;
                string description = dt.Rows[0]["Description"]?.ToString() ?? string.Empty;

                if (string.IsNullOrWhiteSpace(code))
                {
                    return Json(new { error = "Config CODE_INVOICE is empty." });
                }

                Expression exp = new Expression("GroupType", 2, "=");
                exp = exp.And(new Expression("IsActive", 1, "="));
                exp = exp.And(new Expression("Code", code, "="));
                ArrayList arrTrans = TransactionsBO.Instance.FindByExpression(exp);

                if (arrTrans == null || arrTrans.Count == 0)
                {
                    return Json(new { error = "Default invoice code is invalid or inactive." });
                }

                TransactionsModel invoiceTransaction = (TransactionsModel)arrTrans[0];

                return Json(new
                {
                    Code = invoiceTransaction.Code,
                    Description = invoiceTransaction.Description ?? description
                });
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }

        [HttpGet]
        public IActionResult GetArticles(string transactionCode)
        {
            try
            {
                string safeCode = transactionCode.Replace("'", "''");

                string sql = string.Format(@"
                    select Code, Description, DefaultPrice 
                    from Article 
                    where (Code like N'%%' or Description like N'%%') 
                      and Code in (select ArticleCode from TransactionArticleLnk where TransactionCode='{0}') 
                    order by Code", safeCode);

                DataTable dt = TextUtils.Select(sql);

                var result = (from r in dt.AsEnumerable()
                              select new
                              {
                                  Code = !string.IsNullOrEmpty(r["Code"].ToString()) ? r["Code"] : "",
                                  Description = !string.IsNullOrEmpty(r["Description"].ToString()) ? r["Description"] : "",
                                  DefaultPrice = r["DefaultPrice"] != DBNull.Value ? r["DefaultPrice"] : 0
                              }).ToList();

                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        [HttpGet]
        public IActionResult CalculatePricePlusPlus(string transactionCode, decimal netPrice)
        {
            try
            {
                decimal gross = _iPostService.CalculatePriceNet(transactionCode, netPrice);
                return Json(gross);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }
        [HttpGet]
        public IActionResult CalculatePriceNet(string transactionCode, decimal grossPrice)
        {
            try
            {
                decimal net = _iPostService.CalculatePricePlusPlus(transactionCode, grossPrice);
                return Json(net);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }
        }

        private sealed class InvoicePostingMetadata
        {
            public string MasterTransactionCode { get; set; }
            public string InvoiceDescription { get; set; }
            public string InvoiceReference { get; set; }
            public string InvoiceSupplement { get; set; }
        }

        private static InvoicePostingMetadata ParseInvoicePostingMetadata(string rawValue)
        {
            if (string.IsNullOrWhiteSpace(rawValue))
            {
                return new InvoicePostingMetadata();
            }

            try
            {
                return JsonSerializer.Deserialize<InvoicePostingMetadata>(rawValue) ?? new InvoicePostingMetadata();
            }
            catch
            {
                return new InvoicePostingMetadata
                {
                    MasterTransactionCode = rawValue.Trim()
                };
            }
        }


        private int EnsureFolio(int reservationId, int folioNo, ProcessTransactions pt)
        {
            bool isMaster = folioNo < 0;
            int realFolioNo = Math.Abs(folioNo);

            string sql = string.Format(@"SELECT TOP 1 ID FROM Folio WITH (NOLOCK) WHERE ReservationID = {0} AND FolioNo = {1} AND IsMasterFolio = {2}",
                                        reservationId, realFolioNo, isMaster ? 1 : 0);

            DataTable dt = TextUtils.Select(sql);
            if (dt != null && dt.Rows.Count > 0) return Convert.ToInt32(dt.Rows[0]["ID"]);

            FolioModel newFolio = new FolioModel
            {
                ReservationID = reservationId,
                FolioNo = realFolioNo,
                IsMasterFolio = isMaster,
                Status = false,
                FolioDate = TextUtils.GetBusinessDate(),
                BalanceVND = 0,
                CreateDate = DateTime.Now,
                UpdateDate = DateTime.Now
            };

            return (int)pt.Insert(newFolio);
        }

        #endregion

        #region Billing: View Transaction Detail
        [HttpGet]
        public IActionResult GetTransactionDetailBreakdown(int invoiceNo)
        {
            try
            {
                DataTable dataTable = _iPostService.TransactionDetail(invoiceNo);
                var result = (from d in dataTable.AsEnumerable()
                              select new
                              {
                                  ID = !string.IsNullOrEmpty(d["Index"].ToString()) ? d["Index"] : "",
                                  GroupCode = !string.IsNullOrEmpty(d["GroupCode"].ToString()) ? d["GroupCode"] : "",
                                  SubgroupCode = !string.IsNullOrEmpty(d["SubgroupCode"].ToString()) ? d["SubgroupCode"] : "",
                                  PostType = !string.IsNullOrEmpty(d["PostType"].ToString()) ? d["PostType"] : "",
                                  RowState = !string.IsNullOrEmpty(d["RowState"].ToString()) ? d["RowState"] : "",
                                  IsSplit = !string.IsNullOrEmpty(d["IsSplit"].ToString()) ? d["IsSplit"] : "",
                                  InvoiceNo = !string.IsNullOrEmpty(d["InvoiceNo"].ToString()) ? d["InvoiceNo"] : "",
                                  TransactionNo = !string.IsNullOrEmpty(d["TransactionNo"].ToString()) ? d["TransactionNo"] : "",
                                  Date = !string.IsNullOrEmpty(d["Date"].ToString()) ? d["Date"] : "",
                                  Time = !string.IsNullOrEmpty(d["Time"].ToString()) ? d["Time"] : "",
                                  IsVisible = !string.IsNullOrEmpty(d["IsVisible"].ToString()) ? d["IsVisible"] : "",
                                  Code = !string.IsNullOrEmpty(d["Code"].ToString()) ? d["Code"] : "",
                                  Description = !string.IsNullOrEmpty(d["Description"].ToString()) ? d["Description"] : "",
                                  VirtualCode = !string.IsNullOrEmpty(d["VirtualCode"].ToString()) ? d["VirtualCode"] : "",
                                  Amount = d["Amount"] != DBNull.Value ? Convert.ToDecimal(d["Amount"]) : (decimal)0,
                                  Currency = !string.IsNullOrEmpty(d["Currency"].ToString()) ? d["Currency"] : "",
                                  Supplement = !string.IsNullOrEmpty(d["Supplement"].ToString()) ? d["Supplement"] : "",
                                  Reference = !string.IsNullOrEmpty(d["Reference"].ToString()) ? d["Reference"] : "",
                                  UserName = !string.IsNullOrEmpty(d["UserName"].ToString()) ? d["UserName"] : "",
                                  ShiftID = !string.IsNullOrEmpty(d["ShiftID"].ToString()) ? d["ShiftID"] : "",
                                  IsPackageInfo = d.Table.Columns.Contains("IsPackageInfo") && d["IsPackageInfo"] is bool packageInfo && packageInfo
                              }).ToList();
                return Json(result);
            }
            catch (Exception ex)
            {
                return Json(new { error = ex.Message });
            }
        }
        #endregion

    }
}
