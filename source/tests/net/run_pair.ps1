param([int]$Port = 17777)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../../tools/env.ps1"
Push-Location $env:FPS_ROOT
try {
    $base = @('--headless','--audio-driver','Dummy','--max-fps','120','res://tests/net/pair.tscn','--','--no-music')
    $logs = Join-Path $env:TEMP ("oms-pair-" + [guid]::NewGuid())
    New-Item -ItemType Directory $logs | Out-Null
    Write-Output $logs
    function Start-PairProcess($role, $options) {
        Start-Process $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList ($base + $options) -RedirectStandardOutput "$logs/$role.log" -RedirectStandardError "$logs/$role.err"
    }
    function Wait-PairProcess($process, $role) {
        if (!$process.WaitForExit(35000)) { $process.Kill(); throw "$role timeout" }
        Get-Content "$logs/$role.log" -Tail 4
        if ($process.ExitCode -ne 0 -or (Select-String 'ERROR|SCRIPT ERROR' "$logs/$role.err")) {
            Get-Content "$logs/$role.err" -First 12
            throw "$role failed"
        }
    }
    Wait-PairProcess (Start-PairProcess offline @()) offline
    $server = Start-PairProcess server @("--net-host=$Port")
    try {
        Start-Sleep -Milliseconds 800
        Wait-PairProcess (Start-PairProcess client @("--net-join=127.0.0.1:$Port",'--net-sim=100,20,2')) client
        Wait-PairProcess $server server
    } finally { if (!$server.HasExited) { $server.Kill() } }
} finally { Pop-Location }
