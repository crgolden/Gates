#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommon.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateIsolation.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePesterSuites.ps1')
    $script:suiteName = (Get-LowercaseToken) + $script:pesterSuiteSuffix
    $script:title = "$(Get-LowercaseToken) <_>"
    $script:firstRow, $script:secondRow = (Get-LowercaseToken), (Get-LowercaseToken)
    $script:rows = @($script:firstRow, $script:secondRow)
    Set-Content -LiteralPath (Join-Path $TestDrive $script:suiteName) -Value @"
Describe '$(Get-LowercaseToken)' {
    It '$($script:title)' -ForEach @('$($script:firstRow)', '$($script:secondRow)') {
        `$_ | Should -Not -BeNullOrEmpty
    }
    It '$(Get-LowercaseToken)' {
        throw [InvalidOperationException]::new()
    }
}
"@
    function Invoke-Probe([string]$Title) {
        $null, $arguments = Get-ManifestPesterCommand -Pester @{ Paths = @($script:suiteName) } -Tokens @{ $script:repoToken = $TestDrive } -Only $Title -OnlyFile $script:suiteName
        $output = & pwsh @arguments *>&1
        [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($output | ForEach-Object { "$_" }) }
    }
}

Describe 'a Pester probe of a data-driven It through the command the library builds' {
    It 'must-run: every row of the It named, and no other test of its file' {
        $result = Invoke-Probe -Title $script:title
        $pattern = $script:pesterProbePassedLine -f '*', $script:rows.Count, '*'
        $passed, $more = @($result.Output | Where-Object { $_ -like $pattern })
        $result.ExitCode | Should -Be $script:commandSucceeded
        $more | Should -BeNullOrEmpty
        $passed | Should -BeLike $pattern
    }
    It 'control: a title naming no It fails without running a test' {
        $missing = Get-LowercaseToken
        $result = Invoke-Probe -Title $missing
        $pattern = $script:pesterNoDefinitionLine -f '*', $missing, '*'
        $refused, $more = @($result.Output | Where-Object { $_ -like $pattern })
        $result.ExitCode | Should -Not -Be $script:commandSucceeded
        $more | Should -BeNullOrEmpty
        $refused | Should -BeLike $pattern
    }
}
