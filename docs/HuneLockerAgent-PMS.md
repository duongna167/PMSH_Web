# HuneLockerAgent for PMS

Source: Tools/HuneLockerAgent (PMS-owned fork of the working SSMC agent). The SSMC source and executable are unchanged.

## Components
- PMS Web hosts /locker-device/ws. A private PmsHune:AgentToken authenticates agents. Version 2.0.0 or newer is required. Duplicate StationId connections are rejected.
- The workstation agent only calls the native Hune SDK, verifies card readback and journals commands. It has no database account or local room mapping.
- PMS resolves dbo.HuneRoomMapping, allocates unique CardNo and reconciles HData. dbo.HuneAgentOperation stores encrypted recovery data and results. Preserve ASP.NET Data Protection keys when moving/redeploying the server.
- Agent results are durably saved and reconciled before ACK. No write is automatically resent. Restarted in-progress commands return Unknown. Failed vendor/PMS reconciliation keeps the result unacknowledged for replay on reconnect.

## Server deployment
Apply docs/sql/HuneRoomMapping.sql and docs/sql/HuneAgentOperation.sql, plus the existing Hune history migrations. Keep HData supporting allocation tables already used by Verified. Import room mappings only once; maintain them in PMS afterwards.
Deploy the new WebApp. The private WebApp/hune.agent.server.json contains PmsHune.AgentToken and ConnectionStrings.HData; never commit or send it to browsers. On another server configure its own valid HData connection and copy the same agent token to the workstation config. Keep Simulation disabled. The app loads this private file automatically. IIS hosting requires the WebSocket feature enabled.

## Workstation deployment
Copy the entire published HuneLockerAgent folder, including HUNERF.dll, vcl60.bpl, rtl60.bpl and cc3260mt.dll. Install the encoder driver. Configure appsettings.json: ServerUrl (e.g. http://192.168.0.139:8024), StationId or UseMachineNameAsStationId, AgentToken matching PMS, Simulation=false, Hune COM and vendor credentials. There is no database connection string or room mapping in this agent.
Stop Verified/HUNELOCK before using the encoder. Run HuneLockerAgent.exe. Install.cmd optionally installs this PMS-specific agent for automatic Windows logon. Its data/journal/log directory is %LOCALAPPDATA%/oneS/PMSH/HuneLockerAgent; it is separate from the SSMC agent. Preserve the journal, especially unacknowledged operations.
Open Frontdesk -> Hotel door lock Interface -> Hune. Select the correct Encoder station. Cut key waits 60 seconds for a different serial for each selected guest; Verify performs a read only. Reservation dates and addresses come from PMS. Terminate old card keeps its room-wide semantics after the replacement is used at the physical door. Open bolt stays hidden/off.

## Checks
Agent --self-test uses an in-memory fake device and isolated temporary journal. Tools/HuneIntegrationChecks uses a temporary local WebSocket host and fake agent, without production DB/device access. A physical write and lock-open test still needs the hotel hardware.

## Multiple servers (agent 2.1)
Set Servers to an array of objects with ServerUrl and AgentToken. When Servers is non-empty it replaces the legacy top-level ServerUrl/AgentToken pair. Each endpoint authenticates independently; its server must accept the matching token. Tokens of 16 or more characters are accepted, including the explicitly configured legacy 26-character token. Credentials are never shared with a different endpoint.
All connections share one encoder gate/STA thread. A busy encoder rejects another command without writing. Each canonical server authority (including port) has an independent hashed journal directory under servers. The original single-server journal is copied only to its recorded legacy owner; it is never sent to other servers. A disconnected server retries its connection independently without disconnecting other endpoints. Use this only for servers intended to share the same physical encoder and vendor configuration.

## Background startup (agent 2.2)
Running HuneLockerAgent.exe once with valid configuration registers that exact executable path in the current Windows account Run key (AutoStart defaults to true). Keep the folder at that path. The WinExe agent stays in the background when the browser closes and starts again after Windows login. End task stops the process without a watchdog restarting it; a later Windows login or manual launch starts it again. AutoStart=false removes this executable startup entry on its next launch. A per-session single-instance mutex prevents repeated launches from creating duplicate agent processes.
