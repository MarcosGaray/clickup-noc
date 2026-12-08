#Requires -Version 5.1
<#
.SYNOPSIS
    Actualiza el motor de clickup-noc sin tocar la configuración.

.DESCRIPTION
    Sin -TargetDir actualiza todas las instalaciones registradas en
    state.instalaciones. Con -TargetDir actualiza solo esa.

    Por cada destino:
    1. Compara los archivos instalados contra el manifiesto anterior.
    2. Respalda en _conflicts/ los editados a mano.
    3. Borra los archivos que ya no existen en la versión nueva.
    4. Copia los nuevos.

    Después, una sola vez: migra configuración, compara reglas y diagnostica.
#>

param(
    [string]$TargetDir,
    [string]$SourceDir,
    [switch]$SkipDoctor,
    [switch]$Quiet
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $SourceDir) { $SourceDir = Join-Path $repoRoot 'dist' }

$sourceRemote = ''
try {
    $gitCommand = Get-Command git -ErrorAction SilentlyContinue
    if ($null -ne $gitCommand) {
        $sourceRemote = [string](& $gitCommand.Source -C $repoRoot remote get-url origin 2>$null)
        if ($LASTEXITCODE -ne 0) { $sourceRemote = '' }
    }
}
catch {
    $sourceRemote = ''
}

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

# --- Manifiesto nuevo ---

$newManifestPath = Join-Path $SourceDir 'MANIFEST.json'
if (-not (Test-Path -LiteralPath $newManifestPath)) {
    throw "Falta el manifiesto nuevo en $SourceDir. Ejecutá scripts\build-manifest.ps1."
}

$newManifest = Read-JsonFile $newManifestPath
$newMap = ConvertTo-FileMap $newManifest
$newVersion = [string]$newManifest.version

. (Join-Path $SourceDir 'scripts\ClickUpConfig.ps1')
$configRoot = New-ClickUpConfig
$defaultTarget = Join-Path $env:USERPROFILE '.config\opencode\skill\clickup-noc'

# --- Destinos ---

if ($TargetDir) {
    $targets = @($TargetDir)
}
else {
    $registered = @(Get-ClickUpInstallations | ForEach-Object { [string](Get-Prop $_ 'target_dir' '') } | Where-Object { $_ })
    if ($registered.Count -gt 0) { $targets = $registered }
    else { $targets = @($defaultTarget) }
}

$conflictRoot = Join-Path $configRoot '_conflicts'
if (-not (Test-Path -LiteralPath $conflictRoot)) {
    New-Item -ItemType Directory -Path $conflictRoot -Force | Out-Null
}

$stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
$upgraded = 0
$totalConflicts = New-Object System.Collections.ArrayList
$totalRemoved = New-Object System.Collections.ArrayList

foreach ($target in $targets) {
    $normalized = [System.IO.Path]::GetFullPath($target).TrimEnd('\')
    $oldManifestPath = Join-Path $normalized 'MANIFEST.json'

    if (-not (Test-Path -LiteralPath $oldManifestPath)) {
        if (-not $Quiet) { Write-Warning "Sin instalación en $normalized. Se omite." }
        continue
    }

    $oldManifest = Read-JsonFile $oldManifestPath
    $oldMap = ConvertTo-FileMap $oldManifest
    $oldVersion = [string]$oldManifest.version
    $leaf = Split-Path -Leaf $normalized

    foreach ($rel in $oldMap.Keys) {
        $path = Join-Path $normalized ($rel -replace '/', '\')
        if (-not (Test-Path -LiteralPath $path)) { continue }
        if ((Get-FileHashLower $path) -ne $oldMap[$rel]) {
            $safeName = ($rel -replace '/', '__')
            $backup = Join-Path $conflictRoot ("{0}.{1}.{2}.bak" -f $leaf, $safeName, $stamp)
            Copy-Item -LiteralPath $path -Destination $backup -Force
            [void]$totalConflicts.Add("$leaf/$rel")
        }
    }

    foreach ($rel in $oldMap.Keys) {
        if ($newMap.ContainsKey($rel)) { continue }
        $path = Join-Path $normalized ($rel -replace '/', '\')
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force
            [void]$totalRemoved.Add("$leaf/$rel")
        }
    }

    Copy-Item -Path (Join-Path $SourceDir '*') -Destination $normalized -Recurse -Force
    $upgraded++

    if (-not $Quiet) {
        Write-Host ("{0}: {1} -> {2}" -f $leaf, $oldVersion, $newVersion)
    }
}

if ($upgraded -eq 0) {
    throw 'No se actualizó ninguna instalación. Verificá las rutas registradas.'
}

# --- Migración de configuración (una sola vez) ---

$grantsMigrated = Update-ClickUpGrantsSchema
$stateMigrated = Update-ClickUpStateSchema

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

# --- Estado del motor y registro de destinos ---

$statePath = Join-Path $configRoot 'state.json'
$state = Read-JsonFile $statePath
if ($null -ne $state) {
    $motor = $state.PSObject.Properties['motor']
    if ($null -ne $motor) {
        $motor.Value.version = $newVersion
        $motor.Value | Add-Member -NotePropertyName 'ultimo_chequeo' -NotePropertyValue ((Get-Date).ToString('o')) -Force
        $motor.Value | Add-Member -NotePropertyName 'version_remota' -NotePropertyValue $newVersion -Force
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        $tmp = "$statePath.tmp"
        [System.IO.File]::WriteAllText($tmp, ($state | ConvertTo-Json -Depth 12), $utf8)
        Move-Item -LiteralPath $tmp -Destination $statePath -Force
    }
}

foreach ($target in $targets) {
    $normalized = [System.IO.Path]::GetFullPath($target).TrimEnd('\')
    if (-not (Test-Path -LiteralPath (Join-Path $normalized 'MANIFEST.json'))) { continue }
    if ($normalized -eq [System.IO.Path]::GetFullPath($defaultTarget).TrimEnd('\')) {
        Set-ClickUpInstallation -AgentName 'opencode' -TargetDir $normalized -Version $newVersion -SourceRepo $repoRoot -SourceRemote $sourceRemote
    }
    else {
        Set-ClickUpInstallation -TargetDir $normalized -Version $newVersion -SourceRepo $repoRoot -SourceRemote $sourceRemote
    }
}

# --- Reglas ---

$rulesNewPath = Join-Path $targets[0] 'rules-manifest.json'
$rulesNew = $null
if (Test-Path -LiteralPath $rulesNewPath) { $rulesNew = Read-JsonFile $rulesNewPath }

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
    if ($acceptedVersion -ne [string]$rulesNew.version) { $rulesChanged = $true }
}

# --- Diagnóstico (una sola vez) ---

$doctorCode = 0
if (-not $SkipDoctor) {
    $doctor = Join-Path $targets[0] 'scripts\doctor.ps1'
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
    Write-Host ("Motor:            {0} destinos en {1}" -f $upgraded, $newVersion) -ForegroundColor Green
    if ($totalRemoved.Count -gt 0) { Write-Host ("Archivos retirados: {0}" -f ($totalRemoved -join ', ')) }
    if ($totalConflicts.Count -gt 0) {
        Write-Host ("Editados a mano, respaldados en _conflicts: {0}" -f ($totalConflicts -join ', ')) -ForegroundColor Yellow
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
