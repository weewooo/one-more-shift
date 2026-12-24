# Run the explicitly reviewed headless checks in series. Without -Run, only show the plan.
# Example: .\tests\sw_batch.ps1 -Run -Only render,nav_portals
param([switch]$Run, [string[]]$Only)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\tools\env.ps1"

# Capture-only scenes must never be auto-discovered and launched.
$checks = [ordered]@{
    render = 'SW_RENDER failures=\[\]'
    difficulty = 'DIFFICULTY PASSED'
    train = 'TRAINING PASSED'
    stream = 'SW STREAM PASS'
    bounds = 'SW BOUNDS PASS'
    bunker = 'SW-BUNKER PASS '
    crossing = 'CROSSING PASSED'
    longrooms = 'SW LONGROOMS PASS'
    pump_room = 'PUMPHOUSE: 28 walks, 0 failures'
    turbine = 'SW_TURBINE PASS'
    freight = 'SW_FREIGHT failures=\[\]'
    nav_difficulty = 'RIFLEMAN DIFFICULTY errors=0'
    nav_portals = 'NAV PORTALS: 0 failures in [1-9]'
    split_portals = 'SPLIT PORTALS: 0 failures in 320 directions'
    arsenal = 'SW ARSENAL PASSED'
    arsenal_feel = 'SW HANDLING PASSED'
    arsenal_optic = 'SW REFLEX PASSED'
    access = 'SW-ACCESS: (\d+) / \1 passed'
    access_ui = 'SW-UI PASSED'
    ui_polish_difficulty = 'UI DIFFICULTY PASSED'
    balance = 'SW_BALANCE PASS errors=0'
    arena = 'SW_ARENA PASS errors=0'
    blast = 'BLAST FX PASS'
    impact = 'IMPACT FX PASS'
    sfx = 'SW SFX PASSED'
    leak = 'SHUTDOWN PROBE PASSED'
    motion = 'Toe contact '
    motion_grip = 'Peak grip lag'
    probe_enemy_aim = 'PROBE \w+ shots [1-9]'
    lash = 'SW-LASH PASSED'
    trap = 'SW_TRAP PASS'
    lash_move = 'SW-MOVE PASSED'
    pilot = 'PILOT PASSED'
    visual = 'VISUAL: 0 errors'
    foundry = 'FOUNDRY: 7 rooms with bridge navigation, 11 sightlines, 42 capsule sweeps, 0 errors'
    foundry_combo = 'FOUNDRY COMBO PASSED'
    corr = 'CORRIDORS: 48 walks, 0 failures'
    dock = 'DOCK GARAGE: 196 walks, 9 sightlines, 0 issues'
    stairart_routes = 'SW-STAIRART 16 walks, 0 failures'
    sky_routes = 'Skyline: 32 routes, 4 drops, 0 failures'
    streetart = 'SW_STREETART PASS walks=17 heights=38 issues=0'
    split = 'Split: 0 failures'
    court = 'COURTYARD: .* 0 failures'
    atrium = 'ATRIUM: .* 0 issues'
    nav_seams = 'SEAM NAVIGATION: 0 failures in 70 queries'
    nav = 'NAVIGATION: 0 failures'
}
foreach ($name in $Only) {
    if (!$checks.Contains($name)) { throw "Unregistered test: $name" }
}
$plan = foreach ($name in $checks.Keys) {
    if ($Only -and $name -notin $Only) { continue }
    $script = $name -in 'access', 'arena', 'balance', 'longrooms'
    $file = if ($script) { "sw_$name.gd" } elseif ($name -in 'ui_polish_difficulty','probe_enemy_aim') { "$name.tscn" } else { "sw_$name.tscn" }
    $fps = if ($name -in 'render','arsenal_feel','arsenal_optic','pilot','corr','pump_room','access','access_ui','ui_polish_difficulty') { 60 } else { 120 }
    $limit = switch ($name) {
        'render' { 300 }
        'arsenal' { 6000 }
        'arsenal_optic' { 900 }
        'arsenal_feel' { 2400 }
        'freight' { 12000 }
        'access' { 150 }
        'access_ui' { 1200 }
        { $_ -in 'atrium','court','split','nav','dock','crossing' } { 200000 }
        default { 30000 }
    }
    $flags = @('--headless', '--audio-driver', 'Dummy', '--path', $env:FPS_ROOT)
    if ($name -ne 'longrooms') { $flags += @('--fixed-fps', $fps) }
    $flags += @('--quit-after', $limit)
    if ($script) { $flags += '-s' }
    $flags += @("res://tests/$file", '--')
    if ($name -eq 'render') { $flags += '--fx-nowarm' }
    elseif ($name -in 'arsenal','corr','pump_room') { $flags += '--no-music' }
    elseif ($name -ne 'leak') { $flags += @('--no-music','--no-ambience') }
    if ($name -eq 'balance') { $flags += '--seed=42' }
    [pscustomobject]@{Name=$name; File=$file; Ready=(Test-Path -LiteralPath "$PSScriptRoot\$file"); Flags=$flags}
}
if (!$Run) { $plan; return }

$directory = Join-Path $env:FPS_ROOT 'docs\reports\SWARM\batch'
New-Item -ItemType Directory -Force -Path $directory | Out-Null
$stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
$csv = "$directory\$stamp.csv"
$previous = $env:APPDATA
$failed = 0
try {
    foreach ($case in $plan) {
        $name = $case.Name
        $head = git -C $env:FPS_ROOT rev-parse --short HEAD
        $env:APPDATA = Join-Path $env:TEMP ("sw_" + $name + "_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
        $start = [DateTime]::UtcNow
        Write-Host "RUN $name $head"
        if (Test-Path -LiteralPath "$PSScriptRoot\$($case.File)") {
            $flags = $case.Flags
            $ErrorActionPreference = 'Continue'
            $log = @(& $env:GODOT @flags 2>&1 | ForEach-Object { "$_" })
            $code = $LASTEXITCODE
            $ErrorActionPreference = 'Stop'
        } else {
            $code = 127
            $log = @("ERROR: Missing $($case.File)")
        }
        $scripts = @($log -match 'SCRIPT ERROR|Parse Error|Compile Error|Failed to load script')
        $errors = @($log -match '^ERROR:')
        $warnings = @($log -match '^WARNING:')
        $matchesFound = @($log -match $checks[$name])
        $passed = $code -eq 0 -and !$scripts.Count -and !$errors.Count -and $matchesFound.Count -gt 0
        if ($name -eq 'freight') { $passed = $passed -and ($log -match 'SW_FREIGHT routes=18 ') }
        if ($name -eq 'motion') { $passed = $passed -and $matchesFound.Count -eq 14 -and ($log -match 'Motion transitions PASS') }
        if ($name -eq 'probe_enemy_aim') { $passed = $passed -and $matchesFound.Count -eq 4 }
        if ($name -eq 'motion_grip') { $passed = $passed -and @($log -match 'grip / support / shoulder errors').Count -eq 24 }
        if ($name -eq 'stairart_routes') { $passed = $passed -and ($log -match 'SW-STAIRART elbow/stair portal 2/2') }
        if ($name -eq 'foundry') { $passed = $passed -and ($log -match 'FOUNDRY INTAKES: 21 mounted launch targets') }
        if ($name -eq 'foundry_combo') { $passed = $passed -and ($log -match 'FOUNDRY QF .* contacts=1 ') }
        if ($name -eq 'lash_move') { $passed = $passed -and @($log -match 'PAD LINEAR fps=(30|60|120|240) ').Count -eq 4 }
        if ($name -eq 'lash') { $passed = $passed -and @($log -match 'QF spike contact ticks=').Count -eq 2 }
        if ($name -eq 'balance') { $passed = $passed -and ($log -match 'SW_BALANCE regression suites=8') }
        $result = if ($passed) { 'PASS' } else { $failed++; 'FAIL' }
        $row = [pscustomobject]@{
            UTC=$start.ToString('HH:mm:ss'); Test=$name; Head=$head; Result=$result; Exit=$code
            ScriptErrors=$scripts.Count; EngineErrors=$errors.Count; Warnings=$warnings.Count
            Seconds=[Math]::Round(([DateTime]::UtcNow - $start).TotalSeconds,1)
            Marker=($matchesFound | Select-Object -Last 1)
        }
        $row | Export-Csv -LiteralPath $csv -Append -Encoding UTF8
        Write-Host "$result $name exit=$code scripts=$($scripts.Count) errors=$($errors.Count) warnings=$($warnings.Count) $($row.Marker)"
        if (!$passed -or $warnings.Count -or $name -in 'render','motion','motion_grip','probe_enemy_aim','lash','lash_move','arsenal','arsenal_feel','arsenal_optic','freight','foundry','foundry_combo','stairart_routes','balance','bounds','trap','bunker','crossing','longrooms','visual') {
            $log | Set-Content -LiteralPath "$directory\$stamp-$name.txt" -Encoding UTF8
            $log | Where-Object { $_ -match 'FAIL|ERROR|WARNING|SW_RENDER' } | Select-Object -First 8
        }
    }
} finally {
    $env:APPDATA = $previous
}
Write-Host "Completed $($plan.Count) checks, $failed failed. $csv"
exit [int]($failed -gt 0)
