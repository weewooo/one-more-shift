param([ValidateSet('victory','defeat','revive')][string]$Scenario='victory')
$ErrorActionPreference='Stop'
. "$PSScriptRoot/../../../tools/env.ps1"
. "$PSScriptRoot/../../../tools/load_guard.ps1"
$dir=New-Item -ItemType Directory -Path "$env:TEMP/oms-coop-$([guid]::NewGuid())"
$base=@('--headless','--audio-driver','Dummy','--path',('"' + $env:FPS_ROOT + '"'),'--max-fps','120','res://tests/net/online/coop_pair.tscn','--')
$original=$env:APPDATA
function Start-GameRole($role,$argument) {
    $env:APPDATA=(New-Item -ItemType Directory "$dir/$role").FullName
    $argsList=$base+@($role,('"'+$argument+'"'),'--no-music',$Scenario)
    Start-Process $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList $argsList -RedirectStandardOutput "$dir/$role.out" -RedirectStandardError "$dir/$role.err"
}
$slots=Enter-LoadSlots cpu 2   # both before the start, so host and client overlap
try {
    Write-Output $dir.FullName
    $server=Start-GameRole host "$dir/key"
    for ($i=0;$i -lt 160 -and !$server.HasExited -and !(Test-Path "$dir/key");$i++) { Start-Sleep -Milliseconds 100 }
    if (!(Test-Path "$dir/key")) { Get-Content "$dir/host.out"; throw 'Lobby not created' }
    $client=Start-GameRole client (Get-Content "$dir/key" -Raw)
    foreach ($proc in $server,$client) {
        if (!$proc.WaitForExit(65000)) { throw 'Gameplay process did not exit' }
    }
    foreach ($role in 'host','client') {
        Get-Content "$dir/$role.out" | Select-String '^GAME '
        if (!(Select-String '^GAME PASS' "$dir/$role.out") -or (Select-String 'ERROR:' "$dir/$role.err")) { throw "$role failed" }
    }
    $a=(Select-String '^GAME result=' "$dir/host.out").Line
    $b=(Select-String '^GAME result=' "$dir/client.out").Line
    if (!$a -or $a -ne $b) { throw 'Final co-op states differ' }
} finally {
    $env:APPDATA=$original
    foreach ($proc in $server,$client) { if ($proc -and !$proc.HasExited) { $proc.Kill() } }
    Exit-LoadSlots $slots
    if (Test-Path "$dir/key") { Remove-Item -LiteralPath "$dir/key" }
}
