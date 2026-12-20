# Windows PowerShell 5.1 or PowerShell 7 x64. No downloads, Godot export, game launch or elevation.
[CmdletBinding(DefaultParameterSetName='Release')]
param(
    [Parameter(Mandatory, ParameterSetName='Preflight')][switch]$Preflight,
    [Parameter(Mandatory, ParameterSetName='Release')][ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$GameSHA256
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$manifest = [xml][IO.File]::ReadAllText((Join-Path $PSScriptRoot 'app.manifest'))
if ($manifest.assembly.assemblyIdentity.version -ne '0.3.4.1') { throw 'Unexpected installer manifest version.' }
$release = [IO.Path]::GetFullPath([IO.Path]::Combine($PSScriptRoot, '..', '..', 'builds', 'OMS-0.3.4.1'))
$repo = [IO.Path]::GetFullPath([IO.Path]::Combine($PSScriptRoot, '..', '..'))
$final = Join-Path $release 'OneMoreShift-Setup.exe'
$work = Join-Path ([IO.Path]::GetTempPath()) ('OneMoreShift-Package-' + [guid]::NewGuid().ToString('N'))
if (-not [Environment]::Is64BitProcess -or -not [IO.File]::Exists($compiler)) {
    throw 'Windows x64 and the .NET Framework 4.8 compiler are required.'
}
if ([IO.Directory]::Exists($work)) { throw 'Occupied staging directory.' }
if (-not $Preflight -and (Test-Path -LiteralPath $final)) { throw 'Setup already exists. Existing builds are never overwritten.' }

function Invoke-ShiftCompiler([string[]]$Options) {
    & $compiler /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /utf8output /langversion:5 @Options
    if ($LASTEXITCODE -ne 0) { throw "C# compilation failed ($LASTEXITCODE)." }
}

function Write-ShiftTable([Collections.IDictionary]$Files, [string]$Path) {
    $rows = foreach ($name in $Files.Keys) {
        $inputFile = Get-Item -LiteralPath $Files[$name]
        if ($inputFile.Length -eq 0 -or ($inputFile.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Invalid package input $name"
        }
        $digest = (Get-FileHash -LiteralPath $inputFile.FullName -Algorithm SHA256).Hash
        'new Entry(@"' + $name + '","' + $digest + '",' + $inputFile.Length + 'L),'
    }
    [IO.File]::WriteAllText($Path, "namespace OneMoreShift { static class Payload { internal static readonly Entry[] Files = { " +
        ($rows -join [Environment]::NewLine) + " }; } }", [Text.Encoding]::UTF8)
}

function Write-ShiftGuide([string]$Source, [string]$Target) {
    $body = [IO.File]::ReadAllText($Source)
    if (-not $body.Contains('One More Shift')) { throw "Unexpected title in $Source" }
    $body = $body -replace '(?m)^#{1,4} +', '' -replace '\*\*', '' -replace '\x60',''
    $body = $body -replace '\[([^\]]+)\]\([^)]+\)', '$1' -replace '\r?\n',[Environment]::NewLine
    [IO.File]::WriteAllText($Target, $body, [Text.Encoding]::UTF8)
}

[IO.Directory]::CreateDirectory($work) | Out-Null
try {
    $setup = Join-Path $work 'OneMoreShift-Setup.exe'
    $remove = Join-Path $work 'OneMoreShift-Uninstall.exe'
    $icon = Join-Path $work 'OneMoreShift.ico'
    $table = Join-Path $work 'Payload.cs'
    $notices = Join-Path $work 'Notices.txt'
    [IO.File]::Copy((Join-Path $PSScriptRoot 'OneMoreShift.ico'), $icon, $false)
    if ($Preflight) {
        $game = Join-Path $work 'OneMoreShift.exe'
        $source = Join-Path $work 'Fixture.cs'
        [IO.File]::WriteAllText($source, 'class EmptyFixture { static int Main() { return 101; } }')
        Invoke-ShiftCompiler @("/out:$game", $source)
        $GameSHA256 = (Get-FileHash -LiteralPath $game -Algorithm SHA256).Hash
        $build = Join-Path $work 'BUILD.txt'
        [IO.File]::WriteAllText($build, 'LOCAL FIXTURE ONLY')
    } else {
        $game = Join-Path $release 'OneMoreShift.exe'
        $build = Join-Path $release 'BUILD.txt'
        if ([IO.File]::ReadAllText($build) -cnotmatch '\AOMS-0\.3\.4\.1 [0-9a-f]{40}(?:\r?\n)?\z') { throw 'Unexpected BUILD.txt.' }
        $metadata = [Diagnostics.FileVersionInfo]::GetVersionInfo($game)
        if ($metadata.ProductName -ne 'One More Shift' -or $metadata.FileVersion -ne '0.3.4.1' -or $metadata.ProductVersion -ne '0.3.4.1') { throw 'Unexpected release EXE metadata.' }
        if ([IO.File]::Exists([IO.Path]::ChangeExtension($game,'.pck'))) { throw 'Expected a self-contained export.' }
    }
    $binary = [IO.BinaryReader]::new([IO.File]::OpenRead($game))
    try {
        $binary.BaseStream.Position = 60
        $binary.BaseStream.Position = $binary.ReadInt32()
        if ($binary.ReadUInt32() -ne 0x4550 -or $binary.ReadUInt16() -ne 0x8664) { throw 'Expected x64 PE.' }
    } finally { $binary.Dispose() }
    $files = [ordered]@{'OneMoreShift.exe' = $game; 'OneMoreShift.ico' = $icon; 'BUILD.txt' = $build}
    $dll = 'libwebrtc_native.windows.template_release.x86_64.dll'
    $plugin = Join-Path $repo 'addons\webrtc'
    $files[$dll] = if ($Preflight) { Join-Path $plugin "lib\$dll" } else { Join-Path $release $dll }
    if ((Get-FileHash $files[$dll]).Hash -ne (Get-FileHash (Join-Path $plugin "lib\$dll")).Hash) {
        throw 'Unexpected WebRTC library.'
    }
    foreach ($license in Get-ChildItem $plugin -Filter 'LICENSE.*' -File) {
        $files["licenses\$($license.Name)"] = $license.FullName
    }
    foreach ($doc in @('GUIDE', 'KNOWN_ISSUES')) {
        $destination = Join-Path $work "$doc.txt"
        Write-ShiftGuide (Join-Path $repo "docs\release\$doc.md") $destination
        $files["$doc.txt"] = $destination
    }
    $text = foreach ($file in @('ASSET_LICENSES.md','Godot-LICENSE.txt','Godot-COPYRIGHT.txt','OFL_Barlow.txt','credits.json')) {
        $src = Join-Path $PSScriptRoot "licenses\$file"
        $files["licenses\$file"] = $src
        [Environment]::NewLine + '=== ' + $file + ' ===' + [Environment]::NewLine + [IO.File]::ReadAllText($src)
    }
    [IO.File]::WriteAllText($notices, ($text -join [Environment]::NewLine), [Text.Encoding]::UTF8)
    $common = @('/reference:System.Windows.Forms.dll','/reference:System.Drawing.dll','/reference:System.Core.dll',
        '/reference:Microsoft.CSharp.dll',"/win32manifest:$PSScriptRoot\app.manifest","/win32icon:$icon",
        "/resource:$notices,Notices")
    $sources = @("$PSScriptRoot\Profile.cs","$PSScriptRoot\Taskbar.cs","$PSScriptRoot\Wizard.cs",$table)
    Write-ShiftTable $files $table
    if (-not [IO.File]::ReadAllText($table).Contains('new Entry(@"OneMoreShift.exe","' + $GameSHA256.ToUpperInvariant() + '"')) { throw 'Unapproved EXE hash.' }
    Invoke-ShiftCompiler ($common + @("/out:$remove",'/define:REMOVE',"/resource:$PSScriptRoot\Finalize.ps1,Finalize.ps1") + $sources + @("$PSScriptRoot\Uninstall.cs"))
    $files['OneMoreShift-Uninstall.exe'] = $remove
    # Keep the original digests in both binaries, even if an input changes while packing.
    $digest = (Get-FileHash -LiteralPath $remove -Algorithm SHA256).Hash
    $row = 'new Entry(@"OneMoreShift-Uninstall.exe","' + $digest + '",' + ([IO.FileInfo]::new($remove)).Length + 'L),'
    [IO.File]::WriteAllText($table, [IO.File]::ReadAllText($table).Replace(' }; } }', $row + ' }; } }'), [Text.Encoding]::UTF8)
    Invoke-ShiftCompiler ($common + @("/out:$setup",'/reference:System.IO.Compression.dll') + $sources + @("$PSScriptRoot\Install.cs","$PSScriptRoot\Upgrade.cs","$PSScriptRoot\Proof.cs"))

    # The receiver needs no external archiver. PowerShell 7.2+ offers the maximum
    # lossless DEFLATE setting, .NET Framework on the recipient reads both variants.
    $compression = [IO.Compression.CompressionLevel]::Optimal
    if ([Enum]::GetNames([IO.Compression.CompressionLevel]) -contains 'SmallestSize') {
        $compression = [IO.Compression.CompressionLevel]::SmallestSize
    }
    Write-Output "DEFLATE $compression"
    # Streaming SFX with a normal ZIP central directory. The peak staging buffer is independent of game size.
    $stream = [IO.File]::Open($setup, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $stream.Position = $stream.Length
        $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create,$true)
        try {
            foreach ($file in $files.Keys) {
                $part = $zip.CreateEntry($file.Replace('\','/'), $compression)
                $writer = $part.Open()
                try {
                    $reader = [IO.File]::OpenRead($files[$file])
                    try { $reader.CopyTo($writer,262144) } finally { $reader.Dispose() }
                } finally { $writer.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    & (Join-Path $PSScriptRoot 'Test-Installer.ps1') -Setup $setup -GameSHA256 $GameSHA256
    if ($Preflight) {
        Write-Output 'PASS isolated fixture only, no game packaged'
    } else {
        $sha = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
        [IO.File]::Move($setup, $final)
        Write-Output "INSTALLER $final"
        Write-Output "SHA256 $sha"
    }
} finally {
    # No recursive removal and no user-selected path.
    foreach ($owned in @('OneMoreShift-Setup.exe','OneMoreShift-Uninstall.exe','OneMoreShift.ico','Payload.cs',
                         'Notices.txt','OneMoreShift.exe','Fixture.cs','BUILD.txt','GUIDE.txt','KNOWN_ISSUES.txt')) {
        $path = Join-Path $work $owned
        if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
    }
    if ([IO.Directory]::GetFileSystemEntries($work).Length -eq 0) { [IO.Directory]::Delete($work,$false) }
}
