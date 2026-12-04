#Requires -Version 5.1
<#
.SYNOPSIS
    Genera dist/MANIFEST.json a partir del contenido de dist/.

.DESCRIPTION
    El manifiesto declara qué archivos pertenecen al motor, con su hash.
    Nunca se edita a mano. Se ejecuta antes de publicar.
#>

param(
    [string]$DistPath,
    [string]$Version
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not $DistPath) { $DistPath = Join-Path $repoRoot 'dist' }
if (-not $Version) {
    $versionFile = Join-Path $repoRoot 'VERSION'
    if (-not (Test-Path -LiteralPath $versionFile)) { throw 'Falta VERSION.' }
    $Version = [System.IO.File]::ReadAllText($versionFile, [System.Text.Encoding]::UTF8).Trim()
}

if (-not (Test-Path -LiteralPath $DistPath)) { throw "No existe dist: $DistPath" }

$files = [ordered]@{}
$items = Get-ChildItem -LiteralPath $DistPath -Recurse -File | Sort-Object FullName

foreach ($item in $items) {
    $relative = $item.FullName.Substring($DistPath.Length).TrimStart('\', '/') -replace '\\', '/'
    if ($relative -eq 'MANIFEST.json') { continue }
    $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $files[$relative] = $hash
}

$manifest = [ordered]@{
    version   = $Version
    generated = (Get-Date).ToString('o')
    files     = $files
}

$json = $manifest | ConvertTo-Json -Depth 6
$outPath = Join-Path $DistPath 'MANIFEST.json'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($outPath, $json, $utf8)

Write-Host ("Manifiesto: {0} archivos, versión {1}" -f $files.Count, $Version) -ForegroundColor Green
