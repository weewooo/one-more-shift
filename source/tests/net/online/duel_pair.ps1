param([switch]$ClientWins,[switch]$Rematch)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/../../../tools/env.ps1"
. "$PSScriptRoot/../../../tools/load_guard.ps1"
$slots=Enter-LoadSlots cpu 2   # both before the start, so host and client overlap
$dir=New-Item -ItemType Directory -Path "$env:TEMP/oms-duel-$([guid]::NewGuid())"
$base=@('--headless','--audio-driver','Dummy','--path',('"' + $env:FPS_ROOT + '"'),'--max-fps','120','res://tests/net/online/duel_pair.tscn','--')
$original=$env:APPDATA
function Start-GameRole($role,$argument) {
    $env:APPDATA=(New-Item -ItemType Directory "$dir/$role").FullName
    $argsList=$base+@($role,('"'+$argument+'"'),'--no-music')
    if ($Rematch) { $argsList += "--rematch" }
    if ($ClientWins) { $argsList += "--client-wins" }
    Start-Process $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList $argsList -RedirectStandardOutput "$dir/$role.out" -RedirectStandardError "$dir/$role.err"
}
try {
    Write-Output $dir.FullName
    $server=Start-GameRole host "$dir/key"
    for ($i=0;$i -lt 160 -and !$server.HasExited -and !(Test-Path "$dir/key");$i++) { Start-Sleep -Milliseconds 100 }
    if (!(Test-Path "$dir/key")) { throw 'Lobby not created' }
    $client=Start-GameRole client "$dir/key"
    foreach ($proc in $server,$client) {
        if (!$proc.WaitForExit(58000)) { throw 'Gameplay process did not exit' }
    }
    $passed = $true
    foreach ($role in 'host','client') {
        Get-Content "$dir/$role.out" | Select-String '^DUEL '
        if ($Rematch -and (!(Select-String '^DUEL reset ' "$dir/$role.out") -or !(Select-String '^DUEL replay point ' "$dir/$role.out"))) { $passed = $false }
        if (!(Select-String '^DUEL PASS' "$dir/$role.out") -or (Select-String 'ERROR:' "$dir/$role.err")) { $passed = $false }
    }
    if ($ClientWins -and !(Select-String '^DUEL strafe hit .*live_hit=false verified=true' "$dir/host.out" -Quiet)) {
        throw 'Missing authoritative moving hit with a negative live-pose control'
    }
    if (!$passed) { throw 'Duel failed' }
} finally {
    Exit-LoadSlots $slots
    $env:APPDATA=$original
    foreach ($proc in $server,$client) { if ($proc -and !$proc.HasExited) { $proc.Kill() } }
    if (Test-Path "$dir/key") { Remove-Item -LiteralPath "$dir/key" }
}
