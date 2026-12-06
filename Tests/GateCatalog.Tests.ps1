#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-SourceFile { "$(Get-Word)/$(Get-Name)$($script:csharpSourceExtension)" }
    function Get-Changed([string]$Path, [string]$Kind = $script:gateInputChanged) { $script:gateChangedInputFormat -f $Path, $Kind }
    function Get-Owed([string[]]$Changed, [string]$Reason = $script:gateInputsChangedReason) {
        @{ decision = $script:gateOwedDecision; reason = $Reason; changedInputs = $Changed }
    }
    function Get-CodeStyleOwed([string]$Name, [string]$Changed) {
        if ($Name -eq $script:codeStyle) { Get-Owed -Changed @(Get-Changed -Path $Changed) }
    }
    function Get-CatalogRow {
        [pscustomobject]@{ Path = (Get-SourceFile); Line = (Get-GeneratedNumber); Category = (Get-Word); Disposition = (Get-Word); Snippet = (Get-Word) }
    }
    function Format-CatalogRow($Row) { $script:catalogRowLineFormat -f $Row.Path, $Row.Line, $Row.Category, $Row.Disposition, $Row.Snippet }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { $script:GateStubBoundParameters = $PSBoundParameters }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Test-StepCarried([string]$name) { $false }
    function Test-ProbedStep([string]$name) { $false }
    function Test-ProbeStepSkipped([string]$name) { -not (Test-ProbedStep $name) }
    function Get-StepCarryDecision([string]$name) { $script:gateCarryDecisions[$name] }
    function Enter-AlwaysStep([string]$name) { }
    $script:outputFolder = Join-Path $TestDrive (Get-Word)
    function Get-GateOutputDirectory([string]$repo) { $script:outputFolder }
    $script:library = Join-Path $TestDrive (Get-Word)
    function Get-GateCatalogScriptMap {
        $map = [ordered]@{}
        foreach ($step in $script:gateCatalogSteps) { $map[$step] = Join-Path $script:library "$(Get-Name)$($script:powerShellScriptExtension)" }
        $map
    }
    function Invoke-OriginCurrencyStep { }
    function Invoke-DependencyOrderStep { }
    function Register-CatalogOutput([object[]]$Rows = @(), [bool]$Written = $true) {
        $script:catalogRows = $Rows
        $script:catalogWritten = $Written
        $script:pathsWritten = $null
        Mock Invoke-GateScriptToLog { 0 }
        Mock Test-GateFile { $script:catalogWritten }
        Mock Remove-GateFile { }
        Mock Read-GateCsv { $script:catalogRows }
        Mock Write-GateFileLine { $script:pathsWritten = $Lines }
    }
    $script:codeStyle = $script:gateCodeStyleCatalogStep
}

Describe 'Loading GateCatalog.ps1' {
    BeforeEach {
        $script:plantedCatalog = Join-Path $script:library "$(Get-Name)$($script:powerShellScriptExtension)"
        Mock Read-GateFileText { "`$$(Get-Word) = $(Get-GeneratedNumber)" }
        Mock Test-GateFile { $false }
        function Get-GateCatalogScriptMap { [ordered]@{ (Get-Name) = $script:plantedCatalog } }
    }

    It 'must not change a LibraryRoot the gate that loads it holds' {
        $LibraryRoot = Join-Path $TestDrive (Get-Word)
        $held = $LibraryRoot
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
        $LibraryRoot | Should -BeExactly $held
    }

    It 'control: still records the files each catalog script reaches' {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
        @($script:gateCatalogToolFiles.Values | ForEach-Object { $_ }).Count | Should -Be 1
    }
}

Describe 'Invoke-GateLibraryStep' {
    BeforeEach {
        $script:gateLibraryRoot = $script:library
        $script:gateRepoName = Get-Name
        $script:gateRepoPath = Join-Path $TestDrive $script:gateRepoName
        $script:gateProbeSteps = $null
        $script:declared = Get-Name
        $script:gateDeclaredSteps = @($script:declared)
        $script:gateCarryDecisions = @{}
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw $name }
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }

    It 'must-run: origin and dependency order and declare both catalogs, running no catalog' {
        Register-CatalogOutput
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
        Should -Invoke Invoke-DependencyOrderStep -Times 1
        Should -Invoke Invoke-GateScriptToLog -Times 0
        $script:gateDeclaredSteps | Should -Be (@($script:gateOriginStep, $script:gateDependencyOrderStep) + $script:gateCatalogSteps + $script:declared)
    }
    It 'runs only the probed origin step in a probe' {
        Register-CatalogOutput
        $script:gateProbeSteps = @($script:gateOriginStep)
        Mock Test-ProbedStep { $name -eq $script:gateOriginStep }
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
        Should -Invoke Invoke-DependencyOrderStep -Times 0
    }
}

Describe 'Invoke-GateCatalogStep' {
    BeforeEach {
        $script:gateLibraryRoot = $script:library
        $script:gateRepoName = Get-Name
        $script:gateRepoPath = Join-Path $TestDrive $script:gateRepoName
        $script:gateProbeSteps = $null
        $script:gateCarryDecisions = @{}
        $script:failures = 0
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw $name }
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }

    It 'passes both catalogs when they report no row, running neither origin nor dependency order' {
        Register-CatalogOutput
        Invoke-GateCatalogStep
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq $script:catalogNoRows }
        Should -Invoke Invoke-OriginCurrencyStep -Times 0
        Should -Invoke Invoke-DependencyOrderStep -Times 0
    }
    It 'must-fail: a row fails its catalog, printing it, whatever its disposition' {
        $row = Get-CatalogRow
        Register-CatalogOutput -Rows @($row)
        Invoke-GateCatalogStep
        Should -Invoke Write-Row -Times 1 -ParameterFilter { $name -eq $script:codeStyle -and $verdict -eq $script:gateFailVerdict }
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Format-CatalogRow $row) }
    }
    It 'must-continue: a catalog with rows records its FAIL and the next catalog still runs, the gate never stopped' {
        Register-CatalogOutput -Rows @(Get-CatalogRow)
        Invoke-GateCatalogStep
        Should -Invoke Stop-GateRun -Times 0
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gateFailVerdict }
        Should -Invoke Invoke-GateScriptToLog -Times $script:gateCatalogSteps.Count -Exactly
        $script:failures | Should -Be $script:gateCatalogSteps.Count
    }
    It 'must-continue: a catalog that wrote no CSV records its FAIL and the next catalog still runs' {
        Register-CatalogOutput -Written $false
        Invoke-GateCatalogStep
        Should -Invoke Stop-GateRun -Times 0
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gateFailVerdict -and $detail -eq ($script:catalogIncompleteFormat -f 0) }
    }
    It 'must-list: every row of a failing catalog is printed, past any first twenty' {
        $rows = @(1..(Get-GeneratedNumber -Minimum 21 -Maximum 40) | ForEach-Object { Get-CatalogRow })
        Register-CatalogOutput -Rows $rows
        Invoke-GateCatalogStep
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Format-CatalogRow $rows[-1]) }
    }
    It 'must-run: a catalog whose inputs are unchanged since its PASS still runs every time, as the step now running, scanning no file' {
        Register-CatalogOutput
        Mock Test-StepCarried { $true }
        Mock Enter-AlwaysStep { }
        $script:gateCatalogSteps | ForEach-Object { $script:gateCarryDecisions[$_] = @{ decision = $script:gateCarriedDecision } }
        Mock Get-StepCarryDecision { @{ decision = $script:gateCarriedDecision } }
        Invoke-GateCatalogStep
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq $script:catalogRemovedOnly }
        Should -Invoke Enter-AlwaysStep -Times $script:gateCatalogSteps.Count -Exactly
        Should -Invoke Test-StepCarried -Times 0 -Exactly
        Should -Invoke Invoke-GateScriptToLog -Times 0
    }
    It 'must-pass: a catalog owed only by files changed since its PASS checks just those files' {
        Register-CatalogOutput
        $changed = Get-SourceFile
        Mock Get-StepCarryDecision { Get-CodeStyleOwed -Name $name -Changed $changed }
        Invoke-GateCatalogStep
        $script:pathsWritten | Should -Be @($changed)
        Should -Invoke Write-GateFileLine -Times 1 -Exactly -ParameterFilter { $Path.EndsWith($script:catalogPathsSuffix) }
        Should -Invoke Invoke-GateScriptToLog -Times 1 -Exactly -ParameterFilter { $Arguments -contains $script:catalogPathsParameter }
    }
    It 'control: a catalog with no PASS to build on checks every file' {
        Register-CatalogOutput
        Mock Get-StepCarryDecision { Get-Owed -Changed @(Get-Changed -Path (Get-SourceFile)) -Reason ($script:gateOwnVerdictReasonFormat -f $script:gateFailVerdict) }
        Invoke-GateCatalogStep
        Should -Invoke Invoke-GateScriptToLog -Times 0 -ParameterFilter { $Arguments -contains $script:catalogPathsParameter }
    }
    It 'must-fail: a change to the catalog''s own script checks every file' {
        $ruleCode = "$($script:gateLibraryPrefix)$($script:gateCatalogRuleCode[$script:codeStyle][0])"
        $script:gateCarryDecisions = @{ $script:codeStyle = (Get-Owed -Changed @((Get-Changed -Path (Get-SourceFile)), (Get-Changed -Path $ruleCode))) }
        (Get-CatalogScanScope $script:codeStyle).Full | Should -BeTrue
    }
    It 'must-pass: a change to a helper outside the code-style rule code scans only the repo''s changed files' {
        $changed = Get-SourceFile
        $helper = "$($script:gateLibraryPrefix)$(Get-Name)$($script:powerShellScriptExtension)"
        $script:gateCarryDecisions = @{ $script:codeStyle = (Get-Owed -Changed @((Get-Changed -Path $changed), (Get-Changed -Path $helper))) }
        $scope = Get-CatalogScanScope $script:codeStyle
        ($scope.Full, @($scope.Paths)) | Should -Be @($false, $changed)
    }
    It 'control: the same helper change still scans every file for the comment catalog, which declares no rule code' {
        $helper = "$($script:gateLibraryPrefix)$(Get-Name)$($script:powerShellScriptExtension)"
        $script:gateCarryDecisions = @{ $script:gateCommentCatalogStep = (Get-Owed -Changed @((Get-Changed -Path (Get-SourceFile)), (Get-Changed -Path $helper))) }
        (Get-CatalogScanScope $script:gateCommentCatalogStep).Full | Should -BeTrue
    }
    It 'control: a catalog owed only by removed files passes without a scan' {
        Register-CatalogOutput
        Mock Get-StepCarryDecision { Get-Owed -Changed @(Get-Changed -Path (Get-SourceFile) -Kind $script:gateInputRemoved) }
        Invoke-GateCatalogStep
        Should -Invoke Invoke-GateScriptToLog -Times 0
    }
}
