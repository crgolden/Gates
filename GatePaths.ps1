Set-StrictMode -Version Latest
$script:gateSettingsFile = 'gate-settings.json'
$script:gateDependenciesFile = 'gate-dependencies.json'
$script:codeStyleCatalogName = 'Code-style catalog'
$script:commentCatalogName = 'Comment catalog'
$script:codeStyleCatalogScript = 'CodeStyle\Get-CodeStyleCatalog.ps1'
$script:commentCatalogScript = 'CommentAudit\Get-CommentCatalog.ps1'

function Get-GateSettingsPath {
    return Join-Path $PSScriptRoot $script:gateSettingsFile
}

function Get-GateDependenciesPath {
    return Join-Path $PSScriptRoot $script:gateDependenciesFile
}

function Get-GateCatalogScriptMap {
    return [ordered]@{
        $script:codeStyleCatalogName = Join-Path $PSScriptRoot $script:codeStyleCatalogScript
        $script:commentCatalogName   = Join-Path $PSScriptRoot $script:commentCatalogScript
    }
}
