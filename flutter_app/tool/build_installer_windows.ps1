# QUÉ HACE: Empaqueta el bundle Release de Windows en un instalador autónomo NanoAI_Flutter_Setup.exe.
# CÓMO FUNCIONA: Comprime los binarios y assets en un ZIP temporal e invoca csc.exe incrustando el payload y el icono oficial.
# POR QUÉ EXISTE: Genera un único archivo Setup .exe distribuible e instalable con doble clic sin requerir Inno Setup ni NSIS (< 200 líneas).

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$appDir = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $appDir "build\windows\x64\runner\Release"
$iconPath = Join-Path $appDir "windows\runner\resources\app_icon.ico"
$distDir = Join-Path $appDir "dist"
$workDir = Join-Path $appDir "build\installer_tmp"
$payloadZip = Join-Path $workDir "payload.zip"
$outputExe = Join-Path $distDir "NanoAI_Flutter_Setup.exe"

if (-not (Test-Path (Join-Path $releaseDir "nanoai.exe"))) {
  throw "No existe Release compilado en $releaseDir. Ejecuta primero tool\build_windows.ps1"
}

if (Test-Path $workDir) { Remove-Item $workDir -Recurse -Force }
New-Item -ItemType Directory -Path $workDir -Force | Out-Null
New-Item -ItemType Directory -Path $distDir -Force | Out-Null

$stageDir = Join-Path $workDir "stage"
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
Get-ChildItem -Path $releaseDir | Where-Object {
  $_.Name -notin @('nanoai.exe.WebView2', 'nanoai.exp', 'nanoai.lib', 'firebase_core_plugin.lib')
} | ForEach-Object {
  Copy-Item -Path $_.FullName -Destination (Join-Path $stageDir $_.Name) -Recurse -Force
}
Copy-Item -Path $iconPath -Destination (Join-Path $stageDir "app_icon.ico") -Force
$nanortimeExe = [IO.Path]::GetFullPath((Join-Path $appDir "..\..\..\target\release\nanortime.exe"))
if (Test-Path $nanortimeExe) {
  Copy-Item -Path $nanortimeExe -Destination (Join-Path $stageDir "nanortime.exe") -Force
}

[System.IO.Compression.ZipFile]::CreateFromDirectory(
  $stageDir,
  $payloadZip,
  [System.IO.Compression.CompressionLevel]::Optimal,
  $false
)

$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$csEngine = Join-Path $PSScriptRoot "installer\InstallerEngine.cs"
$csSetup = Join-Path $PSScriptRoot "installer\SetupProgram.cs"

& $csc /nologo /optimize+ /platform:x64 /target:winexe `
  "/out:$outputExe" `
  "/win32icon:$iconPath" `
  "/resource:$payloadZip,NanoAI.Payload.zip" `
  /r:System.dll `
  /r:System.Drawing.dll `
  /r:System.Windows.Forms.dll `
  /r:System.IO.Compression.dll `
  /r:System.IO.Compression.FileSystem.dll `
  "$csEngine" "$csSetup"

if ($LASTEXITCODE -ne 0) { throw "Falló csc.exe con código $LASTEXITCODE" }
Remove-Item $workDir -Recurse -Force -ErrorAction SilentlyContinue

$sizeMb = [Math]::Round((Get-Item $outputExe).Length / 1MB, 2)
Write-Host "INSTALADOR CREADO: $outputExe ($sizeMb MB)"
