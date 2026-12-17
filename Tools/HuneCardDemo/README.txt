HUNE CARD DEMO
1. Run Start Demo.cmd on the Windows computer connected to the encoder.
2. Open http://127.0.0.1:17779 if the browser does not open.
3. Select the actual COM port, place a test card on the encoder, click Doc the.
4. Enter Hune card number, configured lock address, RoomPass and arrival/departure.
5. Click Ghi the. The app issues one write, reads back serial/card number/address and reports the outcome.
6. After a write, read again before another write. There is no automatic retry.
Simulation checkbox runs the same flow in memory and never calls the encoder or PMS database.
No database or existing PMS booking is updated in this standalone demo.
Without a physical lock, this does not certify unlocking, expiry, lost-card revocation, or compatibility with a particular hotel lock.
Native function declarations and one-room KeyCard parameters were recovered from the supplied HuneLockerAgent, not independently verified with manufacturer documentation.
Keep hune.local.json on the workstation only. Never publish this file to a web server or source control.
COM5 in the supplied configuration is only a previous setting. Choose the port actually shown by Windows.
If the reader only appears as an unknown USB device, install the correct driver first.
Source is in Tools/HuneCardDemo in PMSH_Web.

Build: dotnet publish Tools/HuneCardDemo/HuneCardDemo.csproj -c Release -o D:\PMSHWeb\PMSH_Hune\HuneCardDemo
Copy HUNERF.dll, vcl60.bpl, rtl60.bpl, cc3260mt.dll next to the published exe. Create hune.local.json from the Hune section of the supplied agent appsettings.json.
Tests performed: x86 app startup; simulation read/write/readback; wrong-card rejection; invalid date rejection; API session/origin checks; config file not served. Hardware write and physical unlocking have not been tested.
