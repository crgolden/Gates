#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOrigin.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:variables = @{}
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Expand-GateVariableText { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGitWithError { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Get-GateMachineName { throw [InvalidOperationException]::new() }
    Mock Get-GateAccountName { throw [InvalidOperationException]::new() }
    Mock Open-GateLockFile { throw [InvalidOperationException]::new() }
    Mock Lock-GateFile { throw [InvalidOperationException]::new() }
    Mock Wait-GateFileLock { throw [InvalidOperationException]::new() }
    Mock Write-GateFileInPlace { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    Mock Copy-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFileOver { throw [InvalidOperationException]::new() }
    Mock Read-GateSharedText { throw [InvalidOperationException]::new() }
    Mock Remove-GateFile { throw [InvalidOperationException]::new() }
    Mock Remove-GateTree { throw [InvalidOperationException]::new() }
    Mock Get-GateProcess { throw [InvalidOperationException]::new() }
    Mock Get-GateTempFolder { throw [InvalidOperationException]::new() }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { $script:GateStubBoundParameters = $PSBoundParameters }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] }
    Mock Test-GatePath { $false }
    Mock Get-GateChildFile { }
    Mock Get-GateChildDirectory { }
    Mock Find-GateFile { }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Escaped([string]$Text) { [WildcardPattern]::Escape($Text) }
}

Describe 'The origin steps' {
    BeforeAll {
        function Set-Checkout {
            [CmdletBinding(SupportsShouldProcess)]
            param([hashtable]$State = @{})
            if ($PSCmdlet.ShouldProcess($script:gateRepoPath)) {
                $branch = Get-Word
                $script:checkout = @{
                    FetchExit = $script:commandSucceeded; FetchOutput = (Get-Word); Default = "$($script:originRemotePrefix)$branch"; Branch = $branch
                    Behind = [string](Get-GeneratedNumber); Ahead = [string]$script:originLevel; StagedExit = $script:commandSucceeded; MergeExit = $script:commandSucceeded; MergeOutput = (Get-Word)
                }
                foreach ($key in $State.Keys) { $script:checkout[$key] = $State[$key] }
            }
        }
        function Get-GitLine([string[]]$Arguments) { $Arguments -join ' ' }
        function Get-CountLine([string]$Range) { Get-GitLine ($script:originCountArguments + ($Range -f $script:checkout.Default)) }
        function Get-LevelLine { Get-GitLine ($script:originCountArguments + $script:originLevelRange) }
        function Test-MergeLine([string[]]$Arguments) { (Get-GitLine $Arguments) -eq (Get-GitLine ($script:originMergeArguments + $script:checkout.Default)) }
        function Test-FetchLine([string[]]$Arguments) { (Get-GitLine $Arguments) -eq (Get-GitLine $script:originFetchArguments) }
        function Get-Remedy([string]$Behind = $script:checkout.Behind) {
            $script:originBehind -f $Behind, $script:checkout.Default, ($script:originMergeRemedy -f $script:gateRepoPath, $script:checkout.Default)
        }
        function Get-MergeLine { Get-GitLine ($script:originMergeArguments + $script:checkout.Default) }
        function Get-FetchLine { Get-GitLine $script:originFetchArguments }
        function Get-MergeFailure { $script:originMergeFailed -f $script:checkout.Default, $script:checkout.MergeExit, $script:checkout.MergeOutput }
        $fakeGit = {
            $line = Get-GitLine $Arguments
            $script:gitLines.Add($line)
            $exit = $script:commandSucceeded
            $out = @()
            if (Test-FetchLine $Arguments) { $exit = $script:checkout.FetchExit; $out = @($script:checkout.FetchOutput) }
            elseif ($line -eq (Get-GitLine $script:originDefaultArguments)) { $exit = if ($script:checkout.Default) { $script:commandSucceeded } else { $script:commandFailed }; $out = @($script:checkout.Default) }
            elseif ($line -eq (Get-GitLine $script:originBranchArguments)) { $out = @($script:checkout.Branch) }
            elseif ($line -eq (Get-LevelLine)) { $exit = if ($script:checkout.Default) { $script:commandSucceeded } else { $script:commandFailed }; $out = @($script:checkout.Behind) }
            elseif ($line -eq (Get-CountLine $script:originBehindRange)) { $out = @($script:checkout.Behind) }
            elseif ($line -eq (Get-CountLine $script:originAheadRange)) { $out = @($script:checkout.Ahead) }
            elseif ($line -eq (Get-GitLine $script:originStagedArguments)) { $exit = $script:checkout.StagedExit }
            elseif (Test-MergeLine $Arguments) {
                $exit = $script:checkout.MergeExit
                if ($exit -eq $script:commandSucceeded) { $script:checkout.Behind = [string]$script:originLevel }
                $out = @($script:checkout.MergeOutput)
            }
            else { throw [InvalidOperationException]::new($line) }
            [pscustomobject]@{ ExitCode = $exit; Output = [string[]]@($out | Where-Object { $null -ne $_ }) }
        }
        Mock Invoke-GateGit $fakeGit
        Mock Invoke-GateGitWithError $fakeGit
        Mock Set-GateVariable { if ($null -eq $Value) { $script:variables.Remove($Name) } else { $script:variables[$Name] = $Value } }
        Mock Use-GateModule { }
        Mock Write-Row { $script:rows.Add("$verdict $detail") }
        Mock Stop-GateRun { throw $detail }
    }
    BeforeEach {
        $script:ownerName = Get-Name
        $script:variables = @{ $script:gateOwnerVariable = $script:ownerName }
        $script:gateRepoPath = Join-Path $TestDrive (Get-Name)
        $script:gateOriginStep = Get-Name
        $script:gateOriginFastForward = $null
        $script:gateOriginCatchUpFailed = $false
        $script:gateOriginChecked = $false
        $script:gateOriginFoundLevel = $false
        Set-Checkout
        $script:gitLines = [Collections.Generic.List[string]]::new()
        $script:rows = [Collections.Generic.List[string]]::new()
    }

    Context 'Invoke-OriginFastForward' {
        It 'fast-forwards a checkout on the default branch that is behind and holds nothing origin lacks' {
            $behind = $script:checkout.Behind
            Invoke-OriginFastForward $script:gateRepoPath
            $script:gitLines | Where-Object { $_ -eq (Get-MergeLine) } | Should -Be (Get-MergeLine)
            $script:gateOriginFastForward | Should -Be ($script:originFastForwarded -f $behind, $script:checkout.Default)
        }
        It 'fast-forwards the owner branch the owner variable names' {
            $session = Get-Word
            $script:variables[$script:ownerName] = $session
            Set-Checkout @{ Branch = $session }
            Invoke-OriginFastForward $script:gateRepoPath
            $script:gitLines | Where-Object { $_ -eq (Get-MergeLine) } | Should -Be (Get-MergeLine)
        }
        It 'never moves a checkout with staged changes' {
            Set-Checkout @{ StagedExit = Get-GeneratedNumber }
            Invoke-OriginFastForward $script:gateRepoPath
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-MergeLine $Arguments }
        }
        It 'never moves a checkout on another branch' {
            Set-Checkout @{ Branch = (Get-Word) }
            Invoke-OriginFastForward $script:gateRepoPath
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-MergeLine $Arguments }
        }
        It 'never moves a branch the owner does not name' {
            $script:variables[$script:ownerName] = Get-Word
            Set-Checkout @{ Branch = (Get-Word) }
            Invoke-OriginFastForward $script:gateRepoPath
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-MergeLine $Arguments }
        }
        It 'never moves a checkout holding a commit origin lacks' {
            $session = Get-Word
            $script:variables[$script:ownerName] = $session
            Set-Checkout @{ Branch = $session; Ahead = [string](Get-GeneratedNumber) }
            Invoke-OriginFastForward $script:gateRepoPath
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-MergeLine $Arguments }
        }
        It 'never fetches or moves anything for a triage gate' {
            $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
            Invoke-OriginFastForward $script:gateRepoPath
            Should -Not -Invoke Invoke-GateGit
            Should -Not -Invoke Invoke-GateGitWithError
        }
        It 'must-quiet: the fetch runs while the environment turns every credential prompt off' {
            Mock Invoke-GateGitWithError {
                $script:quiet = @($script:originQuietEnvironment.Keys | Sort-Object | ForEach-Object { $script:variables[$_] })
                [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() }
            } -ParameterFilter { Test-FetchLine $Arguments }
            Invoke-OriginFastForward $script:gateRepoPath
            $script:quiet | Should -BeExactly @($script:originQuietEnvironment.Keys | Sort-Object | ForEach-Object { $script:originQuietEnvironment[$_] })
        }
        It 'control: once the fetch ends, the credential prompt variables read as before' {
            Invoke-OriginFastForward $script:gateRepoPath
            @($script:originQuietEnvironment.Keys | ForEach-Object { $script:variables[$_] } | Where-Object { $null -ne $_ }) | Should -BeNullOrEmpty
        }
        It 'leaves a checkout alone when the fetch fails' {
            Set-Checkout @{ FetchExit = (Get-GeneratedNumber) }
            Invoke-OriginFastForward $script:gateRepoPath
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-MergeLine $Arguments }
            Should -Not -Invoke Invoke-GateGit -ParameterFilter { (Get-GitLine $Arguments).StartsWith((Get-GitLine $script:originCountArguments)) }
        }
        It 'records a failed fast-forward with the merge''s own words, for the currency step to name' {
            Set-Checkout @{ MergeExit = (Get-GeneratedNumber) }
            Invoke-OriginFastForward $script:gateRepoPath
            $script:gateOriginCatchUpFailed | Should -BeTrue
            $script:gateOriginFastForward | Should -Be (Get-MergeFailure)
        }
    }

    Context 'Assert-OriginCatchUp' {
        It 'must-fail: a catch-up that cannot fast-forward fails the gate at once, naming the merge''s own words' {
            Set-Checkout @{ MergeExit = (Get-GeneratedNumber) }
            Assert-OriginCatchUp $script:gateRepoPath | Should -Be ($script:originGateFailed -f (Get-MergeFailure))
        }
        It 'control: a checkout that catches up returns no failure' {
            Assert-OriginCatchUp $script:gateRepoPath | Should -BeNullOrEmpty
        }
        It 'must-fail: a checkout still behind origin, here one with staged changes it will not move, fails with the remedy' {
            Set-Checkout @{ StagedExit = Get-GeneratedNumber }
            Assert-OriginCatchUp $script:gateRepoPath | Should -Be ($script:originGateFailed -f (Get-Remedy))
        }
        It 'must-skip: a probe''s catch-up fetches nothing and fast-forwards to the origin refs last fetched' {
            $behind = $script:checkout.Behind
            Assert-OriginCatchUp $script:gateRepoPath | Should -BeNullOrEmpty
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-FetchLine $Arguments }
            $script:gateOriginFastForward | Should -Be ($script:originFastForwarded -f $behind, $script:checkout.Default)
        }
        It 'control: a checkout level with origin returns no failure, nothing moved' {
            Set-Checkout @{ Behind = [string]$script:originLevel }
            Assert-OriginCatchUp $script:gateRepoPath | Should -BeNullOrEmpty
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-MergeLine $Arguments }
        }
        It 'control: a triage gate, which never fetches, is judged on the refs the runner fetched' {
            $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
            Set-Checkout @{ Behind = [string]$script:originLevel }
            Assert-OriginCatchUp $script:gateRepoPath | Should -BeNullOrEmpty
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-FetchLine $Arguments }
        }
        It 'must-skip: a checkout level with origin''s own HEAD is judged by that one count, never asked where its default points or which branch it is on' {
            Set-Checkout @{ Behind = [string]$script:originLevel }
            Assert-OriginCatchUp $script:gateRepoPath | Should -BeNullOrEmpty
            @($script:gitLines) | Should -Be @(Get-LevelLine)
        }
        It 'control: a checkout whose origin HEAD is unset, so the one count fails, still fails naming the unknown default' {
            Set-Checkout @{ Default = $null }
            Assert-OriginCatchUp $script:gateRepoPath | Should -Be ($script:originGateFailed -f ($script:originNoDefault -f $script:gateRepoPath))
        }
        It 'must-skip: a checkout the catch-up fast-forwarded is not asked again how far behind origin it is' {
            Assert-OriginCatchUp $script:gateRepoPath | Should -BeNullOrEmpty
            @($script:gitLines | Where-Object { $_ -eq (Get-CountLine $script:originBehindRange) }) | Should -Be @(Get-CountLine $script:originBehindRange)
        }
        It 'control: a checkout on a branch the catch-up never moves is still judged against origin, failing with the remedy' {
            Set-Checkout @{ Branch = (Get-Word) }
            Assert-OriginCatchUp $script:gateRepoPath | Should -Be ($script:originGateFailed -f (Get-Remedy))
        }
        It 'must-skip: once checked, a later catch-up in the same run fetches nothing' {
            $null = Assert-OriginCatchUp $script:gateRepoPath
            Invoke-OriginFastForward $script:gateRepoPath
            $script:gitLines | Where-Object { $_ -eq (Get-FetchLine) } | Should -BeNullOrEmpty
        }
    }

    Context 'Invoke-OriginCurrencyStep' {
        It 'fails a checkout behind origin with the fast-forward remedy' {
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage (Get-Escaped (Get-Remedy))
        }
        It 'fails a diverged checkout with merge or rebase, never a fast-forward' {
            Set-Checkout @{ Ahead = [string](Get-GeneratedNumber) }
            $expected = $script:originBehind -f $script:checkout.Behind, $script:checkout.Default, ($script:originDivergedRemedy -f $script:checkout.Ahead, $script:checkout.Default)
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        }
        It 'fails with the failed fast-forward''s words when the catch-up was refused' {
            $script:gateOriginCatchUpFailed = $true
            $script:gateOriginFastForward = Get-Word
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage $script:gateOriginFastForward
        }
        It 'fails closed on an unreachable origin' {
            Set-Checkout @{ FetchExit = (Get-GeneratedNumber) }
            $expected = $script:originFetchFailed -f $script:checkout.FetchExit, $script:checkout.FetchOutput
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        }
        It 'fails closed with the remedy when origin/HEAD is not set' {
            $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
            Set-Checkout @{ Default = $null }
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage (Get-Escaped ($script:originNoDefault -f $script:gateRepoPath))
        }
        It 'fails an unknown GATE_RUN_KIND rather than guessing' {
            $kind = $script:gateTriageRunKind.ToUpperInvariant()
            $script:variables[$script:gateRunKindVariable] = $kind
            $expected = $script:gateRunKindRefusal -f $script:gateRunKindVariable, $kind, $script:gateTriageRunKind
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        }
        It 'fails a triage gate behind the refs its runner fetched, without fetching' {
            $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage (Get-Escaped (Get-Remedy))
            Should -Not -Invoke Invoke-GateGitWithError -ParameterFilter { Test-FetchLine $Arguments }
        }
        It 'passes a triage gate current with the refs its runner fetched' {
            $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
            Set-Checkout @{ Behind = [string]$script:originLevel }
            Invoke-OriginCurrencyStep
            $script:rows | Should -Be "$($script:gatePassVerdict) $($script:originPassDetail -f $script:checkout.Default, $script:originTriageRefs)"
        }
        It 'passes a checkout the gate fast-forwarded, naming the catch-up' {
            Set-Checkout @{ Behind = [string]$script:originLevel }
            $script:gateOriginFastForward = Get-Word
            $script:sources = @($script:originFetchedNow, $script:gateOriginFastForward) -join $script:originSourceJoin
            Invoke-OriginCurrencyStep
            $script:rows | Should -Be "$($script:gatePassVerdict) $($script:originPassDetail -f $script:checkout.Default, $script:sources)"
        }
        It 'passes a checkout ahead of origin' {
            Set-Checkout @{ Behind = [string]$script:originLevel; Ahead = [string](Get-GeneratedNumber) }
            Invoke-OriginCurrencyStep
            $script:rows | Should -Be "$($script:gatePassVerdict) $($script:originPassDetail -f $script:checkout.Default, $script:originFetchedNow)"
        }
    }
}
