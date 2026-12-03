#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:catalog = Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\Get-CodeStyleCatalog.ps1'

    function Write-Fixture([string]$Path, [string[]]$Lines) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
        Set-Content -LiteralPath $Path -Value $Lines
    }

    function Invoke-Catalog([string[]]$Arguments) {
        $output = pwsh -NoProfile -File $script:catalog @Arguments *>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Output = (@($output | ForEach-Object { "$_" }) -join "`n") }
    }

    $script:workspace = Join-Path $TestDrive 'workspace'
    $script:repo = Get-UppercaseToken
    $script:script = 'Invoke-{0}.ps1' -f (Get-UppercaseToken)
    Write-Fixture (Join-Path $script:workspace "$script:repo\scripts\$script:script") @("if (`$env:COMPUTERNAME -eq '$(Get-UppercaseToken)') { }")

    $script:manifest = Join-Path $TestDrive 'fleet.json'
    @{
        repos       = @(@{ name = $script:repo; visibility = 'PUBLIC'; agentGuide = "$(Get-UppercaseToken)/$script:repo.md" })
        machines    = @(@{ name = Get-UppercaseToken })
        privateUrls = @("https://$(Get-LowercaseToken).example/")
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $script:manifest

    $script:csv = Join-Path $TestDrive 'whole\rows.csv'
    $script:run = Invoke-Catalog @('-WorkspaceRoot', $script:workspace, '-OutputPath', $script:csv, '-FleetManifest', $script:manifest)
    $script:rows = @(Import-Csv -LiteralPath $script:csv)

    $script:checkouts = Join-Path $TestDrive 'checkouts'
    $script:checkout = Join-Path $script:checkouts (Get-LowercaseToken)
    Write-Fixture (Join-Path $script:checkout "$(Get-LowercaseToken).ps1") @("if (`$env:COMPUTERNAME -eq '$(Get-UppercaseToken)') { }")
    Write-Fixture (Join-Path "$script:checkout$(Get-LowercaseToken)" "$(Get-LowercaseToken).ps1") @("if (`$env:USERNAME -eq '$(Get-UppercaseToken)') { }")
    $script:named = Get-UppercaseToken
    $script:namedCsv = Join-Path $TestDrive 'named\rows.csv'
    Invoke-Catalog @('-RepoPath', $script:checkout, '-Repo', $script:named, '-Rule', '28', '-OutputPath', $script:namedCsv) | Out-Null
    $script:unnamedCsv = Join-Path $TestDrive 'unnamed\rows.csv'
    Invoke-Catalog @('-RepoPath', $script:checkout, '-Rule', '28', '-OutputPath', $script:unnamedCsv) | Out-Null
}

Describe 'Get-CodeStyleCatalog.ps1 over a workspace' {
    It 'must-run: the catalog over a workspace exits 0' {
        $script:run.Code | Should -Be 0
    }
    It 'must-write: a finding reaches the CSV under its repo, file, line and rule' {
        @($script:rows | ForEach-Object { '{0}|{1}|{2}|{3}' -f $_.Repo, $_.Path, $_.Line, $_.Rule }) |
            Should -Contain ('{0}|{0}\scripts\{1}|1|28' -f $script:repo, $script:script)
    }
}

Describe 'Get-CodeStyleCatalog.ps1 -RepoPath, a checkout under another folder name' {
    It 'must-name: rows under the -Repo name a checkout is given' {
        @(Import-Csv -LiteralPath $script:namedCsv).Repo | Should -Be @($script:named)
    }
    It 'must-name: rows under the folder name when no -Repo is given' {
        @(Import-Csv -LiteralPath $script:unnamedCsv).Repo | Should -Be @((Split-Path -Leaf $script:checkout))
    }
    It 'control: a sibling folder beside the checkout is not read' {
        @(Import-Csv -LiteralPath $script:unnamedCsv) | Should -HaveCount 1
    }
}

Describe 'Get-CodeStyleCatalog.ps1 refusals and exit codes' {
    It 'must-fail: rule 29 with an absent fleet manifest' {
        $absent = Join-Path $TestDrive "$(Get-LowercaseToken).json"
        $result = Invoke-Catalog @('-WorkspaceRoot', $script:workspace, '-Rule', '29', '-OutputPath', (Join-Path $TestDrive 'absent\rows.csv'), '-FleetManifest', $absent)
        "$($result.Code) $($result.Output -match 'absent')" | Should -Be '1 True'
    }
    It 'must-fail: -Only naming a rule with a finding exits 1' {
        (Invoke-Catalog @('-RepoPath', $script:checkout, '-Only', '28', '-OutputPath', (Join-Path $TestDrive 'only-fires\rows.csv'))).Code | Should -Be 1
    }
    It 'control: -Only naming a rule with no finding exits 0' {
        (Invoke-Catalog @('-RepoPath', $script:checkout, '-Only', '22', '-OutputPath', (Join-Path $TestDrive 'only-clean\rows.csv'))).Code | Should -Be 0
    }
}
