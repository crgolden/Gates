Set-StrictMode -Version Latest
function Get-GateSettingsPath {
    return Join-Path $PSScriptRoot 'gate-settings.json'
}

function Get-GateDependenciesPath {
    return Join-Path $PSScriptRoot 'gate-dependencies.json'
}

function Get-GateCatalogScriptMap {
    return [ordered]@{
        'Code-style catalog' = Join-Path $PSScriptRoot 'CodeStyle\Get-CodeStyleCatalog.ps1'
        'Comment catalog'    = Join-Path $PSScriptRoot 'CommentAudit\Get-CommentCatalog.ps1'
    }
}
