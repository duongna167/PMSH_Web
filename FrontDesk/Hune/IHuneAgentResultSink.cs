using System.Text.Json;
namespace FrontDesk.Hune;
public interface IHuneAgentResultSink{JsonElement Complete(string station,Guid operationId,JsonElement result);}
