# Собирает контрольный лист: все PNG из папки иконок в сетку с подписями имён файлов.
# Использование: pwsh make_sheet.ps1 <папка-иконок> <выход.png>
param(
  [Parameter(Mandatory=$true)][string]$IconDir,
  [Parameter(Mandatory=$true)][string]$OutPng
)
Add-Type -AssemblyName System.Drawing

$files = Get-ChildItem -Path $IconDir -Filter *.png | Sort-Object Name
if ($files.Count -eq 0) { Write-Error "нет PNG в $IconDir"; exit 1 }

$cols = 6
$cellW = 260; $cellH = 110
$rows = [Math]::Ceiling($files.Count / $cols)
$bmp = New-Object System.Drawing.Bitmap ($cols * $cellW), ($rows * $cellH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(24,28,38))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas', 10)
$brush = [System.Drawing.Brushes]::Gainsboro

for ($i = 0; $i -lt $files.Count; $i++) {
  $cx = ($i % $cols) * $cellW; $cy = [Math]::Floor($i / $cols) * $cellH
  $g.DrawRectangle([System.Drawing.Pens]::FromArgb(60,60,70), $cx, $cy, $cellW, $cellH) | Out-Null
  $img = [System.Drawing.Image]::FromFile($files[$i].FullName)
  $scale = [Math]::Min(2.4, [Math]::Min(($cellW - 20) / $img.Width, ($cellH - 40) / $img.Height))
  $dw = [int]($img.Width * $scale); $dh = [int]($img.Height * $scale)
  $g.DrawImage($img, $cx + 10, $cy + 26, $dw, $dh)
  $g.DrawString($files[$i].Name, $font, $brush, $cx + 6, $cy + 4)
  $img.Dispose()
}
$g.Dispose()
$bmp.Save($OutPng, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "OK: $OutPng ($($files.Count) иконок, $cols x $rows)"
