#Requires -Version 5.1
<#
.SYNOPSIS
    Detecta secretos y datos reales antes de publicar.

.DESCRIPTION
    Busca tokens, claves, contraseñas y identificadores numéricos de ClickUp
    en el repositorio. Falla si encuentra algo.

.PARAMETER Path
    Ruta a escanear. Por defecto, la raíz del repositorio.

.PARAMETER IncludeGit
    Incluye el directorio .git en el escaneo. No recomendado.
#>

param(
    [string]$Path,
    [switch]$IncludeGit
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $Path) { $Path = Split-Path -Parent $PSScriptRoot }

$patterns = @(
    @{ Name = 'Token personal de ClickUp'; Regex = 'pk_\d{5,}_[A-Za-z0-9]{10,}' },
    @{ Name = 'Bearer token';              Regex = '(?i)\bBearer\s+[A-Za-z0-9\-\._~\+/]{20,}' },
    @{ Name = 'client_secret';             Regex = '(?i)client_secret\s*[:=]\s*\S{8,}' },
    @{ Name = 'Clave privada';             Regex = '-----BEGIN [A-Z ]*PRIVATE KEY-----' },
    @{ Name = 'Password literal';          Regex = '(?i)password\s*[:=]\s*[''"][^''"]{6,}[''"]' },
    @{ Name = 'Connection string con credenciales'; Regex = '(?i)(postgres|mysql|mongodb)://[^:\s]+:[^@\s]+@' }
)

$idPattern = '(?i)"(team_id|space_id|folder_id|list_id|field_id|task_id)"\s*:\s*"(\d{6,})"'

$excludeDirs = @('\.git', 'node_modules', 'bin', 'obj')
$files = Get-ChildItem -LiteralPath $Path -Recurse -File -ErrorAction SilentlyContinue | Where-Object {
    $relative = $_.FullName.Substring($Path.Length)
    $skip = $false
    foreach ($d in $excludeDirs) {
        if ($relative -match $d) { $skip = $true; break }
    }
    if ($skip) { return $false }
    if ($_.Length -gt 2MB) { return $false }
    return $true
}

$violations = New-Object System.Collections.ArrayList

foreach ($file in $files) {
    $relative = $file.FullName.Substring($Path.Length).TrimStart('\', '/') -replace '\\', '/'
    $lines = [System.IO.File]::ReadAllLines($file.FullName, [System.Text.Encoding]::UTF8)

    for ($i = 0; $i -lt $lines.Length; $i++) {
        $line = $lines[$i]

        foreach ($p in $patterns) {
            if ($line -match $p.Regex) {
                [void]$violations.Add([pscustomobject]@{
                        File   = $relative
                        Line   = ($i + 1)
                        Rule   = $p.Name
                        Detail = 'Coincidencia detectada'
                    })
            }
        }

        if ($line -match $idPattern) {
            [void]$violations.Add([pscustomobject]@{
                    File   = $relative
                    Line   = ($i + 1)
                    Rule   = 'Identificador real de ClickUp'
                    Detail = ($line.Trim() -replace '\s+', ' ')
                })
        }
    }
}

# Términos prohibidos opcionales, uno por línea
$termsFile = Join-Path $Path 'tests\fixtures\forbidden.txt'
if (Test-Path -LiteralPath $termsFile) {
    $terms = @([System.IO.File]::ReadAllLines($termsFile, [System.Text.Encoding]::UTF8) | Where-Object { $_.Trim() -and -not $_.StartsWith('#') })
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($Path.Length).TrimStart('\', '/') -replace '\\', '/'
        $text = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
        foreach ($term in $terms) {
            if ($text.IndexOf($term.Trim(), [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                [void]$violations.Add([pscustomobject]@{
                        File   = $relative
                        Line   = 0
                        Rule   = 'Término prohibido'
                        Detail = $term.Trim()
                    })
            }
        }
    }
}

if ($violations.Count -eq 0) {
    Write-Host ("Sin hallazgos en {0} archivos." -f $files.Count) -ForegroundColor Green
    exit 0
}

$violations | Format-Table -AutoSize File, Line, Rule, Detail | Out-String -Width 200 | Write-Host
Write-Host ("Hallazgos: {0}. Corregir antes de publicar." -f $violations.Count) -ForegroundColor Red
exit 1
