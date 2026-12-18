@echo off
set "HUNE_DRIVER=%~dp0..\CP210x_Universal_Windows_Driver\silabser.inf"
if not exist "%HUNE_DRIVER%" (
 echo Driver file not found: %HUNE_DRIVER%
 pause
 exit /b 1
)
powershell -NoProfile -Command "Start-Process -FilePath pnputil.exe -Verb RunAs -ArgumentList ('/add-driver ' + [char]34 + $env:HUNE_DRIVER + [char]34 + ' /install') -Wait"
echo After approval, check Device Manager for Silicon Labs CP210x USB to UART Bridge (COMx).
pause
