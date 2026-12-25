namespace CardReaderAgent;

public sealed class AgentOptions
{
    public string StationId { get; set; } = "default";
    public bool UseMachineNameAsStationId { get; set; } = true;
    public bool OpenBrowserOnStart { get; set; } = false;
    public string PortName { get; set; } = "COM5";
    public int BaudRate { get; set; } = 9600;
    public int CardReaderType { get; set; } = 4;
    public bool AllowInvalidServerCertificate { get; set; }
    public List<ReaderTarget> Targets { get; set; } = new();
    // Keep existing single-server installations readable during migration.
    public string ServerUrl { get; set; } = "";
    public string AgentToken { get; set; } = "";
    public string BrowserPath { get; set; } = "/";
}

public sealed class ReaderTarget
{
    public string Name { get; set; } = "";
    public string ServerUrl { get; set; } = "";
    public string AgentToken { get; set; } = "";
}
