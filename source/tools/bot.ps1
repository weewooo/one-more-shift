# Silent Endless test bot (T3.9). Runs the exported exe (default build\OneMoreShift.exe) or, with -Godot, the GUI Godot, hidden + silent via tools\bg.ps1.
#   .\tools\bot.ps1 [-Exe build\OneMoreShift.exe] [-Seed 7] [-Seconds 180] [-Godot]
# Writes docs\reports\bot\seed_<seed>.json (+ latest.json); prints the summary. Exit code 1 = stuck > 30% or no chunk progress.
param([string]$Exe = 'build\OneMoreShift.exe', [int]$Seed = -1, [int]$Seconds = 180, [switch]$Godot)
. "$PSScriptRoot\env.ps1"
$outDir = Join-Path $env:FPS_ROOT 'docs\reports\bot'
New-Item -ItemType Directory -Force $outDir | Out-Null
$tag = if ($Seed -ge 0) { "seed_$Seed" } else { 'seed_random' }
$out = Join-Path $outDir "$tag.json"
Remove-Item $out -ErrorAction SilentlyContinue
$ua = @('--', '--endless', "--bot=$Seconds", '--perf-log', "--bot-out=$out")
if ($Seed -ge 0) { $ua += "--seed=$Seed" }
$bg = Join-Path $PSScriptRoot 'bg.ps1'
$timeout = $Seconds + 90
if ($Godot) { & $bg -TimeoutSec $timeout @ua } else { & $bg -Exe $Exe -TimeoutSec $timeout @ua }
$code = $LASTEXITCODE
if (-not (Test-Path $out)) { Write-Host "bot.ps1: no report written (exit $code)"; exit 2 }
Copy-Item $out (Join-Path $outDir 'latest.json') -Force
$r = Get-Content $out -Raw | ConvertFrom-Json
Write-Host ("BOT {0}: {1}s dist {2} m chunks {3} (best depth {4}) kills {5} deaths {6} awards {7} falls {8} stuck {9:P0} ({10} events) hooks {11} slides {12} wallruns {13} mantles {14}" -f $tag, $r.seconds, $r.distance_m, $r.chunks_passed, $r.best_depth, $r.kills, $r.deaths, $r.awards, $r.falls, $r.stuck_fraction, $r.stuck_count, $r.hooks, $r.slides, $r.wallruns, $r.mantles)
if ($r.frame) { Write-Host ("FRAMES avg {0} fps, 1% low {1} fps, p99 {2} ms, max {3} ms, spikes>33ms {4}" -f $r.frame.avg_fps, $r.frame.low1_fps, $r.frame.p99_ms, $r.frame.max_ms, $r.frame.spikes_over_33ms) }
if ($r.errors.Count -gt 0) { Write-Host ("ERRORS: " + ($r.errors -join '; ')) }
if ($r.verdict.Count -gt 0) { Write-Host ("VERDICT: " + ($r.verdict -join '; ')) }
exit $r.exit_code
