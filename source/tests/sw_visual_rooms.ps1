# Check fixed-camera pairs and dated views captured by tests/sw_rooms.tscn without starting Godot.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$folder = Join-Path $PSScriptRoot '..\docs\reports\SWARM\rooms'
$expected = @{
    atrium_hall = 1; factory_floor = 2; warehouse_hall = 2
    street_courtyard = 2; street_gate = 3; street_segment = 7
    rooftop_run_a = 5; rooftop_run_b = 2
    split_fork_up = 1; split_fork_down = 2; split_merge_down = 1; split_merge_up = 1
    garage_deck = 1; corridor_straight = 2; stairwell_up = 2; lab_corridor = 1
    service_tunnel = 2; shaft_up = 2; shaft_top = 2; loading_dock = 4
    corridor_elbow_r = 3; test_room = 2
}
$additional = @{
    pumphouse = 3; turbine_hall = 3; freight_terminal = 3
    start_room = 2; warehouse_hall = 4; warehouse_fork = 1
    warehouse_merge = 1; factory_floor = 2; factory_fork = 1
    factory_merge = 1; garage_deck = 2; garage_climb = 1
    loading_dock = 4; atrium_hall = 1; atrium_rise = 1
    atrium_sink = 1; street_courtyard = 2; split_fork_up = 1
    split_fork_down = 1; split_merge_up = 1; split_merge_down = 1
    street_segment = 3; rooftop_run_a = 3; rooftop_run_b = 2
    roof_access = 3; roof_descent = 1; stairwell_down = 1
    stairwell_up = 1; shaft_top = 1; shaft_up = 2
    lab_corridor = 1; corridor_elbow_l = 1; skybridge = 1
    underpass = 1; works_crossing = 11; bunker_exchange = 4
}
$latest = Get-ChildItem -LiteralPath $folder -Filter 'new_????-??-??_*.jpg' | Sort-Object Name -Descending | Select-Object -First 1
if (-not $latest) { throw 'No dated room views found' }
$stages = @{ before = $expected; after = $expected }
$stages[$latest.BaseName.Substring(0,14)] = $additional
$stages['seal'] = @{ door = 1; street = 1; rooftop = 1 }
$hashes = @{}
foreach ($stage in $stages.Keys) {
    $counts = $stages[$stage]
    foreach ($room in $counts.Keys) {
        foreach ($index in 1..$counts[$room]) {
            $file = Join-Path $folder ("{0}_{1}_{2}.jpg" -f $stage, $room, $index)
            if ($stage -eq 'seal') { $file = Join-Path $folder ("..\visual\seal_{0}.jpg" -f $room) }
            $bytes = [IO.File]::ReadAllBytes($file)
            if ($bytes[-2] -ne 255 -or $bytes[-1] -ne 217) { throw "Incomplete JPEG $file" }
            $image = [Drawing.Bitmap]::FromFile($file)
            try {
                if ($image.Width -ne 2560 -or $image.Height -ne 1440) { throw "Wrong resolution $file" }
                $null = $image.GetPixel(2559, 1439)
            } finally { $image.Dispose() }
            $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
            if ($hashes.ContainsKey($hash)) { throw "Duplicate capture $file and $($hashes[$hash])" }
            $hashes[$hash] = $file
        }
    }
}
$pairs = ($expected.Values | Measure-Object -Sum).Sum
$extra = ($additional.Values | Measure-Object -Sum).Sum
$rooms = @($expected.Keys) + @($additional.Keys) | Sort-Object -Unique
Write-Output ("VISUAL: {0} scenes, {1} camera pairs, {2} new views, 3 staged seals, {3} distinct 2560x1440 JPEGs" -f $rooms.Count, $pairs, $extra, $hashes.Count)
