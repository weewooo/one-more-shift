# Run the game for automated checks (extra args are passed to Godot, e.g. --quit-after 120).
# Background by default (owner rule): private hidden desktop = no window, no focus; audio driver Dummy. See tools\bg.ps1.
# -Visible: normal window for a deliberate owner-facing run. -WithAudio: deliberate listening test.
param([switch]$WithAudio, [switch]$Visible)
$flags = @()
if ($WithAudio) { $flags += '-WithAudio' }
if ($Visible) { $flags += '-Visible' }
& "$PSScriptRoot\bg.ps1" @flags @args
exit $LASTEXITCODE
