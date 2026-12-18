<#
.SYNOPSIS
  Generates src/ClaudeUsageTray/Assets/app.ico (dark rounded tile + blue usage ring).
  Re-run only when the icon design changes; the generated .ico is checked in.
#>
param(
    [string]$OutFile
)
$ErrorActionPreference = "Stop"
if (-not $OutFile) { $OutFile = Join-Path $PSScriptRoot "..\src\ClaudeUsageTray\Assets\app.ico" }
Add-Type -AssemblyName System.Drawing

function New-IconFrame([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    # Rounded dark tile
    $r = [single]($size * 0.22)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $w = [single]($size - 1)
    $path.AddArc(0, 0, $r * 2, $r * 2, 180, 90)
    $path.AddArc($w - $r * 2, 0, $r * 2, $r * 2, 270, 90)
    $path.AddArc($w - $r * 2, $w - $r * 2, $r * 2, $r * 2, 0, 90)
    $path.AddArc(0, $w - $r * 2, $r * 2, $r * 2, 90, 90)
    $path.CloseFigure()
    $bg = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 0x18, 0x18, 0x18))
    $g.FillPath($bg, $path)

    # Ring: track + 75% arc
    $stroke = [single][Math]::Max(1.5, $size * 0.11)
    $pad = [single]($size * 0.2 + $stroke / 2)
    $rect = New-Object System.Drawing.RectangleF $pad, $pad, ($size - 2 * $pad), ($size - 2 * $pad)
    $track = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 0x45, 0x45, 0x45)), $stroke
    $g.DrawEllipse($track, $rect)
    $arc = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 0x00, 0x78, 0xD4)), $stroke
    $arc.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $arc.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $g.DrawArc($arc, $rect, -90, 270)

    # Centre dot
    $dot = [single]($size * 0.14)
    $dotBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 0xCC, 0xCC, 0xCC))
    $g.FillEllipse($dotBrush, ($size - $dot) / 2, ($size - $dot) / 2, $dot, $dot)

    $g.Dispose()
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    return , $ms.ToArray()
}

$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256
$frames = foreach ($s in $sizes) { , (New-IconFrame $s) }

New-Item -ItemType Directory -Force (Split-Path $OutFile) | Out-Null
$fs = [System.IO.File]::Create($OutFile)
$bw = New-Object System.IO.BinaryWriter $fs
# ICONDIR
$bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $data = $frames[$i]
    $dim = if ($s -ge 256) { 0 } else { $s }
    $bw.Write([byte]$dim); $bw.Write([byte]$dim); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([UInt16]1); $bw.Write([UInt16]32)
    $bw.Write([UInt32]$data.Length); $bw.Write([UInt32]$offset)
    $offset += $data.Length
}
foreach ($data in $frames) { $bw.Write($data) }
$bw.Close()
Write-Host "Wrote $OutFile ($((Get-Item $OutFile).Length) bytes, sizes: $($sizes -join ', '))"
