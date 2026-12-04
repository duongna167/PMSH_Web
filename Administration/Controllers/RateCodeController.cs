using BaseBusiness.Auth;
using System.Data;
using System;
using System.Collections.Generic;
using System.ComponentModel.DataAnnotations;
using System.Linq;
using Administration.Services.Interfaces;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using DevExpress.DataProcessing.InMemoryDataProcessor;
using Dapper;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Logging;

namespace Administration.Controllers
{
    [Route("/Administration/RateCode")]
    public class RateCodeController(IRateCodeService rateCodeService, ILogger<RateCodeController> logger) : Controller
    {
        private readonly IRateCodeService _rateCodeSer = rateCodeService;

        [HttpGet("")]
        [RequireFunction("admin_RC_RateCode")]
        public IActionResult RateCode()
        {
            List<RateCodeModel> listRateCode = PropertyUtils.ConvertToList<RateCodeModel>(RateCodeBO.Instance.FindAll());
            List<RateCategoryModel> listRateCate = PropertyUtils.ConvertToList<RateCategoryModel>(RateCategoryBO.Instance.FindAll());
            List<RateClassModel> listRateClass = PropertyUtils.ConvertToList<RateClassModel>(RateClassBO.Instance.FindAll());
            ViewBag.RateCodeList = listRateCode;
            ViewBag.RateCateList = listRateCate;
            ViewBag.RateClass = listRateClass;
            return PartialView("~/Views/Administration/RateCode/RateCode.cshtml");
        }
        [HttpGet("GetAllRateCode")]
        public IActionResult GetAllRateCode(string rateCode, string rateCategory)
        {
            try
            {
                DataTable dataTable = _rateCodeSer.GetAllRateCode(rateCode, rateCategory);

                var data = (from d in dataTable.AsEnumerable()
                            select new
                            {
                                ID = d.Field<int>("ID"),
                                Sequence = d.Field<int>("Sequence"),
                                RateCode = d.Field<string>("RateCode") ?? "",
                                Category = d.Field<string>("Category") ?? "",
                                Description = d.Field<string>("Description") ?? ""
                            }).ToList();

                return Json(new
                {
                    totalCount = data.Count, // 🔥 số bản ghi
                    data
                });
            }
            catch (Exception ex)
            {
                return Json(new
                {
                    totalCount = 0,
                    data = new List<object>(),
                    error = ex.Message
                });
            }
        }

        [HttpGet("GetByID")]
        public async Task<IActionResult> GetByID(int id)
        {
            try
            {
                if (id <= 0)
                {
                    return Json(new
                    {
                        success = false,
                        message = "Invalid ID"
                    });
                }
                var codeModel = RateCodeBO.Instance.FindByPrimaryKey(id) as RateCodeModel;
                if (codeModel == null || codeModel.ID == 0)
                {
                    return Json(new
                    {
                        success = false,
                        message = $"Rate Code not found (ID = {id})"
                    });
                }

                return Json(new
                {
                    success = true,
                    message = "Success",
                    data = codeModel
                });
            }
            catch (Exception ex)
            {
                // _logger.LogError(ex, $"GetByID failed with ID {id}");
                return Json(new
                {
                    success = false,
                    message = "Error: " + ex.Message
                });
            }
        }


        [HttpGet("History")]
        [RequireFunction("admin_RC_RateCode")]
        public IActionResult History(int id)
        {
            if (id <= 0) return BadRequest();

            try
            {
                using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
                var entries = connection.Query<ActivityLogModel>(
                    """
                    SELECT [UserName], [ChangeDate], [Change], [OldValue], [NewValue], [Description]
                    FROM ActivityLog
                    WHERE TableName = @tableName AND ObjectID = @id
                    ORDER BY ChangeDate DESC, ID DESC
                    """, new { tableName = nameof(RateCode), id });

                return Json(entries.Select(entry => new
                {
                    entry.UserName,
                    Time = entry.ChangeDate.ToString("HH:mm:ss", System.Globalization.CultureInfo.InvariantCulture),
                    Date = entry.ChangeDate.ToString("dd/MM/yyyy", System.Globalization.CultureInfo.InvariantCulture),
                    entry.Change,
                    entry.OldValue,
                    entry.NewValue,
                    entry.Description
                }).ToList());
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Could not load history for Rate Code {RateCodeId}", id);
                return StatusCode(StatusCodes.Status500InternalServerError);
            }
        }

        [HttpPost("Save")]
        [RequireFunction("admin_RC_RateCode")]
        public IActionResult Save([FromBody] RateCodeDto model)
        {
            try
            {
                Console.WriteLine($"Model: {System.Text.Json.JsonSerializer.Serialize(model)}");
                // Collect validation errors as field-message pairs
                var errors = new List<object>();

                if (string.IsNullOrWhiteSpace(model.RateCode))
                    errors.Add(new { field = "txtRateCode", message = "RateCode is required." });
                else if (model.RateCode.Length > 100)
                    errors.Add(new { field = "txtRateCode", message = "RateCode must be at most 100 characters." });

                if (!string.IsNullOrEmpty(model.Description) && model.Description.Length > 500)
                    errors.Add(new { field = "txtDescription", message = "Description must be at most 500 characters." });

                if (model.Sequence < 0)
                    errors.Add(new { field = "txtSequence", message = "Sequence must be greater than or equal to 0." });

                if (model.Display != 0 && model.Display != 1)
                    errors.Add(new { field = "display", message = "Display must be .Net 0 or C++." });

                if (model.DayUse != 0 && model.DayUse != 1)
                    errors.Add(new { field = "chkDayUse", message = "Day Use must be checked or uncheked." });

                var userId = HttpContext.Session.GetInt32("UserID") ?? 0;
                if (userId <= 0) return Unauthorized();

                if (model.RateClass <= 0)
                    errors.Add(new { field = "modalRateCodeSel", message = "Rate Class is required." });

                // Check duplicate RateCode (case-insensitive)
                var allRateCodes = PropertyUtils.ConvertToList<RateCodeModel>(RateCodeBO.Instance.FindAll()) ?? [];
                if (!string.IsNullOrWhiteSpace(model.RateCode))
                {
                    bool duplicate = allRateCodes.Any(r => string.Equals(r.RateCode?.Trim(), model.RateCode.Trim(), StringComparison.OrdinalIgnoreCase) && r.ID != model.Id);
                    if (duplicate)
                        errors.Add(new { field = "modalRateCodeSel", message = "RateCode already exists." });
                }
                var allRateCategorys = PropertyUtils.ConvertToList<RateCategoryModel>(RateCategoryBO.Instance.FindAll()) ?? [];

                //Kiểm tra Category

                if (model.RateCategory <= 0)
                {
                    errors.Add(new { field = "modalRateCategorySel", message = "Rate Category is required." });
                }
                else
                {
                    // Kiểm tra duplicate RateCategory (ví dụ nếu cần)
                    bool duplicate = allRateCategorys.Any(r =>
                        string.Equals(r.Code?.Trim(), model.RateCategory.ToString(), StringComparison.OrdinalIgnoreCase)
                        && r.ID != model.Id);

                    if (duplicate)
                        errors.Add(new { field = "modalRateCategorySel", message = "Rate Category already exists." });
                }


                // Return errors if any
                if (errors.Count != 0)
                {
                    return Json(new { success = false, message = "Validation failed.", errors });
                }

                var businessDates = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll());
                if (businessDates == null || businessDates.Count == 0)
                    return NotFound(new { success = false, message = "Business date not available. Contact system administrator." });

                using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
                connection.Open();
                using var transaction = connection.BeginTransaction();
                RateCodeModel? existing = null;
                if (model.Id > 0)
                {
                    existing = GetRateCodeForUpdate(connection, transaction, model.Id);
                    if (existing == null)
                        return NotFound(new { success = false, message = $"RateCode not found (ID = {model.Id})" });
                }

                var entity = new RateCodeModel
                {
                    ID = existing?.ID ?? 0,
                    UserInsertID = existing?.UserInsertID ?? userId,
                    UserUpdateID = userId,
                    CreateDate = existing?.CreateDate ?? businessDates[0].BusinessDate,
                    UpdateDate = businessDates[0].BusinessDate
                };

                // Map properties
                entity.RateCode = model.RateCode?.Trim() ?? string.Empty;
                entity.Descripton = model.Description ?? string.Empty;
                entity.RateCategoryID = model.RateCategory;
                entity.RateClassID = model.RateClass;
                entity.Sequence = model.Sequence;
                entity.DefaultDisplay = (byte)Math.Clamp(model.Display, 0, 255);
                entity.DayUse = model.DayUse == 1;
                entity.Status = model.Active;
                entity.Negotiated = model.Negotiated;
                entity.IndividualOnly = model.IndividualOnly;
                entity.IsModify = model.IsModifiable;

                if (existing == null)
                {
                    var insert = DBUtils.SQLInsert(entity).Replace("@@IDENTITY", "SCOPE_IDENTITY()", StringComparison.Ordinal);
                    entity.ID = connection.QuerySingle<int>(insert, entity, transaction);
                    WriteHistory(connection, transaction, entity.ID, userId,
                        [("Create", "", entity.RateCode)], "Rate Code created.");
                }
                else
                {
                    connection.Execute(DBUtils.SQLUpdate(entity), entity, transaction);
                    var changes = TextUtils.GetModelPropertyChanges(existing, entity);
                    WriteHistory(connection, transaction, entity.ID, userId, changes, "Rate Code updated.");
                }

                transaction.Commit();
                var message = existing == null ? "Create Rate Code successfully." : "Update Rate Code successfully.";
                return Json(new { success = true, message, data = new { id = entity.ID } });
            }
            catch (Exception ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }
        [HttpPost("RateCodeDelete")]
        [RequireFunction("admin_RC_RateCode")]
        public IActionResult RateCodeDelete(int id)
        {
            try
            {
                var userId = HttpContext.Session.GetInt32("UserID") ?? 0;
                if (userId <= 0) return Unauthorized();

                using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
                connection.Open();
                using var transaction = connection.BeginTransaction();
                var existing = GetRateCodeForUpdate(connection, transaction, id);
                if (existing == null)
                {
                    return Ok(new { success = false, message = $"RateCode ID {id} not found." });
                }

                // Lấy danh sách RateCodeDetail
                var rateCodeDetails = PropertyUtils.ConvertToList<RateCodeDetailModel>(
                    RateCodeDetailBO.Instance.FindByAttribute("RateCodeID", id)
                );

                // Lấy danh sách UserRateCodePermission liên quan
                var userPermissions = PropertyUtils.ConvertToList<UserRateCodePermissionModel>(
                    UserRateCodePermissionBO.Instance.FindByAttribute("RateCodeID", id)
                );

                // Kiểm tra tồn tại dữ liệu trước khi xóa
                if (rateCodeDetails != null && rateCodeDetails.Count > 0)

                {
                    return BadRequest(new
                    {
                        success = false,
                        message = "Cannot delete this RateCode because it is used in details."
                    });
                }
                if (userPermissions != null && userPermissions.Count > 0)
                {
                    return BadRequest(new
                    {
                        success = false,
                        message = "Cannot delete this RateCode because it is used in user permissions.."
                    });
                }

                connection.Execute("DELETE FROM RateCode WHERE ID = @id", new { id }, transaction);
                WriteHistory(connection, transaction, id, userId,
                    [("Delete", existing.RateCode, "")], "Rate Code deleted.");
                transaction.Commit();
                return Json(new { success = true, message = $"Record was removed successfully ID: {id}." });
            }
            catch (Exception ex)
            {
                return BadRequest(new { success = false, message = ex.Message });
            }
        }


        private static RateCodeModel? GetRateCodeForUpdate(SqlConnection connection, SqlTransaction transaction, int id)
        {
            return connection.QuerySingleOrDefault<RateCodeModel>(
                "SELECT * FROM RateCode WITH (UPDLOCK) WHERE ID = @id", new { id }, transaction);
        }

        private void WriteHistory(SqlConnection connection, SqlTransaction transaction, int id, int userId,
            IReadOnlyList<(string PropertyName, string OldValue, string NewValue)> changes, string description)
        {
            if (changes.Count == 0) return;

            var changedAt = connection.QuerySingle<DateTime>("SELECT GETDATE()", transaction: transaction);
            var userName = HttpContext.Session.GetString("LoginName") ?? string.Empty;
            foreach (var (propertyName, oldValue, newValue) in changes)
            {
                ActivityLogBO.Instance.Insert(new ActivityLogModel
                {
                    TableName = nameof(RateCode),
                    ObjectID = id,
                    UserID = userId,
                    UserName = userName,
                    ChangeDate = changedAt,
                    Change = propertyName == nameof(RateCodeModel.Descripton) ? "Description" : propertyName,
                    OldValue = oldValue,
                    NewValue = newValue,
                    Description = description
                }, connection, transaction);
            }
        }

        public class RateCodeDto
        {
            public int Id { get; set; } = 0;

            public string RateCode { get; set; } = string.Empty;
            public string Description { get; set; } = string.Empty;

            public int RateClass { get; set; } = 0;
            public int RateCategory { get; set; } = 0;
            public int Sequence { get; set; } = 0;
            public int Display { get; set; } = 0;
            public int DayUse { get; set; } = 0;

            public bool Active { get; set; } = false;
            public bool Negotiated { get; set; } = false;
            public bool IndividualOnly { get; set; } = false;
            public bool IsModifiable { get; set; } = false;
        }
    }
}
