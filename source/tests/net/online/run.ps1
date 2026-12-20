param([string]$Version, [switch]$Relay)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/../../../tools/env.ps1"
if (!$Version) {
    $source=Join-Path $env:FPS_ROOT 'game/net/online/webrtc_transport.gd'
    $Version=(Select-String '^const LOBBY_VERSION := "([0-9.]+)"$' $source).Matches.Groups[1].Value
    if (!$Version) { throw 'No signaling version declared.' }
}
$dir=New-Item -ItemType Directory -Path "$env:TEMP/oms-rtc-$([guid]::NewGuid())"
$base=@('--headless','--audio-driver','Dummy','--path',('"' + $env:FPS_ROOT + '"'),'-s','res://tests/net/online/probe.gd','--')
$original=$env:APPDATA
function Start-ProbeRole($role,$argument) {
    $env:APPDATA=(New-Item -ItemType Directory "$dir/$role").FullName
    $argsList=$base+@($role,$Version,('"'+$argument+'"'))
    if ($Relay) { $argsList+='--relay' }
    Start-Process $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList $argsList -RedirectStandardOutput "$dir/$role.out" -RedirectStandardError "$dir/$role.err"
}
try {
    Write-Output $dir.FullName
    $server=Start-ProbeRole host "$dir/key"
    for ($i=0;$i -lt 100 -and !$server.HasExited -and !(Test-Path "$dir/key");$i++) { Start-Sleep -Milliseconds 100 }
    if (!(Test-Path "$dir/key")) { Get-Content "$dir/host.out"; throw 'Lobby not created' }
    $client=Start-ProbeRole client (Get-Content "$dir/key" -Raw)
    foreach ($proc in $server,$client) {
        if (!$proc.WaitForExit(22000)) { throw 'Probe timed out' }
    }
    foreach ($role in 'host','client') {
        Get-Content "$dir/$role.out" | Select-String '^RTC '
        if (!(Select-String '^RTC PASS' "$dir/$role.out") -or (Select-String 'ERROR:' "$dir/$role.err")) { throw "$role failed" }
    }
} finally {
    $env:APPDATA=$original
    foreach ($proc in $server,$client) { if ($proc -and !$proc.HasExited) { $proc.Kill() } }
    if (Test-Path "$dir/key") { Remove-Item -LiteralPath "$dir/key" }
}
