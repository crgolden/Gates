#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommon.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifestRun.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateIsolation.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePesterSuites.ps1')
    $script:library = Split-Path -Parent $PSScriptRoot
    $script:adapter = (Get-Command -Name Get-GateFolder).ScriptBlock.File
    $script:adapterName = Split-Path -Leaf $script:adapter
    $script:hook = (Get-Command -Name Invoke-GateIsolated).ScriptBlock.File
    $script:hookName = Split-Path -Leaf $script:hook
    $script:suiteName = (Get-LowercaseToken) + $script:pesterSuiteSuffix
    $script:title = Get-LowercaseToken
    function Get-HookWithoutHiding {
        $text = Get-Content -LiteralPath $script:hook -Raw
        $ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$null)
        $hidden = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.AttributeAst] -and $node.TypeName.GetReflectionType() -eq [System.Diagnostics.DebuggerHiddenAttribute] }, $true) |
                Sort-Object -Property { $_.Extent.StartOffset } -Descending)
        foreach ($attribute in $hidden) { $text = $text.Remove($attribute.Extent.StartOffset, $attribute.Extent.EndOffset - $attribute.Extent.StartOffset) }
        $text
    }
    function Get-LookupProperty([type]$Type) {
        @([Management.Automation.CommandLookupEventArgs].GetProperties() | Where-Object { $_.PropertyType -eq $Type })[0].Name
    }
    function Get-BlockHoldingHook {
        $text = Get-Content -LiteralPath $script:hook -Raw
        $command = Get-LookupProperty ([Management.Automation.CommandInfo])
        $block = Get-LookupProperty ([scriptblock])
        $compiled = @([Management.Automation.ExternalScriptInfo].GetProperties() | Where-Object { $_.PropertyType -eq [scriptblock] })[0].Name
        $ast = [Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$null)
        $hold = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq (Get-Command -Name Use-GateIsolationHold).Name }, $true)
        $handed = @($hold.FindAll({ param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] -and $node.Left -is [Management.Automation.Language.MemberExpressionAst] -and $node.Left.Member.Value -eq $command }, $true))
        $assignment, $extra = $handed
        if ($null -eq $assignment -or $null -ne $extra) { throw [InvalidOperationException]::new("$($handed.Count)") }
        $replacement = "$($assignment.Left.Expression.Extent.Text).$block = $($assignment.Right.Extent.Text).$compiled"
        $text.Remove($assignment.Extent.StartOffset, $assignment.Extent.EndOffset - $assignment.Extent.StartOffset).Insert($assignment.Extent.StartOffset, $replacement)
    }
    function Get-AdapterTest {
        @"
Describe '$(Get-LowercaseToken)' {
    It '$($script:title)' {
        Get-GateFolder | Should -Not -BeNullOrEmpty
    }
}
"@
    }
    function Get-ScopeTest {
        $name = $script:stepStringParameter
        $value = Get-LowercaseToken
        @"
Describe '$(Get-LowercaseToken)' {
    It '$($script:title)' {
        `$script:$name = [Collections.Generic.List[string]]::new()
        `$script:$name.Add('$value')
        `$script:$name | Should -Be '$value'
    }
}
"@
    }
    function Write-PlantedSuite([string]$Repo, [string]$Arrange, [string]$Body = (Get-AdapterTest)) {
        Set-Content -LiteralPath (Join-Path $Repo $script:suiteName) -Value @"
BeforeAll {
    . (Join-Path `$PSScriptRoot '$($script:hookName)')
    . (Join-Path `$PSScriptRoot '$($script:adapterName)')
    $Arrange
}
$Body
"@
    }
    function Initialize-PlantedRepo([string]$Arrange) {
        $repo = Join-Path $TestDrive (Get-LowercaseToken)
        $null = New-Item -ItemType Directory -Path $repo
        Copy-Item -LiteralPath $script:adapter -Destination $repo
        Copy-Item -LiteralPath $script:hook -Destination $repo
        Write-PlantedSuite -Repo $repo -Arrange $Arrange
        $repo
    }
    function Initialize-PlantedLibrary([string]$HookText, [string]$Body = (Get-AdapterTest)) {
        $repo = Join-Path $TestDrive (Get-LowercaseToken)
        foreach ($file in @(Get-GateRepoFile -RepoPath $script:library | Where-Object { Test-Path -LiteralPath (Join-Path $script:library $_) -PathType Leaf })) {
            $target = Join-Path $repo $file
            $null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target)
            Copy-Item -LiteralPath (Join-Path $script:library $file) -Destination $target
        }
        Set-Content -LiteralPath (Join-Path $repo $script:hookName) -Value $HookText
        Write-PlantedSuite -Repo $repo -Arrange $script:mockArrange -Body $Body
        git -C $repo init --quiet
        git -C $repo config core.fsmonitor false
        $repo
    }
    function Invoke-PlantedProbe([string]$Repo, [bool]$Isolated) {
        $loader = @($script:probePesterModules | ForEach-Object { Join-Path $script:library $_ })
        $job = Start-GateScriptJob -Loader $loader -Command $script:probePesterCommand -Parameters @{ RepoPath = $Repo; OnlyFile = $script:suiteName; Only = $script:title; Isolated = $Isolated }
        $output = @(Receive-GateJob -Job $job *>&1)
        $code = $null
        foreach ($item in $output) { if ($item -is [int]) { $code = $item } }
        [pscustomobject]@{ ExitCode = $code; Output = @($output | ForEach-Object { "$_" }) }
    }
    function Invoke-PlantedCoverageRun([string]$Library) {
        $pester = @{ Paths = @($script:suiteName); Isolated = $true; Parallel = $false; Coverage = @($script:hookName); Report = (Join-Path $TestDrive (Get-LowercaseToken)) }
        $null, $arguments = Get-ManifestPesterCommand -Pester $pester -Tokens @{ $script:repoToken = $Library } -LibraryRoot $Library
        $output = & pwsh @arguments *>&1
        [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = @($output | ForEach-Object { "$_" }) }
    }
    $step = Get-Command -Name (Join-Path $script:library $script:pesterStepRunner)
    $script:stepStringParameter = @($step.Parameters.Values | Where-Object { $_.ParameterType -eq [string] })[0].Name
    $script:mockArrange = { Mock Get-GateFolder { $TestDrive } }.ToString()
    $script:unmocked = Initialize-PlantedRepo
    $script:mocked = Initialize-PlantedRepo -Arrange $script:mockArrange
    $script:hiddenHookLibrary = Initialize-PlantedLibrary -HookText (Get-Content -LiteralPath $script:hook -Raw)
    $script:visibleHookLibrary = Initialize-PlantedLibrary -HookText (Get-HookWithoutHiding)
    $hookText = Get-Content -LiteralPath $script:hook -Raw
    $script:scopedLibrary = Initialize-PlantedLibrary -HookText $hookText -Body (Get-ScopeTest)
    $script:blockLibrary = Initialize-PlantedLibrary -HookText (Get-BlockHoldingHook) -Body (Get-ScopeTest)
}

Describe 'the isolation hook over a planted unit suite probed on the runner thread' {
    It 'must-fail: an unmocked adapter call fails the isolated run, naming the adapter file that made it, though the suite loaded the hook''s own file first' {
        $result = Invoke-PlantedProbe -Repo $script:unmocked -Isolated $true
        $pattern = $script:pesterFailMark + ($script:isolationRefusal -f '*', '*', (Join-Path $script:unmocked $script:adapterName))
        $result.ExitCode | Should -Not -Be $script:commandSucceeded
        @($result.Output | Where-Object { $_ -like $pattern }) | Should -Not -BeNullOrEmpty
    }
    It 'control: the same suite run without the hook passes, so the hook is what failed it' {
        (Invoke-PlantedProbe -Repo $script:unmocked -Isolated $false).ExitCode | Should -Be $script:commandSucceeded
    }
    It 'control: the adapter mocked passes the isolated run' {
        $result = Invoke-PlantedProbe -Repo $script:mocked -Isolated $true
        $result.ExitCode | Should -Be $script:commandSucceeded
        @($result.Output | Where-Object { $_ -like "$($script:pesterFailMark)*" }) | Should -BeNullOrEmpty
    }
}

Describe 'the isolation hook under Pester''s coverage tracer, in a library that covers its own hook' {
    It 'must-pass: a full isolated run with coverage of the hook''s file completes, since the hook''s lines never reach the tracer' {
        $result = Invoke-PlantedCoverageRun -Library $script:hiddenHookLibrary
        $result.ExitCode | Should -Be $script:commandSucceeded -Because ($result.Output -join [Environment]::NewLine)
    }
    It 'must-fail: the same library with the hook''s DebuggerHidden attributes stripped breaks the run so Invoke-Pester returns none, so the attributes are what keep the tracer whole' {
        $result = Invoke-PlantedCoverageRun -Library $script:visibleHookLibrary
        $result.ExitCode | Should -Not -Be $script:commandSucceeded -Because ($result.Output -join [Environment]::NewLine)
        @($result.Output | Where-Object { $_ -like ($script:pesterNoRunLine -f '*') }) | Should -Not -BeNullOrEmpty -Because ($result.Output -join [Environment]::NewLine)
    }
}

Describe 'the isolation hook''s held scripts in a full isolated run' {
    It 'must-pass: a suite''s script variable named like a string parameter of the step script stays the suite''s own' {
        $result = Invoke-PlantedCoverageRun -Library $script:scopedLibrary
        $result.ExitCode | Should -Be $script:commandSucceeded -Because ($result.Output -join [Environment]::NewLine)
    }
    It 'control: the same library holding each script as a block runs the suite in the step script''s scope and fails it' {
        $result = Invoke-PlantedCoverageRun -Library $script:blockLibrary
        $result.ExitCode | Should -Not -Be $script:commandSucceeded -Because ($result.Output -join [Environment]::NewLine)
    }
}
