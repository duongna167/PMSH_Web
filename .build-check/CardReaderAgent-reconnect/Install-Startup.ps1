$ErrorActionPreference = 'Stop'

$installDirectory = Join-Path $env:LOCALAPPDATA 'oneS\CardReaderAgent'
$sourceDirectory = $PSScriptRoot
$runKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runValueName = 'oneS Card Reader Agent'
$executableName = 'CardReaderAgent.exe'

if (-not (Test-Path -LiteralPath (Join-Path $sourceDirectory $executableName))) {
       throw "Cannot find $executableName. Run this installer from the published agent folder."
}

Get-Process -Name 'CardReaderAgent' -ErrorAction SilentlyContinue | Stop-Process -Force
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
Start-Process -FilePath $executablePath

Write-Host "Card Reader Agent installed at: $installDirectory"
Write-Host 'The agent is running in background and will start automatically at Windows logon.'
Write-Host "Configuration: $installDirectory\appsettings.json"
Write-Host "Log: $installDirectory\logs"
