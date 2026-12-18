# Dot-source: . .\tools\env.ps1   Sets tool paths for this session.
$env:GODOT = 'D:\DevTools\godot\4.8\Godot_v4.8-stable_win64_console.exe'
$env:GODOT_GUI = 'D:\DevTools\godot\4.8\Godot_v4.8-stable_win64.exe'
$env:BLENDER = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
$env:FPS_ROOT = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

# Automated runs must never capture/clip the owner's real mouse (read by game/core/mouse_lock.gd).
$env:FPS_NO_MOUSE_LOCK = '1'
