# Tier 3 runs the shared suite once in the isolated acceptance snapshot.
[CmdletBinding(DefaultParameterSetName='Suite')]
param(
    [ValidateSet(1,2,3)][int]$Tier = 2,
    [Parameter(ParameterSetName='Unit')][switch]$SkipSmoke,
    [Parameter(ParameterSetName='Focus')][string[]]$Only,
    [Parameter(ParameterSetName='Docs')][string]$Base = 'HEAD',
    [Parameter(ParameterSetName='Release')][string]$ReleaseExe,
    [switch]$Plan
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$mode = $PSCmdlet.ParameterSetName
if (($mode -eq 'Docs' -and $Tier -ne 1) -or
    ($mode -in 'Unit','Focus' -and $Tier -ne 2) -or
    ($mode -eq 'Release' -and $Tier -ne 3)) {
    throw 'Use -Base with Tier 1, -Only or -SkipSmoke with Tier 2, -ReleaseExe with Tier 3.'
}
if ($Tier -eq 1) {
    Write-Host "Tier 1: Markdown changes from $Base to working tree, local links and Git whitespace. No Godot."
    if ($Plan) { return }
    & "$PSScriptRoot/check_docs.ps1" -Base $Base
    exit 0
}
$selection = @{}
if ($SkipSmoke) { $selection.Only = @('unit') }
if ($Only) { $selection.Only = $Only }
if ($selection.Only) {
    Write-Host "Tier 2 development only: $($selection.Only -join ', '). Full suite still required."
} else {
    Write-Host "Tier $Tier - full import, unit and smoke suite."
}
if ($Tier -eq 3) {
    Write-Host 'One clean snapshot: shared suite, integrated acceptance, QA export and negative public-build check.'
    Write-Host 'Separate review required: independent reviewer, human playtest, relevant hardware and live network checks.'
    if (!$ReleaseExe) { Write-Host 'No release artifact specified. Release verification still pending.' }
    else { Write-Host "Public artifact check: $ReleaseExe" }
}
if ($Plan) { return }
if ($Tier -eq 3) {
    if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'Tier 3 requires pwsh 7.' }
    $candidate = git -C $root rev-parse --verify HEAD
    if ($LASTEXITCODE) { throw 'No candidate commit' }
    $dirty = git -C $root status --porcelain --untracked-files=no
    if ($LASTEXITCODE -or $dirty) { throw "Commit candidate changes before Tier 3: $dirty" }
    $dirty = git -C $root ls-files --others --exclude-standard -- . ':(exclude).claude/agents/*.md'
    if ($LASTEXITCODE -or $dirty) { throw "Commit candidate changes before Tier 3: $dirty" }
    Write-Host "Candidate: $candidate"
    if ($ReleaseExe) {
        & "$PSScriptRoot/check_public.ps1" $ReleaseExe
        if ($LASTEXITCODE) { exit $LASTEXITCODE }
        Write-Host "Artifact SHA256: $((Get-FileHash -LiteralPath $ReleaseExe -Algorithm SHA256).Hash)"
    }
}
if ($Tier -eq 2) {
    & "$PSScriptRoot/test_parallel.ps1" -Jobs 3 @selection
    exit $LASTEXITCODE
}
& "$PSScriptRoot/accept-oms.ps1" -RunFull -BuildQa -Candidate $candidate
$result = $LASTEXITCODE
if ((git -C $root rev-parse HEAD) -ne $candidate) { throw 'Candidate changed during suite' }
git -C $root diff --quiet $candidate --
if ($LASTEXITCODE) { throw 'Candidate files changed during suite' }
exit $result
