# Reproduce the original chevrons from the 0.3.0 installer at game and shell sizes.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
function New-ShiftIcon([string]$Path, [string]$PngPath) {
    # Two forward chevrons. Use DIBs for the framework compiler. Keep the same proportions from taskbar to large icons.
    $sizes = @(16, 24, 32, 48, 64, 128, 256)
    $icons = [Collections.Generic.List[byte[]]]::new()
    foreach ($n in $sizes) {
        $bitmap = [Drawing.Bitmap]::new($n, $n)
        $g = [Drawing.Graphics]::FromImage($bitmap)
        $paint = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(245,168,56))
        try {
            $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.Clear([Drawing.Color]::FromArgb(18,25,27))
            $g.ScaleTransform($n / 64.0, $n / 64.0)
            foreach ($x in @(8, 29)) {
                $points = [Drawing.PointF[]]@(
                    [Drawing.PointF]::new($x,15), [Drawing.PointF]::new(($x+13),15),
                    [Drawing.PointF]::new(($x+26),32), [Drawing.PointF]::new(($x+13),49),
                    [Drawing.PointF]::new($x,49), [Drawing.PointF]::new(($x+13),32))
                $g.FillPolygon($paint,$points)
            }
            $bmp = [IO.MemoryStream]::new()
            try {
                if ($n -eq 256) {
                    $bitmap.Save($bmp, [Drawing.Imaging.ImageFormat]::Png)
                    $icons.Add($bmp.ToArray())
                    [IO.File]::WriteAllBytes($PngPath, $bmp.ToArray())
                    continue
                }
                $bitmap.Save($bmp, [Drawing.Imaging.ImageFormat]::Bmp)
                $bytes = $bmp.ToArray()
                $dib = [byte[]]::new($bytes.Length - 14 + (4 * [Math]::Ceiling($n/32) * $n))
                [Buffer]::BlockCopy($bytes,14,$dib,0,($bytes.Length - 14))
                [BitConverter]::GetBytes([int]($n*2)).CopyTo($dib,8)
                $icons.Add($dib)
            } finally { $bmp.Dispose() }
        } finally { $g.Dispose(); $paint.Dispose(); $bitmap.Dispose() }
    }
    $output = [IO.BinaryWriter]::new([IO.File]::Open($Path, [IO.FileMode]::CreateNew))
    try {
        $output.Write([uint16]0); $output.Write([uint16]1); $output.Write([uint16]$sizes.Count)
        $offset = 6 + 16 * $sizes.Count
        for ($i=0; $i -lt $sizes.Count; $i++) {
            $edge = [byte]($sizes[$i] % 256)
            $output.Write($edge); $output.Write($edge); $output.Write([uint16]0)
            $output.Write([uint16]1); $output.Write([uint16]32)
            $output.Write([int]$icons[$i].Length); $output.Write([int]$offset)
            $offset += $icons[$i].Length
        }
        foreach ($image in $icons) { $output.Write([byte[]]$image) }
    } finally { $output.Dispose() }
}

$ico = Join-Path $PSScriptRoot 'OneMoreShift.ico'
$png = Join-Path $PSScriptRoot 'OneMoreShift.png'
if ((Test-Path -LiteralPath $ico) -or (Test-Path -LiteralPath $png)) { throw 'Existing logo files are protected.' }
New-ShiftIcon $ico $png
