#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOrigin.ps1')
    $script:variables = @{}
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { $script:variables["$Scope/$Name"] }
    Mock Set-GateVariable { throw 'Set-GateVariable is an adapter, which a unit test replaces' }
    Mock Enter-GateFolder { throw 'Enter-GateFolder is an adapter, which a unit test replaces' }
    Mock Exit-GateFolder { throw 'Exit-GateFolder is an adapter, which a unit test replaces' }
    Mock Invoke-GateNative { throw 'Invoke-GateNative is an adapter, which a unit test replaces' }
    Mock Invoke-GateCommandWithError { throw 'Invoke-GateCommandWithError is an adapter, which a unit test replaces' }
    Mock Get-GateChildName { throw 'Get-GateChildName is an adapter, which a unit test replaces' }
    Mock New-GateDirectory { throw 'New-GateDirectory is an adapter, which a unit test replaces' }
    Mock Open-GateLockFile { throw 'Open-GateLockFile is an adapter, which a unit test replaces' }
    Mock Write-GateFileInPlace { throw 'Write-GateFileInPlace is an adapter, which a unit test replaces' }
    Mock Write-GateFileText { throw 'Write-GateFileText is an adapter, which a unit test replaces' }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { $script:GateStubBoundParameters = $PSBoundParameters }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    $script:gateDependencyOrderStep = 'Dependency order'
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] }
    Mock Test-GatePath { $false }
    Mock Get-GateChildFile { }
    Mock Get-GateChildDirectory { }
    Mock Find-GateFile { }
    $script:nugetConfig = @'
<configuration>
  <packageSources>
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
    <add key="GitHub" value="https://nuget.pkg.github.com/fleet/index.json" />
  </packageSources>
  <packageSourceMapping>
    <packageSource key="nuget.org"><package pattern="*" /></packageSource>
    <packageSource key="GitHub"><package pattern="Shared" /><package pattern="Shared.*" /></packageSource>
  </packageSourceMapping>
</configuration>
'@
}

Describe 'Test-NuGetPatternMatch' {
    It 'matches a package named exactly, case aside' {
        Test-NuGetPatternMatch -Name 'Shared' -patterns @('shared') | Should -BeTrue
    }
    It 'matches a prefix pattern' {
        Test-NuGetPatternMatch -Name 'Shared.Testing' -patterns @('Shared.*') | Should -BeTrue
    }
    It 'matches nothing a pattern does not name' {
        Test-NuGetPatternMatch -Name 'Newtonsoft.Json' -patterns @('Shared', 'Shared.*') | Should -BeFalse
    }
}

Describe 'Get-AncestorDirectory' {
    It 'lists the repo root and every folder down to the file' {
        @(Get-AncestorDirectory -repoPath 'C:\w\App' -file 'src/Api/App.csproj') | Should -Be @('C:\w\App', 'C:\w\App\src', 'C:\w\App\src\Api')
    }
}

Describe 'Get-PrivateNpmScopeList' {
    It 'reads each private scope from an .npmrc at the root or beside the manifest' {
        $repo = 'C:\w\scopes'
        $script:files = @{
            'C:\w\scopes\.npmrc' = @('@fleet:registry=https://npm.pkg.github.com')
            'C:\w\scopes\web\.npmrc' = @('@other:registry=https://registry.npmjs.org/', '@team:registry=https://npm.example.test')
        }
        [string[]](Get-PrivateNpmScopeList -repoPath $repo -file 'web/package.json').ToArray() | Should -Be @('@fleet', '@team')
    }
    It 'reads none where no .npmrc names a scope' {
        $script:files = @{}
        (Get-PrivateNpmScopeList -repoPath 'C:\w\none' -file 'package.json').Count | Should -Be 0
    }
}

Describe 'Get-PrivateNuGetPatternList' {
    It 'reads the patterns mapped to a private source and skips nuget.org' {
        $repo = 'C:\w\nuget'
        $script:files = @{ 'C:\w\nuget\nuget.config' = $script:nugetConfig }
        Mock Get-GateChildFile { 'C:\w\nuget\nuget.config' } -ParameterFilter { $Path -eq 'C:\w\nuget' -and $Filter -eq 'nuget.config' }
        [string[]](Get-PrivateNuGetPatternList -repoPath $repo -file 'App.csproj').ToArray() | Should -Be @('Shared', 'Shared.*')
    }
}

Describe 'Get-WorkspacePackageVersionTable' {
    It 'reads an npm package and a NuGet package from repos that are not git checkouts' {
        $script:files = @{
            'C:\w\workspace\Packages\package.json' = '{"name":"@fleet/modules","version":"2.3.0"}'
            'C:\w\workspace\Library\src\Library.csproj' = '<Project><PropertyGroup><PackageId>Library</PackageId><Version>1.4.2</Version></PropertyGroup></Project>'
        }
        Mock Get-GateChildDirectory { 'C:\w\workspace\Packages', 'C:\w\workspace\Library' } -ParameterFilter { $Path -eq 'C:\w\workspace' }
        Mock Find-GateFile { 'C:\w\workspace\Packages\package.json' } -ParameterFilter { $Root -eq 'C:\w\workspace\Packages' }
        Mock Find-GateFile { 'C:\w\workspace\Library\src\Library.csproj' } -ParameterFilter { $Root -eq 'C:\w\workspace\Library' }
        $versions = Get-WorkspacePackageVersionTable -workspace 'C:\w\workspace'
        $versions['@fleet/modules'] | Should -Be '2.3.0'
        $versions['Library'] | Should -Be '1.4.2'
    }
    It 'reads a git checkout''s package sources from the files git lists' {
        $script:files = @{ 'C:\w\checkouts\Packages\package.json' = '{"name":"@fleet/modules","version":"2.3.0"}' }
        Mock Get-GateChildDirectory { 'C:\w\checkouts\Packages' } -ParameterFilter { $Path -eq 'C:\w\checkouts' }
        Mock Test-GatePath { $true } -ParameterFilter { $Path -eq 'C:\w\checkouts\Packages\.git' }
        Mock Get-GateRepoFile { 'package.json', 'README.md' } -ParameterFilter { $RepoPath -eq 'C:\w\checkouts\Packages' }
        (Get-WorkspacePackageVersionTable -workspace 'C:\w\checkouts')['@fleet/modules'] | Should -Be '2.3.0'
        Should -Invoke Find-GateFile -Times 0
    }
    It 'must-skip: a sibling manifest holding conflict markers names no package and the others still read' {
        $script:files = @{
            'C:\w\conflicted\Packages\package.json' = '{"name":"@fleet/modules","version":"2.3.0"}'
            'C:\w\conflicted\Api\package.json' = "{`n<<<<<<< Updated upstream`n}"
        }
        Mock Get-GateChildDirectory { 'C:\w\conflicted\Packages', 'C:\w\conflicted\Api' } -ParameterFilter { $Path -eq 'C:\w\conflicted' }
        Mock Find-GateFile { 'C:\w\conflicted\Packages\package.json' } -ParameterFilter { $Root -eq 'C:\w\conflicted\Packages' }
        Mock Find-GateFile { 'C:\w\conflicted\Api\package.json' } -ParameterFilter { $Root -eq 'C:\w\conflicted\Api' }
        $versions = Get-WorkspacePackageVersionTable -workspace 'C:\w\conflicted'
        $versions.Keys | Should -Be @('@fleet/modules')
    }
}

Describe 'Get-SharedPackagePinList' {
    BeforeAll {
        $script:pinRepo = 'C:\w\pins'
    }
    BeforeEach {
        $script:files = @{
            'C:\w\pins\web\.npmrc' = @('@fleet:registry=https://npm.pkg.github.com')
            'C:\w\pins\web\package.json' = '{"dependencies":{"@fleet/modules":"^2.3.0","express":"^5.0.0"}}'
            'C:\w\pins\nuget.config' = $script:nugetConfig
            'C:\w\pins\App.csproj' = '<Project><ItemGroup><PackageReference Include="Shared" Version="1.4.2" /><PackageReference Include="Newtonsoft.Json" Version="13.0.3" /></ItemGroup></Project>'
            'C:\w\pins\README.md' = '# App'
        }
        Mock Get-GateChildFile { 'C:\w\pins\nuget.config' } -ParameterFilter { $Path -eq 'C:\w\pins' -and $Filter -eq 'nuget.config' }
        Mock Get-GateRepoFile { 'web/package.json', 'App.csproj', 'README.md', 'web/.npmrc', 'nuget.config' }
    }
    It 'must-find: a private-scope npm dependency and a privately mapped PackageReference, each with its pin and file' {
        $pins = Get-SharedPackagePinList -repoPath $script:pinRepo
        @($pins | ForEach-Object { "$($_.package) $($_.pin) $($_.file)" }) | Should -Be @('@fleet/modules ^2.3.0 web/package.json', 'Shared 1.4.2 App.csproj')
    }
    It 'control: a public npm dependency, a nuget.org package and a file of neither kind pin nothing' {
        $pins = Get-SharedPackagePinList -repoPath $script:pinRepo
        $packages = @($pins | ForEach-Object { $_.package })
        $packages | Should -Not -Contain 'express'
        $packages | Should -Not -Contain 'Newtonsoft.Json'
    }
}

Describe 'Invoke-DependencyOrderStep' {
    BeforeEach {
        $script:gateRepoPath = 'C:\w\App'
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw 'stopped' }
    }

    It 'passes a repo that pins no shared package' {
        Mock Get-SharedPackagePinList { , [Collections.Generic.List[object]]::new() }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -eq 'pins no shared package' }
    }
    It 'passes a pin current with the local package' {
        Mock Get-SharedPackagePinList { $pins = [Collections.Generic.List[object]]::new(); $pins.Add(@{ package = 'Shared'; pin = '1.4.2'; file = 'App.csproj' }); , $pins }
        Mock Get-WorkspacePackageVersionTable { @{ Shared = '1.4.2' } }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like '1 pin(s) current*' }
    }
    It 'must-pass: a pin newer than a lagging local checkout of its package' {
        Mock Get-SharedPackagePinList { $pins = [Collections.Generic.List[object]]::new(); $pins.Add(@{ package = 'Shared'; pin = '1.5.1'; file = 'App.csproj' }); , $pins }
        Mock Get-WorkspacePackageVersionTable { @{ Shared = '1.5.0' } }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like '1 pin(s) current*' }
    }
    It 'stops on a pin behind the local package' {
        Mock Get-SharedPackagePinList { $pins = [Collections.Generic.List[object]]::new(); $pins.Add(@{ package = 'Shared'; pin = '1.4.1'; file = 'App.csproj' }); , $pins }
        Mock Get-WorkspacePackageVersionTable { @{ Shared = '1.4.2' } }
        { Invoke-DependencyOrderStep } | Should -Throw 'stopped'
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*pins Shared 1.4.1 but the local package is at 1.4.2*' }
    }
    It 'stops on a pin whose package source is not in the workspace' {
        Mock Get-SharedPackagePinList { $pins = [Collections.Generic.List[object]]::new(); $pins.Add(@{ package = 'Shared'; pin = '1.4.2'; file = 'App.csproj' }); , $pins }
        Mock Get-WorkspacePackageVersionTable { @{} }
        { Invoke-DependencyOrderStep } | Should -Throw 'stopped'
    }
    It 'stops on a pin that is not a plain version' {
        Mock Get-SharedPackagePinList { $pins = [Collections.Generic.List[object]]::new(); $pins.Add(@{ package = '@fleet/modules'; pin = '^2.3.0'; file = 'package.json' }); , $pins }
        Mock Get-WorkspacePackageVersionTable { @{ '@fleet/modules' = '2.3.0' } }
        { Invoke-DependencyOrderStep } | Should -Throw 'stopped'
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*not a plain version*' }
    }
}

Describe 'The origin steps' {
    BeforeAll {
        function Set-Checkout {
            [CmdletBinding(SupportsShouldProcess)]
            param([hashtable]$State = @{})
            if ($PSCmdlet.ShouldProcess('checkout', 'Set')) {
                $script:checkout = @{ FetchExit = 0; Default = 'origin/trunk'; Branch = 'trunk'; Behind = '1'; Ahead = '0'; StagedExit = 0; MergeExit = 0; MergeOutput = '' }
                foreach ($key in $State.Keys) { $script:checkout[$key] = $State[$key] }
            }
        }
    }
    BeforeEach {
        $script:variables = @{ 'GATE_OWNER_VARIABLE' = 'GATE_ORIGIN_TEST_OWNER' }
        $script:gateRepoPath = 'C:\w\App'
        $script:gateOriginStep = 'Current with origin'
        $script:gateOriginFastForward = $null
        $script:gateOriginCatchUpFailed = $false
        $script:gateOriginChecked = $false
        Set-Checkout
        $fakeGit = {
            $line = $Arguments -join ' '
            $exit = 0
            $out = @()
            if ($line -match '^fetch ') { $exit = $script:checkout.FetchExit; $out = @('fatal: unable to access origin') }
            elseif ($line -match 'refs/remotes/origin/HEAD') { $exit = [int](-not $script:checkout.Default); $out = @($script:checkout.Default) }
            elseif ($line -match '--short HEAD') { $out = @($script:checkout.Branch) }
            elseif ($line -match 'rev-list --count HEAD\.\.') { $out = @($script:checkout.Behind) }
            elseif ($line -match 'rev-list --count \S+\.\.HEAD') { $out = @($script:checkout.Ahead) }
            elseif ($line -match 'diff --cached') { $exit = $script:checkout.StagedExit }
            elseif ($line -match 'merge --ff-only') {
                $exit = $script:checkout.MergeExit
                if ($exit -eq 0) { $script:checkout.Behind = '0' }
                $out = @($script:checkout.MergeOutput)
            }
            else { throw "unexpected git $line" }
            [pscustomobject]@{ ExitCode = $exit; Output = [string[]]@($out | Where-Object { $null -ne $_ }) }
        }
        Mock Invoke-GateGit $fakeGit
        Mock Invoke-GateGitWithError $fakeGit
        Mock Set-GateVariable { if ($null -eq $Value) { $script:variables.Remove($Name) } else { $script:variables[$Name] = $Value } }
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw $detail }
    }

    Context 'Invoke-OriginFastForward' {
        It 'fast-forwards a checkout on the default branch that is behind and holds nothing origin lacks' {
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 1 -ParameterFilter { ($Arguments -join ' ') -match 'merge --ff-only --quiet origin/trunk' }
            $script:gateOriginFastForward | Should -Be 'fast-forwarded 1 commit(s) to origin/trunk'
        }
        It 'fast-forwards the owner branch the owner variable names' {
            $script:variables['GATE_ORIGIN_TEST_OWNER'] = 'session-under-test'
            Set-Checkout @{ Branch = 'session-under-test' }
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 1 -ParameterFilter { ($Arguments -join ' ') -match 'merge --ff-only' }
        }
        It 'never moves a checkout with staged changes' {
            Set-Checkout @{ StagedExit = 1 }
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'merge' }
        }
        It 'never moves a checkout on another branch' {
            Set-Checkout @{ Branch = 'feature' }
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'merge' }
        }
        It 'never moves a branch the owner does not name' {
            $script:variables['GATE_ORIGIN_TEST_OWNER'] = 'another-session'
            Set-Checkout @{ Branch = 'session-under-test' }
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'merge' }
        }
        It 'never moves a checkout holding a commit origin lacks' {
            $script:variables['GATE_ORIGIN_TEST_OWNER'] = 'session-under-test'
            Set-Checkout @{ Branch = 'session-under-test'; Ahead = '1' }
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'merge' }
        }
        It 'never fetches or moves anything for a triage gate' {
            $script:variables['GATE_RUN_KIND'] = 'triage'
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGit -Times 0
            Should -Invoke Invoke-GateGitWithError -Times 0
        }
        It 'must-quiet: the fetch runs while the environment turns every credential prompt off' {
            Mock Invoke-GateGitWithError { $script:quiet = "$($script:variables['GIT_TERMINAL_PROMPT'])|$($script:variables['GCM_INTERACTIVE'])"; [pscustomobject]@{ ExitCode = 0; Output = [string[]]@() } } -ParameterFilter { ($Arguments -join ' ') -match '^fetch ' }
            Invoke-OriginFastForward 'C:\w\App'
            $script:quiet | Should -Be '0|never'
        }
        It 'control: once the fetch ends, the credential prompt variables read as before' {
            Invoke-OriginFastForward 'C:\w\App'
            "$($null -eq $script:variables['GIT_TERMINAL_PROMPT'])|$($null -eq $script:variables['GCM_INTERACTIVE'])" | Should -Be 'True|True'
        }
        It 'leaves a checkout alone when the fetch fails' {
            Set-Checkout @{ FetchExit = 128 }
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'merge' }
            Should -Invoke Invoke-GateGit -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'rev-list' }
        }
        It 'records a failed fast-forward with the merge''s own words, for the currency step to name' {
            Set-Checkout @{ MergeExit = 1; MergeOutput = 'error: untracked working tree file upstream.cs would be overwritten' }
            Invoke-OriginFastForward 'C:\w\App'
            $script:gateOriginCatchUpFailed | Should -BeTrue
            $script:gateOriginFastForward | Should -Be 'git merge --ff-only origin/trunk failed (exit 1): error: untracked working tree file upstream.cs would be overwritten'
        }
    }

    Context 'Assert-OriginCatchUp' {
        It 'must-fail: a catch-up that cannot fast-forward fails the gate at once, naming the merge''s own words' {
            Set-Checkout @{ MergeExit = 1; MergeOutput = 'error: Your local changes would be overwritten by merge' }
            Assert-OriginCatchUp 'C:\w\App' |
                Should -Be 'GATE: FAILED (Current with origin: git merge --ff-only origin/trunk failed (exit 1): error: Your local changes would be overwritten by merge)'
        }
        It 'control: a checkout that catches up returns no failure' {
            Assert-OriginCatchUp 'C:\w\App' | Should -BeNullOrEmpty
        }
        It 'must-fail: a checkout still behind origin, here one with staged changes it will not move, fails with the remedy' {
            Set-Checkout @{ StagedExit = 1 }

            Assert-OriginCatchUp 'C:\w\App' |
                Should -Be 'GATE: FAILED (Current with origin: 1 commit(s) behind origin/trunk: set uncommitted edits aside, git -C "C:\w\App" merge --ff-only origin/trunk, reapply them, then gate)'
        }
        It 'must-fail: a fetch that fails fails the probe, since the checkout cannot be shown current' {
            Set-Checkout @{ FetchExit = 128 }

            Assert-OriginCatchUp 'C:\w\App' | Should -BeLike 'GATE: FAILED (Current with origin: git fetch origin failed (exit 128)*'
        }
        It 'control: a checkout level with origin returns no failure, nothing moved' {
            Set-Checkout @{ Behind = '0' }

            Assert-OriginCatchUp 'C:\w\App' | Should -BeNullOrEmpty
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match 'merge' }
        }
        It 'control: a triage gate, which never fetches, is judged on the refs the runner fetched' {
            $script:variables['GATE_RUN_KIND'] = 'triage'
            Set-Checkout @{ Behind = '0' }

            Assert-OriginCatchUp 'C:\w\App' | Should -BeNullOrEmpty
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match '^fetch ' }
        }
        It 'must-skip: once checked, the gate body''s own catch-up fetches nothing again' {
            $null = Assert-OriginCatchUp 'C:\w\App'
            Invoke-OriginFastForward 'C:\w\App'
            Should -Invoke Invoke-GateGitWithError -Times 1 -Exactly -ParameterFilter { ($Arguments -join ' ') -match '^fetch ' }
        }
    }

    Context 'Invoke-OriginCurrencyStep' {
        It 'fails a checkout behind origin with the fast-forward remedy' {
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage '1 commit(s) behind origin/trunk: set uncommitted edits aside, git -C "C:\w\App" merge --ff-only origin/trunk, reapply them, then gate'
        }
        It 'fails a diverged checkout with merge or rebase, never a fast-forward' {
            Set-Checkout @{ Ahead = '1' }
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage '*HEAD also holds 1 commit(s) origin/trunk lacks, so merge or rebase onto origin/trunk*'
        }
        It 'fails with the failed fast-forward''s words when the catch-up was refused' {
            $script:gateOriginCatchUpFailed = $true
            $script:gateOriginFastForward = 'git merge --ff-only origin/trunk failed (exit 1): upstream.cs'
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage 'git merge --ff-only origin/trunk failed (exit 1): upstream.cs'
        }
        It 'fails closed on an unreachable origin' {
            Set-Checkout @{ FetchExit = 128 }
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage 'git fetch origin failed (exit 128)*'
        }
        It 'fails closed with the remedy when origin/HEAD is not set' {
            $script:variables['GATE_RUN_KIND'] = 'triage'
            Set-Checkout @{ Default = '' }
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage '*remote set-head origin --auto'
        }
        It 'fails an unknown GATE_RUN_KIND rather than guessing' {
            $script:variables['GATE_RUN_KIND'] = 'Triage'
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage "GATE_RUN_KIND 'Triage' is neither unset nor triage"
        }
        It 'fails a triage gate behind the refs its runner fetched, without fetching' {
            $script:variables['GATE_RUN_KIND'] = 'triage'
            { Invoke-OriginCurrencyStep } | Should -Throw -ExpectedMessage '1 commit(s) behind origin/trunk*'
            Should -Invoke Invoke-GateGitWithError -Times 0 -ParameterFilter { ($Arguments -join ' ') -match '^fetch ' }
        }
        It 'passes a triage gate current with the refs its runner fetched' {
            $script:variables['GATE_RUN_KIND'] = 'triage'
            Set-Checkout @{ Behind = '0' }
            Invoke-OriginCurrencyStep
            Should -Invoke Write-Row -Times 1 -ParameterFilter { $verdict -eq 'PASS' -and $detail -eq 'HEAD contains origin/trunk (against the refs the triage runner fetched for this job)' }
        }
        It 'passes a checkout the gate fast-forwarded, naming the catch-up' {
            Set-Checkout @{ Behind = '0' }
            $script:gateOriginFastForward = 'fast-forwarded 1 commit(s) to origin/trunk'
            Invoke-OriginCurrencyStep
            Should -Invoke Write-Row -Times 1 -ParameterFilter { $verdict -eq 'PASS' -and $detail -eq 'HEAD contains origin/trunk (fetched now; fast-forwarded 1 commit(s) to origin/trunk)' }
        }
        It 'passes a checkout ahead of origin' {
            Set-Checkout @{ Behind = '0'; Ahead = '1' }
            Invoke-OriginCurrencyStep
            Should -Invoke Write-Row -Times 1 -ParameterFilter { $verdict -eq 'PASS' -and $detail -eq 'HEAD contains origin/trunk (fetched now)' }
        }
    }
}
