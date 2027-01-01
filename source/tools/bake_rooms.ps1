# Writes game\data\chunks\room_defs.res, the finished list of rooms (and plane_lifts.res, which faces step out of a shared plane, and picture_book.res, the triangles of the models for bullets), so that an exported game does not build all of them at the
# first start of a mode. Every export script calls it right before the export and removes the file again: it is only right for
# exactly this state of the rooms and is not in git.   .\tools\bake_rooms.ps1 [-Remove] [-Project <folder>]
# -Project: the imported runtime of a production stage, which has no tools of its own. They are lent to it for the run.
param([switch]$Remove, [string]$Project)
. "$PSScriptRoot\env.ps1"
if ($Project) {
	$env:FPS_ROOT = (Resolve-Path $Project).Path
	$lent = Join-Path $env:FPS_ROOT 'tools'
	if (Test-Path $lent) { Write-Host 'bake_rooms: the stage must not have a tools folder'; exit 1 }
}
$book = Join-Path $env:FPS_ROOT 'game\data\chunks\room_defs.res'
$lifts = Join-Path $env:FPS_ROOT 'game\data\chunks\plane_lifts.res'
$pictures = Join-Path $env:FPS_ROOT 'game\data\chunks\picture_book.res'
Remove-Item $book, $lifts, $pictures -ErrorAction SilentlyContinue
if ($Remove) { exit 0 }
$from = $PSScriptRoot
if ($Project) {
	New-Item -ItemType Directory $lent | Out-Null
	Copy-Item "$PSScriptRoot\bake_rooms.gd", "$PSScriptRoot\bake_rooms.gd.uid", "$PSScriptRoot\bake_rooms.tscn", "$PSScriptRoot\gd.ps1", "$PSScriptRoot\env.ps1", "$PSScriptRoot\load_guard.ps1" $lent
	$from = $lent
}
$out = & "$from\gd.ps1" -TimeoutSec 300 res://tools/bake_rooms.tscn *>&1
$code = $LASTEXITCODE
if ($Project) { Remove-Item -Recurse -Force $lent }
if ($code -ne 0 -or -not (Test-Path $book) -or -not (Test-Path $lifts) -or -not (Test-Path $pictures)) { $out | Select-Object -Last 20 | Write-Host; Write-Host 'bake_rooms: FAILED'; exit 1 }
Write-Host ("bake_rooms: ok, {0:N1} MB" -f ((Get-Item $book).Length / 1MB))
exit 0
