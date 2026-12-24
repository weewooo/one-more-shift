# Headless test run: unit tests (tests/run_tests.gd), then every tests/smoke_*.tscn headless. Exit code 0 = all pass.
# Fails on a non-zero exit code OR on any "SCRIPT ERROR" / "Parse Error" / "Failed to load script" line in the output
# (a runtime error inside a test's run() would otherwise be swallowed by GDScript and look like a pass).
# Smoke scenes must also print a "...PASSED" line (they quit themselves; --quit-after is only a failsafe).
# It first re-runs the Godot import and fails on any import error (an aborted import leaves audio unimported and smokes silently weak).
# The audio smoke (smoke_weapon) must report more than 0 sounds played ("sfx plays N").
# -SkipSmoke runs only the unit tests.
# All runs here are --headless (no window). Visual/GUI runs go through tools\bg.ps1 (hidden desktop, no focus).
param([switch]$SkipSmoke)
. "$PSScriptRoot\env.ps1"
$ErrorActionPreference = 'Continue'

$script:LastLines = @()
function Invoke-Godot([string[]]$GodotArgs, [switch]$RequirePassed) {
	$lines = & $env:GODOT @GodotArgs 2>&1 | ForEach-Object { "$_" }
	$code = $LASTEXITCODE
	$lines | ForEach-Object { Write-Host $_ }
	$script:LastLines = $lines
	$bad = @($lines | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Failed to load script|Compile Error' })
	if ($bad.Count -gt 0 -and $code -eq 0) { Write-Host "script errors in output ($($bad.Count)): treating as failure"; $code = 1 }
	if ($RequirePassed -and $code -eq 0 -and -not ($lines | Where-Object { $_ -match 'PASSED' })) { Write-Host 'no PASSED marker (scene cut off by --quit-after or crashed): treating as failure'; $code = 1 }
	return $code
}

# import (also builds the script class cache so class_name types resolve); import errors fail the run
$phase = [Diagnostics.Stopwatch]::StartNew()
Write-Host 'IMPORT START'
$imp = & $env:GODOT --headless --audio-driver Dummy --path $env:FPS_ROOT --import 2>&1 | ForEach-Object { "$_" }
$impCode = $LASTEXITCODE
$impBad = @($imp | Where-Object { $_ -match '^ERROR:|SCRIPT ERROR|Failed loading resource|Parse Error|Compile Error' })
if ($impCode -ne 0 -or $impBad.Count -gt 0) {
	$imp | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }
	Write-Host "IMPORT FAILED (exit $impCode, $($impBad.Count) error lines)"
	exit 1
}
Write-Host ("IMPORT PASSED ({0:N1} s)" -f $phase.Elapsed.TotalSeconds)
$phase.Restart()
Write-Host 'UNIT TESTS START'
$code = Invoke-Godot @('--headless', '--audio-driver', 'Dummy', '--path', $env:FPS_ROOT, '-s', 'res://tests/run_tests.gd') -RequirePassed
if ($code -ne 0) { Write-Host "UNIT TESTS FAILED (exit $code)"; exit $code }
Write-Host ("UNIT TESTS PASSED ({0:N1} s)" -f $phase.Elapsed.TotalSeconds)
if ($SkipSmoke) { exit 0 }
$phase.Restart()
$failed = @()
$scenes = @(Get-ChildItem (Join-Path $env:FPS_ROOT 'tests') -Filter 'smoke_*.tscn' | Sort-Object Name)
if (-not $scenes) { throw 'No smoke scenes found.' }
Write-Host "SMOKE START ($($scenes.Count) scenes)"
foreach ($scene in $scenes) {
	Write-Host "--- smoke: $($scene.Name)"
	$argsForScene = @('--headless', '--audio-driver', 'Dummy', '--path', $env:FPS_ROOT, "res://tests/$($scene.Name)")
	if ($scene.Name -eq 'smoke_stairs.tscn') {
		# Walking the full stair set needs more than 40,000 ticks. Keep the physics rate and all assertions.
		$argsForScene += @('--fixed-fps', '120', '--quit-after', '200000')
	} else {
		$argsForScene += @('--quit-after', '40000')
	}
	# Paced by fixed frames: four walks of 1.5 km, every gun in real time.
	if ($scene.Name -match '^smoke_(open_walk|feel_input|zombie_buy)') { $argsForScene = $argsForScene[0..5] + @('--fixed-fps', '120', '--quit-after', '200000') }
	$c = Invoke-Godot $argsForScene -RequirePassed
	if ($c -eq 0 -and $scene.Name -eq 'smoke_weapon.tscn') {
		$m = $script:LastLines | Where-Object { $_ -match 'sfx plays (\d+)' } | Select-Object -First 1
		if (-not $m -or [int]([regex]::Match($m, 'sfx plays (\d+)').Groups[1].Value) -eq 0) { Write-Host 'audio smoke played 0 sounds (audio unimported?)'; $c = 1 }
	}
	if ($c -ne 0) { $failed += $scene.Name; Write-Host "SMOKE FAILED: $($scene.Name) (exit $c)" }
}
if ($failed.Count -gt 0) { Write-Host "SMOKE FAILED: $($failed -join ', ')"; exit 1 }
Write-Host ("SMOKE PASSED ({0} scenes, {1:N1} s)" -f $scenes.Count, $phase.Elapsed.TotalSeconds)
Write-Host 'ALL TESTS + SMOKE PASSED'
exit 0
