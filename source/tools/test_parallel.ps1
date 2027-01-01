# One plan for serial and parallel headless tests. Every child runs gd.ps1 in
# its own PowerShell process so APPDATA and load slots cannot race between jobs.
param(
    [ValidateRange(1,64)][int]$Jobs = [Math]::Min(4, [Math]::Max(1, [int]([Environment]::ProcessorCount / 2))),
    [switch]$SkipImport,
    [string[]]$Only = @()
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\env.ps1"
. "$PSScriptRoot\load_guard.ps1"
$Jobs = [Math]::Min($Jobs, $script:LoadLimits.cpu)
if (Test-ReservedSlot cpu) { $Jobs = 1 }
$shell = if ($PSVersionTable.PSEdition -eq 'Core') { "$PSHOME\pwsh.exe" } else { "$PSHOME\powershell.exe" }
$scenes = @(Get-ChildItem "$env:FPS_ROOT\tests" -File -Filter 'smoke_*.tscn' | Sort-Object Name)
if (!$scenes.Count) { throw 'No smoke scenes found' }
$runs = @(
    @{ Name = 'unit'; Flags = @('-s','res://tests/run_tests.gd') }
    @{ Name = 'rack'; Flags = @('-s','res://tests/smoke_rack.gd') }
    foreach ($scene in $scenes) {
        $path = "res://tests/$($scene.Name)"
        if ($scene.BaseName -eq 'smoke_stairs') {
            # All four partitions together cover every flight.
            foreach ($part in 0..3) {
                @{ Name = "smoke_stairs_$part"; Flags = @($path,'--fixed-fps','120','--quit-after','200000','--',"--part=$part/4") }
            }
        } else {
            $limit = if ($scene.BaseName -match '^smoke_(open_walk|feel_input|zombie_buy)') { '200000' } else { '40000' }
            @{ Name = $scene.BaseName; Flags = @($path,'--fixed-fps','120','--quit-after',$limit) }
        }
    }
)
if ($Only.Count) {
    $names = @($Only -split ',' | ForEach-Object { $_.Trim() })
    foreach ($name in $names) {
        if ($name -ne 'smoke_stairs' -and $name -notin $runs.Name) { throw "Unknown test: $name" }
    }
    $runs = @($runs | Where-Object { $_.Name -in $names -or ('smoke_stairs' -in $names -and $_.Name -match '^smoke_stairs_[0-3]$') })
    if (!$runs.Count) { throw 'No test matches -Only' }
}

$logDir = Join-Path $env:FPS_ROOT ("_work\testlogs\{0:yyyyMMdd-HHmmss}-{1}" -f (Get-Date), $PID)
New-Item -ItemType Directory -Path $logDir | Out-Null
Write-Host "Logs: $logDir"
function Start-TestCase($case) {
    $log = Join-Path $logDir "$($case.Name).log"
    $flags = @('-NoProfile','-NonInteractive','-File',"`"$PSScriptRoot\gd.ps1`"",'-TimeoutSec','1200') + $case.Flags
    $process = Start-Process -FilePath $shell -ArgumentList $flags -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $null = $process.Handle
    return @{ Name = $case.Name; Process = $process; Log = $log }
}

function Complete-TestCase($item) {
    $item.Process.WaitForExit()
    $code = $item.Process.ExitCode
    $item.Process.Dispose()
    $lines = @(Get-Content -LiteralPath $item.Log, "$($item.Log).err")
    $reason = if ($null -eq $code -or $code -ne 0) { "exit $code" }
    elseif ($lines -match 'SCRIPT ERROR|Parse Error|Failed to load script|Compile Error') { 'script error' }
    elseif ($item.Name -eq 'import') {
        if ($lines -match '^ERROR:|Failed loading resource' -or !($lines -match 'Godot Engine')) { 'import failed' }
    } elseif ($item.Name -eq 'unit' -and !($lines -match 'TESTS PASSED \([1-9]')) { 'no completed unit tests' }
    elseif (!($lines -match '\bPASSED\b')) { 'missing PASSED marker' }
    elseif ($item.Name -eq 'smoke_weapon' -and !($lines -match 'sfx plays [1-9]')) { 'no sounds played' }
    if ($reason) {
        Write-Host "FAIL $($item.Name) ($reason): $($item.Log)"
        if ($item.Name -eq 'unit') { $lines -match '^FAIL ' | ForEach-Object { Write-Host $_ } }
        $lines | Select-Object -Last 25 | ForEach-Object { Write-Host $_ }
        return $false
    }
    Write-Host "ok   $($item.Name)"
    return $true
}

if (!$SkipImport) {
    $import = Start-TestCase @{ Name = 'import'; Flags = @('--import') }
    if (!(Complete-TestCase $import)) { exit 1 }
}
$failed = @()
$active = @()
# Run the generator frame budget alone, after all other cases.
foreach ($isolated in $false,$true) {
    $queue = [Collections.Queue]::new(@($runs | Where-Object { ($_.Name -eq 'smoke_gen') -eq $isolated }))
    while ($queue.Count -or $active.Count) {
        while ($queue.Count -and $active.Count -lt $Jobs) {
            $active += Start-TestCase $queue.Dequeue()
        }
        Start-Sleep -Milliseconds 200
        foreach ($item in $active) {
            if (!$item.Process.HasExited) { continue }
            if (!(Complete-TestCase $item)) { $failed += $item.Name }
            $active = @($active | Where-Object { $_ -ne $item })
        }
    }
}
if ($failed.Count) { Write-Host "FAILED: $($failed -join ', ')"; exit 1 }
if ($Only.Count) { Write-Host "SELECTED TESTS PASSED ($($runs.Count))" }
else { Write-Host 'ALL TESTS + SMOKE PASSED' }
exit 0
