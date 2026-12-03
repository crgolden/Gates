#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
    Mock Get-GateChildFile { throw 'Get-GateChildFile is an adapter, which a unit test replaces' }
    Mock Get-GateFileHash { throw 'Get-GateFileHash is an adapter, which a unit test replaces' }
    Mock Get-GateRepoFile { throw 'Get-GateRepoFile is an adapter, which a unit test replaces' }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { $script:GateStubBoundParameters = $PSBoundParameters }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Test-StepCarried([string]$name) { $false }
    function Test-ProbedStep([string]$name) { $false }
    function Test-ProbeStepSkipped([string]$name) { -not (Test-ProbedStep $name) }
    function Get-StepCarryDecision([string]$name) { $script:gateCarryDecisions[$name] }
    function Enter-AlwaysStep([string]$name) { }
    function Get-GateOutputDirectory([string]$repo) { 'C:\w\output' }
    function Get-GateCatalogScriptMap {
        [ordered]@{ 'Code-style catalog' = 'C:\w\library\CodeStyle\Get-CodeStyleCatalog.ps1'; 'Comment catalog' = 'C:\w\library\CommentAudit\Get-CommentCatalog.ps1' }
    }
    function Invoke-OriginCurrencyStep { }
    function Invoke-DependencyOrderStep { }
    function Register-CatalogOutput([string]$Rows) {
        $script:catalogRows = $Rows
        $script:pathsWritten = $null
        Mock Invoke-GateScriptToLog { 0 }
        Mock Test-GateFile { [bool]$script:catalogRows }
        Mock Remove-GateFile { }
        Mock Read-GateCsv { $script:catalogRows | ConvertFrom-Csv }
        Mock Write-GateFileLine { $script:pathsWritten = $Lines }
    }
}

Describe 'Loading GateCatalog.ps1' {
    BeforeEach {
        $script:plantedCatalog = "C:\w\library\$(New-Guid).ps1"
        Mock Read-GateFileText { '$x = 1' }
        Mock Test-GateFile { $false }
        function Get-GateCatalogScriptMap { [ordered]@{ "$(New-Guid)" = $script:plantedCatalog } }
    }

    It 'must not change a LibraryRoot the gate that loads it holds' {
        $LibraryRoot = Join-Path $TestDrive "$(New-Guid)"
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
        $script:gateLibraryRoot = 'C:\w\library'
        $script:gateRepoPath = 'C:\w\App'
        $script:gateRepoName = 'App'
        $script:gateProbeSteps = $null
        $script:gateDeclaredSteps = @('Build')
        $script:gateOriginStep = 'Current with origin'
        $script:gateDependencyOrderStep = 'Dependency order'
        $script:gateCarryDecisions = @{}
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw "stopped: $name" }
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }

    It 'must-run: origin and dependency order and declare both catalogs, running no catalog' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
        Should -Invoke Invoke-DependencyOrderStep -Times 1
        Should -Invoke Invoke-GateScriptToLog -Times 0
        $script:gateDeclaredSteps[0..3] | Should -Be @('Current with origin', 'Dependency order', 'Code-style catalog', 'Comment catalog')
    }
}

Describe 'Invoke-GateCatalogStep' {
    BeforeEach {
        $script:gateLibraryRoot = 'C:\w\library'
        $script:gateRepoPath = 'C:\w\App'
        $script:gateRepoName = 'App'
        $script:gateProbeSteps = $null
        $script:gateCarryDecisions = @{}
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw "stopped: $name" }
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }

    It 'passes both catalogs when they report no row, running neither origin nor dependency order' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        Invoke-GateCatalogStep
        Should -Invoke Write-Row -Times 2 -ParameterFilter { $verdict -eq 'PASS' -and $detail -eq '0 rows' }
        Should -Invoke Invoke-OriginCurrencyStep -Times 0
        Should -Invoke Invoke-DependencyOrderStep -Times 0
    }
    It 'must-fail: a row fails its catalog, printing it, whatever its disposition, keep included' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet`nsrc/A.cs,3,comment,keep,// old note"
        $script:failures = 0
        Invoke-GateCatalogStep
        Should -Invoke Write-Row -Times 1 -ParameterFilter { $name -eq 'Code-style catalog' -and $verdict -eq 'FAIL' }
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*src/A.cs:3 comment/keep // old note*' }
    }
    It 'must-continue: a catalog with rows records its FAIL and the next catalog still runs, the gate never stopped' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet`nsrc/A.cs,3,comment,delete,// old note"
        $script:failures = 0
        Invoke-GateCatalogStep
        Should -Invoke Stop-GateRun -Times 0
        Should -Invoke Write-Row -Times 2 -Exactly -ParameterFilter { $verdict -eq 'FAIL' }
        Should -Invoke Invoke-GateScriptToLog -Times 2 -Exactly
        $script:failures | Should -Be 2
    }
    It 'must-continue: a catalog that wrote no CSV records its FAIL and the next catalog still runs' {
        Register-CatalogOutput $null
        $script:failures = 0
        Invoke-GateCatalogStep
        Should -Invoke Stop-GateRun -Times 0
        Should -Invoke Write-Row -Times 2 -Exactly -ParameterFilter { $verdict -eq 'FAIL' -and $detail -like 'the catalog did not complete*' }
    }
    It 'must-list: every row of a failing catalog is printed, past any first twenty' {
        $rows = @(1..25 | ForEach-Object { "src/A.cs,$_,comment,delete,// note" })
        Register-CatalogOutput ((@('Path,Line,Category,Disposition,Snippet') + $rows) -join "`n")
        $script:failures = 0
        Invoke-GateCatalogStep
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*src/A.cs:25 comment/delete*' }
    }
    It 'must-run: a catalog whose inputs are unchanged since its PASS still runs every time, as the step now running, scanning no file' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        Mock Test-StepCarried { $true }
        Mock Enter-AlwaysStep { }
        $script:gateCarryDecisions = @{ 'Code-style catalog' = @{ decision = 'carried' }; 'Comment catalog' = @{ decision = 'carried' } }
        try { Invoke-GateCatalogStep } finally { $script:gateCarryDecisions = $null }
        Should -Invoke Write-Row -Times 2 -Exactly -ParameterFilter { $verdict -eq 'PASS' -and $detail -like '0 rows (no file changed since its PASS*' }
        Should -Invoke Enter-AlwaysStep -Times 2 -Exactly
        Should -Invoke Test-StepCarried -Times 0 -Exactly
        Should -Invoke Invoke-GateScriptToLog -Times 0
    }
    It 'must-pass: a catalog owed only by files changed since its PASS checks just those files' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        $changed = "src/$([guid]::NewGuid().ToString('N')).cs"
        $script:gateCarryDecisions = @{ 'Code-style catalog' = @{ decision = 'owed'; reason = 'its inputs changed since its PASS'; changedInputs = @("$changed (changed)") } }
        try { Invoke-GateCatalogStep } finally { $script:gateCarryDecisions = $null }
        $script:pathsWritten | Should -Be @($changed)
        Should -Invoke Write-GateFileLine -Times 1 -Exactly -ParameterFilter { $Path -like '*Code-style-catalog.paths.txt' }
        Should -Invoke Invoke-GateScriptToLog -Times 1 -Exactly -ParameterFilter { $Arguments -contains '-PathsFile' }
    }
    It 'control: a catalog with no PASS to build on checks every file' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        $script:gateCarryDecisions = @{ 'Code-style catalog' = @{ decision = 'owed'; reason = 'its own last verdict was FAIL'; changedInputs = @('src/A.cs (changed)') } }
        try { Invoke-GateCatalogStep } finally { $script:gateCarryDecisions = $null }
        Should -Invoke Invoke-GateScriptToLog -Times 0 -ParameterFilter { $Arguments -contains '-PathsFile' }
    }
    It 'must-fail: a change to the catalog''s own script checks every file' {
        $decision = @{ decision = 'owed'; reason = 'its inputs changed since its PASS'; changedInputs = @('src/A.cs (changed)', 'library/CodeStyle/Get-CodeStyleCatalog.ps1 (changed)') }
        $script:gateCarryDecisions = @{ 'Code-style catalog' = $decision }
        try { (Get-CatalogScanScope 'Code-style catalog').Full | Should -BeTrue } finally { $script:gateCarryDecisions = $null }
    }
    It 'must-pass: a change to a helper outside the code-style rule code scans only the repo''s changed files' {
        $changed = "src/$([guid]::NewGuid().ToString('N')).cs"
        $decision = @{ decision = 'owed'; reason = 'its inputs changed since its PASS'; changedInputs = @("$changed (changed)", 'library/GateSlot.ps1 (changed)') }
        $script:gateCarryDecisions = @{ 'Code-style catalog' = $decision }
        try { $scope = Get-CatalogScanScope 'Code-style catalog' } finally { $script:gateCarryDecisions = $null }
        ($scope.Full, @($scope.Paths)) | Should -Be @($false, $changed)
    }
    It 'control: the same helper change still scans every file for the comment catalog, which declares no rule code' {
        $decision = @{ decision = 'owed'; reason = 'its inputs changed since its PASS'; changedInputs = @('src/A.cs (changed)', 'library/GateSlot.ps1 (changed)') }
        $script:gateCarryDecisions = @{ 'Comment catalog' = $decision }
        try { (Get-CatalogScanScope 'Comment catalog').Full | Should -BeTrue } finally { $script:gateCarryDecisions = $null }
    }
    It 'control: a catalog owed only by removed files passes without a scan' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        $decision = @{ decision = 'owed'; reason = 'its inputs changed since its PASS'; changedInputs = @('src/Gone.cs (removed)') }
        $script:gateCarryDecisions = @{ 'Code-style catalog' = $decision; 'Comment catalog' = $decision }
        try { Invoke-GateCatalogStep } finally { $script:gateCarryDecisions = $null }
        Should -Invoke Invoke-GateScriptToLog -Times 0
    }
    It 'runs only the probed origin step in a probe' {
        Register-CatalogOutput "Path,Line,Category,Disposition,Snippet"
        $script:gateProbeSteps = @('Current with origin')
        Mock Test-ProbedStep { $name -eq 'Current with origin' }
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
        Should -Invoke Invoke-DependencyOrderStep -Times 0
    }
}
