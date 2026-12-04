#Requires -Version 5.1
<#
.SYNOPSIS
    Registro de tiempo local y envío por API.

.DESCRIPTION
    El cronómetro nativo de ClickUp es único por usuario: iniciar uno detiene el
    anterior. Por eso el agente nunca lo usa. Registra localmente, por sesión, y
    envía entradas manuales que no modifican el cronómetro.

    Requiere ClickUpConfig.ps1 y ClickUpApi.ps1.
#>

Set-StrictMode -Version Latest

if (-not (Get-Command Get-ClickUpConfigRoot -ErrorAction SilentlyContinue)) {
    . (Join-Path $PSScriptRoot 'ClickUpConfig.ps1')
}
if (-not (Get-Command Get-ClickUpWorkspaceId -ErrorAction SilentlyContinue)) {
    . (Join-Path $PSScriptRoot 'ClickUpApi.ps1')
}

$script:ClickUpPhases = @('planificacion', 'desarrollo', 'pruebas')

function Get-ClickUpTimeRoot {
    $root = Join-Path (Get-ClickUpConfigRoot) 'time'
    if (-not (Test-Path -LiteralPath $root)) {
        New-Item -ItemType Directory -Path $root -Force | Out-Null
    }
    return $root
}

function Get-ClickUpTimeSessionId {
    if ($env:CLICKUP_NOC_SESSION -and $env:CLICKUP_NOC_SESSION.Trim()) {
        $raw = $env:CLICKUP_NOC_SESSION.Trim()
    }
    elseif ($env:OPENCODE_SESSION_ID -and $env:OPENCODE_SESSION_ID.Trim()) {
        $raw = $env:OPENCODE_SESSION_ID.Trim()
    }
    else {
        $raw = 'default'
    }
    return ($raw -replace '[^A-Za-z0-9._-]', '-')
}

function Get-ClickUpTimeStorePath {
    param([string]$SessionId)
    if (-not $SessionId) { $SessionId = Get-ClickUpTimeSessionId }
    return (Join-Path (Get-ClickUpTimeRoot) ($SessionId + '.json'))
}

function Read-ClickUpTimeStore {
    param([string]$SessionId)
    $path = Get-ClickUpTimeStorePath -SessionId $SessionId
    $store = Read-ClickUpJson -Path $path
    if ($null -eq $store) {
        $store = [pscustomobject]@{
            schema_version = 1
            session        = if ($SessionId) { $SessionId } else { Get-ClickUpTimeSessionId }
            agent          = [string]$env:CLICKUP_NOC_AGENT
            entries        = @()
        }
    }
    return $store
}

function Save-ClickUpTimeStore {
    param(
        [Parameter(Mandatory = $true)]$Store,
        [string]$SessionId
    )
    Write-ClickUpJson -Path (Get-ClickUpTimeStorePath -SessionId $SessionId) -Object $Store
}

function Get-ClickUpRunningEntry {
    param([string]$SessionId)
    $store = Read-ClickUpTimeStore -SessionId $SessionId
    foreach ($e in @(Get-Prop $store 'entries' @())) {
        if ((Get-Prop $e 'state' '') -eq 'running') { return $e }
    }
    return $null
}

function Start-ClickUpTimeEntry {
    <#
    .SYNOPSIS
        Abre una entrada local. No toca ClickUp.
    #>
    param(
        [string]$TaskId = $null,
        [string]$WorkId = '',
        [Parameter(Mandatory = $true)]
        [ValidateSet('planificacion', 'desarrollo', 'pruebas')]
        [string]$Phase,
        [string]$Description = '',
        [string]$ListId = $null,
        [string]$SessionId
    )

    $store = Read-ClickUpTimeStore -SessionId $SessionId
    $entries = New-Object System.Collections.ArrayList
    foreach ($e in @(Get-Prop $store 'entries' @())) { [void]$entries.Add($e) }

    foreach ($e in $entries) {
        if ((Get-Prop $e 'state' '') -eq 'running') {
            throw "Ya hay una entrada activa ($($e.phase), tarea $($e.task_id)). Cerrala antes de abrir otra."
        }
    }

    if (-not $WorkId) { $WorkId = if ($TaskId) { $TaskId } else { [guid]::NewGuid().ToString() } }

    $entry = [ordered]@{
        id                = [guid]::NewGuid().ToString()
        work_id           = $WorkId
        task_id           = $TaskId
        list_id           = $ListId
        phase             = $Phase
        description       = $Description
        start             = (Get-Date).ToString('o')
        end               = $null
        state             = 'running'
        pushed_at         = $null
        clickup_entry_id  = $null
    }

    [void]$entries.Add([pscustomobject]$entry)
    $store.entries = @($entries)
    Save-ClickUpTimeStore -Store $store -SessionId $SessionId

    return [pscustomobject]$entry
}

function Stop-ClickUpTimeEntry {
    param(
        [string]$Id,
        [string]$SessionId
    )

    $store = Read-ClickUpTimeStore -SessionId $SessionId
    $found = $null
    foreach ($e in @(Get-Prop $store 'entries' @())) {
        if ((Get-Prop $e 'state' '') -eq 'running') { $found = $e; break }
        if ($Id -and (Get-Prop $e 'id' '') -eq $Id) { $found = $e; break }
    }

    if ($null -eq $found) { throw 'No hay entrada activa para cerrar.' }
    if ($Id -and (Get-Prop $found 'id' '') -ne $Id) { throw "La entrada $Id no está activa." }

    $found.end = (Get-Date).ToString('o')
    $found.state = 'stopped'
    Save-ClickUpTimeStore -Store $store -SessionId $SessionId

    return $found
}

function Get-ClickUpTimeDurationMs {
    param($Entry)
    $start = [DateTimeOffset]::Parse([string](Get-Prop $Entry 'start'), [System.Globalization.CultureInfo]::InvariantCulture)
    $end = [DateTimeOffset]::Parse([string](Get-Prop $Entry 'end'), [System.Globalization.CultureInfo]::InvariantCulture)
    return [int64]($end - $start).TotalMilliseconds
}

function Send-ClickUpTimeEntry {
    <#
    .SYNOPSIS
        Envía una entrada cerrada como entrada manual. No toca el cronómetro.
    .DESCRIPTION
        Idempotente: si ya fue enviada, devuelve la existente sin duplicar.
        Con -DryRun devuelve el payload sin llamar a la API.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [string]$SessionId,
        [switch]$DryRun
    )

    $store = Read-ClickUpTimeStore -SessionId $SessionId
    $entry = $null
    foreach ($e in @(Get-Prop $store 'entries' @())) {
        if ((Get-Prop $e 'id' '') -eq $Id) { $entry = $e; break }
    }

    if ($null -eq $entry) { throw "No existe la entrada $Id." }
    if ((Get-Prop $entry 'state' '') -eq 'running') { throw 'La entrada sigue activa. Cerrala antes de enviarla.' }
    if ((Get-Prop $entry 'state' '') -eq 'pushed') {
        return [pscustomobject]@{ already = $true; clickup_entry_id = (Get-Prop $entry 'clickup_entry_id') }
    }
    if (-not (Get-Prop $entry 'task_id' '')) {
        throw 'La entrada no tiene tarea asociada. Vinculá la tarea antes de enviarla.'
    }

    $taskId = [string](Get-Prop $entry 'task_id')
    $listId = [string](Get-Prop $entry 'list_id')
    if ($listId) {
        Assert-ClickUpWriteAllowed -ListId $listId -Operation 'time_tracking'
    }

    $start = [DateTimeOffset]::Parse([string](Get-Prop $entry 'start'), [System.Globalization.CultureInfo]::InvariantCulture)
    $end = [DateTimeOffset]::Parse([string](Get-Prop $entry 'end'), [System.Globalization.CultureInfo]::InvariantCulture)
    $duration = [int64]($end - $start).TotalMilliseconds

    $phase = [string](Get-Prop $entry 'phase' '')
    $description = [string](Get-Prop $entry 'description' '')
    if ($phase) { $description = "[$phase] $description".Trim() }

    $payload = [ordered]@{
        tid         = $taskId
        start       = [int64]$start.ToUnixTimeMilliseconds()
        end         = [int64]$end.ToUnixTimeMilliseconds()
        duration    = $duration
        description = $description
        billable    = $false
    }

    if ($DryRun) {
        return [pscustomobject]@{ dry_run = $true; payload = $payload; duration_ms = $duration }
    }

    $teamId = Get-ClickUpWorkspaceId
    $response = Invoke-ClickUpApi -Method POST -Path "team/$teamId/time_entries" -Body $payload

    # La respuesta puede venir como { data: {...} }, { data: [ {...} ] } o { id: ... }.
    $entryId = ''
    $data = Get-Prop $response 'data'
    if ($null -ne $data) {
        $candidate = if ($data -is [array]) { @($data)[0] } else { $data }
        $entryId = [string](Get-Prop $candidate 'id' '')
        if (-not $entryId) {
            $intervals = @(Get-Prop $candidate 'intervals' @())
            if ($intervals.Count -gt 0) { $entryId = [string](Get-Prop $intervals[0] 'id' '') }
        }
    }
    if (-not $entryId) { $entryId = [string](Get-Prop $response 'id' '') }

    $entry.pushed_at = (Get-Date).ToString('o')
    $entry.state = 'pushed'
    $entry.clickup_entry_id = $entryId
    Save-ClickUpTimeStore -Store $store -SessionId $SessionId

    return [pscustomobject]@{
        already           = $false
        clickup_entry_id  = $entryId
        duration_ms       = $duration
    }
}

function Get-ClickUpPendingTimeEntries {
    <#
    .SYNOPSIS
        Entradas cerradas sin enviar, de todas las sesiones.
    #>
    $root = Get-ClickUpTimeRoot
    $pending = New-Object System.Collections.ArrayList

    foreach ($file in @(Get-ChildItem -LiteralPath $root -File -Filter '*.json' -ErrorAction SilentlyContinue)) {
        $store = Read-ClickUpJson -Path $file.FullName
        if ($null -eq $store) { continue }
        $session = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
        foreach ($e in @(Get-Prop $store 'entries' @())) {
            if ((Get-Prop $e 'state' '') -ne 'stopped') { continue }
            $entry = [pscustomobject]@{
                id          = Get-Prop $e 'id' ''
                session     = $session
                task_id     = Get-Prop $e 'task_id' $null
                phase       = Get-Prop $e 'phase' ''
                start       = Get-Prop $e 'start' ''
                end         = Get-Prop $e 'end' ''
                duration_ms = (Get-ClickUpTimeDurationMs -Entry $e)
                description = Get-Prop $e 'description' ''
            }
            [void]$pending.Add($entry)
        }
    }

    return $pending
}

function Get-ClickUpNativeTimer {
    <#
    .SYNOPSIS
        Lee el cronómetro nativo. Solo lectura: nunca lo inicia ni lo detiene.
    #>
    try {
        $teamId = Get-ClickUpWorkspaceId
        $response = Invoke-ClickUpApi -Method GET -Path "team/$teamId/time_entries/current"
        $data = Get-Prop $response 'data'
        if ($null -eq $data) { return $null }
        return $data
    }
    catch {
        return $null
    }
}

function Test-ClickUpNativeTimerConflict {
    <#
    .SYNOPSIS
        Verdadero si hay un cronómetro nativo activo sobre la misma tarea.
    #>
    param([Parameter(Mandatory = $true)][string]$TaskId)
    $timer = Get-ClickUpNativeTimer
    if ($null -eq $timer) { return $false }
    $timerTask = [string](Get-Prop $timer 'task' '' )
    if (-not $timerTask) {
        $task = Get-Prop $timer 'task'
        $timerTask = [string](Get-Prop $task 'id' '')
    }
    return ($timerTask -eq $TaskId)
}
