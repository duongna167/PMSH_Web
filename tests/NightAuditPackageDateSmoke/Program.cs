using System.Data;
using System.Globalization;
using System.Reflection;
using NightAudit.Controllers;

// Pure scheduling regression: no database, posting, or business-date changes.
var controller = new NightAuditController(null!, null!, null!, null!, null!, null!);
var checkRhythm = typeof(NightAuditController).GetMethod("_CheckPostingRhythm", BindingFlags.Instance | BindingFlags.NonPublic)!;
var originalCulture = CultureInfo.CurrentCulture;
int checks = 0;
try
{
    CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo("vi-VN");
    var reportedDate = new DateTime(2026, 12, 27);
    bool reproduced = false;
    // Match the reported server's US parser without this test machine's Windows date overrides.
    try { DateTime.Parse("27/12/2026 00:00:00", new CultureInfo("en-US", false)); }
    catch (FormatException) { reproduced = true; }
    if (!reproduced) throw new Exception("Expected the former vi-VN -> en-US date round-trip to fail.");
    Console.WriteLine("PASS: reproduced the reported 27/12/2026 parsing failure in the former conversion.");

    foreach (var culture in new[] { "vi-VN", "en-US", "en-GB", "fr-FR" })
    {
        CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo(culture);
        // Also cover a day <= 12, which the old code silently swapped with the month.
        foreach (var arrival in new[] { reportedDate, new DateTime(2026, 12, 5) })
        {
            var departure = arrival.AddDays(3);
            var table = new DataTable();
            foreach (var name in new[] { "BeginDate", "EndDate", "PostingDate" }) table.Columns.Add(name, typeof(DateTime));
            table.Columns.Add("PostingDay", typeof(string));
            table.Rows.Add(arrival, departure, arrival.AddDays(1), "1,3");
            bool Post(string rhythm, DateTime day) => (bool)checkRhythm.Invoke(controller,
                new object[] { rhythm, table, 0, day, arrival, departure })!;
            void Expect(string rhythm, DateTime day, bool expected)
            {
                if (Post(rhythm, day) != expected) throw new Exception($"Wrong posting day for {culture}, rhythm {rhythm}, {day:yyyy-MM-dd}.");
                checks++;
            }
            Expect("1", arrival.AddDays(-1), false);
            Expect("1", arrival, true);
            Expect("1", departure.AddDays(-1), true);
            Expect("1", departure, false);
            Expect("2", arrival, false);
            Expect("2", arrival.AddDays(1), true);
            Expect("3", arrival, true);
            Expect("3", arrival.AddDays(1), false);
            Expect("3", arrival.AddDays(2), true);
            Expect("4", arrival, true);
            Expect("4", arrival.AddDays(1), false);
            Expect("5", departure.AddDays(-1), true);
            Expect("5", departure, false);
        }
    }
    Console.WriteLine($"PASS: {checks} package scheduling checks across four server cultures, including date boundaries and ambiguous dates.");
}
finally { CultureInfo.CurrentCulture = originalCulture; }

if (args.Contains("--database")) NightAuditPostingChecks.Run();
