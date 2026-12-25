#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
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
    function Get-Owed([string[]]$Changed, [string]$Reason = $script:gateInputsChangedReason, [switch]$NoPassBaseline) {
        @{ decision = $script:gateOwedDecision; reason = $Reason; changedInputs = $Changed; $script:decisionPassBaselineKey = -not $NoPassBaseline }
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
        $script:pathFiles = [Collections.Generic.List[string]]::new()
        $script:scriptRuns = [Collections.Generic.List[object]]::new()
        Mock Invoke-GateScriptToLog { $script:scriptRuns.Add([string[]]$Arguments); $script:commandSucceeded }
        Mock Test-GateFile { $script:catalogWritten }
        Mock Remove-GateFile { }
        Mock Read-GateCsv { $script:catalogRows }
        Mock Write-GateFileLine { $script:pathFiles.Add($Path); $script:pathsWritten = $Lines }
    }
    $script:codeStyle = $script:gateCodeStyleCatalogStep
    $script:gateCatalogToolFiles = [ordered]@{}
    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }
}

Describe 'Loading GateCatalog.ps1' {
    BeforeAll {
        Mock Read-GateFileText { "`$$(Get-Word) = $(Get-GeneratedNumber)" }
        Mock Test-GateFile { $false }
    }
    BeforeEach {
        $script:plantedCatalog = Join-Path $script:library "$(Get-Name)$($script:powerShellScriptExtension)"
        function Get-GateCatalogScriptMap { [ordered]@{ (Get-Name) = $script:plantedCatalog } }
    }
    AfterAll {
        $script:gateCatalogToolFiles = [ordered]@{}
    }

    It 'must not change a LibraryRoot the gate that loads it holds' {
        $LibraryRoot = Join-Path $TestDrive (Get-Word)
        $held = $LibraryRoot
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
        $LibraryRoot | Should -BeExactly $held
    }

    It 'must-not: loading it, or GateCarry.ps1 whose map it reads, reads no file while a catalog script is mapped' {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
        Should -Not -Invoke Read-GateFileText
        Should -Not -Invoke Test-GateFile
    }
}

Describe 'Get-GateCatalogToolFileMap' {
    BeforeAll {
        Mock Read-GateFileText { "`$$(Get-Word) = $(Get-GeneratedNumber)" }
        Mock Test-GateFile { $false }
    }
    BeforeEach {
        $script:plantedCatalog = Join-Path $script:library "$(Get-Name)$($script:powerShellScriptExtension)"
        $script:gateCatalogToolFiles = $null
        function Get-GateCatalogScriptMap { [ordered]@{ (Get-Name) = $script:plantedCatalog } }
    }
    AfterAll {
        $script:gateCatalogToolFiles = [ordered]@{}
    }
    It 'must-record: the files each catalog script reaches, on first asking' {
        @((Get-GateCatalogToolFileMap).Values | ForEach-Object { $_ }) | Should -Be ([IO.Path]::GetRelativePath((Split-Path -Parent $PSScriptRoot), $script:plantedCatalog).Replace([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar))
    }
    It 'must-keep: a second asking walks no file again' {
        $first = Get-GateCatalogToolFileMap
        Mock Read-GateFileText { throw [InvalidOperationException]::new() }
        Get-GateCatalogToolFileMap | Should -Be $first
    }
    It 'control: a map already held is returned as it is, walking nothing' {
        $held = [ordered]@{ (Get-Name) = @((Get-Word)) }
        $script:gateCatalogToolFiles = $held
        Get-GateCatalogToolFileMap | Should -Be $held
        Should -Not -Invoke Read-GateFileText
    }
}

Describe 'Invoke-GateLibraryStep' {
    BeforeAll {
        Mock Write-Row { }
        Mock Stop-GateRun { throw $name }
        Mock Invoke-OriginCurrencyStep { $script:ran.Add($script:gateOriginStep) }
        Mock Invoke-DependencyOrderStep { $script:ran.Add($script:gateDependencyOrderStep) }
    }
    BeforeEach {
        $script:gateLibraryRoot = $script:library
        $script:gateRepoName = Get-Name
        $script:gateRepoPath = Join-Path $TestDrive $script:gateRepoName
        $script:declared = Get-Name
        $script:gateDeclaredSteps = @($script:declared)
        $script:gateCarryDecisions = @{}
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        $script:ran = [Collections.Generic.List[string]]::new()
    }

    It 'must-run: origin and dependency order and declare both catalogs, running no catalog' {
        Register-CatalogOutput
        Invoke-GateLibraryStep
        $script:ran | Should -Be @($script:gateOriginStep, $script:gateDependencyOrderStep)
        Should -Not -Invoke Invoke-GateScriptToLog
        $script:gateDeclaredSteps | Should -Be (@($script:gateOriginStep, $script:gateDependencyOrderStep) + $script:gateCatalogSteps + $script:declared)
    }
}

Describe 'Invoke-GateCatalogStep' {
    BeforeAll {
        Mock Write-Row { $script:rowNames.Add("$name $verdict") }
        Mock Stop-GateRun { throw $name }
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }
    BeforeEach {
        $script:gateLibraryRoot = $script:library
        $script:gateRepoName = Get-Name
        $script:gateRepoPath = Join-Path $TestDrive $script:gateRepoName
        $script:gateCarryDecisions = @{}
        $script:failures = $null
        $script:rowNames = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
    }

    It 'passes both catalogs when they report no row, running neither origin nor dependency order' {
        Register-CatalogOutput
        Invoke-GateCatalogStep
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq $script:catalogNoRows }
        Should -Not -Invoke Invoke-OriginCurrencyStep
        Should -Not -Invoke Invoke-DependencyOrderStep
    }
    It 'must-fail: a row fails its catalog, printing it, whatever its disposition' {
        $row = Get-CatalogRow
        Register-CatalogOutput -Rows @($row)
        Invoke-GateCatalogStep
        $failed = "$($script:codeStyle) $($script:gateFailVerdict)"
        $script:rowNames | Where-Object { $_ -eq $failed } | Should -Be $failed
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Format-CatalogRow $row) }
    }
    It 'must-continue: a catalog with rows records its FAIL and the next catalog still runs, the gate never stopped' {
        Register-CatalogOutput -Rows @(Get-CatalogRow)
        Invoke-GateCatalogStep
        Should -Not -Invoke Stop-GateRun
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gateFailVerdict }
        Should -Invoke Invoke-GateScriptToLog -Times $script:gateCatalogSteps.Count -Exactly
        $script:failures | Should -Be $script:gateCatalogSteps.Count
    }
    It 'must-continue: a catalog that wrote no CSV records its FAIL and the next catalog still runs' {
        Register-CatalogOutput -Written $false
        Invoke-GateCatalogStep
        Should -Not -Invoke Stop-GateRun
        Should -Invoke Write-Row -Times $script:gateCatalogSteps.Count -Exactly -ParameterFilter { $verdict -eq $script:gateFailVerdict -and $detail -eq ($script:catalogIncompleteFormat -f $script:commandSucceeded) }
    }
    It 'must-list: every row of a failing catalog is printed, its last included' {
        $rows = @([string[]]::new((Get-GeneratedCount)) | ForEach-Object { Get-CatalogRow })
        $script:lastRow = Get-Last $rows
        Register-CatalogOutput -Rows $rows
        Invoke-GateCatalogStep
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Format-CatalogRow $script:lastRow) }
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
        Should -Not -Invoke Test-StepCarried
        Should -Not -Invoke Invoke-GateScriptToLog
    }
    It 'must-pass: a catalog owed only by files changed since its PASS checks just those files' {
        Register-CatalogOutput
        $changed = Get-SourceFile
        Mock Get-StepCarryDecision { Get-CodeStyleOwed -Name $name -Changed $changed }
        Invoke-GateCatalogStep
        $script:pathsWritten | Should -Be @($changed)
        $written, $moreWritten = $script:pathFiles
        $moreWritten | Should -BeNullOrEmpty
        $written.EndsWith($script:catalogPathsSuffix) | Should -BeTrue
        $scoped, $moreScoped = @($script:scriptRuns | Where-Object { $_ -contains $script:catalogPathsParameter })
        $moreScoped | Should -BeNullOrEmpty
        $scoped | Should -Contain $written
    }
    It 'control: a catalog whose changes were measured against no PASS of its own checks every file' {
        Register-CatalogOutput
        Mock Get-StepCarryDecision { Get-Owed -Changed @(Get-Changed -Path (Get-SourceFile)) -NoPassBaseline }
        Invoke-GateCatalogStep
        Should -Not -Invoke Invoke-GateScriptToLog -ParameterFilter { $Arguments -contains $script:catalogPathsParameter }
    }
    It 'must-pass: a catalog whose own last verdict was FAIL checks only the files changed since the PASS it kept' {
        $changed = Get-SourceFile
        $script:gateCarryDecisions = @{ $script:codeStyle = (Get-Owed -Changed @(Get-Changed -Path $changed) -Reason ($script:gateOwnVerdictReasonFormat -f $script:gateFailVerdict)) }
        $scope = Get-CatalogScanScope $script:codeStyle
        ($scope.Full, @($scope.Paths)) | Should -Be @($false, $changed)
    }
    It 'must-fail: a change to the catalog''s own script checks every file' {
        $ruleFile, $null = $script:gateCatalogRuleCode[$script:codeStyle]
        $ruleCode = "$($script:gateLibraryPrefix)$ruleFile"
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
    It 'must-scan: a change to the repo''s code-style settings checks every file' {
        $script:gateCarryDecisions = @{ $script:codeStyle = (Get-Owed -Changed @(Get-Changed -Path $script:codeStyleSettingsFile)) }
        (Get-CatalogScanScope $script:codeStyle).Full | Should -BeTrue
    }
    It 'must-scan: removing the repo''s code-style settings checks every file' {
        $script:gateCarryDecisions = @{ $script:codeStyle = (Get-Owed -Changed @(Get-Changed -Path $script:codeStyleSettingsFile -Kind $script:gateInputRemoved)) }
        (Get-CatalogScanScope $script:codeStyle).Full | Should -BeTrue
    }
    It 'control: a catalog owed only by removed files passes without a scan' {
        Register-CatalogOutput
        Mock Get-StepCarryDecision { Get-Owed -Changed @(Get-Changed -Path (Get-SourceFile) -Kind $script:gateInputRemoved) }
        Invoke-GateCatalogStep
        Should -Not -Invoke Invoke-GateScriptToLog
    }
}
