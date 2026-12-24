# Export Windows release build to build\OneMoreShift.exe (uses export_presets.cfg).
. "$PSScriptRoot\env.ps1"
New-Item -ItemType Directory -Force (Join-Path $env:FPS_ROOT 'build') | Out-Null
& "$PSScriptRoot\bake_rooms.ps1"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $env:GODOT --headless --audio-driver Dummy --path $env:FPS_ROOT --export-release "Windows Desktop" (Join-Path $env:FPS_ROOT 'build\OneMoreShift.exe')
$code = $LASTEXITCODE
& "$PSScriptRoot\bake_rooms.ps1" -Remove
if ($code -ne 0) { exit $code }
if (-not (Test-Path (Join-Path $env:FPS_ROOT 'build\OneMoreShift.exe'))) { Write-Error 'export produced no exe'; exit 1 }
Write-Host 'Export OK: build\OneMoreShift.exe'
exit 0
