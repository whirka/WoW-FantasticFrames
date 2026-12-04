<#
.SYNOPSIS
  Draws the project logo: a unit frame (portrait, health and power bars) on a
  dark disc, with four pips below it in the four themes' colours (Cyberpunk
  cyan, Steampunk brass, Fantasy ruby, Simple white).

.EXAMPLE
  .\scripts\make-icon.ps1             # media\icon-400.png
  .\scripts\make-icon.ps1 -Size 1024  # media\icon-1024.png
#>
param([int]$Size = 400)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root "media\icon-$Size.png"
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null

$s = $Size / 400.0 # everything below is laid out on a 400 px canvas
function P([double]$v) { [float]($v * $s) }
function Color([int]$a, [int]$r, [int]$g, [int]$b) { [Drawing.Color]::FromArgb($a, $r, $g, $b) }
function Brush($color) { New-Object Drawing.SolidBrush $color }
function RoundRect([double]$x, [double]$y, [double]$w, [double]$h, [double]$r) {
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $d = 2 * $r
    $path.AddArc((P $x), (P $y), (P $d), (P $d), 180, 90)
    $path.AddArc((P ($x + $w - $d)), (P $y), (P $d), (P $d), 270, 90)
    $path.AddArc((P ($x + $w - $d)), (P ($y + $h - $d)), (P $d), (P $d), 0, 90)
    $path.AddArc((P $x), (P ($y + $h - $d)), (P $d), (P $d), 90, 90)
    $path.CloseFigure()
    $path
}

$bmp = New-Object Drawing.Bitmap $Size, $Size
$g = [Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.Clear([Drawing.Color]::Transparent)

# Background: a dark disc, lighter in the middle
$disc = New-Object Drawing.Drawing2D.GraphicsPath
$disc.AddEllipse((P 8), (P 8), (P 384), (P 384))
$bg = New-Object Drawing.Drawing2D.PathGradientBrush $disc
$bg.CenterColor = Color 255 44 38 62
$bg.SurroundColors = @(Color 255 13 11 22)
$g.FillPath($bg, $disc)

# Metal rim: dark edge, bronze band, light bevel (as the sister projects' icons)
$g.DrawEllipse((New-Object Drawing.Pen (Color 255 8 6 4), (P 10)), (P 13), (P 13), (P 374), (P 374))
$g.DrawEllipse((New-Object Drawing.Pen (Color 255 150 122 74), (P 8)), (P 18), (P 18), (P 364), (P 364))
$g.DrawEllipse((New-Object Drawing.Pen (Color 200 222 196 140), (P 2)), (P 23), (P 23), (P 354), (P 354))

# Cyan glow behind the frame
$glowPath = New-Object Drawing.Drawing2D.GraphicsPath
$glowPath.AddEllipse((P 40), (P 60), (P 320), (P 240))
$glow = New-Object Drawing.Drawing2D.PathGradientBrush $glowPath
$glow.CenterColor = Color 110 0 240 255
$glow.SurroundColors = @(Color 0 0 240 255)
$g.FillPath($glow, $glowPath)

# The unit frame: a panel with a gold border
$panel = RoundRect 58 120 284 132 14
$g.FillPath((Brush (Color 255 16 14 30)), $panel)
$g.DrawPath((New-Object Drawing.Pen (Color 255 8 6 4), (P 12)), $panel)
$g.DrawPath((New-Object Drawing.Pen (Color 255 217 180 90), (P 6)), $panel)

# Portrait: a gold-ringed disc in druid orange
$g.FillEllipse((Brush (Color 255 8 6 4)), (P 72), (P 132), (P 108), (P 108))
$g.FillEllipse((Brush (Color 255 217 180 90)), (P 78), (P 138), (P 96), (P 96))
$g.FillEllipse((Brush (Color 255 255 124 10)), (P 87), (P 147), (P 78), (P 78))
$g.FillEllipse((Brush (Color 90 255 255 255)), (P 99), (P 155), (P 40), (P 22))

# Health and power bars
foreach ($bar in @(
        @(194, 150, 132, 36, 0.86, (Color 255 0 240 255)),
        @(194, 200, 132, 22, 0.66, (Color 255 255 43 214)))) {
    $x, $y, $w, $h, $fill, $color = $bar
    $track = RoundRect $x $y $w $h 6
    $g.FillPath((Brush (Color 255 8 6 4)), $track)
    $g.FillPath((Brush $color), (RoundRect $x $y ($w * $fill) $h 6))
    $g.FillRectangle((Brush (Color 70 255 255 255)), (P ($x + 4)), (P ($y + 3)), (P ($w * $fill - 8)), (P 4))
}

# Four pips below: one per theme
$pips = @((Color 255 0 240 255), (Color 255 201 162 74), (Color 255 179 38 60), (Color 255 232 234 238))
for ($i = 0; $i -lt 4; $i++) {
    $px = 146 + $i * 36; $py = 300
    $g.FillEllipse((Brush (Color 255 10 8 6)), (P ($px - 14)), (P ($py - 14)), (P 28), (P 28))
    $g.FillEllipse((Brush $pips[$i]), (P ($px - 10)), (P ($py - 10)), (P 20), (P 20))
}

$g.Dispose()
$bmp.Save($out, [Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "Saved $out"
