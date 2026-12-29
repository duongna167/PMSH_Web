using System;
using System.Collections.Generic;
using System.Linq;
using Microsoft.AspNetCore.Http;
using Newtonsoft.Json;

namespace BaseBusiness.Auth
{
    public static class MealRights
    {
        public const string SessionKey = "MealConfigID";

        public static readonly string[] Codes =
        {
            "meal_Main",
            "meal_MealChangeManager",
            "meal_MealHistory",
            "meal_ReportMeal"
        };

        public static bool HasRights(IEnumerable<string> codes) =>
            codes != null && codes.Any(c =>
                !string.IsNullOrWhiteSpace(c) &&
                Codes.Contains(c.Trim(), StringComparer.OrdinalIgnoreCase));

        public static bool HasRights(ISession session) => HasRights(ReadCodes(session));

        public static bool NeedsPick(ISession session) =>
            HasRights(session) && session.GetInt32(SessionKey) is not > 0;

        private static IEnumerable<string> ReadCodes(ISession session)
        {
            var raw = session?.GetString("PermissionCodes");
            if (string.IsNullOrWhiteSpace(raw))
                return Array.Empty<string>();
            try
            {
                return JsonConvert.DeserializeObject<string[]>(raw) ?? Array.Empty<string>();
            }
            catch
            {
                return Array.Empty<string>();
            }
        }
    }
}
