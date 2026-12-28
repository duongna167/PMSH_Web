using System;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;
using Microsoft.Data.SqlClient;

namespace BaseBusiness.Auth
{
    public static class AdminGroupRights
    {
        public const string Code = "Admin";

        public static bool IsAdminGroup(int userGroupId)
        {
            if (userGroupId <= 0)
                return false;
            if (UserGroupBO.Instance.FindByPrimaryKey(userGroupId) is not UserGroupModel group || group.ID == 0)
                return false;
            return string.Equals((group.Code ?? string.Empty).Trim(), Code, StringComparison.OrdinalIgnoreCase);
        }

        public static bool HasStoredGroupRights(int userGroupId, bool isDataRight)
        {
            if (userGroupId <= 0)
                return false;
            var idColumn = isDataRight ? "FormAndFunctionDataID" : "FormAndFunctionID";
            var table = DataTableHelper.ExecuteQuery(
                $"SELECT TOP 1 1 AS X FROM UserGroupRightDistribution WITH (NOLOCK) WHERE UserGroupID = @UserGroupID AND ISNULL({idColumn}, 0) > 0",
                new[] { new SqlParameter("@UserGroupID", userGroupId) });
            return table.Rows.Count > 0;
        }

        public static bool UseDefaultFullRights(int userGroupId, bool isDataRight)
        {
            return IsAdminGroup(userGroupId) && !HasStoredGroupRights(userGroupId, isDataRight);
        }
    }
}
