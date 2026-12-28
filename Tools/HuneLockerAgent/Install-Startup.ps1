param(
    [string]$RunKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    [switch]$NoLaunch,
    [string]$ImportDataFrom = '',
    [string]$LegacyDataDirectory = ''
)
$ErrorActionPreference = 'Stop'
$executableName = 'HuneLockerAgent.exe'
$runValueName = 'oneS PMSH HUNE Locker Agent'
$isHune = $true
$relatedExecutables = @('HuneLockerAgent.exe')
function Normalize-Directory([string]$path) {
    $full = [IO.Path]::GetFullPath($path)
    if ($full.Length -gt [IO.Path]::GetPathRoot($full).Length) { return $full.TrimEnd('\') }
    return $full
}
$agentDirectory = Normalize-Directory $PSScriptRoot
$directoryPrefix = $agentDirectory.TrimEnd('\') + '\'
if ((Get-Item -LiteralPath $agentDirectory).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) { throw 'Use the actual agent folder, not a directory link.' }
$executablePath = Join-Path $agentDirectory $executableName
$watchPath = Join-Path $agentDirectory 'Watch-Agent.ps1'
$configPath = Join-Path $agentDirectory 'appsettings.json'
$migrationPending = Join-Path $agentDirectory 'portable-migration.pending'
foreach ($required in @($executablePath, $watchPath, $configPath)) { if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Missing portable agent file: $required" } }
$configuration = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$configurationChanged = $false
$writeProbe = Join-Path $agentDirectory ('.portable-write-' + [Guid]::NewGuid().ToString('N'))
try { [IO.File]::WriteAllText($writeProbe, 'probe') } catch { throw 'The chosen agent folder must be writable. No fallback folder will be created.' }
finally { Remove-Item -LiteralPath $writeProbe -Force -ErrorAction SilentlyContinue }

function Registered-Directory([string]$command) {
    if ($command -match '(?i)-File\s+"([^"]+Watch-Agent\.ps1)"\s+-ExecutableName\s+([\w.-]+\.exe)') {
        if ($relatedExecutables -contains $Matches[2]) { return Split-Path -Path ([IO.Path]::GetFullPath($Matches[1])) -Parent }
    }
    if ($command -match '^\s*"([^"]+\.exe)"\s*$') {
        if ($relatedExecutables -contains [IO.Path]::GetFileName($Matches[1])) { return Split-Path -Path ([IO.Path]::GetFullPath($Matches[1])) -Parent }
    }
    return $null
}
function Data-Files([string]$directory) {
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) { return @() }
    $data = @()
    foreach ($name in @('journal.json','simulated-card.json','legacy-journal-owner.txt')) {
        $file = Join-Path $directory $name
        if (Test-Path -LiteralPath $file -PathType Leaf) { $data += Get-Item -LiteralPath $file }
    }
    $servers = Join-Path $directory 'servers'
    if (Test-Path -LiteralPath $servers -PathType Container) {
        foreach ($server in @(Get-ChildItem -LiteralPath $servers -Directory)) {
            if ($server.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) { throw 'Journal server folders must not be links.' }
            $journal = Join-Path $server.FullName 'journal.json'
            if (Test-Path -LiteralPath $journal -PathType Leaf) { $data += Get-Item -LiteralPath $journal }
        }
    }
    return $data
}
function Config-Identities($config) {
    if ($config.Servers -and @($config.Servers).Count -gt 0) { $endpoints = @($config.Servers) } else { $endpoints = @($config) }
    $identities = @()
    foreach ($endpoint in $endpoints) {
        if ($endpoint.ServerId) { $identities += ('id:' + $endpoint.ServerId.ToLowerInvariant()) }
        foreach ($url in @($endpoint.ServerUrl) + @($endpoint.PreviousServerUrls)) {
            if ($url) { $identities += ('url:' + ([Uri]$url).GetLeftPart([UriPartial]::Authority).ToLowerInvariant()) }
        }
    }
    return $identities
}

$oldEntries = @()
$oldDirectories = @()
if (Test-Path -LiteralPath $RunKeyPath) {
    foreach ($entry in (Get-ItemProperty -LiteralPath $RunKeyPath).PSObject.Properties) {
        if ($entry.Name -match '^PS') { continue }
        if ($isHune -and $entry.Name -ne $runValueName) { continue }
        $directory = Registered-Directory ([string]$entry.Value)
        if ($directory) { $oldEntries += $entry; $oldDirectories += $directory }
    }
}
$oldDirectories = @($oldDirectories | Select-Object -Unique)
$dataSources = @($oldDirectories)
$legacy = $LegacyDataDirectory
if (-not $legacy -and $isHune -and $RunKeyPath -eq 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run') { $legacy = Join-Path $env:LOCALAPPDATA 'oneS\PMSH\HuneLockerAgent' }
$portableRegistrations = @($oldDirectories | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'portable-agent.json') })
if ($ImportDataFrom) { $dataSources = @((Normalize-Directory (Resolve-Path -LiteralPath $ImportDataFrom).ProviderPath)) }
elseif ($portableRegistrations.Count) { $dataSources = $portableRegistrations }
elseif ($isHune -and $legacy -and @(Data-Files $legacy).Count -gt 0) {
    # Older EXEs could live on Desktop but still write data in AppData.
    # Prefer their actual data root over a stale journal bundled beside the old EXE.
    $dataSources = @((Normalize-Directory $legacy))
}
$dataSources = @($dataSources | Where-Object { $_ -ne $agentDirectory } | Select-Object -Unique)
if ($isHune) {
    # Check before stopping any process, then check again while copying a stable snapshot.
    foreach ($directory in @($oldDirectories + $dataSources + $agentDirectory | Select-Object -Unique)) {
        foreach ($file in @(Data-Files $directory | Where-Object Name -eq 'journal.json')) {
            $entries = @(Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json)
            if (@($entries | Where-Object { $_.Stage -eq 'Writing' -or ($_.Stage -eq 'Received' -and -not $_.Acked) }).Count) { throw 'A Hune operation is unfinished. Wait/reconcile before installing; no running agent was stopped.' }
        }
    }
}
$markersCreated = @()
$restartAgents = @()
$registryChanged = $false
try {
    foreach ($directory in @($oldDirectories + $agentDirectory | Select-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $directory -PathType Container)) { continue }
        $marker = Join-Path $directory 'agent.disabled'
        if (-not (Test-Path -LiteralPath $marker)) { New-Item -ItemType File -Path $marker | Out-Null; $markersCreated += $marker }
    }
    if (-not $NoLaunch) { Start-Sleep -Seconds 4 }
    foreach ($process in @(Get-Process -Name ($relatedExecutables | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) }) -ErrorAction SilentlyContinue)) {
        if ($process.Path -and @($oldDirectories + $agentDirectory) -contains (Split-Path -Path $process.Path -Parent)) {
            $restartAgents += $process.Path
            Stop-Process -Id $process.Id -Force
            if (-not $process.WaitForExit(10000)) { throw 'The previous agent did not exit.' }
        }
    }
    if ($isHune) {
        $copyPlan = @()
        foreach ($source in $dataSources) {
            $sourceFiles = @(Data-Files $source)
            if (-not $sourceFiles.Count) { continue }
            $sourceConfigPath = Join-Path $source 'appsettings.json'
            if (-not (Test-Path -LiteralPath $sourceConfigPath) -and $legacy -and [IO.Path]::GetFullPath($source).TrimEnd('\') -eq [IO.Path]::GetFullPath($legacy).TrimEnd('\')) {
                $registeredConfigs = @($oldDirectories | ForEach-Object { Join-Path $_ 'appsettings.json' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -Unique)
                if ($registeredConfigs.Count -eq 1) { $sourceConfigPath = $registeredConfigs[0] }
            }
            if (-not (Test-Path -LiteralPath $sourceConfigPath)) { throw "Cannot identify journal owner at $source. Preserve its settings before importing." }
            $previous = Get-Content -LiteralPath $sourceConfigPath -Raw | ConvertFrom-Json
            $currentIds = @(Config-Identities $configuration); $previousIds = @(Config-Identities $previous)
            if (-not @($currentIds | Where-Object { $previousIds -contains $_ }).Count) { throw 'The previous Hune journals belong to different server settings. Copy the correct settings or configure PreviousServerUrls before importing.' }
            $currentEndpoints = if ($configuration.Servers -and @($configuration.Servers).Count -gt 0) { @($configuration.Servers) } else { @($configuration) }
            $previousEndpoints = if ($previous.Servers -and @($previous.Servers).Count -gt 0) { @($previous.Servers) } else { @($previous) }
            foreach ($endpoint in $currentEndpoints) {
                $endpointIds = @(Config-Identities $endpoint)
                $matching = @($previousEndpoints | Where-Object { $oldIds = @(Config-Identities $_); @($endpointIds | Where-Object { $oldIds -contains $_ }).Count -gt 0 })
                $stableIds = @($matching | Where-Object ServerId | ForEach-Object { $_.ServerId.ToLowerInvariant() } | Select-Object -Unique)
                if ($stableIds.Count -gt 1) { throw 'Multiple stable ServerIds match this endpoint. No journal was changed.' }
                if ($stableIds.Count -eq 1) {
                    if ($endpoint.ServerId -and $endpoint.ServerId -ne $stableIds[0]) { throw 'Keep the previous ServerId when moving the same Hune server; the selected settings use a different ServerId.' }
                    if (-not $endpoint.ServerId) { $endpoint | Add-Member -NotePropertyName ServerId -NotePropertyValue $stableIds[0] -Force; $configurationChanged = $true }
                }
            }
            foreach ($file in $sourceFiles) {
                if ($file.Name -eq 'journal.json') {
                    $entries = @(Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json)
                    if (@($entries | Where-Object { $_.Stage -eq 'Writing' -or ($_.Stage -eq 'Received' -and -not $_.Acked) }).Count) { throw 'A Hune operation is unfinished. Reconcile it before changing the agent data folder.' }
                }
                $relative = $file.FullName.Substring($source.TrimEnd('\').Length).TrimStart('\')
                $destination = [IO.Path]::GetFullPath((Join-Path $agentDirectory $relative))
                if (-not $destination.StartsWith($directoryPrefix,[StringComparison]::OrdinalIgnoreCase)) { throw 'Unexpected journal path.' }
                $parent = Split-Path -Path $destination -Parent
                while ($parent -and $parent.StartsWith($directoryPrefix,[StringComparison]::OrdinalIgnoreCase)) {
                    if ((Test-Path -LiteralPath $parent) -and (Get-Item -LiteralPath $parent).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) { throw 'Portable data folders must not be directory links.' }
                    $parent = Split-Path -Path $parent -Parent
                }
                if (Test-Path -LiteralPath $destination) {
                    if ((Get-FileHash -LiteralPath $destination).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) { throw "Different journal data already exists: $relative. No journal will be overwritten." }
                } else {
                    $existingPlan = @($copyPlan | Where-Object Destination -eq $destination)
                    if ($existingPlan.Count -and (Get-FileHash -LiteralPath $existingPlan[0].Source).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) { throw 'Multiple different journals target the same portable file.' }
                    if (-not $existingPlan.Count) { $copyPlan += [pscustomobject]@{Source=$file.FullName;Destination=$destination} }
                }
            }
        }
        if ($copyPlan.Count) {
            [IO.File]::WriteAllText($migrationPending, 'Journal migration must finish before starting the agent.')
            foreach ($item in $copyPlan) {
                New-Item -ItemType Directory -Path (Split-Path $item.Destination -Parent) -Force | Out-Null
                Copy-Item -LiteralPath $item.Source -Destination $item.Destination
            }
        }
    }
    if ($null -ne $configuration.PSObject.Properties['OpenBrowserOnStart'] -and $configuration.OpenBrowserOnStart) {
        $configuration.OpenBrowserOnStart = $false
        $configurationChanged = $true
    }
    if ($null -ne $configuration.PSObject.Properties['AutoStart'] -and -not $configuration.AutoStart) {
        $configuration.AutoStart = $true
        $configurationChanged = $true
    }
    if ($configurationChanged) {
        $backup = $configPath + '.before-portable.bak'; if (-not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $configPath -Destination $backup }
        [IO.File]::WriteAllText($configPath, ($configuration | ConvertTo-Json -Depth 100), [Text.UTF8Encoding]::new($false))
    }
    if (-not (Test-Path -LiteralPath $RunKeyPath)) { New-Item -Path $RunKeyPath -Force | Out-Null }
    $registryChanged = $true
    foreach ($entry in $oldEntries) { if ($entry.Name -ne $runValueName) { Remove-ItemProperty -LiteralPath $RunKeyPath -Name $entry.Name -ErrorAction SilentlyContinue } }
    $command = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $watchPath + '" -ExecutableName ' + $executableName
    $restartAfterExit = $null -ne $configuration.PSObject.Properties['RestartAfterExit'] -and [bool]$configuration.RestartAfterExit
    if (-not $restartAfterExit) { $command = '"' + $executablePath + '"' }
    New-ItemProperty -LiteralPath $RunKeyPath -Name $runValueName -Value $command -PropertyType String -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $agentDirectory 'portable-agent.json'), '{"schema":1,"dataRoot":"."}')
    Remove-Item -LiteralPath $migrationPending -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath (Join-Path $agentDirectory 'agent.disabled') -Force -ErrorAction SilentlyContinue
    if (-not $NoLaunch -and $restartAfterExit) { Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-File',('"' + $watchPath + '"'),'-ExecutableName',$executableName) -WorkingDirectory $agentDirectory -WindowStyle Hidden }
    if (-not $NoLaunch -and -not $restartAfterExit) { Start-Process -FilePath $executablePath -WorkingDirectory $agentDirectory -WindowStyle Hidden }
} catch {
    if ($registryChanged) {
        Remove-ItemProperty -LiteralPath $RunKeyPath -Name $runValueName -ErrorAction SilentlyContinue
        foreach ($entry in $oldEntries) { New-ItemProperty -LiteralPath $RunKeyPath -Name $entry.Name -Value $entry.Value -PropertyType String -Force | Out-Null }
    }
    foreach ($marker in $markersCreated) { if ((Split-Path $marker -Parent) -ne $agentDirectory -or -not (Test-Path -LiteralPath $migrationPending)) { Remove-Item -LiteralPath $marker -Force -ErrorAction SilentlyContinue } }
    if (-not $NoLaunch) {
        foreach ($oldExe in @($restartAgents | Select-Object -Unique)) {
            $directory = Split-Path -Path $oldExe -Parent
            $oldName = [IO.Path]::GetFileName($oldExe)
            $oldWatch = Join-Path $directory 'Watch-Agent.ps1'
            if (Test-Path -LiteralPath $oldWatch) { Start-Process -FilePath powershell.exe -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-WindowStyle','Hidden','-File',('"' + $oldWatch + '"'),'-ExecutableName',$oldName) -WorkingDirectory $directory -WindowStyle Hidden }
            elseif (Test-Path -LiteralPath $oldExe) { Start-Process -FilePath $oldExe -WorkingDirectory $directory -WindowStyle Hidden }
        }
    }
    throw
}
Write-Host "Portable agent registered at: $agentDirectory"
Write-Host "Logs: $agentDirectory\logs"
Write-Host 'No program files were moved. Run Install.cmd again after moving this folder.'
