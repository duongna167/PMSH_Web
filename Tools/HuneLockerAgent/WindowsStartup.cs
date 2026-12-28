using Microsoft.Win32;
namespace HuneLockerAgent;
internal static class WindowsStartup{
 internal const string ValueName="oneS PMSH HUNE Locker Agent";
 internal const string RunKey=@"Software\Microsoft\Windows\CurrentVersion\Run";
 public static void Configure(bool enabled,bool restartAfterExit=false){
  try{
   var path=Environment.ProcessPath;if(string.IsNullOrWhiteSpace(path)||!string.Equals(Path.GetFileName(path),"HuneLockerAgent.exe",StringComparison.OrdinalIgnoreCase))return;
   using var key=Registry.CurrentUser.CreateSubKey(RunKey,true);
   var command="\""+path+"\"";
   var watcher=Path.Combine(AppContext.BaseDirectory,"Watch-Agent.ps1");
   if(restartAfterExit&&File.Exists(watcher))command="powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \""+watcher+"\" -ExecutableName HuneLockerAgent.exe";
   if(enabled){key.SetValue(ValueName,command,RegistryValueKind.String);AgentLog.Info("Automatic startup enabled for this Windows account.");}
   else if(string.Equals(Convert.ToString(key.GetValue(ValueName)),command,StringComparison.OrdinalIgnoreCase))key.DeleteValue(ValueName,false);
  }catch(Exception error){AgentLog.Error("Cannot update Windows startup: "+error.GetType().Name);}
 }
}
internal sealed class AgentInstance:IDisposable{
 readonly ManualResetEventSlim stop=new(false),ready=new(false);
 readonly Thread owner;bool acquired;
 AgentInstance(){owner=new Thread(Hold){IsBackground=true};owner.Start();ready.Wait();}
 void Hold(){
  try{
   using var mutex=new Mutex(false,@"Local\oneS.PMSH.HuneLockerAgent");
   try{acquired=mutex.WaitOne(0);}catch(AbandonedMutexException){acquired=true;}
   ready.Set();if(acquired){stop.Wait();mutex.ReleaseMutex();}
  }catch{acquired=false;ready.Set();}
 }
 public static AgentInstance? TryAcquire(){var instance=new AgentInstance();if(instance.acquired)return instance;instance.Dispose();return null;}
 public void Dispose(){stop.Set();owner.Join();ready.Dispose();stop.Dispose();}
}
