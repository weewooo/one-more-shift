# Parallel headless test run: import once, then unit tests and every tests/smoke_*.tscn as separate Godot processes.
# Same pass rules as tools\test.ps1 (exit code, SCRIPT ERROR lines, PASSED marker, weapon smoke must play sounds).
# -Jobs defaults to half the logical cores, with a minimum of 1 and a maximum of 4. -SkipImport reuses the current import.
# Run the generator frame budget alone. Never hide a failed check behind a retry.
# Logs: _work\testlogs\<name>.log
# -Only unit,smoke_gen,smoke_stairs runs just these (stairs run in four parts). Every job takes its own machine-wide slot.
param([ValidateRange(1,64)][int]$Jobs = [Math]::Min(4, [Math]::Max(1, [int]([Environment]::ProcessorCount / 2))), [switch]$SkipImport, [string[]]$Only = @())
. "$PSScriptRoot\env.ps1"
. "$PSScriptRoot\load_guard.ps1"
$ErrorActionPreference = 'Continue'
$logDir = Join-Path $env:FPS_ROOT '_work\testlogs'
New-Item -ItemType Directory -Force $logDir | Out-Null
Get-ChildItem $logDir -Filter *.log -ErrorAction SilentlyContinue | Remove-Item -Force

if (-not $SkipImport) {
	$imp = & $env:GODOT --headless --audio-driver Dummy --path $env:FPS_ROOT --import 2>&1 | ForEach-Object { "$_" }
	$bad = @($imp | Where-Object { $_ -match '^ERROR:|SCRIPT ERROR|Failed loading resource|Parse Error|Compile Error' })
	if ($LASTEXITCODE -ne 0 -or $bad.Count -gt 0) { $imp | Select-Object -Last 40 | ForEach-Object { Write-Host $_ }; Write-Host 'IMPORT FAILED'; exit 1 }
}

$runs = @(@{ Name = 'rack'; Args = @('--headless', '--audio-driver', 'Dummy', '--path', "`"$env:FPS_ROOT`"", '-s', 'res://tests/smoke_rack.gd'); Passed = $true }, @{ Name = 'unit'; Args = @('--headless', '--audio-driver', 'Dummy', '--path', "`"$env:FPS_ROOT`"", '-s', 'res://tests/run_tests.gd'); Passed = $true })
foreach ($s in Get-ChildItem (Join-Path $env:FPS_ROOT 'tests') -Filter 'smoke_*.tscn' | Sort-Object Name) {
	if ($s.Name -eq 'smoke_stairs.tscn') {
		# 600 walks take over ten minutes in one process. Each part walks every fourth flight, together they cover all.
		foreach ($part in 0..3) { $runs += @{ Name = "smoke_stairs_$part"; Args = @('--headless', '--audio-driver', 'Dummy', '--path', "`"$env:FPS_ROOT`"", "res://tests/$($s.Name)", '--fixed-fps', '120', '--quit-after', '200000', '--', "--part=$part/4"); Passed = $true } }
		continue
	}
	# Four walks of 1.5 km are 43000 frames without a single pause, the input test plays every gun, the zombie shop waits in real time.
	$frameLimit = if ($s.BaseName -match '^smoke_(open_walk|feel_input|zombie_buy)') { '200000' } else { '40000' }
	$runs += @{ Name = $s.BaseName; Args = @('--headless', '--audio-driver', 'Dummy', '--path', "`"$env:FPS_ROOT`"", "res://tests/$($s.Name)", '--fixed-fps', '120', '--quit-after', $frameLimit); Passed = $true }
}

if ($Only.Count) { $runs = @($runs | Where-Object { $name = $_.Name; @($Only -split ',' | Where-Object { $name -eq $_ -or $name -match "^$([regex]::Escape($_))_\d$" }).Count -gt 0 }) }
if ($runs.Count -eq 0) { Write-Host 'No test matches -Only'; exit 1 }

function Start-Run($r, $slot) {
	$log = Join-Path $logDir "$($r.Name).log"
	# isolated user:// per process (user:// lives under %APPDATA%): no shared settings.cfg / records between parallel runs
	$ud = Join-Path $logDir "appdata_$($r.Name)"
	if (Test-Path $ud) { Remove-Item -Recurse -Force $ud }
	New-Item -ItemType Directory -Force $ud | Out-Null
	$old = $env:APPDATA; $env:APPDATA = $ud
	try { $p = Start-Process -FilePath $env:GODOT -ArgumentList $r.Args -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err" }
	finally { $env:APPDATA = $old }
	$null = $p.Handle   # Windows PowerShell 5.1 only reports ExitCode if the handle was opened while the process ran
	return @{ Run = $r; Proc = $p; Log = $log; Slot = $slot }
}

function Test-Result($item) {
	$lines = @(Get-Content $item.Log -ErrorAction SilentlyContinue) + @(Get-Content "$($item.Log).err" -ErrorAction SilentlyContinue)
	$code = $item.Proc.ExitCode
	if ($null -eq $code) { return 1 }
	if ($code -eq 0 -and ($lines | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Failed to load script|Compile Error' })) { $code = 1 }
	if ($code -eq 0 -and $item.Run.Passed -and -not ($lines | Where-Object { $_ -match 'PASSED' })) { $code = 1 }
	if ($code -eq 0 -and $item.Run.Name -eq 'smoke_weapon') {
		$m = $lines | Where-Object { $_ -match 'sfx plays (\d+)' } | Select-Object -First 1
		if (-not $m -or [int]([regex]::Match($m, 'sfx plays (\d+)').Groups[1].Value) -eq 0) { $code = 1 }
	}
	return $code
}

$sw = [Diagnostics.Stopwatch]::StartNew()
$queue = [Collections.Queue]::new(@($runs | Where-Object { $_.Name -ne "smoke_gen" }))
$active = @(); $final = @()
while ($queue.Count -gt 0 -or $active.Count -gt 0) {
	while ($queue.Count -gt 0 -and $active.Count -lt $Jobs) {
		# Wait for a slot only while holding none, otherwise two of these scripts could block each other.
		$slot = if ($active.Count) { Try-LoadSlot cpu } else { Enter-LoadSlot cpu }
		if (-not $slot) { break }
		$active += Start-Run $queue.Dequeue() $slot
	}
	Start-Sleep -Milliseconds 300
	$still = @()
	foreach ($a in $active) {
		if (-not $a.Proc.HasExited) { $still += $a; continue }
		$a.Proc.WaitForExit(); Exit-LoadSlot $a.Slot
		if ((Test-Result $a) -eq 0) { Write-Host "ok   $($a.Run.Name)" } else { $final += $a.Run.Name; Write-Host "FAIL $($a.Run.Name): $($a.Log)" }
	}
	$active = $still
}
foreach ($r in $runs | Where-Object { $_.Name -eq "smoke_gen" }) {
	$a = Start-Run $r (Enter-LoadSlot cpu); $a.Proc.WaitForExit(); Exit-LoadSlot $a.Slot
	if ((Test-Result $a) -eq 0) { Write-Host "ok   $($r.Name) (isolated)" } else { $final += $r.Name; Write-Host "FAIL $($r.Name): $($a.Log)" }
}
Write-Host ("{0} runs in {1:n0} s with {2} jobs" -f $runs.Count, $sw.Elapsed.TotalSeconds, $Jobs)
if ($final.Count -gt 0) { Write-Host "FAILED: $($final -join ', ')"; exit 1 }
Write-Host 'ALL TESTS + SMOKE PASSED'
exit 0
