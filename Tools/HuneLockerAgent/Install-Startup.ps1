$ErrorActionPreference = 'Stop'

$installDirectory = Join-Path $env:LOCALAPPDATA 'oneS\PMSH\HuneLockerAgent'
$sourceDirectory = $PSScriptRoot
$runKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runValueName = 'oneS PMSH HUNE Locker Agent'
$executableName = 'HuneLockerAgent.exe'

if (-not (Test-Path -LiteralPath (Join-Path $sourceDirectory $executableName))) {
    throw "Cannot find $executableName. Run this installer from the published agent folder."
}
if (-not (Test-Path -LiteralPath (Join-Path $sourceDirectory 'hunerf.dll'))) {
    Write-Warning 'hunerf.dll was not found next to the agent. Only Simulation mode will work until HUNERF.DLL, vcl60.bpl, rtl60.bpl and CC3260MT.DLL are copied here.'
}

Get-Process -Name 'HuneLockerAgent' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $installDirectory 'HuneLockerAgent.exe') -or $_.Path -eq (Join-Path $sourceDirectory 'HuneLockerAgent.exe') } | Stop-Process -Force
New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null

Get-ChildItem -LiteralPath $sourceDirectory -File |
    Where-Object { $_.Name -notin @('Install-Startup.ps1', 'Uninstall.ps1') } |
    ForEach-Object {
        $destination = Join-Path $installDirectory $_.Name
        if ($_.Name -eq 'appsettings.json' -and (Test-Path -LiteralPath $destination)) {
            return
        }
        Copy-Item -LiteralPath $_.FullName -Destination $destination -Force
    }

$executablePath = Join-Path $installDirectory $executableName
New-ItemProperty -Path $runKeyPath -Name $runValueName -Value ('"' + $executablePath + '"') -PropertyType String -Force | Out-Null
Start-Process -FilePath $executablePath -WindowStyle Hidden

Write-Host "HUNE Locker Agent installed at: $installDirectory"
Write-Host 'The agent is running in background and will start automatically at Windows logon.'
Write-Host "Configuration: $installDirectory\appsettings.json"
Write-Host "Log: $installDirectory\logs"
