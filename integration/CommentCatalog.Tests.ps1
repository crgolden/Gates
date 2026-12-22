#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    $script:catalog = (Get-GateCatalogScriptMap)[$script:gateCommentCatalogStep]

    function Invoke-Catalog([hashtable]$Arguments) {
        $output = pwsh -NoProfile -File $script:catalog @Arguments *>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = (@($output | ForEach-Object { "$_" }) -join [Environment]::NewLine) }
    }
    function Get-OutputPath { Join-Path (Join-Path $TestDrive (Get-LowercaseToken)) (Get-LowercaseToken) }

    $script:checkout = Join-Path $TestDrive (Get-LowercaseToken)
    $script:script = "$(Get-LowercaseToken)$script:powerShellScriptExtension"
    $script:comment = Get-LowercaseToken
    $script:file = Join-Path $script:checkout $script:script
    New-Item -ItemType Directory -Force -Path $script:checkout | Out-Null
    Set-Content -LiteralPath $script:file -Value @(
        "`$$(Get-LowercaseToken) = $(Get-GeneratedNumber)",
        "# $script:comment $(Get-LowercaseToken) $(Get-LowercaseToken)")
    $script:csv = Get-OutputPath
    $script:run = Invoke-Catalog @{ RepoPath = $script:checkout; OutputPath = $script:csv }
    $script:rows = @(Import-Csv -LiteralPath $script:csv)
}

Describe 'Get-CommentCatalog.ps1 over a checkout' {
    It 'must-run: the catalog over a checkout exits 0' {
        $script:run.Code | Should -Be $script:commandSucceeded
    }
    It 'must-write: a comment reaches the CSV under its checkout, file and line' {
        $repo = Split-Path -Leaf $script:checkout
        $line = (Select-String -LiteralPath $script:file -SimpleMatch $script:comment).LineNumber
        @($script:rows | ForEach-Object { '{0}|{1}|{2}' -f $_.Repo, $_.Path, $_.Line }) |
            Should -Contain ('{0}|{1}|{2}' -f $repo, (Join-Path $repo $script:script), $line)
    }
}

Describe 'Get-CommentCatalog.ps1 refusals and exit codes' {
    It 'must-fail: -Only naming a category with a row exits 1' {
        $row, $null = $script:rows
        (Invoke-Catalog @{ RepoPath = $script:checkout; Only = $row.Category; OutputPath = (Get-OutputPath) }).Code | Should -Be $script:commandFailed
    }
    It 'must-fail: -Only naming no category the catalog reports exits 1' {
        $output = Get-OutputPath
        (Invoke-Catalog @{ RepoPath = $script:checkout; Only = (Get-LowercaseToken); OutputPath = $output }).Code | Should -Be $script:commandFailed
        Test-Path -LiteralPath $output | Should -BeFalse
    }
}
