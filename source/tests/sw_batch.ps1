# Run the explicitly reviewed headless checks under the shared load guard. Without -Run, only show the plan.
# Example: .\tests\sw_batch.ps1 -Run -Only render,nav_portals
param([switch]$Run, [string[]]$Only, [ValidateRange(1,4)][int]$Workers=3)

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
    crossing = 'CROSSING PASSED walks=74 jumps=4 issues=0'
    longrooms = 'SW LONGROOMS PASS'
    pump_room = 'PUMPHOUSE: 32 walks, 0 failures'
    turbine = 'SW_TURBINE PASS'
    freight = 'SW_FREIGHT failures=\[\]'
    nav_difficulty = 'RIFLEMAN DIFFICULTY errors=0'
    nav_portals = 'NAV PORTALS: 0 failures in [1-9]'
    split_portals = 'SPLIT PORTALS: 0 failures in 320 directions'
    arsenal = 'SW ARSENAL PASSED'
    arsenal_feel = 'SW HANDLING PASSED'
    arsenal_optic = 'SW REFLEX PASSED'
    access = 'SW-ACCESS: ([1-9]\d*) / \1 passed'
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
    sky_routes = 'Skyline: 38 routes, 4 drops, 0 failures'
    streetart = 'SW_STREETART PASS walks=17 heights=38 issues=0'
    split = 'Split: 0 failures in 232 walks and 28 routes'
    court = 'COURTYARD: .* 0 failures'
    atrium = 'ATRIUM: 408 walks, 0 issues'
    nav_seams = 'SEAM NAVIGATION: 0 failures in 70 queries'
    nav = 'NAVIGATION: 0 failures'
}
if ($Only) { $Only = @($Only -split ',') }
foreach ($name in $Only) {
    if (!$checks.Contains($name)) { throw "Unregistered test: $name" }
}
$plan = foreach ($name in $checks.Keys) {
    if ($Only -and $name -notin $Only) { continue }
    $script = $name -in 'access'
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
    $flags = @()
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
$stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss-fff') + "-$PID"
$csv = "$directory\$stamp.csv"
$failed = 0
$head = if ($env:OMS_ACCEPTANCE_CANDIDATE -match "^[a-f0-9]{40}$") { $env:OMS_ACCEPTANCE_CANDIDATE } else { git -C $env:FPS_ROOT rev-parse --short HEAD }
$runner = Join-Path $env:FPS_ROOT 'tools/gd.ps1'
$shell = if ($PSVersionTable.PSEdition -eq 'Core') { "$PSHOME/pwsh.exe" } else { "$PSHOME/powershell.exe" }
# Each guarded process has its own user profile. Only this parent writes the CSV.
foreach ($isolated in $false,$true) {
    $queue = [Collections.Queue]::new(@($plan | Where-Object { ($_.Name -in 'longrooms','leak','stream') -eq $isolated }))
    $active = @()
    while ($queue.Count -or $active.Count) {
        while ($queue.Count -and $active.Count -lt $Workers -and (!$isolated -or !$active.Count)) {
            $case = $queue.Dequeue()
            $name = $case.Name
            $path = "$directory/$stamp-$name"
            $start = [DateTime]::UtcNow
            Write-Host "RUN $name $head"
            $process = $null
            if ($case.Ready) {
                $argsList = @('-NoProfile','-NonInteractive','-File',"`"$runner`"",'-TimeoutSec','3600') + $case.Flags
                $process = Start-Process -FilePath $shell -ArgumentList $argsList -NoNewWindow -PassThru -RedirectStandardOutput "$path.out" -RedirectStandardError "$path.err"
                $null = $process.Handle
            }
            $active += @{ Test=$case; Process=$process; Start=$start; Path=$path }
            if ($isolated) { break }
        }
        $item = $active | Where-Object { !$_.Process -or $_.Process.HasExited } | Select-Object -First 1
        if (!$item) { Start-Sleep -Milliseconds 150; continue }
        $active = @($active | Where-Object { $_ -ne $item })
        $name = $item.Test.Name
        $start = $item.Start
        if ($item.Process) {
            $item.Process.WaitForExit()
            $code = $item.Process.ExitCode
            $item.Process.Dispose()
            $log = @(Get-Content -LiteralPath "$($item.Path).out","$($item.Path).err")
        } else {
            $code = 127
            $log = @("ERROR: Missing $($item.Test.File)")
        }
        $scripts = @($log -match 'SCRIPT ERROR|Parse Error|Compile Error|Failed to load script')
        $errors = @($log -match '^ERROR:')
        $warnings = @($log -match '^WARNING:')
        $matchesFound = @($log -match $checks[$name])
        $passed = $code -eq 0 -and !$scripts.Count -and !$errors.Count -and $matchesFound.Count -gt 0
        if ($name -eq 'freight') { $passed = $passed -and ($log -match 'SW_FREIGHT routes=18 ') }
        if ($name -eq 'motion') { $passed = $passed -and $matchesFound.Count -eq 14 -and ($log -match 'Motion transitions PASS') }
        if ($name -eq 'probe_enemy_aim') { $passed = $passed -and $matchesFound.Count -eq 4 }
        if ($name -eq 'motion_grip') { $passed = $passed -and @($log -match 'grip / support / shoulder errors').Count -eq 48 }
        if ($name -eq 'stairart_routes') { $passed = $passed -and ($log -match 'SW-STAIRART elbow/stair portal 2/2') }
        if ($name -eq 'foundry') { $passed = $passed -and ($log -match 'FOUNDRY INTAKES: 15 mounted launch targets') }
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
            # Keep raw stdout and stderr separately. The CSV identifies the matching pair.
            $log | Where-Object { $_ -match 'FAIL|ERROR|WARNING|SW_RENDER' } | Select-Object -First 8
        }
    }
}
Write-Host "Completed $($plan.Count) checks, $failed failed. $csv"
exit [int]($failed -gt 0)
