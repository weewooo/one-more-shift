$ErrorActionPreference='Stop'
. "$PSScriptRoot/../../../tools/env.ps1"
. "$PSScriptRoot/../../../tools/load_guard.ps1"
$slots=Enter-LoadSlots cpu 2   # both before the start, so host and client overlap
$dir=New-Item -ItemType Directory -Path "$env:TEMP/oms-endless-$([guid]::NewGuid())"
$base=@('--headless','--audio-driver','Dummy','--path',('"' + $env:FPS_ROOT + '"'),'--max-fps','120','res://tests/net/online/endless_pair.tscn','--')
$original=$env:APPDATA
function Start-GameRole($role,$argument) {
    $env:APPDATA=(New-Item -ItemType Directory "$dir/$role").FullName
    $argsList=$base+@($role,('"'+$argument+'"'),'--no-music')
    Start-Process $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList $argsList -RedirectStandardOutput "$dir/$role.out" -RedirectStandardError "$dir/$role.err"
}
try {
    Write-Output $dir.FullName
    $server=Start-GameRole host "$dir/key"
    for ($i=0;$i -lt 160 -and !$server.HasExited -and !(Test-Path "$dir/key");$i++) { Start-Sleep -Milliseconds 100 }
    if (!(Test-Path "$dir/key")) { throw 'Lobby not created' }
    $client=Start-GameRole client "$dir/key"
    foreach ($proc in $server,$client) {
        if (!$proc.WaitForExit(75000)) { throw 'Gameplay process did not exit' }
    }
    foreach ($role in 'host','client') {
        Get-Content "$dir/$role.out" | Select-String '^GAME '
        if (!(Select-String '^GAME PASS' "$dir/$role.out") -or (Select-String 'ERROR:' "$dir/$role.err")) { throw "$role failed" }
    }
    foreach ($marker in '^GAME panel broken=', '^GAME result=', '^GAME rotation weapons=') {
        $a=@(Select-String $marker "$dir/host.out")
        $b=@(Select-String $marker "$dir/client.out")
        if ($a.Count -ne 1 -or $b.Count -ne 1 -or $a[0].Line -ne $b[0].Line) {
            throw "Endless peers disagree or lack evidence for $marker"
        }
    }
} finally {
    Exit-LoadSlots $slots
    $env:APPDATA=$original
    foreach ($proc in $server,$client) { if ($proc -and !$proc.HasExited) { $proc.Kill() } }
    if (Test-Path "$dir/key") { Remove-Item -LiteralPath "$dir/key" }
}
