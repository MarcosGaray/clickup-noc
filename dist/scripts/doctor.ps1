#Requires -Version 5.1
<#
.SYNOPSIS
    Diagnóstico de clickup-noc.

.DESCRIPTION
    Valida configuración, motor, permisos y jerarquía. Si hay cualquier fallo,
    la skill debe quedar en modo lectura.

.PARAMETER Offline
    Valida solo estructura, sin llamadas de red.

.EXAMPLE
    .\doctor.ps1
    .\doctor.ps1 -Offline
    .\doctor.ps1 -Json
#>

param(
    [switch]$Offline,
    [switch]$Json
)

Set-StrictMode -Version Latest

. (Join-Path $PSScriptRoot 'ClickUpConfig.ps1')
. (Join-Path $PSScriptRoot 'ClickUpApi.ps1')
. (Join-Path $PSScriptRoot 'ClickUpTime.ps1')

$engineRoot = Split-Path -Parent $PSScriptRoot
$script:checks = New-Object System.Collections.ArrayList

function Add-Check {
    param([string]$Name, [string]$Status, [string]$Detail = '')
    [void]$script:checks.Add([pscustomobject]@{ Check = $Name; Status = $Status; Detail = $Detail })
}

function Read-EngineJson {
    param([string]$Name)
    $path = Join-Path $engineRoot $Name
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $raw = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
    return ($raw | ConvertFrom-Json)
}

# --- Configuración ---

$profile = Get-ClickUpProfile
if ($null -eq $profile) {
    Add-Check 'Configuración' 'FAIL' 'No existe profile.json. Ejecutá la entrevista de configuración.'
}
else {
    Add-Check 'Configuración' 'OK' (Get-ClickUpConfigRoot)
}

$shapeErrors = Test-ClickUpProfileShape -Profile $profile
if ($shapeErrors.Count -eq 0) {
    Add-Check 'Perfil' 'OK' 'Forma válida'
}
else {
    Add-Check 'Perfil' 'FAIL' (($shapeErrors | Select-Object -First 3) -join ' | ')
}

$state = Get-ClickUpState
if ($null -eq $state) {
    Add-Check 'Estado' 'FAIL' 'No existe state.json.'
}
elseif (-not (Test-ClickUpSetupComplete)) {
    Add-Check 'Configuración completa' 'WARN' "Paso actual: $(Get-Prop (Get-Prop $state 'setup') 'paso' 'desconocido'). Solo se permite la entrevista."
}
else {
    Add-Check 'Configuración completa' 'OK' 'Entrevista completada'
}

# --- Motor ---

$versionFile = Join-Path $engineRoot 'VERSION'
$installedVersion = ''
if (Test-Path -LiteralPath $versionFile) {
    $installedVersion = [System.IO.File]::ReadAllText($versionFile, [System.Text.Encoding]::UTF8).Trim()
}

$manifest = Read-EngineJson 'MANIFEST.json'
if ($null -eq $manifest) {
    Add-Check 'Manifiesto' 'WARN' 'No existe MANIFEST.json en la instalación.'
}
else {
    $manifestVersion = [string](Get-Prop $manifest 'version' '')
    if ($installedVersion -and $manifestVersion -and $installedVersion -ne $manifestVersion) {
        Add-Check 'Manifiesto' 'FAIL' "VERSION $installedVersion no coincide con el manifiesto $manifestVersion."
    }
    else {
        Add-Check 'Manifiesto' 'OK' "Versión $manifestVersion"
    }
}

$rulesManifest = Read-EngineJson 'rules-manifest.json'
if ($null -eq $rulesManifest) {
    Add-Check 'Reglas' 'FAIL' 'No existe rules-manifest.json.'
}
else {
    $ruleVersion = [string](Get-Prop $rulesManifest 'version' '')
    $acceptedVersion = ''
    $accepted = @()
    if ($null -ne $state) {
        $reglas = Get-Prop $state 'reglas'
        $acceptedVersion = [string](Get-Prop $reglas 'version_manifiesto' '')
        $accepted = @(Get-Prop $reglas 'aceptadas' @())
    }

    if ($acceptedVersion -ne $ruleVersion) {
        Add-Check 'Reglas aceptadas' 'WARN' "Manifiesto $ruleVersion, aceptado $acceptedVersion. Se requiere aceptación antes de escribir."
    }
    else {
        $missing = @()
        foreach ($rule in @(Get-Prop $rulesManifest 'rules' @())) {
            $id = [string](Get-Prop $rule 'id' '')
            if ($id -and ($accepted -notcontains $id)) { $missing += $id }
        }
        if ($missing.Count -gt 0) {
            Add-Check 'Reglas aceptadas' 'WARN' ("Faltan aceptar: " + ($missing -join ', '))
        }
        else {
            Add-Check 'Reglas aceptadas' 'OK' "$($accepted.Count) reglas"
        }
    }
}

# --- Permisos ---

$grantsDoc = Get-ClickUpGrantsDocument
$grantCount = @(Get-Prop $grantsDoc 'grants' @() | Where-Object { (Get-Prop $_ 'estado' '') -eq 'vigente' }).Count
if ($grantCount -eq 0) {
    Add-Check 'Permisos' 'WARN' 'Sin permisos vigentes: la skill solo puede leer.'
}
else {
    Add-Check 'Permisos' 'OK' "$grantCount permisos vigentes"
}

# --- Skills de proyecto ---

function Get-SkillFrontmatter {
    param([string[]]$Lines)
    $map = @{}
    if ($Lines.Length -lt 3) { return $map }
    if ($Lines[0].Trim() -ne '---') { return $map }
    for ($i = 1; $i -lt $Lines.Length; $i++) {
        $line = $Lines[$i].Trim()
        if ($line -eq '---') { break }
        if ($line -match '^([A-Za-z0-9_-]+):\s*(.*)$') {
            $map[$Matches[1]] = $Matches[2].Trim().Trim('"').Trim("'")
        }
    }
    return $map
}

if ($null -ne $profile) {
    foreach ($proyecto in @(Get-Prop $profile 'proyectos' @())) {
        $slug = [string](Get-Prop $proyecto 'slug' '')
        $root = [string](Get-Prop $proyecto 'root' '')
        if (-not $root) { continue }

        if (-not (Test-Path -LiteralPath $root)) {
            Add-Check "Proyecto $slug" 'WARN' "El directorio no existe en esta máquina: $root"
            continue
        }

        $skillsDir = Join-Path $root '.agents\skills'
        if (-not (Test-Path -LiteralPath $skillsDir)) {
            Add-Check "Proyecto $slug" 'OK' 'Sin skill propia: aplica la global'
            continue
        }

        $own = @(Get-ChildItem -LiteralPath $skillsDir -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like 'clickup-noc-*' })
        $foreign = @(Get-ChildItem -LiteralPath $skillsDir -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -like 'clickup*' -and $_.Name -notlike 'clickup-noc*' })

        foreach ($dir in $own) {
            $skillFile = Join-Path $dir.FullName 'SKILL.md'
            if (-not (Test-Path -LiteralPath $skillFile)) {
                Add-Check "Proyecto $slug" 'FAIL' "La carpeta $($dir.Name) no tiene SKILL.md."
                continue
            }

            $lines = [System.IO.File]::ReadAllLines($skillFile, [System.Text.Encoding]::UTF8)
            if ($lines.Length -gt 60) {
                Add-Check "Proyecto $slug" 'FAIL' "$($dir.Name) tiene $($lines.Length) líneas. El máximo es 60: es un fork, no un delta."
                continue
            }

            $front = Get-SkillFrontmatter -Lines $lines
            if ($front['extends'] -ne 'clickup-noc') {
                Add-Check "Proyecto $slug" 'FAIL' "$($dir.Name) no declara extends: clickup-noc."
                continue
            }

            $declared = [string](Get-Prop $proyecto 'skill' '')
            if ($declared -and $declared -ne $dir.Name) {
                Add-Check "Proyecto $slug" 'FAIL' "El perfil declara '$declared' pero la carpeta es '$($dir.Name)'."
                continue
            }

            $requires = [string]$front['requires']
            if ($requires -and $installedVersion) {
                $min = ($requires -replace '^[>=<\s]+', '').Trim()
                try {
                    if ([version]$installedVersion -lt [version]$min) {
                        Add-Check "Proyecto $slug" 'FAIL' "Requiere clickup-noc $requires y está instalado $installedVersion."
                        continue
                    }
                }
                catch {
                    Add-Check "Proyecto $slug" 'WARN' "No se pudo interpretar requires: $requires"
                }
            }

            Add-Check "Proyecto $slug" 'OK' ("Skill propia: {0} ({1} líneas)" -f $dir.Name, $lines.Length)
        }

        if ($own.Count -eq 0 -and $foreign.Count -eq 0) {
            Add-Check "Proyecto $slug" 'OK' 'Sin skill propia: aplica la global'
        }

        foreach ($dir in $foreign) {
            Add-Check "Proyecto $slug" 'WARN' ("Skill de ClickUp sin extends, no se mezcla: {0}" -f $dir.Name)
        }
    }
}

# --- Tiempo ---

try {
    $pending = @(Get-ClickUpPendingTimeEntries)
    if ($pending.Count -gt 0) {
        Add-Check 'Tiempo' 'WARN' ("{0} entradas cerradas sin enviar. Se confirman una por una." -f $pending.Count)
    }
    else {
        Add-Check 'Tiempo' 'OK' 'Sin entradas pendientes'
    }

    $running = Get-ClickUpRunningEntry
    if ($null -ne $running) {
        Add-Check 'Tiempo local' 'WARN' ("Entrada activa: {0} desde {1}" -f (Get-Prop $running 'phase' ''), (Get-Prop $running 'start' ''))
    }
}
catch {
    Add-Check 'Tiempo' 'WARN' $_.Exception.Message
}

# --- Red ---

if ($Offline) {
    Add-Check 'Conexión' 'SKIP' 'Modo sin red'
}
else {
    $tokenPath = Get-ClickUpTokenPath
    $hasToken = ((Test-Path -LiteralPath $tokenPath) -or [bool]$env:CLICKUP_NOC_TOKEN)
    if ($hasToken) {
        Add-Check 'Token' 'OK' 'Presente'
    }
    else {
        Add-Check 'Token' 'WARN' "No hay token en $tokenPath. Solo MCP."
    }

    try {
        $user = Test-ClickUpConnection
        $tz = [string](Get-Prop $user 'timezone' '')
        if ($tz) {
            Add-Check 'Identidad' 'OK' ("{0} <{1}> {2}" -f (Get-Prop $user 'username' ''), (Get-Prop $user 'email' ''), $tz)
        }
        else {
            Add-Check 'Identidad' 'FAIL' 'El usuario no tiene zona horaria definida.'
        }
    }
    catch {
        Add-Check 'Identidad' 'FAIL' $_.Exception.Message
    }

    if ($hasToken) {
        $nativeTimer = Get-ClickUpNativeTimer
        if ($null -ne $nativeTimer) {
            Add-Check 'Cronómetro nativo' 'WARN' 'Activo. El agente no lo inicia ni lo detiene.'
        }
        else {
            Add-Check 'Cronómetro nativo' 'OK' 'Sin cronómetro activo'
        }
    }

    if ($null -ne $profile) {
        $teamId = [string](Get-Prop (Get-Prop $profile 'empresa') 'team_id' '')
        $principal = [string](Get-Prop (Get-Prop $profile 'workspaces') 'principal' '')
        $habilitados = @(Get-Prop (Get-Prop $profile 'workspaces') 'habilitados' @())

        if ($teamId -and ($principal -notin @($teamId)) -and ($habilitados -notcontains $teamId)) {
            Add-Check 'Workspace' 'FAIL' "El workspace $teamId no está habilitado en el perfil."
        }

        if ($teamId) {
            try {
                $teams = Invoke-ClickUpApi -Method GET -Path 'team'
                $ids = @(@($teams.teams) | ForEach-Object { [string](Get-Prop $_ 'id' '') })
                if ($ids -contains $teamId) {
                    Add-Check 'Workspace' 'OK' "team $teamId accesible"
                }
                else {
                    Add-Check 'Workspace' 'FAIL' "team $teamId no aparece en la lista de workspaces accesibles."
                }
            }
            catch {
                Add-Check 'Workspace' 'FAIL' $_.Exception.Message
            }
        }

        foreach ($area in @(Get-Prop $profile 'areas' @())) {
            $areaId = [string](Get-Prop $area 'id' '')
            $areaName = [string](Get-Prop $area 'nombre' $areaId)
            foreach ($listId in @(Get-Prop $area 'list_ids' @())) {
                $listId = [string]$listId
                try {
                    $list = Invoke-ClickUpApi -Method GET -Path "list/$listId"

                    $spaceId = [string](Get-Prop (Get-Prop $list 'space') 'id' '')
                    $declaredSpace = [string](Get-Prop $area 'space_id' '')
                    if ($declaredSpace -and $spaceId -and $declaredSpace -ne $spaceId) {
                        Add-Check "Área $areaName" 'FAIL' "La lista $listId pertenece al space $spaceId, no a $declaredSpace."
                        continue
                    }

                    $folderId = [string](Get-Prop (Get-Prop $list 'folder') 'id' '')
                    $declaredFolders = @(Get-Prop $area 'folder_ids' @())
                    if ($folderId -and $declaredFolders.Count -gt 0 -and ($declaredFolders -notcontains $folderId)) {
                        Add-Check "Área $areaName" 'FAIL' "La lista $listId pertenece a la carpeta $folderId, no declarada."
                        continue
                    }

                    $statusNames = @(@(Get-Prop $list 'statuses' @()) | ForEach-Object { [string](Get-Prop $_ 'status' '') })
                    $badStatus = @()
                    $estados = Get-Prop $area 'estados'
                    if ($null -ne $estados) {
                        foreach ($p in $estados.PSObject.Properties) {
                            $wanted = [string]$p.Value
                            if ($wanted -and ($statusNames -notcontains $wanted)) { $badStatus += $wanted }
                        }
                    }
                    if ($badStatus.Count -gt 0) {
                        Add-Check "Área $areaName" 'FAIL' ("Estados inexistentes en la lista {0}: {1}" -f $listId, ($badStatus -join ', '))
                        continue
                    }

                    $fieldIds = @()
                    $fieldsReadable = $true
                    try {
                        $fieldsResp = Invoke-ClickUpApi -Method GET -Path "list/$listId/field"
                        $fieldIds = @(@(Get-Prop $fieldsResp 'fields' @()) | ForEach-Object { [string](Get-Prop $_ 'id' '') })
                    }
                    catch {
                        $fieldsReadable = $false
                    }

                    $badFields = @()
                    $campos = Get-Prop $area 'campos'
                    if ($fieldsReadable -and $null -ne $campos) {
                        foreach ($p in $campos.PSObject.Properties) {
                            $wanted = [string]$p.Value
                            if ($wanted -and ($fieldIds -notcontains $wanted)) { $badFields += "$($p.Name)=$wanted" }
                        }
                    }
                    elseif (-not $fieldsReadable) {
                        Add-Check "Área $areaName" 'WARN' "No se pudieron leer los campos de la lista $listId."
                    }

                    if ($badFields.Count -gt 0) {
                        Add-Check "Área $areaName" 'FAIL' ("Campos inexistentes en la lista {0}: {1}" -f $listId, ($badFields -join ', '))
                        continue
                    }

                    Add-Check "Área $areaName" 'OK' ("lista {0} · {1} estados · {2} campos" -f $listId, $statusNames.Count, $fieldIds.Count)
                }
                catch {
                    Add-Check "Área $areaName" 'FAIL' "No se pudo leer la lista $($listId): $($_.Exception.Message)"
                }
            }
        }
    }
}

# --- Salida ---

$failures = @($script:checks | Where-Object { $_.Status -eq 'FAIL' })
$warnings = @($script:checks | Where-Object { $_.Status -eq 'WARN' })

if ($Json) {
    [pscustomobject]@{
        ok       = ($failures.Count -eq 0)
        failures = $failures.Count
        warnings = $warnings.Count
        checks   = $script:checks
    } | ConvertTo-Json -Depth 6
}
else {
    $script:checks | Format-Table -AutoSize Check, Status, Detail | Out-String -Width 200
    if ($failures.Count -gt 0) {
        Write-Host ("FALLOS: {0}. La skill queda en modo lectura." -f $failures.Count) -ForegroundColor Red
    }
    elseif ($warnings.Count -gt 0) {
        Write-Host ("Advertencias: {0}." -f $warnings.Count) -ForegroundColor Yellow
    }
    else {
        Write-Host 'Diagnóstico en verde.' -ForegroundColor Green
    }
}

if ($failures.Count -gt 0) { exit 1 }
exit 0
