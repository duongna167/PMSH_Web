using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace HuneLockerAgent;

public static class JournalStorage
{
    public static Dictionary<AgentServerOptions, string> Prepare(AgentOptions options, List<AgentServerOptions> servers, string configPath, string dataDirectory)
    {
        var result = new Dictionary<AgentServerOptions, string>();
        var ids = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var root = JsonNode.Parse(File.ReadAllText(configPath))!.AsObject();
        bool changed = false;
        foreach (var server in servers)
        {
            if (string.IsNullOrWhiteSpace(server.ServerId)) { server.ServerId = Guid.NewGuid().ToString("N"); changed = true; }
            server.ServerId = server.ServerId.Trim().ToLowerInvariant();
            if (!Regex.IsMatch(server.ServerId, "^[a-z0-9][a-z0-9._-]{0,63}$") || !ids.Add(server.ServerId))
                throw new InvalidOperationException("Each Hune server requires a unique stable ServerId (letters, digits, '.', '_' or '-').");
            var target = Path.Combine(dataDirectory, "servers", "id-" + server.ServerId, "journal.json");
            if (!File.Exists(target))
            {
                var identities = new[] { server.ServerUrl }.Concat(server.PreviousServerUrls).Select(AgentServerOptions.Identity).Distinct().ToArray();
                var candidates = identities.Select(identity => Path.Combine(dataDirectory, "servers", Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(identity))), "journal.json"))
                    .Where(File.Exists).ToList();
                var legacy = Path.Combine(dataDirectory, "journal.json");
                var ownerFile = Path.Combine(dataDirectory, "legacy-journal-owner.txt");
                var legacyOwner = File.Exists(ownerFile) ? File.ReadAllText(ownerFile) : options.ServerUrl;
                // Migrate only a journal whose server identity is known. Never merge servers.
                if (candidates.Count == 0 && File.Exists(legacy) && !string.IsNullOrWhiteSpace(legacyOwner)
                    && identities.Contains(AgentServerOptions.Identity(legacyOwner))) candidates.Add(legacy);
                if (candidates.Count > 1) throw new InvalidOperationException("Multiple old Hune journals match this server. Reconcile them before migration; no journal was overwritten.");
                if (candidates.Count == 1)
                {
                    _ = new CommandJournal(candidates[0]); // Reject unreadable journals before copying.
                    Directory.CreateDirectory(Path.GetDirectoryName(target)!);
                    File.Copy(candidates[0], target, false);
                }
            }
            result.Add(server, target);
        }
        if (options.Servers.Count > 0)
        {
            var array = root["Servers"] ?? root["servers"];
            for (int index = 0; index < servers.Count; index++)
            {
                var node = array![index]!.AsObject();
                var key = node.ContainsKey("serverId") ? "serverId" : "ServerId";
                if (node[key]?.GetValue<string>() != servers[index].ServerId) { node[key] = servers[index].ServerId; changed = true; }
            }
        }
        else
        {
            var key = root.ContainsKey("serverId") ? "serverId" : "ServerId";
            if (root[key]?.GetValue<string>() != servers[0].ServerId) { root[key] = servers[0].ServerId; changed = true; }
        }
        if (changed)
        {
            var backup = configPath + ".before-stable-journal.bak";
            if (!File.Exists(backup)) File.Copy(configPath, backup, false);
            var temporary = configPath + ".stable-journal.tmp";
            File.WriteAllText(temporary, root.ToJsonString(new() { WriteIndented = true }), new UTF8Encoding(false));
            File.Move(temporary, configPath, true);
        }
        return result;
    }
}
