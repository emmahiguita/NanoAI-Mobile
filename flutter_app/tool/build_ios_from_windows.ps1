[CmdletBinding()]
param(
    [string]$Repository = 'emmahiguita/NanoAI-Mobile',
    [string]$Ref = 'codex/ios-parity-20261207',
    [int]$RunTimeoutMinutes = 90,
    [int]$DiscoveryTimeoutSeconds = 180,
    [string]$OutputRoot = (Join-Path $env:USERPROFILE 'Downloads\NanoAI-iOS')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-Gh {
    # Ejecuta GitHub CLI y convierte fallos en un error claro para detener el flujo.
    param([Parameter(Mandatory)][string[]]$Arguments)
    $result = & gh @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "Falló gh $($Arguments -join ' '):`n$($result -join [Environment]::NewLine)"
    }
    return ($result -join [Environment]::NewLine)
}

function Get-WorkflowRuns {
    # Consulta ejecuciones manuales recientes de la rama para reconocer el despacho recién iniciado.
    param([Parameter(Mandatory)][string]$Branch)
    $raw = Invoke-Gh -Arguments @(
        'run', 'list', '--repo', $Repository, '--workflow', 'build_ios.yml',
        '--branch', $Branch, '--event', 'workflow_dispatch', '--limit', '10',
        '--json', 'databaseId,createdAt,status,conclusion'
    )
    return @($raw | ConvertFrom-Json)
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'Falta GitHub CLI (gh). Instálalo desde https://cli.github.com/.'
}

$auth = & gh auth status 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "La sesión local de GitHub CLI no sirve. Ejecuta una vez: gh auth login -h github.com -p https -w -s workflow`n$($auth -join [Environment]::NewLine)"
}

$before = Get-WorkflowRuns -Branch $Ref
$previousId = if ($before.Count -gt 0) { [long]$before[0].databaseId } else { 0L }
Write-Host "Iniciando compilación iOS de $Repository ($Ref)..."
Invoke-Gh -Arguments @(
    'workflow', 'run', 'build_ios.yml', '--repo', $Repository,
    '--ref', $Ref, '--field', 'delivery=draft-release'
) | Write-Host

$run = $null
$discoveryDeadline = [DateTimeOffset]::UtcNow.AddSeconds($DiscoveryTimeoutSeconds)
while (-not $run -and [DateTimeOffset]::UtcNow -lt $discoveryDeadline) {
    $run = Get-WorkflowRuns -Branch $Ref |
        Where-Object { [long]$_.databaseId -gt $previousId } |
        Select-Object -First 1
    if (-not $run) { Start-Sleep -Seconds 5 }
}
if (-not $run) { throw 'GitHub recibió el despacho, pero no apareció una ejecución nueva dentro del plazo.' }

$runId = [long]$run.databaseId
Write-Host "Compilación iniciada: https://github.com/$Repository/actions/runs/$runId"
$buildDeadline = [DateTimeOffset]::UtcNow.AddMinutes($RunTimeoutMinutes)
do {
    Start-Sleep -Seconds 15
    $state = (Invoke-Gh -Arguments @('run', 'view', "$runId", '--repo', $Repository, '--json', 'status,conclusion')) | ConvertFrom-Json
    Write-Host "Estado: $($state.status)"
} while ($state.status -ne 'completed' -and [DateTimeOffset]::UtcNow -lt $buildDeadline)

if ($state.status -ne 'completed') { throw "La ejecución $runId excedió $RunTimeoutMinutes minutos." }
if ($state.conclusion -ne 'success') { throw "La compilación $runId terminó: $($state.conclusion). Revisa https://github.com/$Repository/actions/runs/$runId" }

$releaseName = "NanoAI iOS unsigned build $runId"
$releaseQuery = '.[] | select(.name == "' + $releaseName + '") | .tag_name'
$tag = $null
$releaseDeadline = [DateTimeOffset]::UtcNow.AddSeconds(120)
while (-not $tag -and [DateTimeOffset]::UtcNow -lt $releaseDeadline) {
    $tag = (Invoke-Gh -Arguments @('api', "repos/$Repository/releases", '--paginate', '--jq', $releaseQuery)).Trim()
    if (-not $tag) { Start-Sleep -Seconds 5 }
}
if (-not $tag) { throw "La compilación terminó, pero no apareció el Draft Release $releaseName." }

$destination = Join-Path $OutputRoot "$runId"
New-Item -ItemType Directory -Path $destination -Force | Out-Null
Invoke-Gh -Arguments @('release', 'download', $tag, '--repo', $Repository, '--pattern', 'NanoAI.ipa', '--dir', $destination) | Write-Host
$ipaPath = Join-Path $destination 'NanoAI.ipa'
if (-not (Test-Path -LiteralPath $ipaPath)) { throw "La descarga terminó sin encontrar $ipaPath." }
Write-Host "IPA compilada (sin firma): $ipaPath"
