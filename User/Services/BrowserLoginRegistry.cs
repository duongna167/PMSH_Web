#if NET9_0_OR_GREATER
#nullable disable
#endif
using System;
using System.Collections.Generic;
using System.Linq;

namespace OneS.Login
{
    // Process-local ownership only. No cashier/shift/database state is changed here.
    public sealed class BrowserLoginRegistry
    {
        public static readonly TimeSpan CloseGrace = TimeSpan.FromSeconds(15);
        public static readonly TimeSpan TabTimeout = TimeSpan.FromMinutes(3);
        private static readonly TimeSpan IdleTimeout = TimeSpan.FromMinutes(30);
        private readonly Func<DateTimeOffset> clock;
        private readonly object gate = new object();
        private readonly Dictionary<int, Entry> entries = new Dictionary<int, Entry>();
        private sealed class Tab { public DateTimeOffset Seen; public bool Rendering; }
        private sealed class Entry
        {
            public string Device, Machine, Token;
            public DateTimeOffset Seen;
            public DateTimeOffset? Closed;
            public readonly Dictionary<string, Tab> Tabs = new Dictionary<string, Tab>();
            public readonly Dictionary<string, DateTimeOffset> Tombstones = new Dictionary<string, DateTimeOffset>();
        }
        public BrowserLoginRegistry(Func<DateTimeOffset> clock) { this.clock = clock; }
        private bool Expired(Entry entry, DateTimeOffset now)
        {
            DateTimeOffset? lastLost = null;
            foreach (var pair in entry.Tabs.Where(p => !p.Value.Rendering && now - p.Value.Seen >= TabTimeout).ToArray())
            {
                var lostAt = pair.Value.Seen + TabTimeout;
                if (!lastLost.HasValue || lostAt > lastLost) lastLost = lostAt;
                entry.Tabs.Remove(pair.Key);
                entry.Tombstones[pair.Key] = now;
            }
            if (entry.Tabs.Count == 0 && lastLost.HasValue && !entry.Closed.HasValue) entry.Closed = lastLost;
            foreach (var key in entry.Tombstones.Where(p => now - p.Value >= TabTimeout).Select(p => p.Key).ToArray()) entry.Tombstones.Remove(key);
            return now - entry.Seen >= IdleTimeout
                || (entry.Tabs.Count == 0 && entry.Closed.HasValue && now - entry.Closed.Value >= CloseGrace);
        }
        private Entry Find(int userId, string device, string token, DateTimeOffset now)
        {
            Entry entry;
            if (!entries.TryGetValue(userId, out entry) || entry.Device != device || entry.Token != token) return null;
            if (!Expired(entry, now)) return entry;
            entries.Remove(userId); return null;
        }
        public bool TryAcquire(int userId, string device, string machine, out string token, out string occupied, out bool created)
        {
            lock (gate)
            {
                var now = clock();
                foreach (var id in entries.Where(p => Expired(p.Value, now)).Select(p => p.Key).ToArray()) entries.Remove(id);
                Entry entry;
                created = false;
                if (entries.TryGetValue(userId, out entry) && entry.Device == device)
                {
                    token = entry.Token; occupied = entry.Machine;
                    entry.Seen = now; return true;
                }
                // The latest authenticated device replaces the previous lease atomically.
                // Old tokens cannot validate, touch, or release the replacement lease.
                token = Guid.NewGuid().ToString("N"); occupied = ""; created = true;
                entries[userId] = new Entry { Device = device, Machine = machine, Token = token, Seen = now };
                return true;
            }
        }
        public bool Validate(int userId, string device, string token, bool touch)
        {
            lock (gate)
            {
                var now = clock(); var entry = Find(userId, device, token, now);
                if (entry == null) return false;
                if (touch) entry.Seen = now;
                return true;
            }
        }
        public string BeginNavigation(int userId, string device, string token)
        {
            lock (gate)
            {
                var now = clock(); var entry = Find(userId, device, token, now);
                if (entry == null) return null;
                var id = Guid.NewGuid().ToString("N");
                entry.Tabs[id] = new Tab { Seen = now, Rendering = true };
                entry.Closed = null;
                return id;
            }
        }
        public void EndNavigation(int userId, string device, string token, string id, bool rendered)
        {
            lock (gate)
            {
                var now = clock(); var entry = Find(userId, device, token, now);
                Tab tab;
                if (entry == null || !entry.Tabs.TryGetValue(id, out tab)) return;
                if (rendered) { tab.Rendering = false; tab.Seen = now; }
                else Close(entry, id, now);
            }
        }
        private static void Close(Entry entry, string id, DateTimeOffset now)
        {
            // A delayed open request cannot revive a document already known to be closed.
            if (entry.Tombstones.ContainsKey(id)) return;
            entry.Tombstones[id] = now; entry.Tabs.Remove(id);
            if (entry.Tabs.Count == 0 && !entry.Closed.HasValue) entry.Closed = now;
        }
        public bool UpdateTab(int userId, string device, string token, string id, bool open)
        {
            lock (gate)
            {
                var now = clock(); var entry = Find(userId, device, token, now);
                if (entry == null) return false;
                if (open)
                {
                    if (entry.Tombstones.ContainsKey(id)) return true;
                    entry.Tabs[id] = new Tab { Seen = now };
                    entry.Closed = null;
                }
                else Close(entry, id, now);
                return true;
            }
        }
        public void Release(int userId, string token)
        {
            lock (gate)
            {
                Entry entry;
                if (entries.TryGetValue(userId, out entry) && entry.Token == token) entries.Remove(userId);
            }
        }
    }
}
