# Verify the actual packaged binaries, without registering in the user's HKCU or opening a GUI.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Setup,
    [Parameter(Mandatory)][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$GameSHA256
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$version = [Diagnostics.FileVersionInfo]::GetVersionInfo($Setup)
if ($version.ProductName -ne 'One More Shift' -or $version.ProductVersion -ne '0.4.5' -or $version.FileVersion -ne '0.4.5') {
    throw "Unexpected Windows file metadata $($version.ProductName) $($version.ProductVersion) $($version.FileVersion)."
}
$archives = [IO.Path]::GetFullPath([IO.Path]::Combine($PSScriptRoot, '..', '..', 'builds'))
$published = @{
    '0.4.4' = '1D090D7ED76C5148C1817AF0BD9843E56F5D7B0554F55FF07FA3276A9C925A85'
    '0.4.3' = 'D147EA15C385E0C557F7BB998E4F325B8032D00F982D7BC6411E6FF4B023F20F'
    '0.4.2' = '2B43130D385E3B18018464C0243770EAD775874ED2CD6EBD2752FEAB71FC5EC4'
    '0.4.1' = '931A4352C284EC0A14926C8D6A25BF9D6571BE075180AA706526634A63DF1913'
    '0.4.0' = 'AED1382618B37BE224708F802B37B0C75AEA79D6743C9D3D780E6B7A9BC029B0'
    '0.3.5.2' = '03C5D77D56AB340A939F9DC123CC5AAE4AD875ED842E78B1A88F5DEFE4B422F5'
    '0.3.5.1' = 'D52990911E04F74D02637D7EA9F6A594063421A869706237C74DAF60B2486818'
    '0.3.5' = '71DB2C349E47ACB6CD96FB7A42521CE2BEBBC9A3ECE8C9325E2061227B287D18'
    '0.3.3' = '97363C8513F01564AE9EB10A037A13C1772A847DECAA1FB11C36DABAACBCFF1C'
    '0.3.4.1' = 'AC36DE4805BF66573CE217DD53D786991071ACC6BB5C1C8A7FD15E26C266703C'
    '0.3.4' = '1496B28A961824116D1E07BFBAAE3DEB1103610D491537E144B3B2E9D9BB7C54'
}
foreach ($old in $published.Keys) {
    $package = Join-Path $archives "OMS-$old\OneMoreShift-Setup.exe"
    if ((Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash -cne $published[$old]) {
        throw "Unrecognized previous installer for $old"
    }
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
    $previous = $env:OMS_VERIFY_ARCHIVES
    try {
        $env:OMS_VERIFY_ARCHIVES = $archives
        $process = Start-Process -FilePath $Setup -ArgumentList @('--verify',$token) -WorkingDirectory $profileDir -WindowStyle Hidden -Wait -PassThru
    } finally { $env:OMS_VERIFY_ARCHIVES = $previous }
    if ($process.ExitCode -ne 0) {
        foreach ($failure in @('Installation.error.txt','Deinstallation.error.txt')) {
            $log = Join-Path $profileDir $failure
            if (Test-Path -LiteralPath $log) { Write-Output ([IO.File]::ReadAllText($log)) }
        }
        throw "Isolated installer failed ($($process.ExitCode)). Fixture kept for diagnosis at $profileDir."
    }
    $report = [IO.File]::ReadAllText($evidence)
    if (-not $report.Contains('PASS upgrade from 0.3.3,') -or
        -not $report.Contains('PASS upgrade from 0.3.4,') -or
        -not $report.Contains('PASS upgrade from 0.3.4.1,') -or
        -not $report.Contains('PASS upgrade from 0.3.5,') -or
        -not $report.Contains('PASS upgrade from 0.3.5.1,') -or
        -not $report.Contains('PASS upgrade from 0.3.5.2,') -or
        -not $report.Contains('PASS upgrade from 0.4.0,') -or
        -not $report.Contains('PASS upgrade from 0.4.1,') -or
        -not $report.Contains('PASS upgrade from 0.4.2,') -or
        -not $report.Contains('PASS upgrade from 0.4.4,') -or
        -not $report.Contains('PASS upgrade from 0.4.3,') -or
        -not $report.Contains('PASS restart guards') -or
        -not $report.Contains('PASS uninstall complete') -or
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
