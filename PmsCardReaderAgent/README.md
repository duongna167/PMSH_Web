# PMS Card Reader Agent

Independent flow: **reader → PMS Agent → PMS web → Payment**.
The SMC web application and SMC Agent are not used by this reader channel.
Card balance/payment still uses the existing SMC databases.

Publish with `dotnet publish PmsCardReaderAgent/PmsCardReaderAgent.csproj -c Release -o outputs/pms-card-reader-agent`.
Deploy that folder to the PMS workstation, configure `appsettings.json`, then run `PmsCardReaderAgent.exe`.

- `ServerUrl`: PMS web address (local default `http://localhost:5012`).
- `AgentToken`: must match the PMS server's `PmsCardReader:AgentToken`; keep it private.
- `PortName`: the PMS workstation's reader port, currently `COM3`.
- `UseMachineNameAsStationId`: use the workstation name as the station identifier.
- `OpenBrowserOnStart`: false; the Agent runs in the background.

On the PMS server set `PmsCardReader:Enabled=true` and `DefaultStation` to the workstation name.
Other workstations can open Payment with `?cardStation=<workstation-name>`; PMS stores this under its own browser storage key.
Logs are in `%LOCALAPPDATA%/oneS/PmsCardReaderAgent/logs`.

For separate PMS and SMC computers, both may use the name COM3: they are different physical ports.
On one test PC, only one Agent may open the same physical COM3 at a time. Stop the SMC Agent while testing the PMS Agent.
No database schema changes are required.
