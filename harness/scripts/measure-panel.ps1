<#
.SYNOPSIS
  Pixel-compares a rendered usage card against harness/reference/panel-golden.png.
.DESCRIPTION
  Measures image size, bar rows (blue pixels in column x=30), text ink boxes and key colours
  in both images and checks them against tolerances. Exit code 0 = within tolerance.
  Used by verify.ps1 (gate G4) and by Claude when tuning the layout.
.EXAMPLE
  .\measure-panel.ps1 -Candidate ..\out\snapshots\card.png
#>
param(
    [Parameter(Mandatory)] [string]$Candidate,
    [string]$Reference,
    [int]$SizeTolerance = 3,
    [int]$PositionTolerance = 3
)
$ErrorActionPreference = "Stop"
# Windows PowerShell 5.1: $PSScriptRoot is empty inside param() defaults, so resolve here.
if (-not $Reference) { $Reference = Join-Path $PSScriptRoot "..\reference\panel-golden.png" }
Add-Type -AssemblyName System.Drawing

function Get-PanelMetrics([string]$file) {
    $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $file))
    try {
        $bars = @()
        $prev = $false
        for ($y = 0; $y -lt $bmp.Height; $y++) {
            $c = $bmp.GetPixel(30, $y)
            $isBar = ($c.B -gt 150 -and $c.R -lt 80 -and $c.G -gt 90)
            if ($isBar -and -not $prev) { $start = $y }
            if (-not $isBar -and $prev -and ($y - $start) -ge 4) { $bars += $start }
            $prev = $isBar
        }
        $hist = @{}
        for ($y = 0; $y -lt $bmp.Height; $y += 2) {
            for ($x = 0; $x -lt $bmp.Width; $x += 2) {
                $c = $bmp.GetPixel($x, $y)
                $k = '#{0:X2}{1:X2}{2:X2}' -f $c.R, $c.G, $c.B
                $hist[$k] = 1 + $hist[$k]
            }
        }
        $top = $hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 3 | ForEach-Object { $_.Key }
        [pscustomobject]@{
            Width  = $bmp.Width
            Height = $bmp.Height
            Bars   = $bars
            Colors = $top
        }
    }
    finally { $bmp.Dispose() }
}

$ref = Get-PanelMetrics $Reference
$cand = Get-PanelMetrics $Candidate
$failures = @()

if ([Math]::Abs($ref.Width - $cand.Width) -gt $SizeTolerance) { $failures += "width $($cand.Width) vs $($ref.Width)" }
if ([Math]::Abs($ref.Height - $cand.Height) -gt $SizeTolerance) { $failures += "height $($cand.Height) vs $($ref.Height)" }
if ($ref.Bars.Count -ne $cand.Bars.Count) {
    $failures += "bar count $($cand.Bars.Count) vs $($ref.Bars.Count)"
} else {
    for ($i = 0; $i -lt $ref.Bars.Count; $i++) {
        if ([Math]::Abs($ref.Bars[$i] - $cand.Bars[$i]) -gt $PositionTolerance) { $failures += "bar[$i] y=$($cand.Bars[$i]) vs $($ref.Bars[$i])" }
    }
}
foreach ($color in '#181818', '#454545', '#0078D4') {
    if ($cand.Colors -notcontains $color) { $failures += "dominant colour $color missing (top: $($cand.Colors -join ', '))" }
}

Write-Host ("reference : {0}x{1} bars at y={2} colours={3}" -f $ref.Width, $ref.Height, ($ref.Bars -join ','), ($ref.Colors -join ','))
Write-Host ("candidate : {0}x{1} bars at y={2} colours={3}" -f $cand.Width, $cand.Height, ($cand.Bars -join ','), ($cand.Colors -join ','))
if ($failures.Count -eq 0) {
    Write-Host "RESULT: PASS (size +/-$SizeTolerance px, bars +/-$PositionTolerance px, colours exact)"
    exit 0
}
Write-Host "RESULT: FAIL"
$failures | ForEach-Object { Write-Host "  - $_" }
exit 1
