#Requires -Version 5.1
<#
.SYNOPSIS
    Verifica y prepara una publicación.

.DESCRIPTION
    1. Valida el layout del repositorio.
    2. Verifica que VERSION coincida con el changelog.
    3. Escanea secretos.
    4. Regenera el manifiesto.
    5. Ejecuta los tests.
    6. Verifica que el manifiesto coincida con dist/.

.PARAMETER Version
    Versión a publicar. Si se omite, se lee de VERSION.

.PARAMETER SkipTests
    Omite la ejecución de tests. Solo para diagnóstico rápido.
#>

param(
    [string]$Version,
    [switch]$SkipTests
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot

function Fail {
    param([string]$Message)
    Write-Host $Message -ForegroundColor Red
    exit 1
}

# --- Layout ---

foreach ($required in @('dist', 'schema', 'scripts', 'tests', 'templates', 'VERSION', 'CHANGELOG.md', 'RELEASES.md', 'AGENTS.md', 'README.md')) {
    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot $required))) {
        Fail "Falta $required en el repositorio."
    }
}
foreach ($required in @('dist\SKILL.md', 'dist\rules-manifest.json', 'dist\MANIFEST.json', 'dist\REPOSITORY', 'dist\reference\agents.md', 'dist\scripts\ClickUpApi.ps1', 'dist\scripts\ClickUpConfig.ps1', 'dist\scripts\doctor.ps1', 'dist\scripts\ensure-git.ps1', 'dist\scripts\ensure-repo.ps1', 'dist\scripts\check-updates.ps1')) {
    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot $required))) {
        Fail "Falta $required en dist."
    }
}

# --- Versión ---

$versionFile = Join-Path $repoRoot 'VERSION'
$fileVersion = [System.IO.File]::ReadAllText($versionFile, [System.Text.Encoding]::UTF8).Trim()
if (-not $Version) { $Version = $fileVersion }
if ($Version -ne $fileVersion) {
    Fail "VERSION dice $fileVersion y se intenta publicar $Version."
}

$changelog = [System.IO.File]::ReadAllText((Join-Path $repoRoot 'CHANGELOG.md'), [System.Text.Encoding]::UTF8)
if ($changelog -notmatch [regex]::Escape("[$Version]")) {
    Fail "CHANGELOG.md no tiene una entrada para $Version."
}

$releases = [System.IO.File]::ReadAllText((Join-Path $repoRoot 'RELEASES.md'), [System.Text.Encoding]::UTF8)
if ($releases -notmatch ('(?m)^##\s+v' + [regex]::Escape($Version) + '\b')) {
    Fail "RELEASES.md no tiene una sección para v$Version."
}

Write-Host "Versión $Version" -ForegroundColor Green

# --- Secretos ---

& (Join-Path $PSScriptRoot 'scan-secrets.ps1') -Path $repoRoot
if ($LASTEXITCODE -ne 0) { Fail 'Escaneo de secretos con hallazgos.' }

# --- Manifiesto ---

& (Join-Path $PSScriptRoot 'build-manifest.ps1') -Version $Version
if ($LASTEXITCODE -ne 0) { Fail 'No se pudo generar el manifiesto.' }

# --- Tests ---

if (-not $SkipTests) {
    & (Join-Path $repoRoot 'tests\run-tests.ps1')
    if ($LASTEXITCODE -ne 0) { Fail 'Tests con fallos.' }
}

# --- Verificación final del manifiesto ---

$manifest = [System.IO.File]::ReadAllText((Join-Path $repoRoot 'dist\MANIFEST.json'), [System.Text.Encoding]::UTF8) | ConvertFrom-Json
$mismatches = New-Object System.Collections.ArrayList

foreach ($p in $manifest.files.PSObject.Properties) {
    $file = Join-Path (Join-Path $repoRoot 'dist') ($p.Name -replace '/', '\')
    if (-not (Test-Path -LiteralPath $file)) {
        [void]$mismatches.Add("Falta $($p.Name)")
        continue
    }
    $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($hash -ne [string]$p.Value) {
        [void]$mismatches.Add("Hash distinto: $($p.Name)")
    }
}

if ($mismatches.Count -gt 0) {
    $mismatches | ForEach-Object { Write-Host $_ -ForegroundColor Red }
    Fail 'El manifiesto no coincide con dist/.'
}

Write-Host ''
Write-Host "Listo para publicar $Version" -ForegroundColor Green
Write-Host ("Siguiente: git tag v{0} && git push --tags" -f $Version)
