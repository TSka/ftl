# Проверка страницы: грузит check_lang.html во встроенном браузере (IE-движок) и печатает
# результаты проверок в stdout. Использование:
#   pwsh check_page.ps1 -Lang ru [-Tab modules] [-Direct]
#   -Direct: грузить index.html напрямую вместо check_lang.html (для скриншотов не нужно)
param(
  [Parameter(Mandatory=$true)][string]$Lang,
  [string]$Tab = "",
  [switch]$Direct
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8   # кириллица в stdout без cp866-кракозябр

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)   # src/tools -> корень проекта
$hash = @()
if ($Lang -ne 'en') { $hash += "lang=$Lang" }
if ($Tab)           { $hash += "tab=$Tab" }
$hashStr = ($hash -join '&')
if ($Direct) {
  $file = Join-Path $root 'index.html'
} else {
  $file = Join-Path $root 'src\tools\check_lang.html'
  if ($Lang -ne 'en' -or $Tab) { $file += "?lang=$Lang" + $(if ($Tab) { "&tab=$Tab" }) }
}
$uri = ([System.Uri] $file).AbsoluteUri

$wb = New-Object System.Windows.Forms.WebBrowser
$wb.ScriptErrorsSuppressed = $true
$wb.AllowNavigation = $true
$wb.Navigate($uri)

$deadline = (Get-Date).AddSeconds(25)
while ((Get-Date) -lt $deadline) {
  [System.Windows.Forms.Application]::DoEvents()
  Start-Sleep -Milliseconds 150
  if ($wb.ReadyState -eq 4 -and $wb.Document) {
    $t = $wb.Document.Title
    if ($Direct -or $t -like 'check done*') { break }
  }
}
if (-not $wb.Document) { Write-Output 'FAIL: document is null'; exit 1 }

if ($Direct) {
  Write-Output ("lang=" + $wb.Document.DocumentElement.GetAttribute('lang'))
  Write-Output ("title=" + $wb.Document.Title)
} else {
  Write-Output $wb.Document.GetElementById('out').InnerText
}
