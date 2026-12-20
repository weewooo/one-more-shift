# Verify the actual packaged binaries, without registering in the user's HKCU or opening a GUI.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Setup,
    [Parameter(Mandatory)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$GameSHA256
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$version = [Diagnostics.FileVersionInfo]::GetVersionInfo($Setup)
if ($version.ProductName -ne 'One More Shift' -or $version.ProductVersion -ne '0.3.4' -or $version.FileVersion -ne '0.3.4.0') {
    throw "Unexpected Windows file metadata $($version.ProductName) $($version.ProductVersion) $($version.FileVersion)."
}
$token = [guid]::NewGuid().ToString('N')
$temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$profileDir = [IO.Path]::Combine($temp, "OneMoreShift-Validation-$token")
if (Test-Path -LiteralPath $profileDir) { throw 'Occupied validation directory.' }
$directory = New-Item -ItemType Directory -Path $profileDir
if ($directory.FullName -ne $profileDir -or $directory.Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Unexpected validation directory.'
}
$junction = Join-Path $profileDir 'TestJunction'
$neighbor = Join-Path $profileDir 'Foreign'
$evidence = Join-Path $profileDir 'Validation.txt'
function Clear-ShiftValidation([string]$Dir) {
    $location = Get-Item -LiteralPath $Dir -Force
    if (($location.FullName -ne $profileDir -and -not $location.FullName.StartsWith($profileDir+'\',[StringComparison]::OrdinalIgnoreCase)) -or
        ($location.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Unsafe validation path $Dir" }
    foreach ($item in (Get-ChildItem -LiteralPath $Dir -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected reparse point $item" }
        if ($item.PSIsContainer) { Clear-ShiftValidation $item.FullName }
        elseif ($item.Name -match '^(Private\.hiv.*|Validation\.txt|Installation\.error\.txt|Deinstallation\.error\.txt|test-sentinel\.txt)$') {
            [IO.File]::Delete($item.FullName)
        } else { throw "Unexpected installer residue $($item.FullName)" }
    }
    [IO.Directory]::Delete($location.FullName, $false)
}
try {
    [IO.Directory]::CreateDirectory($neighbor) | Out-Null
    $sentinel = Join-Path $neighbor 'test-sentinel.txt'
    [IO.File]::WriteAllText($sentinel, $token)
    New-Item -ItemType Junction -Path $junction -Target $neighbor | Out-Null
    $process = Start-Process -FilePath $Setup -ArgumentList @('--verify',$token) -WorkingDirectory $profileDir -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        foreach ($failure in @('Installation.error.txt','Deinstallation.error.txt')) {
            $log = Join-Path $profileDir $failure
            if (Test-Path -LiteralPath $log) { Write-Output ([IO.File]::ReadAllText($log)) }
        }
        throw "Isolated installer failed ($($process.ExitCode)). Fixture kept for diagnosis at $profileDir."
    }
    $report = [IO.File]::ReadAllText($evidence)
    if (-not $report.Contains('PASS uninstall complete') -or
        -not $report.Contains('PASS uninstall preserving saves') -or
        [regex]::Matches($report, 'EXE SHA256 ' + $GameSHA256.ToUpperInvariant()).Count -ne 2 -or
        [IO.File]::ReadAllText($sentinel) -ne $token) { throw 'Hash, save policy or sentinel verification failed.' }
    Write-Output $report.Trim()
} finally {
    # Never follow this link when clearing the isolated, generated fixture.
    if ([IO.Directory]::Exists($junction) -and ([IO.File]::GetAttributes($junction) -band [IO.FileAttributes]::ReparsePoint)) {
        [IO.Directory]::Delete($junction, $false)
    }
}
Clear-ShiftValidation $profileDir
Write-Output 'PASS validation-only files removed'
