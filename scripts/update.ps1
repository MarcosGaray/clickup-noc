#Requires -Version 5.1
<#
.SYNOPSIS
    Actualiza el motor de clickup-noc sin tocar la configuración.

.DESCRIPTION
    1. Compara los archivos instalados contra el manifiesto anterior.
    2. Respalda en _conflicts/ los archivos editados a mano.
    3. Borra los archivos que ya no existen en la versión nueva.
    4. Copia los nuevos.
    5. Migra el perfil de forma aditiva.
    6. Avisa si hay reglas nuevas que requieren aceptación.
    7. Ejecuta el diagnóstico.

    La configuración nunca se lee para escribir, salvo la migración aditiva.
#>

param(
    [string]$TargetDir = (Join-Path $env:USERPROFILE '.config\opencode\skill\clickup-noc'),
    [string]$SourceDir,
    [switch]$SkipDoctor,
    [switch]$Quiet
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $SourceDir) { $SourceDir = Join-Path $repoRoot 'dist' }

function Read-JsonFile {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    return ([System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) | ConvertFrom-Json)
}

function Get-FileHashLower {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function ConvertTo-FileMap {
    param($Manifest)
    $map = @{}
    if ($null -eq $Manifest) { return $map }
    $files = $Manifest.PSObject.Properties['files']
    if ($null -eq $files) { return $map }
    foreach ($p in $files.Value.PSObject.Properties) {
        $map[$p.Name] = [string]$p.Value
    }
    return $map
}

# --- Verificaciones previas ---

$newManifestPath = Join-Path $SourceDir 'MANIFEST.json'
if (-not (Test-Path -LiteralPath $newManifestPath)) {
    throw "Falta el manifiesto nuevo en $SourceDir. Ejecutá scripts\build-manifest.ps1."
}

$oldManifestPath = Join-Path $TargetDir 'MANIFEST.json'
if (-not (Test-Path -LiteralPath $oldManifestPath)) {
    throw "No hay instalación en $TargetDir. Usá scripts\install.ps1."
}

$oldManifest = Read-JsonFile $oldManifestPath
$newManifest = Read-JsonFile $newManifestPath

$oldMap = ConvertTo-FileMap $oldManifest
$newMap = ConvertTo-FileMap $newManifest

$oldVersion = [string]$oldManifest.version
$newVersion = [string]$newManifest.version

if (-not $Quiet) {
    Write-Host ("Actualizando {0} -> {1}" -f $oldVersion, $newVersion)
}

# --- Respaldo de archivos editados a mano ---

. (Join-Path $SourceDir 'scripts\ClickUpConfig.ps1')
$configRoot = Get-ClickUpConfigRoot
$conflictRoot = Join-Path $configRoot '_conflicts'
if (-not (Test-Path -LiteralPath $conflictRoot)) {
    New-Item -ItemType Directory -Path $conflictRoot -Force | Out-Null
}

$stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
$conflicts = New-Object System.Collections.ArrayList

foreach ($rel in $oldMap.Keys) {
    $path = Join-Path $TargetDir ($rel -replace '/', '\')
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $actual = Get-FileHashLower $path
    if ($actual -ne $oldMap[$rel]) {
        $safeName = ($rel -replace '/', '__')
        $backup = Join-Path $conflictRoot ("{0}.{1}.bak" -f $safeName, $stamp)
        Copy-Item -LiteralPath $path -Destination $backup -Force
        [void]$conflicts.Add($rel)
    }
}

# --- Eliminar archivos que ya no existen ---

$removed = New-Object System.Collections.ArrayList
foreach ($rel in $oldMap.Keys) {
    if ($newMap.ContainsKey($rel)) { continue }
    $path = Join-Path $TargetDir ($rel -replace '/', '\')
    if (Test-Path -LiteralPath $path) {
        Remove-Item -LiteralPath $path -Force
        [void]$removed.Add($rel)
    }
}

# --- Copiar el motor nuevo ---

Copy-Item -Path (Join-Path $SourceDir '*') -Destination $TargetDir -Recurse -Force

# --- Migración aditiva del perfil ---

$profilePath = Join-Path $configRoot 'profile.json'
$migrated = @()

if (Test-Path -LiteralPath $profilePath) {
    $profile = Read-JsonFile $profilePath
    $changed = $false

    $defaults = [ordered]@{
        schema_version = 1
        empresa        = [pscustomobject]@{ team_id = ''; nombre = '' }
        workspaces     = [pscustomobject]@{ principal = ''; habilitados = @() }
        canales        = [pscustomobject]@{ mcp = $true; api = $false }
        areas          = @()
        proyectos      = @()
        propuestas     = [pscustomobject]@{ list_id = '' }
    }

    foreach ($key in $defaults.Keys) {
        if ($null -eq $profile.PSObject.Properties[$key]) {
            $profile | Add-Member -NotePropertyName $key -NotePropertyValue $defaults[$key] -Force
            $migrated += $key
            $changed = $true
        }
    }

    if ($changed) {
        $tmp = "$profilePath.tmp"
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($tmp, ($profile | ConvertTo-Json -Depth 12), $utf8)
        Move-Item -LiteralPath $tmp -Destination $profilePath -Force
    }
}

# --- Migración de permisos y estado ---

$grantsMigrated = Update-ClickUpGrantsSchema
$stateMigrated = Update-ClickUpStateSchema

# --- Reglas ---

$rulesNewPath = Join-Path $TargetDir 'rules-manifest.json'
$rulesOld = $null
$rulesNew = $null
if (Test-Path -LiteralPath $rulesNewPath) { $rulesNew = Read-JsonFile $rulesNewPath }

$statePath = Join-Path $configRoot 'state.json'
$state = Read-JsonFile $statePath
$acceptedVersion = ''
if ($null -ne $state) {
    $reglas = $state.PSObject.Properties['reglas']
    if ($null -ne $reglas) {
        $v = $reglas.Value.PSObject.Properties['version_manifiesto']
        if ($null -ne $v) { $acceptedVersion = [string]$v.Value }
    }
}

$rulesChanged = $false
if ($null -ne $rulesNew) {
    $newRulesVersion = [string]$rulesNew.version
    if ($acceptedVersion -ne $newRulesVersion) { $rulesChanged = $true }
}

# --- Actualizar estado del motor (solo versión) ---

if ($null -ne $state) {
    $motor = $state.PSObject.Properties['motor']
    if ($null -ne $motor) {
        $motor.Value.version = $newVersion
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        $tmp = "$statePath.tmp"
        [System.IO.File]::WriteAllText($tmp, ($state | ConvertTo-Json -Depth 12), $utf8)
        Move-Item -LiteralPath $tmp -Destination $statePath -Force
    }
}

# --- Diagnóstico ---

$doctorCode = 0
if (-not $SkipDoctor) {
    $doctor = Join-Path $TargetDir 'scripts\doctor.ps1'
    if (Test-Path -LiteralPath $doctor) {
        $exeName = if ($PSVersionTable.PSEdition -eq 'Core') { 'pwsh.exe' } else { 'powershell.exe' }
        $exe = Join-Path $PSHOME $exeName
        & $exe -NoProfile -ExecutionPolicy Bypass -File $doctor
        $doctorCode = $LASTEXITCODE
    }
}

# --- Resumen ---

if (-not $Quiet) {
    Write-Host ''
    Write-Host ("Motor:          {0} -> {1}" -f $oldVersion, $newVersion) -ForegroundColor Green
    Write-Host ("Archivos nuevos: {0}" -f $newMap.Count)
    if ($removed.Count -gt 0) { Write-Host ("Archivos retirados: {0}" -f ($removed -join ', ')) }
    if ($conflicts.Count -gt 0) {
        Write-Host ("Editados a mano, respaldados en _conflicts: {0}" -f ($conflicts -join ', ')) -ForegroundColor Yellow
    }
    if ($migrated.Count -gt 0) {
        Write-Host ("Perfil migrado (claves agregadas): {0}" -f ($migrated -join ', '))
    }
    else {
        Write-Host 'Perfil: sin cambios.'
    }
    if ($grantsMigrated) { Write-Host 'Permisos migrados a v2 (target_id + target_type).' }
    if ($stateMigrated) { Write-Host 'Estado migrado (entrevista_version + pasos_completados).' }
    if ($rulesChanged) {
        Write-Host 'Reglas nuevas o modificadas: requieren aceptación antes de escribir.' -ForegroundColor Yellow
    }
    if ($doctorCode -ne 0) {
        Write-Host 'Diagnóstico con fallos: la skill queda en modo lectura.' -ForegroundColor Red
    }
    Write-Host ''
}

exit $doctorCode
