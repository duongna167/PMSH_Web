namespace HuneLockerAgent;

internal static class PortableStorage
{
    public static void Validate(string legacyDirectory)
    {
        var current = Path.GetFullPath(AppContext.BaseDirectory);
        if (File.Exists(Path.Combine(current, "portable-migration.pending")))
            throw new InvalidOperationException("Portable journal migration is unfinished. Run Install.cmd in this folder before using the encoder.");
        if (File.Exists(Path.Combine(current, "portable-agent.json"))) return;
        var legacy = Path.GetFullPath(legacyDirectory);
        if (string.Equals(current.TrimEnd(Path.DirectorySeparatorChar), legacy.TrimEnd(Path.DirectorySeparatorChar), StringComparison.OrdinalIgnoreCase)) return;
        if (HasJournal(legacy))
            throw new InvalidOperationException("Existing Hune journals were found in the previous installation. Run Install.cmd from this folder to import them without overwriting data.");
    }

    private static bool HasJournal(string directory)
    {
        if (File.Exists(Path.Combine(directory, "journal.json"))) return true;
        var servers = Path.Combine(directory, "servers");
        if (!Directory.Exists(servers)) return false;
        return Directory.EnumerateDirectories(servers).Any(server => File.Exists(Path.Combine(server, "journal.json")));
    }
}
