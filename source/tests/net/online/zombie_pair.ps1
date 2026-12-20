# Real signaling, two isolated peers. Run only in the integrated -Online stage.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../../../tools/env.ps1"
$dir = (New-Item -ItemType Directory -Path "$env:TEMP/oms-zombie-$([guid]::NewGuid())").FullName
$key = Join-Path $dir 'lobby'
$peers = @{}
$original = @($env:APPDATA, $env:TEMP, $env:TMP)

function Start-ZombiePeer([string]$Role) {
    $env:APPDATA = (New-Item -ItemType Directory -Path "$dir/$Role").FullName
    $env:TEMP = (New-Item -ItemType Directory -Path "$dir/$Role/tmp").FullName
    $env:TMP = $env:TEMP
    $env:FPS_NO_MOUSE_LOCK = '1'
    $flags = @('--headless','--audio-driver','Dummy','--path',('"' + $env:FPS_ROOT + '"'),
        '--max-fps','120','res://tests/net/online/zombie_pair.tscn','--',$Role,('"' + $key + '"'),'--no-music')
    $peers[$Role] = Start-Process -FilePath $env:GODOT -WindowStyle Hidden -PassThru -ArgumentList $flags `
        -RedirectStandardOutput "$dir/$Role.out" -RedirectStandardError "$dir/$Role.err"
}

try {
    Write-Output $dir
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Start-ZombiePeer host
    while (!(Test-Path -LiteralPath $key -PathType Leaf)) {
        if ($peers.host.HasExited -or $clock.Elapsed.TotalSeconds -ge 28) { throw 'Zombie lobby failed to open' }
        Start-Sleep -Milliseconds 100
    }
    Start-ZombiePeer client
    while (!$peers.host.HasExited -or !$peers.client.HasExited) {
        if ($clock.Elapsed.TotalSeconds -ge 153) { throw 'Zombie pair exceeded its shared deadline' }
        foreach ($role in 'host','client') {
            if ($peers[$role].HasExited -and $peers[$role].ExitCode -ne 0) { throw "Zombie $role exited with $($peers[$role].ExitCode)" }
        }
        Start-Sleep -Milliseconds 200
    }
    foreach ($role in 'host','client') {
        $peers[$role].WaitForExit()
        $lines = @(Get-Content -LiteralPath "$dir/$role.out")
        $lines | Where-Object { $_ -match '^ZOMBIE ' }
        $errors = Select-String -LiteralPath "$dir/$role.out","$dir/$role.err" -Pattern 'ERROR:|Parse Error|Compile Error|^ZOMBIE FAIL'
        if ($peers[$role].ExitCode -ne 0 -or $errors -or @($lines -match "^ZOMBIE OK $role$").Count -ne 1) {
            throw "Zombie $role did not finish cleanly"
        }
    }
    foreach ($stage in 'room','combat','purchase') {
        $a = @(Select-String -LiteralPath "$dir/host.out" -Pattern "^ZOMBIE $stage ")
        $b = @(Select-String -LiteralPath "$dir/client.out" -Pattern "^ZOMBIE $stage ")
        if ($a.Count -ne 1 -or $b.Count -ne 1 -or $a[0].Line -cne $b[0].Line) {
            throw "Zombie $stage evidence missing or inconsistent"
        }
    }
    Write-Output 'ZOMBIE PAIR PASS'
} finally {
    $env:APPDATA, $env:TEMP, $env:TMP = $original
    foreach ($peer in $peers.Values) {
        if (!$peer.HasExited) { $peer.Kill($true) }
        $peer.Dispose()
    }
    foreach ($file in $key, "$key.part") {
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
    }
}
