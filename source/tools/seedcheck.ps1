# Bulk seed validator (headless). Usage: .\tools\seedcheck.ps1 [-Seeds 2000] [-Chunks 30] [-First 1]
# Checks per seed: determinism-independent layout validity (connectivity, AABB overlaps, connector type/position/facing match,
# no dead ends, >= 2 spawn slots + cover per chunk, anti-repetition) and prints variety stats + total time. Exit 0 = pass.
param([int]$Seeds = 2000, [int]$Chunks = 30, [int]$First = 1)
if ($Seeds -lt 1 -or $Chunks -lt 1) { throw 'Seeds and Chunks must both be positive.' }
. "$PSScriptRoot\env.ps1"
$sw = [Diagnostics.Stopwatch]::StartNew()
$out = & $env:GODOT --headless --audio-driver Dummy --path $env:FPS_ROOT -s res://tests/seedcheck_gen.gd -- $Seeds $Chunks $First 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Host $_ }
if ($out -match 'SCRIPT ERROR|Parse Error|Compile Error|Failed to load script') { Write-Host 'script errors: failure'; $code = 1 }
if (-not ($out -match '^SEEDCHECK PASSED$')) { Write-Host 'missing seed validation marker'; $code = 1 }
Write-Host ("wall time {0:N1} s" -f $sw.Elapsed.TotalSeconds)
exit $code
