using Administration.Services.Implements;
using Administration.Services.Interfaces;
using BaseBusiness.Auth;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using DevExpress.Office.Utils;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using Newtonsoft.Json;
using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using System.Net.Mail;
using System.Net;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Web;
using static System.Runtime.InteropServices.JavaScript.JSType;
using DocumentFormat.OpenXml.Packaging;
using DocumentFormat.OpenXml;
using DocumentFormat.OpenXml.Wordprocessing;

namespace Administration.Controllers
{
    public class EmailController : Controller
    {
        private readonly IConfiguration _configuration;
        private readonly ILogger<EmailController> _logger;
        private readonly IMemoryCache _cache;
        private readonly IEmailService _iEmailService;
        private readonly IHttpContextAccessor _httpContextAccessor;
        public EmailController(ILogger<EmailController> logger,
                IMemoryCache cache, IConfiguration configuration, IHttpContextAccessor httpContextAccessor, IEmailService iEmailService)
        {
            _cache = cache;
            _logger = logger;
            _configuration = configuration;
            _httpContextAccessor = httpContextAccessor;
            _iEmailService = iEmailService;
        }
        [RequireFunction("admin_SetupEmail_web")]
        public IActionResult SetupEmail()
        {
            if (!string.Equals(Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest", StringComparison.OrdinalIgnoreCase))
                return RedirectToAction("Index", "Home", new { open = "setupEmail" });

            return PartialView();
        }

        public IActionResult SendEmail()
        {
            if (!string.Equals(Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest", StringComparison.OrdinalIgnoreCase))
                return RedirectToAction("Index", "Home", new { open = "sendEmail" });

            return PartialView();
        }
        [RequireFunction("admin_SendSMS_web")]
        public IActionResult SendSMS()
        {
            if (!string.Equals(Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest", StringComparison.OrdinalIgnoreCase))
                return RedirectToAction("Index", "Home", new { open = "sendSms" });

            return PartialView();
        }

        [HttpPost]
        public IActionResult SendSMSGuest(int templateID, List<int> profileIDs)
        {
            try
            {
                if (profileIDs == null || profileIDs.Count == 0)
                    return Json(new { code = 1, msg = "Please select at least 1 guest." });

                var template = (ContactEmailTemplateModel)ContactEmailTemplateBO.Instance.FindByPrimaryKey(templateID);
                if (template == null)
                    return Json(new { code = 1, msg = "Cannot find SMS template." });

                var withPhone = 0;
                foreach (var id in profileIDs)
                {
                    if (ProfileBO.Instance.FindByPrimaryKey(id) is not ProfileModel profile)
                        continue;
                    var phone = string.IsNullOrWhiteSpace(profile.Telephone) ? profile.HandPhone : profile.Telephone;
                    if (!string.IsNullOrWhiteSpace(phone))
                        withPhone++;
                }

                if (withPhone == 0)
                    return Json(new { code = 1, msg = "Selected guests have no telephone number." });

                return Json(new { code = 1, msg = "SMS gateway is not configured. This function uses telephone, not email." });
            }
            catch (Exception ex)
            {
                return Json(new { code = 1, msg = ex.Message });
            }
        }
        [RequireFunction("admin_EmailSendingHistory_web")]
        public IActionResult EmailSendingHistory()
        {
            if (!string.Equals(Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest", StringComparison.OrdinalIgnoreCase))
                return RedirectToAction("Index", "Home", new { open = "emailSendingHistory" });

            return PartialView();
        }
        public IActionResult SendEmailBirthday()
        {
            if (!string.Equals(Request.Headers["X-Requested-With"].ToString(), "XMLHttpRequest", StringComparison.OrdinalIgnoreCase))
                return RedirectToAction("Index", "Home", new { open = "sendEmailBirthday" });

            return PartialView();
        }
        #region DatVP __ SetupEmail: Get config email in config system
        [HttpGet]
        [RequireFunction("admin_SetupEmail_web")]
        public IActionResult GetEmailConfig()
        {
            try
            {
                return Json(new
                {
                    senderName = ReadEmailSetting("MAIL_FROMNAME"),
                    host = ReadEmailSetting("MAIL_SERVERNAME"),
                    port = ReadEmailSetting("MAIL_SERVERPORT"),
                    userName = ReadEmailSetting("MAIL_FROM"),
                    hasPassword = !string.IsNullOrEmpty(ReadEmailSetting("MAIL_PASSWORD")),
                    ssl = EmailSslEnabled()
                });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Unable to read email configuration.");
                return StatusCode(500, new { message = "Unable to load email configuration." });
            }
        }
        #endregion

        #region DatVP __ SetUpEmail: Save config email
        [HttpPost]
        [RequireFunction("admin_SetupEmail_web")]
        public ActionResult SaveConfigEmail()
        {
            var pt = new ProcessTransactions();
            try
            {
                var form = Request.Form;
                int userId = HttpContext.Session.GetInt32("UserID") ?? 0;
                var settings = new List<(string Key, string Value, string Description)>
                {
                    ("MAIL_FROMNAME", form["senderName"].ToString(), "Sender Name"),
                    ("MAIL_SERVERNAME", form["host"].ToString(), "Server host"),
                    ("MAIL_SERVERPORT", form["port"].ToString(), "Server port"),
                    ("MAIL_FROM", form["userNameEmail"].ToString(), "User name"),
                    ("MAIL_USE_SSL", form["ssl"] == "1" ? "1" : "0", "SSL")
                };
                var password = form["password"].ToString();
                if (!string.IsNullOrEmpty(password))
                    settings.Add(("MAIL_PASSWORD", password, "Password"));

                pt.OpenConnection();
                pt.BeginTransaction();

                using var command = new SqlCommand(@"
                    UPDATE dbo.ConfigSystem WITH (UPDLOCK, HOLDLOCK)
                    SET KeyValue = @Value, UserUpdateID = @UserID, UpdateDate = @Now
                    WHERE KeyName = @Key;
                    IF @@ROWCOUNT = 0
                        INSERT dbo.ConfigSystem (KeyName, KeyValue, Desciption, UserInsertID, UserUpdateID, CreateDate, UpdateDate)
                        VALUES (@Key, @Value, @Description, @UserID, @UserID, @Now);", pt.Connection, pt.Transaction);
                var keyParameter = command.Parameters.Add("@Key", SqlDbType.NVarChar, 100);
                var valueParameter = command.Parameters.Add("@Value", SqlDbType.NVarChar, -1);
                var descriptionParameter = command.Parameters.Add("@Description", SqlDbType.NVarChar, 255);
                command.Parameters.Add("@UserID", SqlDbType.Int).Value = userId;
                command.Parameters.Add("@Now", SqlDbType.DateTime).Value = DateTime.Now;
                foreach (var setting in settings)
                {
                    keyParameter.Value = setting.Key;
                    valueParameter.Value = setting.Value;
                    descriptionParameter.Value = setting.Description;
                    command.ExecuteNonQuery();
                }

                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Email configuration saved." });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Unable to save email configuration.");
                return Json(new { code = 1, msg = "Unable to save email configuration." });
            }
            finally
            {
                pt.CloseConnection();
            }
        }
        #endregion

        #region DatVP __ SetupEmail: Get all parameter
        [HttpGet]
        public IActionResult GetAllParameter()
        {
            try
            {
                var senderName = PropertyUtils.ConvertToList<ParameterMailModel>(ParameterMailBO.Instance.FindAll()).ToList();


                return Json(senderName);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }

        }
        #endregion

        #region DatVP __ SetupEmail: Save param
        [HttpPost]
        public ActionResult SaveParam()
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                #region lưu sender name
                ParameterMailModel param = PropertyUtils.ConvertToList<ParameterMailModel>(ParameterMailBO.Instance.FindByAttribute("Parameter", Request.Form["param"])).FirstOrDefault();
                if (param != null)
                {
                    return Json(new { code = 1, msg = "Param invalid" });

                }
                ParameterMailModel paramSave = new ParameterMailModel();
                paramSave.Parameter = Request.Form["param"];
                ParameterMailBO.Instance.InsertStringNoneId(paramSave);
                #endregion



                pt.CommitTransaction();
                return Json(new { code = 0, msg = $"Saved param" });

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

        #region DatVP __  SetupEmail: Get all template email
        [HttpGet]
        public IActionResult GetAllTemplateEmail()
        {
            try
            {
                PmsMailConfig.EnsureResetPasswordTemplate();
                var senderName = PropertyUtils.ConvertToList<ContactEmailTemplateModel>(ContactEmailTemplateBO.Instance.FindAll()).ToList();


                return Json(senderName);
            }
            catch (Exception ex)
            {
                return Json(ex.Message);
            }

        }
        #endregion

        #region DatVP __ SetupEmail: Save contact template email
        [HttpPost]
        [RequireFunction("admin_SetupEmail_web")]
        public ActionResult SaveContactTemplateEmail(int templateId = 0)
        {
            ProcessTransactions pt = new ProcessTransactions();
            try
            {
                pt.OpenConnection();
                pt.BeginTransaction();
                var model = templateId == 0
                    ? new ContactEmailTemplateModel { Language = 1 }
                    : ContactEmailTemplateBO.Instance.FindByPrimaryKey(templateId) as ContactEmailTemplateModel;
                if (model == null || (templateId != 0 && model.ID != templateId))
                    return Json(new { code = 1, msg = "Email template not found." });

                model.Name = Request.Form["subject"];
                model.Content = Request.Form["content"];
                if (templateId == 0)
                    model.ID = (int)ContactEmailTemplateBO.Instance.Insert(model);
                else
                    ContactEmailTemplateBO.Instance.Update(model);


                pt.CommitTransaction();
                return Json(new { code = 0, msg = "Saved contact email template", id = model.ID });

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

        #region DatVP __ SendEmail: Get Email of guest
        [HttpGet]
        public IActionResult GetAllEmailOfGuest(DateTime fromDate,DateTime toDate, int status)
        {
            try
            {
                var data = _iEmailService.GetAllEmailOfGuest(fromDate,toDate, status);

                var result = (from d in data.AsEnumerable()
                              select d.Table.Columns.Cast<DataColumn>()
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
        #endregion

        #region DatVP __ SendEmail: Send Email
        [HttpPost]
        [RequireFunction("admin_SendEmail_web")]
        public ActionResult SendEmailGuest(int templateID, List<int> profileIDs)
        {
            return SendGuestEmails(templateID, profileIDs, (profile, template, body) =>
            {
                using var document = GenerateReservationWordDocument(profile, template);
                SendEmail(profile.Email.Trim(), template.Name, body, document);
            });
        }

        private ActionResult SendGuestEmails(
            int templateId,
            List<int> profileIds,
            Action<ProfileModel, ContactEmailTemplateModel, string> send)
        {
            if (profileIds == null || profileIds.Count == 0)
                return Json(new { code = 1, msg = "Select at least one guest." });

            try
            {
                if (ContactEmailTemplateBO.Instance.FindByPrimaryKey(templateId) is not ContactEmailTemplateModel { ID: > 0 } template)
                    return Json(new { code = 1, msg = "Email template not found." });

                var sentProfileIds = new List<int>();
                var skippedProfileIds = new List<int>();
                var failedProfileIds = new List<int>();
                var historyFailures = 0;
                var senderId = HttpContext.Session.GetInt32("UserID") ?? 0;
                foreach (int profileId in profileIds.Distinct())
                {
                    string recipient = null;
                    bool delivered;
                    try
                    {
                        if (ProfileBO.Instance.FindByPrimaryKey(profileId) is not ProfileModel { ID: > 0 } profile
                            || string.IsNullOrWhiteSpace(profile.Email))
                        {
                            skippedProfileIds.Add(profileId);
                            continue;
                        }

                        recipient = profile.Email.Trim();
                        var body = Regex.Replace(template.Content ?? "", @"##(\w+)##", match =>
                        {
                            var property = profile.GetType().GetProperty(match.Groups[1].Value);
                            return property == null ? match.Value : property.GetValue(profile)?.ToString() ?? "";
                        });
                        send(profile, template, body);
                        delivered = true;
                        sentProfileIds.Add(profileId);
                    }
                    catch (Exception ex)
                    {
                        _logger.LogWarning(ex, "Unable to send an email for profile {ProfileId}.", profileId);
                        delivered = false;
                        failedProfileIds.Add(profileId);
                    }

                    if (recipient == null)
                        continue;

                    var now = DateTime.Now;
                    try
                    {
                        ContactEmailHistoryBO.Instance.Insert(new ContactEmailHistoryModel
                        {
                            GroupID = 0,
                            Subject = template.Name,
                            Content = template.Content,
                            ContactRelateID = 0,
                            SendBy = senderId,
                            SendDate = now,
                            SendOK = delivered ? 1 : 0,
                            SendTo = recipient,
                            Reason = delivered ? "" : "Delivery failed.",
                            SuccessSendDate = delivered ? now : GlobalConstant.MIN_DATE,
                            ContactEmailTemplateID = templateId
                        });
                    }
                    catch (Exception ex)
                    {
                        historyFailures++;
                        _logger.LogError(ex, "Unable to record email history for profile {ProfileId}.", profileId);
                    }
                }

                var message = $"Sent: {sentProfileIds.Count}. Skipped (missing guest or email): {skippedProfileIds.Count}. Failed: {failedProfileIds.Count}.";
                if (historyFailures > 0)
                    message += $" History entries not saved: {historyFailures}.";
                int code = sentProfileIds.Count == 0 ? 1
                    : skippedProfileIds.Count + failedProfileIds.Count + historyFailures == 0 ? 0 : 2;
                return Json(new { code, msg = message, sentProfileIds, skippedProfileIds, failedProfileIds });
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Unable to process the email request.");
                return Json(new { code = 1, msg = "Unable to process the email request." });
            }
        }

        private static string ReadEmailSetting(string key) =>
            PropertyUtils.ConvertToList<ConfigSystemModel>(ConfigSystemBO.Instance.FindByAttribute("KeyName", key))
                ?.FirstOrDefault()?.KeyValue ?? "";

        private static bool EmailSslEnabled()
        {
            var setting = ReadEmailSetting("MAIL_USE_SSL");
            return string.IsNullOrWhiteSpace(setting)
                || setting == "1"
                || string.Equals(setting, "true", StringComparison.OrdinalIgnoreCase);
        }

        private void SendEmail(string recipient, string subject, string body, MemoryStream attachmentStream = null)
        {
            var host = ReadEmailSetting("MAIL_SERVERNAME");
            var username = ReadEmailSetting("MAIL_FROM");
            var password = ReadEmailSetting("MAIL_PASSWORD");
            if (string.IsNullOrWhiteSpace(host) || string.IsNullOrWhiteSpace(username)
                || !int.TryParse(ReadEmailSetting("MAIL_SERVERPORT"), out int port) || port < 1 || port > 65535)
                throw new InvalidOperationException("SMTP host, port and sender address must be configured.");

            using var mail = new MailMessage
            {
                From = new MailAddress(username, ReadEmailSetting("MAIL_FROMNAME")),
                Subject = subject,
                Body = body,
                IsBodyHtml = true
            };
            mail.To.Add(recipient);
            if (attachmentStream != null)
            {
                attachmentStream.Position = 0;
                mail.Attachments.Add(new Attachment(attachmentStream, "Reservation_Confirmation.docx",
                    "application/vnd.openxmlformats-officedocument.wordprocessingml.document"));
            }

            using var smtp = new SmtpClient(host, port)
            {
                EnableSsl = EmailSslEnabled(),
                Credentials = new NetworkCredential(username, password),
                DeliveryMethod = SmtpDeliveryMethod.Network
            };
            smtp.Send(mail);
        }

        private MemoryStream GenerateReservationWordDocument(ProfileModel profile, ContactEmailTemplateModel contactEmail)
        {
            MemoryStream memoryStream = new MemoryStream();
            using (WordprocessingDocument wordDoc = WordprocessingDocument.Create(memoryStream, WordprocessingDocumentType.Document, true))
            {
                // Tạo cấu trúc tài liệu Word cơ bản
                MainDocumentPart mainPart = wordDoc.AddMainDocumentPart();
                mainPart.Document = new Document();
                Body body = mainPart.Document.AppendChild(new Body());

                // Thêm tiêu đề
                Paragraph title = body.AppendChild(new Paragraph());
                Run titleRun = title.AppendChild(new Run());
                titleRun.AppendChild(new Text("XÁC NHẬN ĐẶT PHÒNG"));
                titleRun.RunProperties = new RunProperties(new Bold(), new FontSize() { Val = "28" });

                // Thêm thông tin công ty và liên hệ
                body.AppendChild(new Paragraph(new Run(new Text($"Công ty: abc"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Người liên hệ: Vu Phat Dat"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Ngày xác nhận: {DateTime.Now.ToString("dd.MM.yyyy")}"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Số điện thoại: 0379516359"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Email: {profile.Email}"))));

                // Thêm lời chào
                body.AppendChild(new Paragraph(new Run(new Text("Kính gửi Quý khách,"))));
                body.AppendChild(new Paragraph(new Run(new Text("Cảm ơn quý khách đã tin tưởng và lựa chọn sử dụng dịch vụ tại Khách sạn Kovie Hải Phòng. Khách sạn xác nhận thông tin đặt phòng của quý khách chi tiết như sau:"))));

                // Thêm bảng thông tin đặt phòng
                Table table = body.AppendChild(new Table());
                TableProperties tblProps = new TableProperties(
                    new TableBorders(
                        new TopBorder() { Val = new EnumValue<BorderValues>(BorderValues.Single), Size = 6 },
                        new BottomBorder() { Val = new EnumValue<BorderValues>(BorderValues.Single), Size = 6 },
                        new LeftBorder() { Val = new EnumValue<BorderValues>(BorderValues.Single), Size = 6 },
                        new RightBorder() { Val = new EnumValue<BorderValues>(BorderValues.Single), Size = 6 },
                        new InsideHorizontalBorder() { Val = new EnumValue<BorderValues>(BorderValues.Single), Size = 6 },
                        new InsideVerticalBorder() { Val = new EnumValue<BorderValues>(BorderValues.Single), Size = 6 }
                    )
                );
                table.AppendChild(tblProps);

                // Tiêu đề bảng
                TableRow headerRow = table.AppendChild(new TableRow());
                headerRow.Append(
                    new TableCell(new Paragraph(new Run(new Text("Số xác nhận")))),
                    new TableCell(new Paragraph(new Run(new Text("Tên khách")))),
                    new TableCell(new Paragraph(new Run(new Text("Hạng phòng")))),
                    new TableCell(new Paragraph(new Run(new Text("Chặng ở")))),
                    new TableCell(new Paragraph(new Run(new Text("Giá phòng/đêm"))))
                );

                // Dữ liệu đặt phòng
                TableRow dataRow = table.AppendChild(new TableRow());
                dataRow.Append(
                    new TableCell(new Paragraph(new Run(new Text("31231321")))),
                    new TableCell(new Paragraph(new Run(new Text("dadư")))),
                    new TableCell(new Paragraph(new Run(new Text("dăđư")))),
                    new TableCell(new Paragraph(new Run(new Text("dădư")))),
                    new TableCell(new Paragraph(new Run(new Text("dađư"))))
                );

                // Thêm phần lưu ý và quyền lợi
                body.AppendChild(new Paragraph(new Run(new Text("LƯU Ý:"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Giá trên được tính theo tiền Việt Nam Đồng và áp dụng cho 01 người/phòng/đêm. Giá trên đã bao gồm 10% Thuế GTGT và 5% phí dịch vụ."))));

                body.AppendChild(new Paragraph(new Run(new Text("QUYỀN LỢI:"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Bữa sáng hàng ngày"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Miễn phí 02 chai nước lọc/người/đêm"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Miễn phí 05 đồ giặt là/người/ngày (không bao gồm đồ giặt nhanh, giặt khô, đồ nặng và không cộng dồn số đồ giặt.)"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Trà và cà phê trong phòng"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Miễn phí sử dụng các tiện ích bể bơi, phòng tập Gym, xông hơi, phòng tập Golf"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Miễn phí xe đưa đón Kovie ↔ KCN Tràng Duệ theo lịch trình xe cố định của khách sạn"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Internet tốc độ cao"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Dịch vụ dọn phòng hàng ngày"))));

                // Thêm các phần khác (Dịch vụ xe, Thanh toán, Thông tin chung, Chính sách hủy phòng, v.v.)
                body.AppendChild(new Paragraph(new Run(new Text("LƯU Ý ĐẶT CHỖ:"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Dịch vụ xe: Đón đă, Tiễn đă"))));
                body.AppendChild(new Paragraph(new Run(new Text("ĐIỀU KHOẢN THANH TOÁN:"))));
                body.AppendChild(new Paragraph(new Run(new Text("KHÁCH LƯU TRÚ vui lòng thanh toán toàn bộ tiền phòng khi nhận phòng và chi phí phát sinh (nếu có) khi trả phòng."))));
                body.AppendChild(new Paragraph(new Run(new Text("THÔNG TIN TÀI KHOẢN:"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Tên tài khoản: đă"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Số tài khoản thụ hưởng: đă"))));
                body.AppendChild(new Paragraph(new Run(new Text($"Ngân hàng: đă"))));

                // Thêm chính sách nhận/trả phòng
                body.AppendChild(new Paragraph(new Run(new Text("THÔNG TIN CHUNG:"))));
                body.AppendChild(new Paragraph(new Run(new Text("1. Chính sách nhận/trả phòng"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Giờ nhận phòng tiêu chuẩn: 14:00; Giờ trả phòng tiêu chuẩn: 12:00 trưa."))));
                body.AppendChild(new Paragraph(new Run(new Text("• Nhận phòng sớm trước 9:00: phụ thu 01 đêm tiền phòng; Nhận phòng sớm từ 9:00 – 13:59: phụ thu 50% tiền phòng 01 đêm."))));
                body.AppendChild(new Paragraph(new Run(new Text("• Trả phòng muộn trước 18:00: phụ thu 50% tiền phòng 01 đêm; Trả phòng muộn sau 18:00: phụ thu tiền phòng 01 đêm."))));

                // Thêm chính sách hủy phòng
                body.AppendChild(new Paragraph(new Run(new Text("CHÍNH SÁCH HỦY PHÒNG:"))));
                body.AppendChild(new Paragraph(new Run(new Text("• Dưới 03 ngày trước ngày nhận phòng đã xác nhận hoặc khách không đến mà không thông báo trước: 100% tiền phòng đêm đầu tiên theo số lượng phòng đặt."))));
                body.AppendChild(new Paragraph(new Run(new Text("• 03 ngày trước ngày nhận phòng đã xác nhận: 50% tiền phòng đêm đầu tiên theo số lượng phòng đặt."))));
                body.AppendChild(new Paragraph(new Run(new Text("• 07 ngày trước ngày nhận phòng đã xác nhận: Không áp dụng phí phạt."))));

                // Thêm chính sách trả phòng sớm
                body.AppendChild(new Paragraph(new Run(new Text("CHÍNH SÁCH TRẢ PHÒNG SỚM:"))));
                body.AppendChild(new Paragraph(new Run(new Text("• 30 ngày trước ngày trả phòng: Không áp dụng phí phạt."))));
                body.AppendChild(new Paragraph(new Run(new Text("• 15 – 29 ngày trước ngày trả phòng: 10% giá phòng những đêm còn lại."))));
                body.AppendChild(new Paragraph(new Run(new Text("• 01 – 14 ngày trước ngày trả phòng: 20% giá phòng những đêm còn lại."))));

                // Thêm lời cảm ơn
                body.AppendChild(new Paragraph(new Run(new Text("Chân thành cảm ơn và rất mong được đón tiếp quý khách hàng tại Khách sạn Kovie."))));
                body.AppendChild(new Paragraph(new Run(new Text("Xác nhận bởi: Kovie Hotel"))));
            }
            return memoryStream;
        }
        #endregion

        #region DatVP __ SendEmail:  Get Profile by dob
        [HttpGet]
        public async Task<IActionResult> GetAllProfiles(DateTime fromDate, DateTime toDate)
        {
            try
            {
                // Lấy danh sách profile và lọc theo điều kiện
                var profiles = ProfileBO.GetListProfileByBOD(fromDate,toDate);



                // Trả về dữ liệu cùng với thông tin phân trang
                return Json(profiles);
            }
            catch (Exception ex)
            {
                return StatusCode(500, ex.Message);
            }
        }
        #endregion

        #region DatVP __ SendEmail: Email Sending History
        [HttpGet]
        public async Task<IActionResult> GetHistorySendEmail(DateTime fromDate, DateTime toDate)
        {
            try
            {
                var from = fromDate.Date;
                var to = toDate.Date;
                var profile = PropertyUtils.ConvertToList<ContactEmailHistoryModel>(ContactEmailHistoryBO.Instance.FindAll())
                    .Where(x => x.SendDate.Date >= from && x.SendDate.Date <= to)
                    .ToList();
                return Json(profile);
            }
            catch (Exception ex)
            {
                return StatusCode(500, ex.Message);
            }
        }
        #endregion
        #region DatVP __ SendEmailBirthday
        [HttpPost]
        [RequireFunction("admin_SendEmailBirthday_web")]
        public ActionResult SendEmailGuestBirthday(int templateID, List<int> profileIDs)
        {
            return SendGuestEmails(templateID, profileIDs, (profile, template, body) =>
                SendEmail(profile.Email.Trim(), template.Name, body));
        }
        #endregion
    }
}
