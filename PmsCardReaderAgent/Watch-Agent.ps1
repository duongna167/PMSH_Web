param([Parameter(Mandatory = $true)][string]$ExecutableName)
$ErrorActionPreference = 'Stop'
if ($ExecutableName -notin @('CardReaderAgent.exe', 'PmsCardReaderAgent.exe', 'PosCardReaderAgent.exe', 'HuneLockerAgent.exe')) { throw 'Unknown reader agent.' }
$agentPath = Join-Path $PSScriptRoot $ExecutableName
$disabledPath = Join-Path $PSScriptRoot 'agent.disabled'
$identityHasher = [Security.Cryptography.SHA256]::Create()
try { $identity = ([BitConverter]::ToString($identityHasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($agentPath.ToLowerInvariant())))).Replace('-', '') } finally { $identityHasher.Dispose() }
$watchMutex = [Threading.Mutex]::new($false, ('Local\oneS.AgentWatch.' + $identity))
$ownsMutex = $false
try {
    try { $ownsMutex = $watchMutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $ownsMutex = $true }
    if (-not $ownsMutex) { exit }
    while ((Test-Path -LiteralPath $agentPath) -and -not (Test-Path -LiteralPath $disabledPath)) {
        try {
            $runningAgent = Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($ExecutableName)) -ErrorAction SilentlyContinue |
                Where-Object { $_.Path -eq $agentPath } | Select-Object -First 1
            if (-not $runningAgent) {
                $runningAgent = Start-Process -FilePath $agentPath -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru
            }
            while (-not $runningAgent.HasExited -and -not (Test-Path -LiteralPath $disabledPath)) {
                Start-Sleep -Seconds 3
                $runningAgent.Refresh()
            }
        } catch {
            # Recovery is independent of browser sessions and network availability.
        }
        for ($retrySecond = 0; $retrySecond -lt 5 -and -not (Test-Path -LiteralPath $disabledPath); $retrySecond++) { Start-Sleep -Seconds 1 }
    }
} finally {
    if ($ownsMutex) { $watchMutex.ReleaseMutex() }
    $watchMutex.Dispose()
}
