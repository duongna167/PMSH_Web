$ErrorActionPreference = 'Stop'

$installDirectory = Join-Path $env:LOCALAPPDATA 'oneS\CardReaderAgent'
$runKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runValueName = 'oneS Card Reader Agent'

Get-Process -Name 'CardReaderAgent' -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-ItemProperty -Path $runKeyPath -Name $runValueName -ErrorAction SilentlyContinue

if (Test-Path -LiteralPath $installDirectory) {
    Remove-Item -LiteralPath $installDirectory -Recurse -Force
}

Write-Host 'oneS Card Reader Agent has been removed from Windows Startup.'
