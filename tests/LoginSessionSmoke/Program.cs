using OneS.Login;

static void Check(bool value, string message)
{
    if (!value) throw new Exception(message);
    Console.WriteLine("PASS: " + message);
}
var now = DateTimeOffset.Parse("2026-12-19T00:00:00Z");
BrowserLoginRegistry Fresh() => new(() => now);
string Own(BrowserLoginRegistry registry, int id = 1)
{
    Check(registry.TryAcquire(id, "A", "machine-A", out var token, out _, out _), "acquire original device");
    return token;
}

var r = Fresh(); var t = Own(r);
r.UpdateTab(1, "A", t, "old", true);
r.UpdateTab(1, "A", t, "old", false);
now += TimeSpan.FromSeconds(5);
var navigation = r.BeginNavigation(1, "A", t);
Check(navigation != null, "F5 reserves the new document at request start");
now += TimeSpan.FromMinutes(4);
Check(r.Validate(1, "A", t, true), "a four-minute server render survives the close grace and tab timeout");
r.EndNavigation(1, "A", t, navigation!, true);
r.UpdateTab(1, "A", t, navigation!, true);
Check(r.Validate(1, "A", t, false), "F5 completes without signing out");
r.UpdateTab(1, "A", t, navigation!, false);
now += TimeSpan.FromSeconds(14);
Check(!r.TryAcquire(1, "B", "machine-B", out _, out _, out _), "another device is blocked at 14 seconds");
now += TimeSpan.FromSeconds(1);
Check(r.TryAcquire(1, "B", "machine-B", out var next, out _, out _), "another device acquires at 15 seconds after final close");
Check(!r.Validate(1, "A", t, true), "old session cannot resume after ownership transfer");
Check(!r.UpdateTab(1, "A", t, "late", false), "a stale close cannot release the new owner");
Check(r.Validate(1, "B", next, false), "new owner survives stale requests");

r = Fresh(); t = Own(r);
r.UpdateTab(1, "A", t, "first", true);
r.UpdateTab(1, "A", t, "second", true);
r.UpdateTab(1, "A", t, "first", false);
now += TimeSpan.FromSeconds(20);
Check(r.Validate(1, "A", t, false), "closing one tab preserves another live tab");
r.UpdateTab(1, "A", t, "second", false);
r.UpdateTab(1, "A", t, "second", true);
now += TimeSpan.FromSeconds(15);
Check(!r.Validate(1, "A", t, false), "out-of-order open cannot revive a closed document");

r = Fresh(); t = Own(r);
r.UpdateTab(1, "A", t, "lost-close", true);
now += BrowserLoginRegistry.TabTimeout + BrowserLoginRegistry.CloseGrace;
Check(r.TryAcquire(1, "B", "machine-B", out _, out _, out _), "missing close beacon is cleaned up without waiting thirty minutes");

r = Fresh(); t = Own(r);
r.UpdateTab(1, "A", t, "phantom", true);
var live = r.BeginNavigation(1, "A", t)!;
r.EndNavigation(1, "A", t, live, true);
for (int i = 0; i < 12; i++) { now += TimeSpan.FromSeconds(20); r.UpdateTab(1, "A", t, live, true); }
Check(r.Validate(1, "A", t, false), "heartbeat preserves a live tab while stale phantom tabs expire");
r.UpdateTab(1, "A", t, live, false);
now += TimeSpan.FromSeconds(15);
Check(!r.Validate(1, "A", t, false), "phantom tab no longer blocks final close");

r = Fresh(); t = Own(r);
var failed = r.BeginNavigation(1, "A", t)!;
r.EndNavigation(1, "A", t, failed, false);
now += TimeSpan.FromSeconds(15);
Check(!r.Validate(1, "A", t, false), "aborted navigation leaves no phantom document");

r = Fresh(); t = Own(r);
r.UpdateTab(1, "A", t, "idle", true);
for (int i = 0; i < 90; i++) { now += TimeSpan.FromSeconds(20); r.UpdateTab(1, "A", t, "idle", true); }
Check(!r.Validate(1, "A", t, false), "presence heartbeat does not extend the thirty-minute login idle timeout");
Check(!new BrowserLoginRegistry(() => now).Validate(1, "A", t, false), "process restart invalidates old ownership");

await LoginStationChecks.RunAsync();
Console.WriteLine("Login policy checks completed without database access.");
