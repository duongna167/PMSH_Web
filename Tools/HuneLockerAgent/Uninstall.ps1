$ErrorActionPreference = 'Stop'

$installDirectory = Join-Path $env:LOCALAPPDATA 'oneS\PMSH\HuneLockerAgent'
$runKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runValueName = 'oneS PMSH HUNE Locker Agent'
$journalPath = Join-Path $installDirectory 'journal.json'

Get-Process -Name 'HuneLockerAgent' -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq (Join-Path $installDirectory 'HuneLockerAgent.exe') -or $_.Path -eq (Join-Path $PSScriptRoot 'HuneLockerAgent.exe') } | Stop-Process -Force
Remove-ItemProperty -Path $runKeyPath -Name $runValueName -ErrorAction SilentlyContinue

# Keep the command journal while any card write has no acknowledged result yet:
# it is the only evidence of what was written to a card during an interrupted operation.
$keepJournal = $false
if (Test-Path -LiteralPath $journalPath) {
    $entries = @(Get-Content -LiteralPath $journalPath -Raw | ConvertFrom-Json)
    $keepJournal = @($entries | Where-Object { -not $_.Acked }).Count -gt 0
}

$expectedDirectory = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'oneS\PMSH\HuneLockerAgent'))
if ([IO.Path]::GetFullPath($installDirectory) -ne $expectedDirectory) { throw 'Unexpected uninstall directory' }
if (Test-Path -LiteralPath $installDirectory) {
    if ($keepJournal) {
        Get-ChildItem -LiteralPath $installDirectory -Force |
            Where-Object { $_.Name -ne 'journal.json' } |
            Remove-Item -Recurse -Force
        Write-Warning "Unfinished locker operations found. Kept: $journalPath"
    }
    else {
        Remove-Item -LiteralPath $installDirectory -Recurse -Force
    }
}

Write-Host 'oneS HUNE Locker Agent has been removed from Windows Startup.'
