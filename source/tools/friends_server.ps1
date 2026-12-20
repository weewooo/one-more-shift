#requires -Version 5.1
# Optional LAN duel host. Only start this interactively on a trusted network.
# No automatic firewall changes, discovery service or internet port mapping.
[CmdletBinding()]
param(
    [string]$GameExe,
    [string]$BindAddress = '127.0.0.1',
    [ValidateRange(1,65535)][int]$Port = 7777,
    [ValidateRange(0,4)][int]$Map = 0,
    [switch]$Once
)
$ErrorActionPreference = 'Stop'
if (![Environment]::UserInteractive) { throw 'Start this host from an interactive Windows desktop.' }
$address = [Net.IPAddress]::Parse($BindAddress)
$ip = $address.GetAddressBytes()
if ($address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork -or
    $address.ToString() -ne $BindAddress -or
    -not ($BindAddress -eq '127.0.0.1' -or $ip[0] -eq 10 -or
        ($ip[0] -eq 172 -and $ip[1] -ge 16 -and $ip[1] -le 31) -or
        ($ip[0] -eq 192 -and $ip[1] -eq 168))) {
    throw 'Bind to 127.0.0.1 or one private IPv4 address on this computer.'
}
$localAddresses = foreach ($adapter in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($adapter.OperationalStatus -eq 'Up') {
        foreach ($unicast in $adapter.GetIPProperties().UnicastAddresses) { $unicast.Address.ToString() }
    }
}
if ($BindAddress -ne '127.0.0.1' -and $BindAddress -notin $localAddresses) {
    throw 'That address is not assigned to a connected adapter. Check the Wi-Fi or Ethernet IPv4 address in Windows Settings.'
}

$info = New-Object System.Diagnostics.ProcessStartInfo
if (!$GameExe -and (Test-Path -LiteralPath "$PSScriptRoot/OneMoreShift.exe" -PathType Leaf)) {
    $GameExe = "$PSScriptRoot/OneMoreShift.exe"
}
if (!$GameExe -and !(Test-Path -LiteralPath "$PSScriptRoot/../project.godot")) {
    $installed = Join-Path $env:LOCALAPPDATA 'Programs/One More Shift/OneMoreShift.exe'
    if (Test-Path -LiteralPath $installed -PathType Leaf) { $GameExe = $installed }
}
if ($GameExe) {
    $file = Get-Item -LiteralPath $GameExe
    if ($file.Name -ne 'OneMoreShift.exe' -or $file.PSIsContainer -or $file.FullName.StartsWith('\\')) {
        throw 'Choose the installed OneMoreShift.exe on this computer.'
    }
    $info.FileName = $file.FullName
    $info.WorkingDirectory = $file.DirectoryName
} elseif ((Test-Path -LiteralPath "$PSScriptRoot/env.ps1") -and (Test-Path -LiteralPath "$PSScriptRoot/../project.godot")) {
    # Development checkout only. The installed game needs no editor or toolchain.
    . "$PSScriptRoot/env.ps1"
    $info.FileName = $env:GODOT_GUI
    $info.WorkingDirectory = $env:FPS_ROOT
} else {
    throw 'Specify -GameExe with the full path of the installed OneMoreShift.exe.'
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$random = [Security.Cryptography.RandomNumberGenerator]::Create()
$bytes = New-Object byte[] 16
try { $random.GetBytes($bytes) } finally { $random.Dispose() }
$token = [BitConverter]::ToString($bytes).Replace('-', '').ToLowerInvariant()
[Array]::Clear($bytes,0,$bytes.Length)
# Only this child gets the secret. No command line, log or automatic clipboard copy.
$info.UseShellExecute = $false
$info.CreateNoWindow = $true
$info.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
$info.EnvironmentVariables['OMS_FRIENDS_TOKEN'] = $token
$info.EnvironmentVariables['APPDATA'] = Join-Path $env:LOCALAPPDATA 'OneMoreShift-FriendsHost'
$info.Arguments = '--headless --audio-driver Dummy --max-fps 120 -- --friends-host ' +
    "--friends-ip=$BindAddress --friends-port=$Port --friends-map=$Map --no-music"
if ($Once) { $info.Arguments += ' --friends-once' }

$server = $null
$invite = $null
$form = $null
$timer = $null
try {
    $server = [Diagnostics.Process]::Start($info)
    $info.EnvironmentVariables.Remove('OMS_FRIENDS_TOKEN')
    # GUI exports do not guarantee stdout. Verify the actual socket belongs
    # to this exact child before revealing an invitation.
    $deadline = [DateTime]::UtcNow.AddSeconds(35)
    do {
        if ($server.HasExited) { throw 'Host exited during startup. Check the installed version, address and UDP port.' }
        $bindings = @(Get-NetUDPEndpoint -LocalPort $Port -OwningProcess $server.Id -ErrorAction SilentlyContinue)
        if ($bindings.Count) { break }
        Start-Sleep -Milliseconds 300
    } while ([DateTime]::UtcNow -lt $deadline)
    if ($bindings.Count -ne 1 -or $bindings[0].LocalAddress -notin @($BindAddress,"::ffff:$BindAddress")) {
        throw 'Could not verify the private listener. Use a matching game release and an available UDP port.'
    }

    $form = New-Object Windows.Forms.Form
    $form.Text = 'One More Shift  |  Private duel host'
    $form.ClientSize = [System.Drawing.Size]::new(586,212)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.Font = [System.Drawing.Font]::new('Segoe UI',10)
    $form.AutoScaleMode = 'Dpi'
    $label = New-Object Windows.Forms.Label
    $label.SetBounds(18,16,550,66)
    $maps = @('Training Hall','Freight Yard','Turbine Bay','Skybridge','Relay Court')
    $scope = if ($BindAddress -eq '127.0.0.1') { 'This computer only' } else { 'Trusted LAN only' }
    $label.Text = "$scope   /   $($maps[$Map])   /   Two players`r`nShare privately. Both players paste the invite in Private multiplayer.`r`nClosing this window stops the server and invalidates the invite."
    $invite = New-Object Windows.Forms.TextBox
    $invite.SetBounds(18,90,550,32)
    $invite.Font = [System.Drawing.Font]::new('Consolas',11)
    $invite.ReadOnly = $true
    $invite.UseSystemPasswordChar = $true
    $invite.Text = "${BindAddress}:$Port#$token"
    $token = $null
    $show = New-Object Windows.Forms.CheckBox
    $show.SetBounds(18,146,224,34)
    $show.Text = 'Show and select invite'
    $show.Add_CheckedChanged({
        $invite.UseSystemPasswordChar = !$show.Checked
        if ($show.Checked) { [void]$invite.Focus(); $invite.SelectAll() }
    })
    $stop = New-Object Windows.Forms.Button
    $stop.SetBounds(414,144,154,38)
    $stop.Text = 'Stop server'
    $stop.Add_Click({ $form.Close() })
    $form.Controls.AddRange(@($label,$invite,$show,$stop))
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 500
    $timer.Add_Tick({ if ($server.HasExited) { $form.Close() } })
    $timer.Start()
    [void]$form.ShowDialog()
    if ($server.HasExited -and $server.ExitCode -ne 0) { throw 'The private host stopped unexpectedly.' }
} finally {
    $info.EnvironmentVariables.Remove('OMS_FRIENDS_TOKEN')
    $token = $null
    if ($timer) { $timer.Dispose() }
    if ($invite) { $invite.Clear() }
    if ($form) { $form.Dispose() }
    if ($server) {
        if (!$server.HasExited) { $server.Kill(); [void]$server.WaitForExit(5000) }
        $server.Dispose()
    }
}
