# Start rendered checks on a private Windows desktop. Pass launcher flags before Godot or game arguments.
#   .\tools\bg.ps1 res://tests/qa_shots.tscn --resolution 2560x1440
#   .\tools\bg.ps1 -Exe build\OneMoreShift.exe -TimeoutSec 240 -- --perf-log --perf-log-seconds=30
# Without -Exe the launcher uses GODOT_GUI and supplies --path <repo> unless specified.
# The hidden desktop receives no focus or SendInput events from the owner's desktop.
# If private startup fails, the launcher aborts. It never retries on the visible desktop.
# The default timeout is 300 seconds. A timeout ends the process tree and returns exit 124.
# Leave Dummy audio and the mouse-lock guard enabled for automation.
# user:// is never the owner's: background runs use %LOCALAPPDATA%\Temp\oms-bg\<worktree>, without settings, unless the caller has
# already set its own APPDATA. -OwnerSettings plays with a copy of his settings.cfg. Only -Visible uses his real profile.
# -ColdCache starts like the very first start on a PC: empty shader caches of the graphics driver and of the engine. The real ones stay untouched.
# -KeepParseErrors: a script that does not parse does not end the run (tools/live.ps1 changes scripts while it runs).
# Reserve -Visible and -WithAudio for explicitly requested owner-facing sessions.
# See docs/TOOLCHAIN.md for the background capture setup.
# Manual arg parsing (no param block) so Godot args such as "--" and "--path" pass through untouched.
$Exe = ''; $CheckWindowIcon = ''; $WithAudio = $false; $Visible = $false; $OwnerSettings = $false; $ColdCache = $false; $KeepParseErrors = $false; $TimeoutSec = 300; $Rest = @()
for ($i = 0; $i -lt $args.Count; $i++) {
	switch -CaseSensitive -Regex ([string]$args[$i]) {
		'^-Exe$' { $i++; $Exe = [string]$args[$i]; continue }
		'^-TimeoutSec$' { $i++; $TimeoutSec = [int]$args[$i]; continue }
		'^-CheckWindowIcon$' { $i++; $CheckWindowIcon = [string]$args[$i]; continue }
		'^-WithAudio$' { $WithAudio = $true; continue }
		'^-Visible$' { $Visible = $true; continue }
		'^-OwnerSettings$' { $OwnerSettings = $true; continue }
		'^-ColdCache$' { $ColdCache = $true; continue }
		'^-KeepParseErrors$' { $KeepParseErrors = $true; continue }
		default { $Rest += [string]$args[$i] }
	}
}
. "$PSScriptRoot\env.ps1"
$ErrorActionPreference = 'Continue'

if (-not ('BgDesk' -as [type])) {
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class BgDesk {
	public static Func<IntPtr, string> IconProbe;
	public static string IconResult;
	[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
	struct STARTUPINFO { public int cb; public string lpReserved; public string lpDesktop; public string lpTitle; public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags; public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError; }
	[StructLayout(LayoutKind.Sequential)]
	struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
	[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateDesktop(string name, string dev, IntPtr mode, int flags, uint access, IntPtr sa);
	[DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr h);
	[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern bool CreateProcess(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
	[DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, int ms);
	[DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr h, out int code);
	[DllImport("kernel32.dll")] static extern bool TerminateProcess(IntPtr h, int code);
	[DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
	// cmd.exe is the root of the launched tree: TerminateProcess alone would orphan the game, so kill the whole tree.
	static void KillTree(int pid) {
		try { var p = System.Diagnostics.Process.Start(new System.Diagnostics.ProcessStartInfo("taskkill", "/T /F /PID " + pid) { CreateNoWindow = true, UseShellExecute = false }); p.WaitForExit(10000); } catch {}
	}
	// Runs a command line on a private desktop. Returns exit code; -1 = could not start; -2 = timeout (killed);
	// -3 = stopped because the output in LogFile reports a script that does not parse.
	public static string LogFile;
	public static string Why;
	static bool Broken() {
		if (string.IsNullOrEmpty(LogFile)) return false;
		try { using (var s = new System.IO.StreamReader(new System.IO.FileStream(LogFile, System.IO.FileMode.Open, System.IO.FileAccess.Read, System.IO.FileShare.ReadWrite | System.IO.FileShare.Delete))) return s.ReadToEnd().Contains("SCRIPT ERROR: Parse Error"); }
		catch (System.IO.IOException) { return false; }
	}
	public static int Run(string cmdLine, string cwd, int timeoutMs) {
		string name = "fpsbg_" + Guid.NewGuid().ToString("N").Substring(0, 8);
		IntPtr desk = CreateDesktop(name, null, IntPtr.Zero, 0, 0x10000000u, IntPtr.Zero);
		if (desk == IntPtr.Zero) { Why = "CreateDesktop, Windows error " + Marshal.GetLastWin32Error(); return -1; }
		try {
			STARTUPINFO si = new STARTUPINFO(); si.cb = Marshal.SizeOf(typeof(STARTUPINFO)); si.lpDesktop = name;
			PROCESS_INFORMATION pi;
			if (!CreateProcess(null, cmdLine, IntPtr.Zero, IntPtr.Zero, false, 0x08000000u, IntPtr.Zero, cwd, ref si, out pi)) { Why = "CreateProcess, Windows error " + Marshal.GetLastWin32Error(); return -1; }
			// Only release checks inspect icons. Query our own hidden desktop after startup.
			if (IconProbe != null) {
				var watch = System.Diagnostics.Stopwatch.StartNew();
				IconResult = null;
				while (watch.ElapsedMilliseconds < Math.Min(20000, timeoutMs) && WaitForSingleObject(pi.hProcess, 500) == 258) {
					IconResult = IconProbe(desk);
					if (IconResult != null) break;
				}
				timeoutMs = Math.Max(0, timeoutMs - (int)watch.ElapsedMilliseconds);
			}
			var clock = System.Diagnostics.Stopwatch.StartNew(); bool broken = false;
			int code; int rc;
			while ((rc = (int)WaitForSingleObject(pi.hProcess, Math.Min(1000, Math.Max(0, timeoutMs - (int)clock.ElapsedMilliseconds)))) == 258 && clock.ElapsedMilliseconds < timeoutMs && !(broken = Broken())) {}
			if (rc != 0) { KillTree(pi.dwProcessId); TerminateProcess(pi.hProcess, 1); WaitForSingleObject(pi.hProcess, 5000); code = broken ? -3 : -2; }
			else GetExitCodeProcess(pi.hProcess, out code);
			CloseHandle(pi.hProcess); CloseHandle(pi.hThread);
			return code;
		} finally { CloseDesktop(desk); }
	}
}
"@
}

$exePath = if ($Exe) { (Resolve-Path $Exe).Path } else { $env:GODOT_GUI }
$workDir = if ($Exe) { Split-Path $exePath -Parent } else { $env:FPS_ROOT }
$all = @()
if (-not $Exe -and -not ($Rest -contains '--path')) { $all += @('--path', $env:FPS_ROOT) }
if (-not $WithAudio) { $all += @('--audio-driver', 'Dummy') }
$all += $Rest
$argLine = ($all | ForEach-Object { if ($_ -match '[\s]' -or $_ -eq '') { '"' + $_ + '"' } else { $_ } }) -join ' '
$so = [IO.Path]::GetTempFileName()

function Show-Out { Get-Content $so | ForEach-Object { Write-Host $_ }; Remove-Item $so -ErrorAction SilentlyContinue }

if ($Visible) {
	$p = Start-Process -FilePath $exePath -ArgumentList $argLine -PassThru -RedirectStandardOutput $so -RedirectStandardError "$so.err" -WorkingDirectory $workDir
	$null = $p.Handle
	if (-not $p.WaitForExit($TimeoutSec * 1000)) { taskkill /T /F /PID $p.Id | Out-Null; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; Write-Host "bg.ps1: timeout, killed"; Show-Out; exit 124 }
	Get-Content "$so.err" -ErrorAction SilentlyContinue | ForEach-Object { Write-Host $_ }; Remove-Item "$so.err" -ErrorAction SilentlyContinue
	$code = $p.ExitCode; Show-Out; exit $code
}

# cmd.exe wrapper only to redirect stdout+stderr to a file (outer quotes + /s keep inner quoting intact)
$cl = 'cmd.exe /s /c ""' + $exePath + '" ' + $argLine + ' > "' + $so + '" 2>&1"'
[BgDesk]::IconProbe = $null
if ($CheckWindowIcon) {
	if (-not ('ReleaseIcon' -as [type])) {
		Add-Type -Path (Join-Path $PSScriptRoot 'ReleaseIcon.cs') -ReferencedAssemblies 'System.Drawing.dll','System.Core.dll','System.dll' -ErrorAction Stop
	}
	[BgDesk]::IconProbe = [ReleaseIcon]::Observe($exePath, (Resolve-Path -LiteralPath $CheckWindowIcon).Path)
}
. "$PSScriptRoot\load_guard.ps1"
$ownerData = [Environment]::GetFolderPath('ApplicationData')      # from the registry, not from $env:APPDATA
$callerData = $env:APPDATA
$slot = Enter-LoadSlot gpu
[BgDesk]::LogFile = if ($KeepParseErrors) { $null } else { $so }
try {
	if (-not $callerData -or [IO.Path]::GetFullPath($callerData).TrimEnd('\') -eq $ownerData.TrimEnd('\')) {
		$env:APPDATA = Join-Path $env:LOCALAPPDATA "Temp\oms-bg\$(Split-Path $env:FPS_ROOT -Leaf)"
		Get-ChildItem "$env:APPDATA\Godot\app_userdata\Endless FPS" -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '\.cfg(\.bak)?$' } | Remove-Item
	}
	if ($OwnerSettings) {
		$to = New-Item -ItemType Directory -Force "$env:APPDATA\Godot\app_userdata\Endless FPS"
		Copy-Item "$ownerData\Godot\app_userdata\Endless FPS\settings.cfg" $to.FullName -Force
	}
	$localData = $env:LOCALAPPDATA
	if ($ColdCache) {
		if ([IO.Path]::GetFullPath($env:APPDATA).TrimEnd("\") -ne $ownerData.TrimEnd("\")) {      # the engine keeps compiled shaders of its own
			foreach ($part in "shader_cache", "vulkan") { Remove-Item "$env:APPDATA\Godot\app_userdata\Endless FPS\$part" -Recurse -Force -ErrorAction SilentlyContinue }
		}
		$cold = (New-Item -ItemType Directory -Force (Join-Path $env:APPDATA "cold-$([guid]::NewGuid().ToString('N'))")).FullName
		$env:LOCALAPPDATA = $cold; $env:AMD_SHADER_DISK_CACHE_PATH = $cold
	}
	# Windows sometimes refuses the hidden desktop for a moment (seen twice on 2026-12-29, picture jobs were lost): name the reason, try again.
	foreach ($try in 1..5) {
		[BgDesk]::Why = $null
		$code = [BgDesk]::Run($cl, $workDir, $TimeoutSec * 1000)
		if (-not [BgDesk]::Why) { break }
		Write-Host "bg.ps1: start refused, try $try of 5: $([BgDesk]::Why)"
		if ($try -lt 5) { Start-Sleep -Seconds 8 }
	}
} finally {
	$env:APPDATA = $callerData
	if ($ColdCache) {
		$env:LOCALAPPDATA = $localData; $env:AMD_SHADER_DISK_CACHE_PATH = $null
		Write-Host ("bg.ps1: driver cache written in the cold folder: {0:N1} MB" -f ((Get-ChildItem $cold -Recurse -File | Measure-Object Length -Sum).Sum / 1MB))
		Remove-Item $cold -Recurse -Force -ErrorAction SilentlyContinue
	}
	Exit-LoadSlot $slot
}
if ($CheckWindowIcon -and $code -eq 0) {
	if (-not [BgDesk]::IconResult) { Show-Out; throw 'Both icons must match the running game window on the private desktop.' }
	Write-Host ([BgDesk]::IconResult)
}
if ($code -eq -2) { Write-Host "bg.ps1: timeout after $TimeoutSec s, process killed"; Show-Out; exit 124 }
if ($code -eq -3) { Write-Host 'bg.ps1: a script does not parse, run stopped'; Show-Out; exit 1 }
if (-not [BgDesk]::Why -and $code -eq -1) { Show-Out; Write-Host 'bg.ps1: the run was ended from outside (-1), see memguard.txt in the QA folder'; exit 125 }
if (-not [BgDesk]::Why) { Show-Out; exit $code }

throw "Private desktop unavailable. Silent background run cancelled."
