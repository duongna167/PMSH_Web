$ErrorActionPreference = 'Stop'
$installDirectory = Join-Path $env:LOCALAPPDATA 'oneS\CardReaderAgent'
$sourceDirectory = $PSScriptRoot
$executable = 'CardReaderAgent.exe'
if (!(Test-Path -LiteralPath (Join-Path $sourceDirectory $executable))) { throw 'Run Install.cmd from the published shared agent folder.' }
$supplied = Get-Content -LiteralPath (Join-Path $sourceDirectory 'appsettings.json') -Raw | ConvertFrom-Json
if (!$supplied.Targets -or $supplied.Targets.Count -lt 1) { throw 'Shared agent Targets are missing.' }
foreach ($running in @(Get-Process -Name CardReaderAgent,PmsCardReaderAgent,PosCardReaderAgent -ErrorAction SilentlyContinue)) {
    try { Stop-Process -Id $running.Id -Force -ErrorAction Stop; [void]$running.WaitForExit(5000) }
    catch {
        if (Get-Process -Id $running.Id -ErrorAction SilentlyContinue) {
            Write-Warning "Could not stop $($running.ProcessName) (PID $($running.Id)). Close it to release the reader port."
        }
    }
}
New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null
$configPath = Join-Path $installDirectory 'appsettings.json'
if (Test-Path -LiteralPath $configPath) {
    $previous = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    if (!$previous.Targets) {
        Copy-Item -LiteralPath $configPath -Destination ($configPath + '.before-shared.bak') -Force
        foreach ($name in @('PortName','BaudRate','StationId','UseMachineNameAsStationId')) {
            if ($null -ne $previous.PSObject.Properties[$name]) { $supplied.$name = $previous.$name }
        }
        [IO.File]::WriteAllText($configPath, ($supplied | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
    }
} else { Copy-Item -LiteralPath (Join-Path $sourceDirectory 'appsettings.json') -Destination $configPath }
Get-ChildItem -LiteralPath $sourceDirectory -File | Where-Object { $_.Name -ne 'appsettings.json' } | ForEach-Object {
    if ([IO.Path]::GetFullPath($_.FullName) -ne [IO.Path]::GetFullPath((Join-Path $installDirectory $_.Name))) {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $installDirectory $_.Name) -Force
    }
}
$exePath = Join-Path $installDirectory $executable
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if (Test-Path $runKey) {
    foreach ($entry in (Get-ItemProperty -Path $runKey).PSObject.Properties) {
        if ($entry.Name -ne 'oneS Card Reader Agent' -and [string]$entry.Value -match '(?i)(?:^|[\\/"\s])(?:PmsCardReaderAgent|PosCardReaderAgent|CardReaderAgent)\.exe(?:["\s]|$)') {
            Remove-ItemProperty -Path $runKey -Name $entry.Name
        }
    }
}
New-ItemProperty -Path $runKey -Name 'oneS Card Reader Agent' -Value ('"' + $exePath + '"') -PropertyType String -Force | Out-Null
Start-Process -FilePath $exePath -WorkingDirectory $installDirectory -WindowStyle Hidden
Write-Host "Shared agent installed: $installDirectory"
Write-Host 'The installed PortName must match this workstation. Existing multi-target settings are preserved.'
