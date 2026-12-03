#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:catalog = Join-Path (Split-Path -Parent $PSScriptRoot) 'CommentAudit\Get-CommentCatalog.ps1'

    function Invoke-Catalog([string[]]$Arguments) {
        $output = pwsh -NoProfile -File $script:catalog @Arguments *>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = (@($output | ForEach-Object { "$_" }) -join "`n") }
    }

    $script:checkout = Join-Path $TestDrive (Get-LowercaseToken)
    $script:script = 'Invoke-{0}.ps1' -f (Get-UppercaseToken)
    New-Item -ItemType Directory -Force -Path $script:checkout | Out-Null
    Set-Content -LiteralPath (Join-Path $script:checkout $script:script) -Value @(
        ('$value = {0}' -f (Get-GeneratedNumber)),
        ('# {0} {1} {2}' -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))
    $script:csv = Join-Path $TestDrive 'whole\rows.csv'
    $script:run = Invoke-Catalog @('-RepoPath', $script:checkout, '-OutputPath', $script:csv)
    $script:rows = @(Import-Csv -LiteralPath $script:csv)
}

Describe 'Get-CommentCatalog.ps1 over a checkout' {
    It 'must-run: the catalog over a checkout exits 0' {
        $script:run.Code | Should -Be 0
    }
    It 'must-write: a comment reaches the CSV under its checkout, file and line' {
        @($script:rows | ForEach-Object { '{0}|{1}|{2}' -f $_.Repo, $_.Path, $_.Line }) |
            Should -Contain ('{0}|{0}\{1}|2' -f (Split-Path -Leaf $script:checkout), $script:script)
    }
}

Describe 'Get-CommentCatalog.ps1 refusals and exit codes' {
    It 'must-fail: -Only naming a category with a row exits 1' {
        (Invoke-Catalog @('-RepoPath', $script:checkout, '-Only', $script:rows[0].Category, '-OutputPath', (Join-Path $TestDrive 'only-fires\rows.csv'))).Code | Should -Be 1
    }
    It 'must-fail: -Only naming no category the catalog reports exits 1' {
        $result = Invoke-Catalog @('-RepoPath', $script:checkout, '-Only', (Get-LowercaseToken), '-OutputPath', (Join-Path $TestDrive 'only-unknown\rows.csv'))
        "$($result.Code) $(Test-Path -LiteralPath (Join-Path $TestDrive 'only-unknown\rows.csv'))" | Should -Be '1 False'
    }
}
