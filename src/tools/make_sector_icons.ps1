# Генерирует цветные кружки секторов (стиль карты FTL): src/icons/sector_<id>.png
# Использование: pwsh src/tools/make_sector_icons.ps1 <корень-проекта>
param([Parameter(Mandatory=$true)][string]$Proj)
Add-Type -AssemblyName System.Drawing

$sectors = (Get-Content "$Proj\src\data\sectors.json" -Raw -Encoding UTF8 | ConvertFrom-Json).sectors
foreach ($s in $sectors) {
  $bmp = New-Object System.Drawing.Bitmap 22, 22
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::Transparent)
  $col = [System.Drawing.ColorTranslator]::FromHtml($s.color)
  # тёмная кайма и блик — как «бусины» на карте FTL; всё внутри холста 22x22
  $dark = [System.Drawing.Color]::FromArgb(255, [Math]::Max(0, [int]($col.R*0.55)), [Math]::Max(0, [int]($col.G*0.55)), [Math]::Max(0, [int]($col.B*0.55)))
  $g.FillEllipse((New-Object System.Drawing.SolidBrush $dark), 1, 1, 20, 20)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush $col), 2, 2, 18, 18)
  $light = [System.Drawing.Color]::FromArgb(120, 255, 255, 255)
  $g.FillEllipse((New-Object System.Drawing.SolidBrush $light), 6, 5, 7, 5)
  $g.Dispose()
  $bmp.Save("$Proj\src\icons\sector_$($s.id).png", [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
Write-Host "OK: кружки для $($sectors.Count) секторов"
