param([int]$Port = 17777)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../../tools/env.ps1"
$savedAppData = $env:APPDATA
Push-Location $env:FPS_ROOT
try {
    $base = @('--headless','--audio-driver','Dummy','--max-fps','120','res://tests/net/pair.tscn','--','--no-music')
    $logs = Join-Path $env:TEMP ("oms-pair-" + [guid]::NewGuid())
    New-Item -ItemType Directory $logs | Out-Null
    Write-Output $logs
    function Start-PairProcess($role, $options) {
        $env:APPDATA = (New-Item -ItemType Directory "$logs/$role").FullName
        Start-Process $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList ($base + $options) -RedirectStandardOutput "$logs/$role.log" -RedirectStandardError "$logs/$role.err"
    }
    $expected = @{offline='^PASS core and offline'; client='^PAIR flat=true wall=true rope=true'; server='^NETFINAL role=host '}
    function Wait-PairProcess($process, $role) {
        if (!$process.WaitForExit(35000)) { $process.Kill(); throw "$role timeout" }
        Get-Content "$logs/$role.log" -Tail 4
        if ($process.ExitCode -ne 0 -or !(Select-String $expected[$role] "$logs/$role.log" -Quiet) -or
            (Select-String 'ERROR' "$logs/$role.err" -Quiet)) {
            Get-Content "$logs/$role.err" -First 12
            throw "$role failed"
        }
    }
    Wait-PairProcess (Start-PairProcess offline @()) offline
    $server = Start-PairProcess server @("--net-host=$Port")
    try {
        # Join after HELLO_TIMEOUT to catch timers measured from host startup.
        $deadline = [DateTime]::UtcNow.AddSeconds(10)
        while (!(Select-String '^NET host listening' "$logs/server.log" -Quiet)) {
            if ($server.HasExited -or [DateTime]::UtcNow -gt $deadline) { throw 'Server did not start' }
            Start-Sleep -Milliseconds 100
        }
        Start-Sleep -Milliseconds 6500
        Wait-PairProcess (Start-PairProcess client @("--net-join=127.0.0.1:$Port",'--net-sim=100,20,2')) client
        Wait-PairProcess $server server
    } finally { if (!$server.HasExited) { $server.Kill() } }
} finally { $env:APPDATA = $savedAppData; Pop-Location }
