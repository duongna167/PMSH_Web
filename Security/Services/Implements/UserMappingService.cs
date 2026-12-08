using System;
using System.Collections.Generic;
using System.Data;
using System.Linq;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Dapper;
using Microsoft.Data.SqlClient;
using Security.Helpers;
using Security.Services.Interfaces;

namespace Security.Services.Implements
{
    public class UserMappingService : IUserMappingService
    {
        public List<object> Users()
        {
            var dt = DataTableHelper.ExecuteQuery(@"
SELECT a.ID, a.LoginName,
       LTRIM(RTRIM(ISNULL(a.FirstName,'') + ' ' + ISNULL(a.MiddleName,'') + ' ' + ISNULL(a.LastName,''))) AS FullName,
       b.Name AS GroupName, a.UserGroupID, c.Name AS DepartmentName
FROM Users a WITH (NOLOCK)
LEFT JOIN UserGroup b WITH (NOLOCK) ON a.UserGroupID = b.ID
LEFT JOIN Department c WITH (NOLOCK) ON a.DepartmentID = c.ID
WHERE a.Status = 1
ORDER BY a.LoginName");
            return dt.AsEnumerable().Select(d => (object)new
            {
                id = SecurityRow.CellInt(d, "ID"),
                loginName = SecurityRow.Cell(d, "LoginName"),
                fullName = SecurityRow.Cell(d, "FullName"),
                groupName = SecurityRow.Cell(d, "GroupName"),
                departmentName = SecurityRow.Cell(d, "DepartmentName"),
                userGroupId = SecurityRow.CellInt(d, "UserGroupID")
            }).ToList();
        }

        public List<object> Groups()
        {
            var list = PropertyUtils.ConvertToList<UserGroupModel>(UserGroupBO.Instance.FindAll()) ?? new List<UserGroupModel>();
            return list.Where(g => !g.Inactive).Select(g => (object)new { id = g.ID, code = g.Code, name = g.Name }).ToList();
        }

        public List<object> GroupUsers(int groupId)
        {
            var dt = DataTableHelper.ExecuteQuery(@"
SELECT a.ID, a.LoginName,
       LTRIM(RTRIM(ISNULL(a.FirstName,'') + ' ' + ISNULL(a.MiddleName,'') + ' ' + ISNULL(a.LastName,''))) AS FullName
FROM Users a WITH (NOLOCK)
WHERE a.Status = 1 AND a.UserGroupID = @GroupId
ORDER BY a.LoginName",
                new[] { new SqlParameter("@GroupId", groupId) });
            return dt.AsEnumerable().Select(d => (object)new
            {
                id = SecurityRow.CellInt(d, "ID"),
                loginName = SecurityRow.Cell(d, "LoginName"),
                fullName = SecurityRow.Cell(d, "FullName")
            }).ToList();
        }

        private sealed class RightNode
        {
            public int id { get; set; }
            public int parentId { get; set; }
            public string name { get; set; } = "";
            public bool isLeaf { get; set; }
        }

        private static readonly object CatalogLock = new();
        private static List<RightNode>? _fnCatalog;
        private static List<RightNode>? _dataCatalog;
        private static List<int>? _fnLeafIds;
        private static List<int>? _dataLeafIds;

        public static void InvalidateCatalog()
        {
            lock (CatalogLock)
            {
                _fnCatalog = null;
                _dataCatalog = null;
                _fnLeafIds = null;
                _dataLeafIds = null;
            }
        }

        public List<object> Catalog(bool isDataRight)
        {
            InvalidateCatalog();
            return GetCatalog(isDataRight).Select(n => (object)n).ToList();
        }

        public List<int> GrantedIds(int ownerId, bool isDataRight, bool isUser)
        {
            if (ownerId <= 0)
                return new List<int>();
            var idColumn = isDataRight ? "FormAndFunctionDataID" : "FormAndFunctionID";
            HashSet<int> groupIds;
            HashSet<int> userIds = new();
            int groupOwner = ownerId;
            if (isUser)
            {
                groupOwner = LoadUserGroupId(ownerId);
                userIds = LoadDistIds("UserRightDistribution", "UserID", ownerId, idColumn);
            }
            groupIds = LoadDistIds("UserGroupRightDistribution", "UserGroupID", groupOwner, idColumn);
            var leaves = new HashSet<int>(GetLeafIds(isDataRight));
            if (!isUser)
                return groupIds.Where(leaves.Contains).ToList();
            var granted = new HashSet<int>(groupIds);
            foreach (var id in userIds)
            {
                if (!granted.Add(id))
                    granted.Remove(id);
            }
            granted.RemoveWhere(id => !leaves.Contains(id));
            return granted.ToList();
        }

        public List<object> RightTree(int ownerId, bool isDataRight, bool isUser)
        {
            var granted = new HashSet<int>(GrantedIds(ownerId, isDataRight, isUser));
            return GetCatalog(isDataRight).Select(n => (object)new
            {
                n.id,
                n.parentId,
                n.name,
                n.isLeaf,
                granted = n.isLeaf && granted.Contains(n.id)
            }).ToList();
        }

        private static List<RightNode> GetCatalog(bool isDataRight)
        {
            lock (CatalogLock)
            {
                if (isDataRight)
                    return _dataCatalog ??= LoadCatalog(true);
                return _fnCatalog ??= LoadCatalog(false);
            }
        }

        private static List<int> GetLeafIds(bool isDataRight)
        {
            var cat = GetCatalog(isDataRight);
            lock (CatalogLock)
            {
                if (isDataRight)
                    return _dataLeafIds ??= cat.Where(n => n.isLeaf).Select(n => n.id).ToList();
                return _fnLeafIds ??= cat.Where(n => n.isLeaf).Select(n => n.id).ToList();
            }
        }

        private static List<RightNode> LoadCatalog(bool isDataRight)
        {
            var groupTable = isDataRight ? "FormAndFunctionDataGroup" : "FormAndFunctionGroup";
            var leafTable = isDataRight ? "FormAndFunctionData" : "FormAndFunction";
            var groupFk = isDataRight ? "FormAndFunctionDataGroupID" : "FormAndFunctionGroupID";
            var groups = DataTableHelper.ExecuteQuery($"SELECT ID, Name, ParentID FROM {groupTable} WITH (NOLOCK) WHERE ISNULL(IsHide,0)=0 ORDER BY Code, ID");
            var leafSql = isDataRight
                ? $"SELECT ID, Name, {groupFk} AS GroupID, CAST('' AS nvarchar(100)) AS Code FROM {leafTable} WITH (NOLOCK) WHERE ISNULL(IsHide,0)=0 ORDER BY Name, ID"
                : $"SELECT ID, Name, {groupFk} AS GroupID, ISNULL(Code,'') AS Code FROM {leafTable} WITH (NOLOCK) WHERE ISNULL(IsHide,0)=0 ORDER BY Name, ID";
            var leaves = DataTableHelper.ExecuteQuery(leafSql);
            var items = new List<RightNode>();
            foreach (DataRow g in groups.Rows)
            {
                var gid = SecurityRow.CellInt(g, "ID");
                var parent = SecurityRow.CellInt(g, "ParentID");
                items.Add(new RightNode
                {
                    id = -gid,
                    parentId = parent == 0 ? 0 : -parent,
                    name = DisplayGroupName(SecurityRow.Cell(g, "Name")),
                    isLeaf = false
                });
            }
            var leafCodes = new Dictionary<int, string>();
            foreach (DataRow f in leaves.Rows)
            {
                var id = SecurityRow.CellInt(f, "ID");
                leafCodes[id] = SecurityRow.Cell(f, "Code");
                items.Add(new RightNode
                {
                    id = id,
                    parentId = -SecurityRow.CellInt(f, "GroupID"),
                    name = SecurityRow.Cell(f, "Name"),
                    isLeaf = true
                });
            }
            if (!isDataRight)
                ApplyWebReportFolders(items, leafCodes);
            return items;
        }

        // Nhóm 012_5 Report Management (ID 74) trên DB là một list phẳng.
        // Cây quyền web tách đúng các nhóm của View Report. Code tag và FormAndFunctionGroupID không đổi.
        private const int WebReportGroupId = 74;

        private static (string Name, string[] Codes)[] WebReportFolders() => new (string, string[])[]
        {
            ("01 - Account Receivable", new[]
            {
                "rptAgingbyTypeOnly", "rptAgingSummaryByType", "rptAgingSummaryofAllAcounts", "rptARAdjustment",
                "rptARAgingSummaryofAllTypes", "rptARCollectionStatistics", "rptARCreditBalance",
                "rptARCreditCardTransfer", "rptARCreditLimit", "rptARLedger", "rptARPayments",
                "rptARTransferReport", "rptARDetailedAging"
            }),
            ("02 - Arrival & Departure", new[]
            {
                "rptArrivalAndCheckInToDay", "rptArrivalDetailed", "rptArrivalDetailedGroupByHolder",
                "rptDepartureIndividualAndGroup", "rptDepartureReport", "rptDepartureExtended"
            }),
            ("03 - Cashiering", new[]
            {
                "rptDialingInfomation", "rptIncurringDepositCollection", "rptIncurringDepositPaymentPlan",
                "rptIncurringDepositReturn", "rptIncurringDepositSummary",
                "rptJournalByCashierAndTransaction"
            }),
            ("04 - End Of Day", new[]
            {
                "rptARTrace", "rptCashierAudit", "rptCashierSummary", "rptCancellationJournal", "rptGuestTrialBalance",
                "rptRevenueReport", "rptRevenueSummary", "rptRevenueDetail", "rptRevenueSpa",
                "rptManagerReport", "rptPostingJournalInvoicing", "rptDepositTransferAtCheckIn",
                "rptTransferAccountReceivableReport", "rptReservationSummary", "rptReservationRateCheck",
                "rptRoomOccupancyStatistic", "rptNationalStatistic", "rptNoShowReport",
                "tool_RecanculateRoomRevenue"
            }),
            ("05 - Financial", new[]
            {
                "rptTrialBalance", "rpt_Acc_DailyRevenueReportNew", "rpt_Acc_DailyRevenueReport(V2)",
                "rpt_Acc_GroupBalance"
            }),
            ("06 - Guest In House", new[]
            {
                "rptGuestBirthDay", "rptGIHByCompany", "rptGIHByGroup", "rptGIHByRoom",
                "rptGIHByConfirmation",
                "rptGIHCashPaymentMethod", "rptGIHSpecialRequests", "rptMessagesGIHDueArrival",
                "rptRoomMoves", "rptGuestInHouseComplimentaryAndHouseUse", "rptGuestLedger"
            }),
            ("07 - HouseKeeping", new[]
            {
                "rptArticleByRoom", "rptDailyMinibarReport", "rptHouseKeepingStatus",
                "rptJournalByCashierAndArticle", "rptOccupancyByPerson", "rptOutOfOrderByPerson",
                "rptRoomDiscrepancy", "rptSummaryByArticle", "rptVacantRoom"
            }),
            ("08 - Other Reports", new[]
            {
                "rptComplimentaryGuestReport", "rptGIHComplimentary", "rptGIHComplimentaryAndHouseUse",
                "rptPaidOutReport", "rptRevenueBy", "rptHistoryAndForecast", "rptRevenuebyroom",
                "rptDailyPickupReport",
                "rptDetailTAProduction", "rptFeederMarket", "rptNationalBySource", "rptDepartureByConfirmation"
            }),
            ("09 - Profile & Statistics", new[]
            {
                "rptProfileAddress", "rptProfileProductivity", "rptRoomStatistic",
                "rptRoomTypeStatistic", "rpt_Acc_NationalityStatistics"
            }),
            ("10 - Sales & Reservation", new[]
            {
                "rptAlerts", "rptDepositActivity", "rptReservationByCompany", "rptReservationPreblocked",
                "rptReservationRateCheck",
                "rptReservationStatistic", "rptReservationCancellation", "rptRoomOccupancy", "rptTransportation",
                "rptMarketSegmentDetail", "rptDepositLedger", "rpt_Spr_ReservationSummaryReport",
                "rpt_Spr_RateCodeReport", "rpt_OT_RatecodebyDate", "rpt_OT_OTAsMonthly", "rpt_OT_TAProduction",
                "rpt_Spr_SaleInChargeReport", "rpt_Spr_SaleInChargeActivity", "rpt_Spr_GuestMarketReport",
                "rpt_Spr_ProductActivity", "rptFreeUpgradeReport", "rpt_Spr_GroupReservationReport",
                "rpt_Spr_FFPAndotherCards",
                "rpt_Spr_BlackListReport", "rpt_Spr_DepositRequestlogReport", "rptBookingSource",
                "rptDailyBreakfastDetail", "rptBookingSummaryByStatus", "rpt_Spr_LeadTimeReport",
                "rpt_Spr_AnnualRoomOccupancy", "rpt_Spr_TraceReport", "rpt_Spr_GuestStayReport",
                "rpt_Spr_GuestStayOver", "rpt_Spr_FixchargeReport",
                "rpt_OT_ProfileProductionStatistics", "rpt_Spr_BookingbyHolder", "rpt_Spr_ProfileUpdate",
                "rpt_Spr_PackageReportbyPerson", "rpt_Spr_ReservationView", "rptReservationWithDiscount", "rpt_Spr_ReportComments"
            })
        };

        private static void ApplyWebReportFolders(List<RightNode> items, Dictionary<int, string> leafCodes)
        {
            var codeToFolder = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
            var folders = new List<RightNode>();
            var seq = 0;
            foreach (var folder in WebReportFolders())
            {
                var folderId = -91001 - seq;
                seq++;
                folders.Add(new RightNode
                {
                    id = folderId,
                    parentId = -WebReportGroupId,
                    name = folder.Name,
                    isLeaf = false
                });
                foreach (var code in folder.Codes)
                    codeToFolder[code] = folderId;
            }

            var used = new HashSet<int>();
            foreach (var node in items)
            {
                if (!node.isLeaf)
                    continue;
                if (!leafCodes.TryGetValue(node.id, out var code) || string.IsNullOrWhiteSpace(code))
                    continue;
                if (codeToFolder.TryGetValue(code, out var folderId))
                {
                    node.parentId = folderId;
                    used.Add(folderId);
                }
            }
            items.AddRange(folders.Where(f => used.Contains(f.id)));
        }

        private static string DisplayGroupName(string name)
        {
            if (string.Equals(name, "User Management", StringComparison.OrdinalIgnoreCase))
                return "Security";
            return name;
        }

        private static int LoadUserGroupId(int userId)
        {
            var dt = DataTableHelper.ExecuteQuery(
                "SELECT UserGroupID FROM Users WITH (NOLOCK) WHERE ID = @Id",
                new[] { new SqlParameter("@Id", userId) });
            if (dt.Rows.Count == 0)
                return 0;
            return SecurityRow.CellInt(dt.Rows[0], "UserGroupID");
        }

        public OpResult SaveUserRights(int userId, bool isDataRight, string? ids, string login, bool confirmClearAll = false)
        {
            if (userId <= 0)
                return OpResult.Fail("Select a user.");

            var leafIds = GetLeafIds(isDataRight);
            var checkedIds = ParseIdSet(ids);
            if (checkedIds == null || !checkedIds.IsSubsetOf(leafIds))
                return OpResult.Fail("The rights list changed. Reload it before saving.");
            if (checkedIds.Count == 0 && !confirmClearAll)
                return OpResult.Fail("Confirm removal of the displayed rights before saving.");

            using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
            connection.Open();
            using var transaction = connection.BeginTransaction(IsolationLevel.Serializable);
            var groupId = connection.QuerySingleOrDefault<int?>(
                "SELECT ISNULL(UserGroupID, 0) FROM dbo.Users WITH (UPDLOCK) WHERE ID = @userId", new { userId }, transaction);
            if (!groupId.HasValue)
                return OpResult.Fail("User not found.");

            var idColumn = isDataRight ? "FormAndFunctionDataID" : "FormAndFunctionID";
            var groupIds = LoadDistIds("UserGroupRightDistribution", "UserGroupID", groupId.Value, idColumn, transaction);
            var userIds = LoadDistIds("UserRightDistribution", "UserID", userId, idColumn, transaction);
            var now = TextUtils.GetSystemDate();

            foreach (int id in leafIds)
            {
                bool needsOverride = checkedIds.Contains(id) != groupIds.Contains(id);
                if (needsOverride != userIds.Contains(id))
                    SetRight(transaction, "UserRightDistribution", "UserID", userId, id, isDataRight, needsOverride, login, now);
            }

            transaction.Commit();
            return OpResult.Ok("Rights saved.");
        }

        public OpResult SaveGroupRights(int groupId, bool isDataRight, string? ids, string login, bool confirmClearAll = false)
        {
            if (groupId <= 0)
                return OpResult.Fail("Select a group.");

            var leafIds = GetLeafIds(isDataRight);
            var checkedIds = ParseIdSet(ids);
            if (checkedIds == null || !checkedIds.IsSubsetOf(leafIds))
                return OpResult.Fail("The rights list changed. Reload it before saving.");
            if (checkedIds.Count == 0 && !confirmClearAll)
                return OpResult.Fail("Confirm removal of the displayed group rights before saving.");

            using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
            connection.Open();
            using var transaction = connection.BeginTransaction(IsolationLevel.Serializable);
            var groupExists = connection.QuerySingleOrDefault<int>(
                "SELECT ID FROM dbo.UserGroup WITH (UPDLOCK) WHERE ID = @groupId AND ISNULL(Inactive, 0) = 0",
                new { groupId }, transaction);
            if (groupExists == 0)
                return OpResult.Fail("Active user group not found.");

            var idColumn = isDataRight ? "FormAndFunctionDataID" : "FormAndFunctionID";
            var existing = LoadDistIds("UserGroupRightDistribution", "UserGroupID", groupId, idColumn, transaction);
            var now = TextUtils.GetSystemDate();

            foreach (int id in leafIds)
            {
                bool granted = checkedIds.Contains(id);
                if (granted != existing.Contains(id))
                    SetRight(transaction, "UserGroupRightDistribution", "UserGroupID", groupId, id, isDataRight, granted, login, now);
            }

            transaction.Commit();
            return OpResult.Ok("Rights saved.");
        }

        private static HashSet<int> LoadDistIds(
            string table, string ownerCol, int ownerId, string idColumn, SqlTransaction? transaction = null)
        {
            if (ownerId <= 0)
                return new HashSet<int>();

            var sql = $"SELECT {idColumn} FROM dbo.{table} WHERE {ownerCol} = @ownerId AND {idColumn} > 0";
            if (transaction != null)
                return transaction.Connection!.Query<int>(sql, new { ownerId }, transaction).ToHashSet();

            using var connection = new SqlConnection(DBUtils.GetDBConnectionString());
            return connection.Query<int>(sql, new { ownerId }).ToHashSet();
        }

        private static HashSet<int>? ParseIdSet(string? ids)
        {
            var selected = new HashSet<int>();
            if (string.IsNullOrWhiteSpace(ids))
                return selected;

            foreach (var part in ids.Split(','))
            {
                if (!int.TryParse(part, out int id) || id <= 0)
                    return null;
                selected.Add(id);
            }
            return selected;
        }

        private static void SetRight(
            SqlTransaction transaction, string table, string ownerColumn, int ownerId, int functionId,
            bool isDataRight, bool add, string login, DateTime now)
        {
            var connection = transaction.Connection!;
            if (add)
            {
                connection.Execute($@"
                    INSERT INTO dbo.{table}
                        ({ownerColumn}, FormAndFunctionID, FormAndFunctionDataID, ViewRight, CreateRight,
                         ModifyRight, DeleteRight, SpecialRight, CreatedBy, CreatedDate, UpdatedBy, UpdatedDate)
                    VALUES
                        (@ownerId, @function, @data, 1, 1, 1, 1, 1, @login, @now, @login, @now)",
                    new { ownerId, function = isDataRight ? 0 : functionId, data = isDataRight ? functionId : 0, login, now },
                    transaction);
            }
            else
            {
                var idColumn = isDataRight ? "FormAndFunctionDataID" : "FormAndFunctionID";
                connection.Execute(
                    $"DELETE FROM dbo.{table} WHERE {ownerColumn} = @ownerId AND {idColumn} = @functionId",
                    new { ownerId, functionId }, transaction);
            }
        }
    }
}
