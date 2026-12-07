# QUÉ HACE: Compila el ejecutable nativo de escritorio nanoai.exe en modo Release para Windows x64.
# CÓMO FUNCIONA: Ejecuta flutter build windows --release usando Directory.Build.targets y NuGet configurados en windows/CMakeLists.txt.
# POR QUÉ EXISTE: Permite recompilar Nano Flutter en Windows con un solo comando sin errores de MAX_PATH.

$ErrorActionPreference = "Stop"
$appDir = Split-Path -Parent $PSScriptRoot
Set-Location $appDir
flutter build windows --release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Compilación lista en: $appDir\build\windows\x64\runner\Release\nanoai.exe"
