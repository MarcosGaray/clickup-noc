#Requires -Version 5.1
<#
.SYNOPSIS
    Instala el motor de clickup-noc.

.DESCRIPTION
    Copia dist/ al directorio de instalación y crea la configuración local si
    no existe. Nunca sobrescribe configuración existente.

.PARAMETER TargetDir
    Directorio de instalación del motor.

.PARAMETER Force
    Reinstala el motor aunque ya exista. No toca la configuración.
#>

param(
    [string]$TargetDir = (Join-Path $env:USERPROFILE '.config\opencode\skill\clickup-noc'),
    [string]$AgentName = 'opencode',
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $repoRoot 'dist'
$manifestPath = Join-Path $dist 'MANIFEST.json'

if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw 'Falta dist/MANIFEST.json. Ejecutá scripts\build-manifest.ps1 antes de instalar.'
}

$version = [System.IO.File]::ReadAllText((Join-Path $repoRoot 'VERSION'), [System.Text.Encoding]::UTF8).Trim()

if ((Test-Path -LiteralPath $TargetDir) -and -not $Force) {
    $existing = @(Get-ChildItem -LiteralPath $TargetDir -Force -ErrorAction SilentlyContinue)
    if ($existing.Count -gt 0) {
        throw "Ya hay una instalación en $TargetDir. Usá scripts\update.ps1 para actualizar, o -Force para reinstalar."
    }
}

if (-not (Test-Path -LiteralPath $TargetDir)) {
    New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
}

Copy-Item -Path (Join-Path $dist '*') -Destination $TargetDir -Recurse -Force

. (Join-Path $dist 'scripts\ClickUpConfig.ps1')
$configRoot = New-ClickUpConfig
Set-ClickUpInstallation -AgentName $AgentName -TargetDir $TargetDir -Version $version

Write-Host ''
Write-Host ("Motor instalado: {0}" -f $TargetDir) -ForegroundColor Green
Write-Host ("Versión:         {0}" -f $version)
Write-Host ("Configuración:   {0}" -f $configRoot)
Write-Host ''
Write-Host 'Siguiente paso: pedile a tu agente que ejecute workflows/setup-interview.md.'
Write-Host 'Hasta completar la entrevista, la skill no escribe nada.'
