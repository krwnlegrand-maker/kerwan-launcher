# Génère le fond d'accueil par défaut du launcher public : image 100 % originale (aucun élément de Rockstar Games).
param([string]$Out = (Join-Path $PSScriptRoot 'fond-par-defaut.jpg'))
Add-Type -AssemblyName System.Drawing
$W = 1920; $H = 820; $hz = [int]($H * 0.60)
$bmp = New-Object Drawing.Bitmap $W, $H
$g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
function C($a, $r, $gg, $b) { [Drawing.Color]::FromArgb($a, $r, $gg, $b) }
function Lin($x, $y, $w, $h, $c1, $c2) { New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Rectangle $x, $y, $w, $h), $c1, $c2, 90) }
$rnd = New-Object Random 6

# Ciel : violet nuit -> magenta -> orange à l'horizon
$sky = Lin 0 0 $W $hz (C 255 24 8 52) (C 255 255 128 60)
$cb = New-Object Drawing.Drawing2D.ColorBlend 4
$cb.Colors = @((C 255 20 6 46), (C 255 92 20 110), (C 255 214 52 112), (C 255 255 150 70)); $cb.Positions = @(0, 0.45, 0.78, 1)
$sky.InterpolationColors = $cb; $g.FillRectangle($sky, 0, 0, $W, $hz)
# Étoiles
for ($i = 0; $i -lt 140; $i++) { $x = $rnd.Next($W); $y = $rnd.Next([int]($hz * 0.45)); $s = $rnd.Next(1, 3); $g.FillEllipse((New-Object Drawing.SolidBrush (C ($rnd.Next(60, 200)) 255 230 255)), $x, $y, $s, $s) }
# Soleil rayé
$sx = [int]($W * 0.63); $sr = [int]($H * 0.20); $sy = $hz - [int]($sr * 0.85)
$sun = Lin ($sx - $sr) ($sy - $sr) (2 * $sr) (2 * $sr) (C 255 255 236 140) (C 255 255 70 120)
$g.FillEllipse($sun, $sx - $sr, $sy - $sr, 2 * $sr, 2 * $sr)
for ($k = 0; $k -lt 7; $k++) { $yy = $sy + [int]($sr * 0.15) + $k * [int]($sr * 0.13); $hh = 3 + $k * 2; $g.FillRectangle((New-Object Drawing.SolidBrush (C 255 226 70 110)), $sx - $sr, $yy, 2 * $sr, $hh) }
# Nuages fins
foreach ($c in @(@(0.15, 0.30, 520, 18), @(0.55, 0.22, 640, 14), @(0.78, 0.40, 460, 16), @(0.35, 0.47, 700, 12))) {
    $g.FillEllipse((New-Object Drawing.SolidBrush (C 70 255 170 200)), [int]($W * $c[0]), [int]($H * $c[1]), $c[2], $c[3])
}
# Ville au bord de l'eau (silhouettes et fenêtres néon)
$bx = [int]($W * 0.30)
while ($bx -lt [int]($W * 0.98)) {
    $bw = $rnd.Next(34, 90); $bh = $rnd.Next(60, 230); if ($bx -gt $sx - $sr -and $bx -lt $sx + $sr) { $bh = [int]($bh * 0.6) }
    $g.FillRectangle((New-Object Drawing.SolidBrush (C 255 34 12 58)), $bx, $hz - $bh, $bw, $bh)
    for ($wy = $hz - $bh + 8; $wy -lt $hz - 8; $wy += 12) { for ($wx = $bx + 6; $wx -lt $bx + $bw - 6; $wx += 10) { if ($rnd.Next(10) -lt 3) { $col = @((C 230 255 210 120), (C 230 120 230 255), (C 230 255 110 200))[$rnd.Next(3)]; $g.FillRectangle((New-Object Drawing.SolidBrush $col), $wx, $wy, 4, 5) } } }
    if ($rnd.Next(5) -eq 0) { $g.DrawRectangle((New-Object Drawing.Pen (C 200 255 60 200), 2), $bx, $hz - $bh, $bw, $bh) }
    $bx += $bw + $rnd.Next(2, 14)
}
# Océan + reflet du soleil
$sea = Lin 0 $hz $W ($H - $hz) (C 255 70 22 96) (C 255 14 4 30); $g.FillRectangle($sea, 0, $hz, $W, $H - $hz)
for ($k = 0; $k -lt 26; $k++) { $yy = $hz + 4 + $k * 7; $ww = [int]($sr * 2 * (1 - $k / 30.0)) + $rnd.Next(-30, 30); $g.FillRectangle((New-Object Drawing.SolidBrush (C ([int](200 - $k * 6)) 255 160 90)), $sx - [int]($ww / 2), $yy, $ww, 3) }
# Plage au premier plan
$sand = New-Object Drawing.Drawing2D.GraphicsPath
$sand.AddBezier(0, $H - 120, [int]($W * 0.3), $H - 175, [int]($W * 0.65), $H - 95, $W, $H - 150); $sand.AddLine($W, $H - 150, $W, $H); $sand.AddLine($W, $H, 0, $H); $sand.CloseFigure()
$g.FillPath((New-Object Drawing.SolidBrush (C 255 22 6 30)), $sand)
# Palmiers
function Palm($x, $baseY, $hgt, $lean) {
    $b = New-Object Drawing.SolidBrush (C 255 10 2 16); $p = New-Object Drawing.Pen (C 255 10 2 16), 16
    $p.StartCap = 'Round'; $p.EndCap = 'Round'
    $tx = $x + $lean; $ty = $baseY - $hgt
    $g.DrawBezier($p, $x, $baseY, $x + $lean * 0.1, $baseY - $hgt * 0.5, $x + $lean * 0.7, $ty + $hgt * 0.2, $tx, $ty)
    foreach ($a in @(-170, -140, -110, -70, -40, -10, 20, 200)) {
        $r = [Math]::PI * $a / 180; $len = 150 + ($a % 3) * 10
        $ex = $tx + [Math]::Cos($r) * $len; $ey = $ty + [Math]::Sin($r) * $len * 0.55 + 55
        $mx = $tx + [Math]::Cos($r) * $len * 0.5; $my = $ty + [Math]::Sin($r) * $len * 0.5 - 22
        $fp = New-Object Drawing.Drawing2D.GraphicsPath
        $fp.AddBezier([float]$tx, [float]$ty, [float]$mx, [float]($my - 14), [float]$mx, [float]($my - 6), [float]$ex, [float]$ey)
        $fp.AddBezier([float]$ex, [float]$ey, [float]$mx, [float]($my + 12), [float]$mx, [float]($my + 6), [float]$tx, [float]($ty + 6))
        $g.FillPath($b, $fp)
    }
}
Palm 1660 ($H - 120) 560 -120; Palm 1810 ($H - 130) 430 60; Palm 1530 ($H - 105) 330 -40; Palm 120 ($H - 110) 380 90
# Assombrissement à gauche pour la lisibilité du titre
$vig = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Rectangle 0, 0, ([int]($W * 0.6)), $H), (C 170 8 2 18), (C 0 8 2 18), 0)
$g.FillRectangle($vig, 0, 0, [int]($W * 0.6), $H)
$g.Dispose()
$enc = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object Drawing.Imaging.EncoderParameters 1; $ep.Param[0] = New-Object Drawing.Imaging.EncoderParameter([Drawing.Imaging.Encoder]::Quality, [long]86)
$bmp.Save($Out, $enc, $ep); $bmp.Dispose()
Write-Output $Out
