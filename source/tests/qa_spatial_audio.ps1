# Run the real mixer on a silent driver using a fresh settings profile.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../tools/env.ps1"
$profilePath = Join-Path $env:TEMP ("oms-spatial-" + [guid]::NewGuid())
$oldAppData = $env:APPDATA
try {
    $env:APPDATA = (New-Item -ItemType Directory $profilePath).FullName
    $log = & $env:GODOT --headless --audio-driver Dummy --path $env:FPS_ROOT --max-fps 120 --quit-after 2400 res://tests/qa_spatial_audio.tscn -- --no-ambience --no-music 2>&1
    $code = $LASTEXITCODE
    $log
    if ($code -ne 0 -or $log -match 'ERROR:' -or !($log -match 'SPATIAL AUDIO PASSED')) {
        throw 'Spatial audio QA failed'
    }
} finally {
    $env:APPDATA = $oldAppData
}
