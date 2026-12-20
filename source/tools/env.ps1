# Dot-source: . .\tools\env.ps1   Sets tool paths for this session.
if (-not $env:GODOT) { $env:GODOT = (Get-Command 'Godot_v4.8-stable_win64_console.exe' -CommandType Application -ErrorAction SilentlyContinue).Source }
if (-not $env:GODOT_GUI) { $env:GODOT_GUI = (Get-Command 'Godot_v4.8-stable_win64.exe' -CommandType Application -ErrorAction SilentlyContinue).Source }
if (-not $env:BLENDER) { $env:BLENDER = (Get-Command 'blender.exe' -CommandType Application -ErrorAction SilentlyContinue).Source }
$env:FPS_ROOT = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

# Automated runs must never capture/clip the owner's real mouse (read by game/core/mouse_lock.gd).
$env:FPS_NO_MOUSE_LOCK = '1'
