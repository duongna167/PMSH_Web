param([switch]$RestartOnly)
$ErrorActionPreference = 'Stop'
$codeDataRoot = [IO.Path]::GetFullPath('C:\Users\LapTrinh-PC\AppData\Roaming\Code')
$codeExe = 'C:\Users\LapTrinh-PC\AppData\Local\Programs\Microsoft VS Code\Code.exe'
$projectPath = 'D:\vanh\OneS_PMSH_Web'
$cacheNames = @('Service Worker', 'Cache', 'Code Cache', 'GPUCache')
$repairStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportPath = Join-Path $PSScriptRoot "repair-$repairStamp.json"
$report = [ordered]@{ started = (Get-Date).ToString('o'); cacheBackups = @(); restarted = $false }

if (!(Test-Path -LiteralPath $codeExe -PathType Leaf)) { throw 'VS Code executable was not found.' }
foreach ($cacheName in $cacheNames) {
    $candidate = [IO.Path]::GetFullPath((Join-Path $codeDataRoot $cacheName))
    if ([IO.Path]::GetDirectoryName($candidate) -ne $codeDataRoot) { throw "Cache path is outside VS Code data: $candidate" }
}

$codeProcesses = @(Get-Process -Name Code -ErrorAction SilentlyContinue)
$codeWindows = @($codeProcesses | Where-Object { $_.MainWindowHandle -ne 0 })
Write-Output "VS Code processes: $($codeProcesses.Count); application windows: $($codeWindows.Count)"
if ($codeProcesses.Count -gt 0 -and $codeWindows.Count -eq 0) {
    throw 'VS Code is running but no application window is available for a graceful close. No process was force-stopped and no cache was changed.'
}
foreach ($codeWindow in $codeWindows) {
    $null = $codeWindow.CloseMainWindow()
}
$closeDeadline = (Get-Date).AddSeconds(25)
while (@(Get-Process -Name Code -ErrorAction SilentlyContinue).Count -gt 0 -and (Get-Date) -lt $closeDeadline) {
    Start-Sleep -Milliseconds 500
}
if (@(Get-Process -Name Code -ErrorAction SilentlyContinue).Count -gt 0) {
    throw 'VS Code did not finish closing. It may be waiting for an unsaved-file prompt. No process was force-stopped and no cache was changed.'
}

try {
    foreach ($cacheName in $(if ($RestartOnly) { @() } else { $cacheNames })) {
        $source = [IO.Path]::GetFullPath((Join-Path $codeDataRoot $cacheName))
        $backupName = "$cacheName.codex-repair-$repairStamp"
        $backup = [IO.Path]::GetFullPath((Join-Path $codeDataRoot $backupName))
        if ([IO.Path]::GetDirectoryName($source) -ne $codeDataRoot -or [IO.Path]::GetDirectoryName($backup) -ne $codeDataRoot) {
            throw 'Resolved source or backup is outside the intended VS Code directory.'
        }
        if (Test-Path -LiteralPath $source) {
            if ((Get-Item -LiteralPath $source).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing to rename a linked cache directory: $source" }
            if (Test-Path -LiteralPath $backup) { throw "Backup already exists: $backup" }
            Rename-Item -LiteralPath $source -NewName $backupName
            $report.cacheBackups += [ordered]@{ source = $source; backup = $backup }
            Write-Output "Backed up cache: $cacheName"
        }
    }
}
finally {
    # Codex supplies temporary Git config overrides to its command process.
    # VS Code must not inherit a partial override set as a persistent GUI process.
    # This changes only this script process and its child, never User/Machine settings.
    foreach ($gitEnvName in @([Environment]::GetEnvironmentVariables('Process').Keys | Where-Object { $_ -match '^GIT_CONFIG_(COUNT|KEY_\d+|VALUE_\d+|PARAMETERS)$' })) {
        [Environment]::SetEnvironmentVariable($gitEnvName, $null, 'Process')
    }
    Start-Process -FilePath $codeExe -ArgumentList @('--reuse-window', $projectPath) -WindowStyle Hidden
    $report.restarted = $true
    $report.finished = (Get-Date).ToString('o')
    $report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $reportPath -Encoding utf8
    Write-Output "VS Code reopened. Repair report: $reportPath"
}
