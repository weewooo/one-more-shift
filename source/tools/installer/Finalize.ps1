# Embedded in OneMoreShift-Uninstall.exe. Only the exact running image can be removed here.
# All save and program files are handled by the visible, confirmed uninstaller.
$ErrorActionPreference = 'Stop'
$source = [Diagnostics.Process]::GetProcessById([int]$env:OMS_UNINSTALL_PID)
$token = $env:OMS_VALIDATION
if ([string]::IsNullOrEmpty($token)) {
    $local = [Environment]::GetFolderPath('LocalApplicationData')
} else {
    if ($token -cnotmatch '^[a-f0-9]{32}$') { throw 'Invalid validation profile' }
    $local = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'OneMoreShift-Validation-' + $token, 'AppData\Local')
}
$base = [IO.Path]::GetFullPath([IO.Path]::Combine($local, 'Programs\One More Shift'))
$file = [IO.Path]::Combine($base, 'OneMoreShift-Uninstall.exe')
function Confirm-OneMoreShiftFile {
    if ($file -notmatch '^[A-Za-z]:\\' -or $file.Substring(2).Contains(':')) { throw 'Invalid path' }
    for ($p = $file; $p.Length -gt 3; $p = [IO.Path]::GetDirectoryName($p)) {
        if ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::ReparsePoint) { throw 'Linked path' }
    }
    $stream = [IO.File]::OpenRead($file)
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $digest = [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-','')
        if ($digest -cne $env:OMS_UNINSTALL_HASH) { throw 'Image changed' }
    } finally { $hash.Dispose(); $stream.Dispose() }
}
if ($source.MainModule.FileName -ine $file) { throw 'Unexpected executable' }
Confirm-OneMoreShiftFile
[Console]::WriteLine('READY')
if ([Console]::ReadLine() -cne 'FINISH') { exit 0 }
$source.WaitForExit()
for ($i = 0; $i -lt 50; $i++) {
    try {
        Confirm-OneMoreShiftFile
        [IO.File]::Delete($file)
        break
    } catch [IO.IOException] {
        [Threading.Thread]::Sleep(100)
    }
}
if ([IO.Directory]::Exists($base) -and -not ([IO.File]::GetAttributes($base) -band [IO.FileAttributes]::ReparsePoint) -and [IO.Directory]::GetFileSystemEntries($base).Length -eq 0) {
    [IO.Directory]::Delete($base, $false)
}
