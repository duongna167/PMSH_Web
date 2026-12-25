using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;

namespace OneS.Devices
{
    // Only authenticated agent connections register here. Never infer a station
    // from a global list or an untrusted forwarded header.
    public sealed class StationDiscoveryRegistry
    {
        private readonly ConcurrentDictionary<Guid, Registration> registrations = new ConcurrentDictionary<Guid, Registration>();
        private readonly Func<IEnumerable<IPAddress>> localAddresses;
        private readonly object addressGate = new object();
        private HashSet<string> cachedAddresses = new HashSet<string>();
        private DateTime refreshAt = DateTime.MinValue;

        public StationDiscoveryRegistry() : this(ReadLocalAddresses) { }
        public StationDiscoveryRegistry(Func<IEnumerable<IPAddress>> localAddresses) { this.localAddresses = localAddresses; }

        public IDisposable Register(string stationId, IPAddress address, Func<bool> connected)
        {
            var registration = new Registration(this, stationId, address, connected);
            registrations[registration.Id] = registration;
            return registration;
        }

        public StationResolution Resolve(IPAddress address)
        {
            string key = AddressKey(address);
            if (key.Length == 0) return new StationResolution("", false);
            var stations = registrations.Values
                .Where(item => AddressKey(item.Address) == key && item.Connected())
                .Select(item => item.StationId)
                .Distinct(StringComparer.OrdinalIgnoreCase).Take(2).ToArray();
            return new StationResolution(stations.Length == 1 ? stations[0] : "", stations.Length > 1);
        }

        private string AddressKey(IPAddress address)
        {
            if (address == null) return "";
            if (address.IsIPv4MappedToIPv6) address = address.MapToIPv4();
            if (IPAddress.IsLoopback(address)) return "loopback";
            lock (addressGate)
            {
                if (DateTime.UtcNow >= refreshAt)
                {
                    try { cachedAddresses = new HashSet<string>(localAddresses().Select(a => a.IsIPv4MappedToIPv6 ? a.MapToIPv4().ToString() : a.ToString())); }
                    catch (NetworkInformationException) { cachedAddresses.Clear(); }
                    refreshAt = DateTime.UtcNow.AddSeconds(30);
                }
                return cachedAddresses.Contains(address.ToString()) ? "loopback" : address.ToString();
            }
        }

        private static IEnumerable<IPAddress> ReadLocalAddresses()
        {
            return NetworkInterface.GetAllNetworkInterfaces()
                .Where(n => n.OperationalStatus == OperationalStatus.Up)
                .SelectMany(n => n.GetIPProperties().UnicastAddresses.Select(a => a.Address)).ToArray();
        }

        private sealed class Registration : IDisposable
        {
            private readonly StationDiscoveryRegistry owner;
            public Guid Id { get; } = Guid.NewGuid();
            public string StationId { get; }
            public IPAddress Address { get; }
            public Func<bool> Connected { get; }
            public Registration(StationDiscoveryRegistry owner, string stationId, IPAddress address, Func<bool> connected)
            { this.owner = owner; StationId = stationId; Address = address; Connected = connected; }
            public void Dispose() { Registration removed; owner.registrations.TryRemove(Id, out removed); }
        }
    }

    public sealed class StationResolution
    {
        public string StationId { get; }
        public bool Ambiguous { get; }
        public StationResolution(string stationId, bool ambiguous) { StationId = stationId; Ambiguous = ambiguous; }
    }
}
