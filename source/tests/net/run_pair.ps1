# Two headless Godot processes (host and client on 127.0.0.1) inside the machine-wide load limit. Both slots are reserved
# before anything starts, so host and client always overlap. This is two clients on one PC, not two internet connections.
# Lines starting with CHECK must be identical on both sides, SPOT lines (positions) may differ by -Tolerance metres.
#   .\tests\net\run_pair.ps1                                   movement and prediction pair (pair.tscn)
#   .\tests\net\run_pair.ps1 -Scene combat_pair -Part hook     half of the combat pair (hook or kick), about 50 s
#   .\tests\net\run_pair.ps1 -Scene combat_pair -Sim '80,10,1' with latency, jitter, loss (ms, ms, %)
param([int]$Port = 0, [string]$Scene = 'pair', [string]$Sim = '100,20,2', [string]$Part = '', [int]$TimeoutSec = 150,
    [double]$Tolerance = 0.3, [string[]]$GameArgs = @(), [string[]]$HostArgs = @(), [string[]]$ClientArgs = @())
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../../tools/env.ps1"
. "$PSScriptRoot/../../tools/load_guard.ps1"
if ($Port -eq 0) { $Port = Get-Random -Minimum 20000 -Maximum 40000 }
if ($Part) { $GameArgs += "--part=$Part" }
$expect = @{
    pair = @{ offline = '^PASS core and offline'; client = '^PAIR flat=true wall=true rope=true'; server = '^NETFINAL role=host ' }
}[$Scene]
if (!$expect) { $expect = @{ client = '^PAIR OK'; server = '^PAIR OK' } }
$logs = Join-Path $env:TEMP ('oms-pair-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $logs | Out-Null
Write-Output "logs $logs"
$savedAppData = $env:APPDATA
$running = @()
$slots = Enter-LoadSlots cpu 2
$clock = [Diagnostics.Stopwatch]::StartNew()
Push-Location $env:FPS_ROOT
try {
    $base = @('--headless', '--audio-driver', 'Dummy', '--max-fps', '120', "res://tests/net/$Scene.tscn", '--', '--no-music') + $GameArgs
    function Start-PairProcess($role, $options) {
        $env:APPDATA = (New-Item -ItemType Directory "$logs/$role").FullName
        $p = Start-Process $env:GODOT -NoNewWindow -PassThru -ArgumentList ($base + $options) -RedirectStandardOutput "$logs/$role.log" -RedirectStandardError "$logs/$role.err"
        $null = $p.Handle
        $p
    }
    function Wait-PairProcess($process, $role) {
        if (!$process.WaitForExit($TimeoutSec * 1000)) {
            $process.Kill()
            Get-Content "$logs/$role.log" -Tail 12
            throw "$role timeout"
        }
        $process.WaitForExit()
        Get-Content "$logs/$role.log" | Where-Object { $_ -match '^(PASS|PAIR|FAILED|NETFINAL|NET refused|NET session)' } | ForEach-Object { "$role  $_" }
        $bad = Select-String 'SCRIPT ERROR|Parse Error|^ERROR' "$logs/$role.err" | Where-Object { $_.Line -notmatch 'resources still in use|leaked at exit' }
        if ($process.ExitCode -ne 0 -or !(Select-String $expect[$role] "$logs/$role.log" -Quiet) -or $bad) {
            Get-Content "$logs/$role.err" -First 16
            throw "$role failed (exit $($process.ExitCode))"
        }
    }
    function Compare-PairLogs {
        $a = @(Get-Content "$logs/server.log" | Where-Object { $_ -cmatch '^CHECK ' })
        $b = @(Get-Content "$logs/client.log" | Where-Object { $_ -cmatch '^CHECK ' })
        $wrong = 0
        for ($i = 0; $i -lt [Math]::Max($a.Count, $b.Count); $i++) {
            if ($a[$i] -cne $b[$i]) { $wrong++; Write-Output "DIFFERENT host   $($a[$i])"; Write-Output "          client $($b[$i])" }
        }
        $spots = @{}
        foreach ($line in Get-Content "$logs/client.log" | Where-Object { $_ -cmatch '^SPOT ' }) { $w = $line -split ' '; $spots[$w[1]] = $w[2..4] }
        foreach ($line in Get-Content "$logs/server.log" | Where-Object { $_ -cmatch '^SPOT ' }) {
            $w = $line -split ' '
            $far = 0.0
            if ($spots[$w[1]]) { for ($k = 0; $k -lt 3; $k++) { $far += [Math]::Pow([double]$w[$k + 2] - [double]$spots[$w[1]][$k], 2) } } else { $far = 1e6 }
            if ([Math]::Sqrt($far) -gt $Tolerance) { $wrong++; Write-Output "DIFFERENT place host $line, client $($spots[$w[1]] -join ' ')" }
        }
        Write-Output "compared $($a.Count) states and $($spots.Count) places, $wrong different"
        if ($wrong -or ($Scene -ne 'pair' -and !$a.Count)) { throw 'Host and client disagree' }
    }
    if ($expect.offline) {
        $p = Start-PairProcess offline @(); $running += $p
        Wait-PairProcess $p offline
    }
    $server = Start-PairProcess server (@("--net-host=$Port") + $HostArgs); $running += $server
    $deadline = [DateTime]::UtcNow.AddSeconds(60)
    while (!(Select-String '^NET host listening' "$logs/server.log" -Quiet)) {
        if ($server.HasExited -or [DateTime]::UtcNow -gt $deadline) { Get-Content "$logs/server.err" -First 16; throw 'Server did not start' }
        Start-Sleep -Milliseconds 100
    }
    # Join after HELLO_TIMEOUT to catch timers measured from host startup.
    Start-Sleep -Milliseconds 6500
    $client = Start-PairProcess client (@("--net-join=127.0.0.1:$Port", "--net-sim=$Sim") + $ClientArgs); $running += $client
    Wait-PairProcess $client client
    Wait-PairProcess $server server
    Compare-PairLogs
    Write-Output ("PAIR {0} {1} passed in {2:n0} s (two processes on one PC, sim {3})" -f $Scene, $Part, $clock.Elapsed.TotalSeconds, $Sim)
} finally {
    foreach ($p in $running) { if (!$p.HasExited) { $p.Kill() } }
    $env:APPDATA = $savedAppData
    Pop-Location
    Exit-LoadSlots $slots
}
