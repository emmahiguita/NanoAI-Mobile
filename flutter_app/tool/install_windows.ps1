# QUÉ HACE: Instala NanoAI Flutter (Release x64) en %LOCALAPPDATA%\Programs\NanoAI y crea accesos directos.
# CÓMO FUNCIONA: Copia el bundle compilado fuera de build/, añade icono y crea .lnk en Escritorio y Menú Inicio.
# POR QUÉ EXISTE: Permite usar e instalar NanoAI como aplicación de escritorio independiente en Windows.

$ErrorActionPreference = "Stop"
$appDir = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $appDir "build\windows\x64\runner\Release"
$installDir = Join-Path $env:LOCALAPPDATA "Programs\NanoAI"
$exePath = Join-Path $installDir "nanoai.exe"
$iconPath = Join-Path $appDir "windows\runner\resources\app_icon.ico"

if (-not (Test-Path (Join-Path $releaseDir "nanoai.exe"))) {
  throw "No se encontró nanoai.exe en $releaseDir. Ejecuta primero tool\build_windows.ps1"
}

Stop-Process -Name "nanoai" -Force -ErrorAction SilentlyContinue
Stop-Process -Name "nanortime" -Force -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.CommandLine -like "*NanoAI*" } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2

New-Item -ItemType Directory -Path $installDir -Force | Out-Null
# Preserva nanoai.exe.WebView2 (sesión/caché del usuario) y actualiza solo binarios y data/.
Get-ChildItem -Path $releaseDir | Where-Object { $_.Name -ne 'nanoai.exe.WebView2' } | ForEach-Object {
  $dest = Join-Path $installDir $_.Name
  if ($_.PSIsContainer -and (Test-Path $dest)) {
    Remove-Item $dest -Recurse -Force
  }
  Copy-Item -Path $_.FullName -Destination $dest -Recurse -Force
}
Copy-Item -Path $iconPath -Destination (Join-Path $installDir "app_icon.ico") -Force
$nanortimeExe = [IO.Path]::GetFullPath((Join-Path $appDir "..\..\..\target\release\nanortime.exe"))
if (Test-Path $nanortimeExe) {
  Copy-Item -Path $nanortimeExe -Destination (Join-Path $installDir "nanortime.exe") -Force
}

$wsh = New-Object -ComObject WScript.Shell
$targets = @(
  (Join-Path ([Environment]::GetFolderPath("Desktop")) "NanoAI Flutter.lnk"),
  (Join-Path ([Environment]::GetFolderPath("Programs")) "NanoAI.lnk")
)
foreach ($lnk in $targets) {
  $sc = $wsh.CreateShortcut($lnk)
  $sc.TargetPath = $exePath
  $sc.WorkingDirectory = $installDir
  $sc.IconLocation = (Join-Path $installDir "app_icon.ico") + ",0"
  $sc.Description = "NanoAI Flutter Desktop (Windows x64)"
  $sc.Save()
}

Write-Host "INSTALADO EN: $exePath"
Write-Host "ACCESOS DIRECTOS: $($targets -join '; ')"
