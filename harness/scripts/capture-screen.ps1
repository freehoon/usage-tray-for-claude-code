<#
.SYNOPSIS
  Saves screenshots of the primary screen (or a corner of it) to PNG.
.DESCRIPTION
  For runtime checks the verifier cannot do by clicking: e.g. start the app with
  --fixture ... --show-flyout, then capture the bottom-right corner to see the slide panel
  above the tray. With -Frames N it captures a burst (to inspect the slide animation);
  files are named <Out-without-ext>-00.png, -01.png, ...
.EXAMPLE
  .\capture-screen.ps1 -Out ..\out\screens\flyout.png -DelayMs 2500 -CornerWidth 700 -CornerHeight 500
.EXAMPLE
  .\capture-screen.ps1 -Out ..\out\screens\slide.png -Frames 30 -IntervalMs 40 -CornerWidth 500 -CornerHeight 450
#>
param(
    [Parameter(Mandatory)] [string]$Out,
    [int]$DelayMs = 0,
    [int]$Frames = 1,
    [int]$IntervalMs = 100,
    [switch]$AllScreens,
    # Optional crop to the bottom-right corner (where the tray flyout appears), in pixels.
    [int]$CornerWidth = 0,
    [int]$CornerHeight = 0
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# Physical pixels, like the app (system DPI aware).
Add-Type -Namespace Native -Name Dpi -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
[void][Native.Dpi]::SetProcessDPIAware()

if ($DelayMs -gt 0) { Start-Sleep -Milliseconds $DelayMs }

if ($AllScreens) { $bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen }
else { $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds }

$x = $bounds.X; $y = $bounds.Y; $w = $bounds.Width; $h = $bounds.Height
if ($CornerWidth -gt 0 -and $CornerHeight -gt 0) {
    $x = $bounds.Right - $CornerWidth; $y = $bounds.Bottom - $CornerHeight; $w = $CornerWidth; $h = $CornerHeight
}

$dir = Split-Path -Parent $Out
if ($dir) { New-Item -ItemType Directory -Force $dir | Out-Null }
$base = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($Out), [System.IO.Path]::GetFileNameWithoutExtension($Out))

$size = New-Object System.Drawing.Size $w, $h
for ($i = 0; $i -lt $Frames; $i++) {
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($x, $y, 0, 0, $size)
    $g.Dispose()
    $file = if ($Frames -eq 1) { $Out } else { "{0}-{1:D2}.png" -f $base, $i }
    $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    if ($i -lt $Frames - 1) { Start-Sleep -Milliseconds $IntervalMs }
}
Write-Host "Saved $Frames frame(s) of ${w}x${h} at $x,$y -> $Out"
