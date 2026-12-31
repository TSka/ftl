# Извлекает иконку из FTLGame.exe (SHDefExtractIcon) и пишет src/icons/favicon.png (PNG 64x64).
# Сборка (build.pl) встраивает её в index.html как base64 data-URI.
# Использование: pwsh src/tools/make_favicon.ps1 <корень-проекта> [путь-к-FTLGame.exe]
param(
  [Parameter(Mandatory=$true)][string]$Proj,
  [string]$Exe = "E:\Games\Steam Games\steamapps\common\FTL Faster Than Light\FTLGame.exe"
)
if (-not (Test-Path $Exe)) { throw "нет файла $Exe" }
Add-Type -AssemblyName System.Drawing
Add-Type -Name Sh -Namespace Native -MemberDefinition @'
  [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
  public static extern int SHDefExtractIcon(string path, int index, uint flags, out IntPtr hiconLarge, out IntPtr hiconSmall, uint size);
  [DllImport("user32.dll")]
  public static extern bool DestroyIcon(IntPtr hIcon);
'@

# иконка 256x256 (индекс 0), затем даунскейл до 64x64
$p = [IntPtr]::Zero; $small = [IntPtr]::Zero
$r = [Native.Sh]::SHDefExtractIcon($Exe, 0, 0, [ref]$p, [ref]$small, 256)
if ($r -ne 0 -or $p -eq [IntPtr]::Zero) { throw "SHDefExtractIcon: код $r" }
$src = [System.Drawing.Icon]::FromHandle($p).ToBitmap()
[Native.Sh]::DestroyIcon($p) | Out-Null

$bmp = New-Object System.Drawing.Bitmap 64, 64
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($src, 0, 0, 64, 64)
$g.Dispose()
$bmp.Save("$Proj\src\icons\favicon.png", [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose(); $src.Dispose()
Write-Host "OK: src\icons\favicon.png (64x64) из $Exe"
