param([string]$RunKeyPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', [switch]$NoLaunch)
$ErrorActionPreference = 'Stop'
$executableName = 'PmsCardReaderAgent.exe'
$runValueName = 'oneS PMS Card Reader Agent'
$directory = [IO.Path]::GetFullPath($PSScriptRoot)
if ($directory.Length -gt [IO.Path]::GetPathRoot($directory).Length) { $directory = $directory.TrimEnd('\') }
$exe = Join-Path $directory $executableName
$watch = Join-Path $directory 'Watch-Agent.ps1'
[IO.File]::WriteAllText((Join-Path $directory 'agent.disabled'), 'Startup disabled by Uninstall.')
if (-not $NoLaunch) { Start-Sleep -Seconds 4 }
Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($executableName)) -ErrorAction SilentlyContinue | Where-Object Path -eq $exe | ForEach-Object { Stop-Process -Id $_.Id -Force; [void]$_.WaitForExit(10000) }
if (Test-Path -LiteralPath $RunKeyPath) {
    $command = [string](Get-ItemProperty -LiteralPath $RunKeyPath -Name $runValueName -ErrorAction SilentlyContinue).$runValueName
    $ownWatcher = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $watch + '" -ExecutableName ' + $executableName
    if ($command -eq $ownWatcher -or $command -eq ('"' + $exe + '"')) { Remove-ItemProperty -LiteralPath $RunKeyPath -Name $runValueName }
}
$configPath = Join-Path $directory 'appsettings.json'
if (Test-Path -LiteralPath $configPath) {
    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    if ($null -ne $config.PSObject.Properties['AutoStart'] -and $config.AutoStart) {
        $config.AutoStart = $false
        [IO.File]::WriteAllText($configPath, ($config | ConvertTo-Json -Depth 100), [Text.UTF8Encoding]::new($false))
    }
}
Write-Host 'Automatic startup stopped for this folder. Executable, settings, logs and all journals were kept.'
