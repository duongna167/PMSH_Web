namespace CardReaderAgent;

public sealed class AgentOptions
{
    public string ServerUrl { get; set; } = "https://localhost:2511";
    public string StationId { get; set; } = "default";
    public bool UseMachineNameAsStationId { get; set; } = true;
    public bool OpenBrowserOnStart { get; set; } = true;
    public string BrowserPath { get; set; } = "/User";
    public string AgentToken { get; set; } = string.Empty;
    public string PortName { get; set; } = "COM3";
    public int BaudRate { get; set; } = 9600;
    public int CardReaderType { get; set; } = 4;
    public bool AllowInvalidServerCertificate { get; set; }
}
