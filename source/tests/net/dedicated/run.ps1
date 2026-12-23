# Integrated acceptance only. Private IPv4 loopback, no lobby service or server deployment.
[CmdletBinding()]
# -GameExe optionally exercises the packaged server. The two instrumented
# clients still use the matching checkout and its test scenes.
param([string]$GameExe)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../../../tools/env.ps1"
. "$PSScriptRoot/../../../tools/load_guard.ps1"
if ($GameExe) {
    $package = Get-Item -LiteralPath $GameExe
    if ($package.PSIsContainer -or $package.Extension -ne '.exe' -or $package.FullName.StartsWith('\\')) {
        throw 'Expected a local Windows game export.'
    }
}
$folder = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP ("oms-friends-" + [guid]::NewGuid()))).FullName
$children = @{}
$originalProfile = $env:APPDATA
$originalToken = $env:OMS_FRIENDS_TOKEN

function New-DuelTestToken {
    $bytes = New-Object byte[] 16
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
}

function Start-DuelTestProcess([string]$Name, [string[]]$Arguments, [string]$Token) {
    # Launch the actual engine executable, not the console wrapper. This gives
    # the harness a single, owned process to terminate in the outage scenario.
    $env:APPDATA = (New-Item -ItemType Directory -Path "$folder/$Name").FullName
    $env:OMS_FRIENDS_TOKEN = $Token
    try {
        $program = $env:GODOT_GUI
        $cwd = $env:FPS_ROOT
        $options = @('--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--log-file', ('"' + "$folder/$Name.log" + '"'))
        if ($Name -eq 'server' -and $GameExe) {
            $program = $package.FullName
            $cwd = $package.DirectoryName
        } else {
            $options += @('--path', ('"' + $env:FPS_ROOT + '"'))
        }
        $options += $Arguments + @('--no-music')
        $children[$Name] = Start-Process -FilePath $program -WindowStyle Hidden -PassThru -WorkingDirectory $cwd -ArgumentList $options
    } finally {
        $env:APPDATA = $originalProfile
        $env:OMS_FRIENDS_TOKEN = $originalToken
    }
}

function Start-DuelTestClient([string]$Phase, [string]$Role) {
    $key = if ($Role -eq 'invalid') { $wrong } else { $invite }
    Start-DuelTestProcess "$Phase-$Role" @('res://tests/net/dedicated/client.tscn', '--', $Role, $Phase, ('"' + $folder + '"'), "$port") $key
}

function Wait-DuelTestCondition([scriptblock]$Condition, [string[]]$Running, [string]$Step, [int]$Seconds = 25) {
    $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
    while (-not (& $Condition)) {
        foreach ($name in $Running) {
            if ($children[$name].HasExited) { throw "Dedicated $name exited during $Step" }
        }
        if ([DateTime]::UtcNow -gt $deadline) { throw "Dedicated timeout during $Step" }
        Start-Sleep -Milliseconds 80
    }
}

function Confirm-DuelTestClient([string]$Phase, [string]$Role) {
    $name = "$Phase-$Role"
    $process = $children[$name]
    if (-not $process.WaitForExit(20000) -or $process.ExitCode -ne 0) { throw "Dedicated $name did not exit cleanly" }
    if (-not (Select-String -Quiet -LiteralPath "$folder/$name.log" -Pattern "^FRIEND QA PASS $Phase $Role ")) {
        throw "Dedicated $name missing result"
    }
}

function Confirm-DuelTestPair([string]$Phase) {
    $running = @('server', "$Phase-a", "$Phase-b")
    Start-DuelTestClient $Phase 'a'
    Start-DuelTestClient $Phase 'b'
    Wait-DuelTestCondition {
        (Test-Path -LiteralPath "$folder/$Phase-a-ready") -and (Test-Path -LiteralPath "$folder/$Phase-b-ready")
    } $running "$Phase pair admission" 35
    $ids = foreach ($role in 'a','b') { Get-Content -LiteralPath "$folder/$Phase-$role-ready" -Raw }
    if ((($ids | Sort-Object) -join ',') -ne '1,2') { throw 'Expected two distinct player slots' }
}

$invite = New-DuelTestToken
$wrong = New-DuelTestToken
$socket = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback, 0))
try { $port = $socket.Client.LocalEndPoint.Port } finally { $socket.Dispose() }
Write-Output "DEDICATED evidence $folder"
$slots = Enter-LoadSlots cpu 4   # server, two players and one rejected client run at the same time
try {
    Start-DuelTestProcess 'server' @('--', '--friends-host',
        '--friends-ip=127.0.0.1', "--friends-port=$port", '--friends-map=0') $invite
    Wait-DuelTestCondition {
        (Test-Path -LiteralPath "$folder/server.log") -and (Select-String -Quiet -LiteralPath "$folder/server.log" -Pattern '^FRIENDS READY')
    } @('server') 'startup'
    $bindings = @(Get-NetUDPEndpoint -LocalPort $port -OwningProcess $children['server'].Id -ErrorAction Stop)
    if ($bindings.Count -ne 1 -or $bindings[0].LocalAddress -notin @('127.0.0.1', '::ffff:127.0.0.1')) { throw 'Unexpected listener scope' }

    Start-DuelTestClient 'admission' 'invalid'
    Confirm-DuelTestClient 'admission' 'invalid'
    Confirm-DuelTestPair 'duel'
    Start-DuelTestClient 'admission' 'full'
    Confirm-DuelTestClient 'admission' 'full'
    New-Item -ItemType File -Path "$folder/duel-fire" | Out-Null
    Wait-DuelTestCondition {
        (Test-Path -LiteralPath "$folder/duel-a-result") -and (Test-Path -LiteralPath "$folder/duel-b-result")
    } @('server','duel-a','duel-b') 'authoritative duel' 40
    if (-not (Select-String -Quiet -LiteralPath "$folder/server.log" -Pattern '^FRIENDS SCORE 5:0')) {
        throw 'Missing server-side winning score'
    }
    New-Item -ItemType File -Path "$folder/duel-leave" | Out-Null
    Confirm-DuelTestClient 'duel' 'a'
    Confirm-DuelTestClient 'duel' 'b'
    Wait-DuelTestCondition { Select-String -Quiet -LiteralPath "$folder/server.log" -Pattern '^FRIENDS END' } @('server') 'vacating both slots'

    Confirm-DuelTestPair 'rejoin'
    if ($children['server'].HasExited) { throw 'Dedicated host exited before outage' }
    $children['server'].Kill()
    if (-not $children['server'].WaitForExit(5000)) { throw 'Dedicated test server still running' }
    Confirm-DuelTestClient 'rejoin' 'a'
    Confirm-DuelTestClient 'rejoin' 'b'
} finally {
    foreach ($process in $children.Values) {
        if (-not $process.HasExited) { $process.Kill(); $null = $process.WaitForExit(5000) }
        $process.Dispose()
    }
    Exit-LoadSlots $slots
    $env:APPDATA = $originalProfile
    $env:OMS_FRIENDS_TOKEN = $originalToken
    foreach ($file in Get-ChildItem -LiteralPath $folder -Filter '*.log' -File) {
        if (Select-String -LiteralPath $file.FullName -Pattern @($invite,$wrong) -SimpleMatch -Quiet) {
            throw 'Test credential appeared in a process log'
        }
        if (Select-String -LiteralPath $file.FullName -Pattern 'ERROR:|^FRIEND QA FAIL|ObjectDB instances were leaked' -Quiet) {
            throw "Engine error in $($file.Name)"
        }
    }
}
Write-Output 'DEDICATED PASS loopback bad-invite full two-clients 5:0 rejoin outage'
