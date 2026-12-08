#Requires -Version 5.1
<#
.SYNOPSIS
    Compuerta de escritura previa, independiente del canal.

.DESCRIPTION
    Consulta profile.json, grants.json y state.json. No escribe ni modifica la
    configuración. Con -Json devuelve un contrato estable para cualquier cliente.
    Solo usa red cuando se pide resolver la lista desde una tarea (-TaskId con
    -ResolveTaskList).

    Códigos de salida: 0 permitido, 1 denegado, 2 error de entorno o de entrada.

.PARAMETER TargetId
    Identificador del destino: lista o documento. Acepta varios.

.PARAMETER TaskId
    Identificador de tarea. Requiere -ResolveTaskList.

.PARAMETER ResolveTaskList
    Resuelve la lista de cada tarea con GET task/{id}. Hace una llamada por tarea.

.PARAMETER Json
    Emite el resultado como JSON. Sin este modificador, texto para humanos.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File check-write.ps1 -TargetId 123 -Operation crear -Json

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File check-write.ps1 -TaskId 9abc -ResolveTaskList -Operation actualizar -Json
#>
[CmdletBinding()]
param(
    [string[]]$TargetId = @(),
    [string[]]$TaskId = @(),
    [ValidateSet('list', 'doc')][string]$TargetType = 'list',
    [Parameter(Mandatory = $true)]
    [ValidateSet('crear', 'actualizar', 'cerrar', 'comentar', 'time_tracking', 'documentar', 'archivar', 'eliminar')]
    [string]$Operation,
    [switch]$ConfirmDestructive,
    [switch]$ResolveTaskList,
    [switch]$Json
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Get-Command Get-ClickUpWriteDecision -ErrorAction SilentlyContinue)) {
    . (Join-Path $PSScriptRoot 'ClickUpConfig.ps1')
}

function Get-OkText {
    param([bool]$Allowed)
    if ($Allowed) { return 'PERMITIDO' }
    return 'DENEGADO'
}

function Write-GateOutput {
    param(
        [bool]$Ok,
        [object[]]$Results,
        [string]$Summary
    )

    if ($Json) {
        $payload = [ordered]@{
            ok                  = $Ok
            operation           = $Operation
            target_type         = $TargetType
            confirm_destructive = [bool]$ConfirmDestructive
            results             = @($Results)
            summary             = $Summary
        }
        Write-Output ($payload | ConvertTo-Json -Depth 6)
        return
    }

    foreach ($r in $Results) {
        Write-Output ("{0}  {1}  {2}  {3}" -f (Get-OkText $r.allowed), $Operation, $r.target, $r.message)
    }
    Write-Output $Summary
}

$targets = @($TargetId | Where-Object { $_ })
$tasks = @($TaskId | Where-Object { $_ })

$invalid = $null
if ($targets.Count -eq 0 -and $tasks.Count -eq 0) {
    $invalid = 'Falta el destino: usá -TargetId o -TaskId.'
}
elseif ($targets.Count -gt 0 -and $tasks.Count -gt 0) {
    $invalid = 'Usá -TargetId o -TaskId, no los dos.'
}
elseif ($tasks.Count -gt 0 -and -not $ResolveTaskList) {
    $invalid = 'Con -TaskId hace falta -ResolveTaskList.'
}
elseif ($tasks.Count -gt 0 -and $TargetType -eq 'doc') {
    $invalid = 'Una tarea resuelve a lista: -TaskId no admite -TargetType doc.'
}

if ($invalid) {
    Write-GateOutput -Ok $false -Results @() -Summary $invalid
    exit 2
}

$resolved = New-Object System.Collections.ArrayList
$environmentError = $false

foreach ($target in $targets) {
    [void]$resolved.Add([pscustomobject]@{
            list  = [string]$target
            origin = 'target'
            error = ''
        })
}

foreach ($task in $tasks) {
    if (-not (Get-Command Invoke-ClickUpApi -ErrorAction SilentlyContinue)) {
        . (Join-Path $PSScriptRoot 'ClickUpApi.ps1')
    }
    try {
        $taskObject = Invoke-ClickUpApi -Method 'GET' -Path ("task/{0}" -f $task)
        $listId = [string]$taskObject.list.id
        if (-not $listId) { throw 'La tarea no devolvió una lista.' }
        [void]$resolved.Add([pscustomobject]@{
                list  = $listId
                origin = ('task:' + [string]$task)
                error = ''
            })
    }
    catch {
        $environmentError = $true
        [void]$resolved.Add([pscustomobject]@{
                list  = ('task:' + [string]$task)
                origin = ('task:' + [string]$task)
                error = $_.Exception.Message
            })
    }
}

$results = New-Object System.Collections.ArrayList
foreach ($item in $resolved) {
    if ($item.error) {
        [void]$results.Add([pscustomobject][ordered]@{
                target    = $item.list
                origin    = $item.origin
                allowed   = $false
                code      = 'RESOLVE_FAILED'
                scope     = ''
                grant_id  = ''
                expires   = ''
                message   = $item.error
            })
        continue
    }

    $decision = Get-ClickUpWriteDecision -TargetId $item.list -TargetType $TargetType -Operation $Operation -ConfirmDestructive:$ConfirmDestructive
    [void]$results.Add([pscustomobject][ordered]@{
            target    = $decision.target
            origin    = $item.origin
            allowed   = $decision.allowed
            code      = $decision.code
            scope     = $decision.scope
            grant_id  = $decision.grant_id
            expires   = $decision.expires
            message   = $decision.message
        })
}

$denied = @($results | Where-Object { -not $_.allowed })
$ok = ($results.Count -gt 0 -and $denied.Count -eq 0)

if ($environmentError) {
    $summary = 'Error de entorno al resolver el destino. No se escribe.'
}
elseif ($ok) {
    $summary = "Permitido: $Operation sobre $($results.Count) destino(s)."
}
else {
    $summary = "Denegado: $($denied.Count) de $($results.Count) destino(s). No se escribe."
}

Write-GateOutput -Ok $ok -Results @($results) -Summary $summary

if ($environmentError) { exit 2 }
if ($ok) { exit 0 }
exit 1
