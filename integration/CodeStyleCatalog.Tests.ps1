#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\WhereItRunsRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\FleetLiteralRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\ConstantAliasRules.ps1')
    $script:catalog = (Get-GateCatalogScriptMap)[$script:gateCodeStyleCatalogStep]

    function Write-Fixture([string]$Path, [string[]]$Lines) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
        Set-Content -LiteralPath $Path -Value $Lines
    }

    function Invoke-Catalog([hashtable]$Arguments) {
        $output = pwsh -NoProfile -File $script:catalog @Arguments *>&1
        [pscustomobject]@{ Code = $LASTEXITCODE; Lines = @($output | ForEach-Object { "$_" }) }
    }
    function Get-OutputPath { Join-Path (Join-Path $TestDrive (Get-LowercaseToken)) (Get-LowercaseToken) }
    function Get-ScriptName { "$(Get-LowercaseToken)$script:powerShellScriptExtension" }

    $script:workspace = Join-Path $TestDrive (Get-LowercaseToken)
    $script:repo = Get-UppercaseToken
    $script:folder = Get-LowercaseToken
    $script:script = Get-ScriptName
    Write-Fixture (Join-Path (Join-Path (Join-Path $script:workspace $script:repo) $script:folder) $script:script) @"
if (`$env:COMPUTERNAME -eq '$(Get-UppercaseToken)') { }
"@
    $script:module = "$(Get-LowercaseToken)$script:pythonModuleExtension"
    Write-Fixture (Join-Path (Join-Path (Join-Path $script:workspace $script:repo) $script:folder) $script:module) @"
$(Get-UppercaseToken) = $(Get-LowercaseToken).$(Get-UppercaseToken)
"@

    $script:manifest = Join-Path $TestDrive (Get-LowercaseToken)
    @{
        repos       = @(@{ name = $script:repo; visibility = $script:fleetPublicVisibility; agentGuide = (Get-UppercaseToken) + $script:fleetSeparator + (Get-LowercaseToken) })
        machines    = @(@{ name = Get-UppercaseToken })
        privateUrls = @((Get-LowercaseToken) + $script:fleetSeparator)
    } | ConvertTo-Json | Set-Content -LiteralPath $script:manifest

    $script:csv = Get-OutputPath
    $script:run = Invoke-Catalog @{ WorkspaceRoot = $script:workspace; OutputPath = $script:csv; FleetManifest = $script:manifest }
    $script:rows = @(if (Test-Path -LiteralPath $script:csv) { Import-Csv -LiteralPath $script:csv })

    $script:checkout = Join-Path (Join-Path $TestDrive (Get-LowercaseToken)) (Get-LowercaseToken)
    Write-Fixture (Join-Path $script:checkout (Get-ScriptName)) @"
if (`$env:COMPUTERNAME -eq '$(Get-UppercaseToken)') { }
"@
    Write-Fixture (Join-Path "$script:checkout$(Get-LowercaseToken)" (Get-ScriptName)) @"
if (`$env:USERNAME -eq '$(Get-UppercaseToken)') { }
"@
    $script:named = Get-UppercaseToken
    $script:namedCsv = Get-OutputPath
    $script:namedRun = Invoke-Catalog @{ RepoPath = $script:checkout; Repo = $script:named; Rule = $script:machineBranchRule; OutputPath = $script:namedCsv }
    $script:unnamedCsv = Get-OutputPath
    $script:unnamedRun = Invoke-Catalog @{ RepoPath = $script:checkout; Rule = $script:machineBranchRule; OutputPath = $script:unnamedCsv }
}

Describe 'Get-CodeStyleCatalog.ps1 over a workspace' {
    It 'must-run: the catalog over a workspace exits 0' {
        $script:run.Code | Should -Be 0 -Because ($script:run.Lines -join [Environment]::NewLine)
    }
    It 'must-write: a finding reaches the CSV under its repo, file, line and rule' {
        $path = Join-Path (Join-Path $script:repo $script:folder) $script:script
        @($script:rows | ForEach-Object { '{0}|{1}|{2}|{3}' -f $_.Repo, $_.Path, $_.Line, $_.Rule }) |
            Should -Contain ('{0}|{1}|{2}|{3}' -f $script:repo, $path, 1, $script:machineBranchRule)
    }
    It 'must-write: a constant naming another name reaches the CSV under rule 31' {
        $path = Join-Path (Join-Path $script:repo $script:folder) $script:module
        @($script:rows | ForEach-Object { '{0}|{1}|{2}' -f $_.Path, $_.Rule, $_.Category }) |
            Should -Contain ('{0}|{1}|{2}' -f $path, $script:constantAliasRule, $script:constantAliasCategory)
    }
}

Describe 'Get-CodeStyleCatalog.ps1 -RepoPath, a checkout under another folder name' {
    It 'must-name: rows under the -Repo name a checkout is given' {
        @(Import-Csv -LiteralPath $script:namedCsv).Repo | Should -Be @($script:named) -Because ($script:namedRun.Lines -join [Environment]::NewLine)
    }
    It 'must-name: rows under the folder name when no -Repo is given' {
        @(Import-Csv -LiteralPath $script:unnamedCsv).Repo | Should -Be @((Split-Path -Leaf $script:checkout)) -Because ($script:unnamedRun.Lines -join [Environment]::NewLine)
    }
    It 'control: a sibling folder beside the checkout is not read' {
        @(Import-Csv -LiteralPath $script:unnamedCsv) | Should -HaveCount 1
    }
}

Describe 'Get-CodeStyleCatalog.ps1 -RepoPath, a git checkout' {
    BeforeAll {
        $script:gitCheckout = Join-Path (Join-Path $TestDrive (Get-LowercaseToken)) (Get-LowercaseToken)
        $script:ignoredFolder = Get-LowercaseToken
        $script:keptScript = Get-ScriptName
        Write-Fixture (Join-Path $script:gitCheckout $script:keptScript) @"
if (`$env:COMPUTERNAME -eq '$(Get-UppercaseToken)') { }
"@
        Write-Fixture (Join-Path (Join-Path $script:gitCheckout $script:ignoredFolder) (Get-ScriptName)) @"
if (`$env:COMPUTERNAME -eq '$(Get-UppercaseToken)') { }
"@
        git -C $script:gitCheckout init --quiet
        git -C $script:gitCheckout config core.fsmonitor false
        $excludes = Join-Path $TestDrive (Get-LowercaseToken)
        Write-Fixture $excludes @($script:ignoredFolder)
        git -C $script:gitCheckout config core.excludesFile $excludes
        $script:gitCsv = Get-OutputPath
        $script:gitRun = Invoke-Catalog @{ RepoPath = $script:gitCheckout; Rule = $script:machineBranchRule; OutputPath = $script:gitCsv }
    }
    It 'must read: an untracked file git does not ignore is judged, and a file under an ignored folder is not read' {
        @(Import-Csv -LiteralPath $script:gitCsv).Path | Should -Be @(Join-Path (Split-Path -Leaf $script:gitCheckout) $script:keptScript) -Because ($script:gitRun.Lines -join [Environment]::NewLine)
    }
}

Describe 'Get-CodeStyleCatalog.ps1 refusals and exit codes' {
    It 'must-fail: rule 29 with an absent fleet manifest' {
        $absent = Get-OutputPath
        $result = Invoke-Catalog @{ WorkspaceRoot = $script:workspace; Rule = $script:fleetLiteralRule; OutputPath = (Get-OutputPath); FleetManifest = $absent }
        @($result.Code, [bool]@($result.Lines -like "*$($script:fleetManifestAbsent -f $absent)*").Count) | Should -Be @(1, $true) -Because ($result.Lines -join [Environment]::NewLine)
    }
    It 'must-fail: -Only naming a rule with a finding exits 1' {
        (Invoke-Catalog @{ RepoPath = $script:checkout; Only = $script:machineBranchRule; OutputPath = (Get-OutputPath) }).Code | Should -Be 1
    }
    It 'control: -Only naming a rule with no finding exits 0' {
        (Invoke-Catalog @{ RepoPath = $script:checkout; Only = $script:testDataRule; OutputPath = (Get-OutputPath) }).Code | Should -Be 0
    }
}
