#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateNode.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOrigin.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:variables = @{}
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGitWithError { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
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
    function Get-Version { [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)).ToString() }
    function Get-Url([string]$Server = "$(Get-Word).$(Get-Word)") { [UriBuilder]::new([Uri]::UriSchemeHttps, $Server).Uri.AbsoluteUri }
    function Get-Scope { "$($script:nodeScopeMark)$(Get-Word)" }
    function Get-NpmRcLine([string]$Scope, [string]$Url) { "$Scope$($script:npmRegistryKey)=$Url" }
    function Get-NpmManifest([string]$Name, [string]$Version) { ConvertTo-FixtureJson @{ name = $Name; version = $Version } }
    function Get-Project([string]$Id, [string]$Version) {
        @"
<Project><PropertyGroup><PackageId>$Id</PackageId><Version>$Version</Version></PropertyGroup></Project>
"@
    }
    function Get-PackageElement([string]$Pattern) {
        @"
<package pattern="$Pattern" />
"@
    }
    function Get-NuGetConfig([string]$Private, [string[]]$Patterns) {
        $packages = ($Patterns | ForEach-Object { Get-PackageElement $_ }) -join [Environment]::NewLine
        $public = Get-Word
        @"
<configuration>
  <packageSources>
    <add key="$public" value="$(Get-Url $script:nuGetPublicSource)" />
    <add key="$Private" value="$(Get-Url)" />
  </packageSources>
  <packageSourceMapping>
    <packageSource key="$public"><package pattern="$($script:nuGetWildcard)" /></packageSource>
    <packageSource key="$Private">$packages</packageSource>
  </packageSourceMapping>
</configuration>
"@
    }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-PinList([string]$Package, [string]$Pin) {
        $pins = [Collections.Generic.List[object]]::new()
        $pins.Add(@{ package = $Package; pin = $Pin; file = (Get-Word) })
        , $pins
    }
}

Describe 'Test-NuGetPatternMatch' {
    BeforeEach { $script:package = Get-Name }

    It 'matches a package named exactly, case aside' {
        Test-NuGetPatternMatch -Name $script:package -patterns @($script:package.ToLowerInvariant()) | Should -BeTrue
    }
    It 'matches a prefix pattern' {
        Test-NuGetPatternMatch -Name "$($script:package).$(Get-Name)" -patterns @("$($script:package).$($script:nuGetWildcard)") | Should -BeTrue
    }
    It 'matches nothing a pattern does not name' {
        Test-NuGetPatternMatch -Name "$(Get-Name).$(Get-Name)" -patterns @($script:package, "$($script:package).$($script:nuGetWildcard)") | Should -BeFalse
    }
}

Describe 'Get-AncestorDirectory' {
    It 'lists the repo root and every folder down to the file' {
        $repo = Join-Path $TestDrive (Get-Name)
        $first, $second = (Get-Word), (Get-Word)
        $expected = @($repo, (Join-Path $repo $first), (Join-Path (Join-Path $repo $first) $second))
        @(Get-AncestorDirectory -repoPath $repo -file "$first/$second/$(Get-Word)") | Should -Be $expected
    }
}

Describe 'Get-PrivateNpmScopeList' {
    It 'reads each private scope from an .npmrc at the root or beside the manifest' {
        $repo = Join-Path $TestDrive (Get-Name)
        $folder = Get-Word
        $rootScope, $publicScope, $folderScope = (Get-Scope), (Get-Scope), (Get-Scope)
        $script:files = @{
            (Join-Path $repo $script:npmRcFile) = @(Get-NpmRcLine $rootScope (Get-Url))
            (Join-Path (Join-Path $repo $folder) $script:npmRcFile) = @((Get-NpmRcLine $publicScope (Get-Url $script:npmPublicRegistry)), (Get-NpmRcLine $folderScope (Get-Url)))
        }
        [string[]](Get-PrivateNpmScopeList -repoPath $repo -file "$folder/$($script:nodePackageManifest)").ToArray() | Should -Be @($rootScope, $folderScope)
    }
    It 'reads none where no .npmrc names a scope' {
        $script:files = @{}
        (Get-PrivateNpmScopeList -repoPath (Join-Path $TestDrive (Get-Name)) -file $script:nodePackageManifest) | Should -BeNullOrEmpty
    }
}

Describe 'Get-PrivateNuGetPatternList' {
    It 'reads the patterns mapped to a private source and skips nuget.org' {
        $script:repo = Join-Path $TestDrive (Get-Name)
        $script:config = Join-Path $script:repo $script:nuGetConfigFile
        $package = Get-Name
        $patterns = @($package, "$package.$($script:nuGetWildcard)")
        $script:files = @{ $script:config = Get-NuGetConfig -Private (Get-Name) -Patterns $patterns }
        Mock Get-GateChildFile { $script:config } -ParameterFilter { $Path -eq $script:repo -and $Filter -eq $script:nuGetConfigFile }
        [string[]](Get-PrivateNuGetPatternList -repoPath $script:repo -file "$(Get-Name)$($script:dotNetProjectFilter.TrimStart($script:nuGetWildcard))").ToArray() | Should -Be $patterns
    }
    It 'control: a config that maps no source to its packages reads no pattern' {
        $script:repo = Join-Path $TestDrive (Get-Name)
        $script:config = Join-Path $script:repo $script:nuGetConfigFile
        $script:files = @{ $script:config = @"
<configuration>
  <packageSources>
    <add key="$(Get-Name)" value="$(Get-Url)" />
  </packageSources>
</configuration>
"@ }
        Mock Get-GateChildFile { $script:config } -ParameterFilter { $Path -eq $script:repo -and $Filter -eq $script:nuGetConfigFile }
        (Get-PrivateNuGetPatternList -repoPath $script:repo -file "$(Get-Name)$($script:dotNetProjectFilter.TrimStart($script:nuGetWildcard))") | Should -BeNullOrEmpty
    }
}

Describe 'Get-WorkspacePackageVersionTable' {
    BeforeEach {
        $script:workspace = Join-Path $TestDrive (Get-Name)
        $script:npmFolder = Join-Path $script:workspace (Get-Name)
        $script:npmManifest = Join-Path $script:npmFolder $script:nodePackageManifest
        $script:npmName = "$(Get-Scope)/$(Get-Word)"
        $script:npmVersion = Get-Version
    }

    It 'reads an npm package and a NuGet package from repos that are not git checkouts' {
        $script:dotNetFolder = Join-Path $script:workspace (Get-Name)
        $id = Get-Name
        $script:project = Join-Path (Join-Path $script:dotNetFolder (Get-Word)) "$id$($script:dotNetProjectFilter.TrimStart($script:nuGetWildcard))"
        $version = Get-Version
        $script:files = @{ $script:npmManifest = (Get-NpmManifest $script:npmName $script:npmVersion); $script:project = (Get-Project $id $version) }
        Mock Get-GateChildDirectory { $script:npmFolder, $script:dotNetFolder } -ParameterFilter { $Path -eq $script:workspace }
        Mock Find-GateFile { $script:npmManifest } -ParameterFilter { $Root -eq $script:npmFolder }
        Mock Find-GateFile { $script:project } -ParameterFilter { $Root -eq $script:dotNetFolder }
        $versions = Get-WorkspacePackageVersionTable -workspace $script:workspace
        $versions[$script:npmName] | Should -Be $script:npmVersion
        $versions[$id] | Should -Be $version
    }
    It 'reads a git checkout''s package sources from the files git lists' {
        $script:files = @{ $script:npmManifest = (Get-NpmManifest $script:npmName $script:npmVersion) }
        Mock Get-GateChildDirectory { $script:npmFolder } -ParameterFilter { $Path -eq $script:workspace }
        Mock Test-GatePath { $true } -ParameterFilter { $Path -eq (Join-Path $script:npmFolder $script:gitFolder) }
        Mock Get-GateRepoFile { $script:nodePackageManifest, (Get-Word) } -ParameterFilter { $RepoPath -eq $script:npmFolder }
        (Get-WorkspacePackageVersionTable -workspace $script:workspace)[$script:npmName] | Should -Be $script:npmVersion
        Should -Not -Invoke Find-GateFile
    }
    It 'must-skip: a sibling manifest holding conflict markers names no package and the others still read' {
        $script:conflictedFolder = Join-Path $script:workspace (Get-Name)
        $script:conflicted = Join-Path $script:conflictedFolder $script:nodePackageManifest
        $script:files = @{
            $script:npmManifest = (Get-NpmManifest $script:npmName $script:npmVersion)
            $script:conflicted  = @"
{
<<<<<<< $(Get-Word)
}
"@
        }
        Mock Get-GateChildDirectory { $script:npmFolder, $script:conflictedFolder } -ParameterFilter { $Path -eq $script:workspace }
        Mock Find-GateFile { $script:npmManifest } -ParameterFilter { $Root -eq $script:npmFolder }
        Mock Find-GateFile { $script:conflicted } -ParameterFilter { $Root -eq $script:conflictedFolder }
        (Get-WorkspacePackageVersionTable -workspace $script:workspace).Keys | Should -Be @($script:npmName)
    }
}

Describe 'Get-SharedPackagePinList' {
    BeforeEach {
        $script:pinRepo = Join-Path $TestDrive (Get-Name)
        $folder = Get-Word
        $scope = Get-Scope
        $script:npmPackage = "$scope/$(Get-Word)"
        $script:npmPin = "^$(Get-Version)"
        $script:publicNpm = Get-Word
        $script:sharedPackage = Get-Name
        $script:sharedPin = Get-Version
        $script:publicNuGet = "$(Get-Name).$(Get-Name)"
        $script:manifestFile = "$folder/$($script:nodePackageManifest)"
        $script:projectFile = "$(Get-Name)$($script:dotNetProjectFilter.TrimStart($script:nuGetWildcard))"
        $other = Get-Word
        $script:files = @{
            (Join-Path (Join-Path $script:pinRepo $folder) $script:npmRcFile) = @(Get-NpmRcLine $scope (Get-Url))
            (Join-Path $script:pinRepo $script:manifestFile) = ConvertTo-FixtureJson @{ dependencies = @{ $script:npmPackage = $script:npmPin; $script:publicNpm = "^$(Get-Version)" } }
            (Join-Path $script:pinRepo $script:nuGetConfigFile) = Get-NuGetConfig -Private (Get-Name) -Patterns @($script:sharedPackage)
            (Join-Path $script:pinRepo $script:projectFile) = @"
<Project><ItemGroup><PackageReference Include="$($script:sharedPackage)" Version="$($script:sharedPin)" /><PackageReference Include="$($script:publicNuGet)" Version="$(Get-Version)" /></ItemGroup></Project>
"@
            (Join-Path $script:pinRepo $other) = Get-Word
        }
        $script:listed = @($script:manifestFile, $script:projectFile, $other, "$folder/$($script:npmRcFile)", $script:nuGetConfigFile)
        Mock Get-GateChildFile { Join-Path $script:pinRepo $script:nuGetConfigFile } -ParameterFilter { $Path -eq $script:pinRepo -and $Filter -eq $script:nuGetConfigFile }
        Mock Get-GateRepoFile { $script:listed }
    }

    It 'must-find: a private-scope npm dependency and a privately mapped PackageReference, each with its pin and file' {
        $pins = Get-SharedPackagePinList -repoPath $script:pinRepo
        @($pins | ForEach-Object { "$($_.package) $($_.pin) $($_.file)" }) |
            Should -Be @("$($script:npmPackage) $($script:npmPin) $($script:manifestFile)", "$($script:sharedPackage) $($script:sharedPin) $($script:projectFile)")
    }
    It 'control: a public npm dependency, a nuget.org package and a file of neither kind pin nothing' {
        $packages = @((Get-SharedPackagePinList -repoPath $script:pinRepo) | ForEach-Object { $_.package })
        $packages | Should -Not -Contain $script:publicNpm
        $packages | Should -Not -Contain $script:publicNuGet
    }
}

Describe 'Invoke-DependencyOrderStep' {
    BeforeEach {
        $script:gateRepoPath = Join-Path $TestDrive (Get-Name)
        $script:gateDependencyOrderStep = Get-Name
        $script:package = Get-Name
        $script:major, $script:minor = (Get-GeneratedNumber), (Get-GeneratedNumber)
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }
        Mock Stop-GateRun { throw $detail }
    }

    It 'passes a repo that pins no shared package' {
        Mock Get-SharedPackagePinList { , [Collections.Generic.List[object]]::new() }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq $script:dependencyNone }
    }
    It 'passes a pin current with the local package' {
        $script:version = Get-Version
        $script:pins = Get-PinList $script:package $script:version
        Mock Get-SharedPackagePinList { , $script:pins }
        Mock Get-WorkspacePackageVersionTable { @{ $script:package = $script:version } }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq ($script:dependencyCurrent -f $script:pins.Count) }
    }
    It 'must-pass: a pin newer than a lagging local checkout of its package' {
        $script:pins = Get-PinList $script:package "$($script:major).$($script:minor + (Get-GeneratedNumber))"
        Mock Get-SharedPackagePinList { , $script:pins }
        Mock Get-WorkspacePackageVersionTable { @{ $script:package = "$($script:major).$($script:minor)" } }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq ($script:dependencyCurrent -f $script:pins.Count) }
    }
    It 'stops on a pin behind the local package' {
        $script:pins = Get-PinList $script:package "$($script:major).$($script:minor)"
        $script:local = "$($script:major).$($script:minor + (Get-GeneratedNumber))"
        $local = $script:local
        Mock Get-SharedPackagePinList { , $script:pins }
        Mock Get-WorkspacePackageVersionTable { @{ $script:package = $script:local } }
        { Invoke-DependencyOrderStep } | Should -Throw -ExpectedMessage (Get-Escaped $script:dependencyRemedy)
        $pin = Get-First $script:pins
        $script:listing = $script:dependencyListing -f ($script:dependencyBehind -f $pin.file, $script:package, $pin.pin, $local)
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $script:listing }
    }
    It 'stops on a pin whose package source is not in the workspace' {
        $script:pins = Get-PinList $script:package (Get-Version)
        Mock Get-SharedPackagePinList { , $script:pins }
        Mock Get-WorkspacePackageVersionTable { @{} }
        { Invoke-DependencyOrderStep } | Should -Throw -ExpectedMessage (Get-Escaped $script:dependencyRemedy)
        $pin = Get-First $script:pins
        $script:listing = $script:dependencyListing -f ($script:dependencyNoSource -f $pin.file, $script:package, $pin.pin)
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $script:listing }
    }
    It 'stops on a pin that is not a plain version' {
        $local = Get-Version
        $script:pins = Get-PinList $script:package "^$local"
        Mock Get-SharedPackagePinList { , $script:pins }
        $script:local = $local
        Mock Get-WorkspacePackageVersionTable { @{ $script:package = $script:local } }
        { Invoke-DependencyOrderStep } | Should -Throw -ExpectedMessage (Get-Escaped $script:dependencyRemedy)
        $pin = Get-First $script:pins
        $script:listing = $script:dependencyListing -f ($script:dependencyNotPlain -f $pin.file, $script:package, $pin.pin, $local)
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $script:listing }
    }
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
        function Test-MergeLine([string[]]$Arguments) { (Get-GitLine $Arguments) -eq (Get-GitLine ($script:originMergeArguments + $script:checkout.Default)) }
        function Test-FetchLine([string[]]$Arguments) { (Get-GitLine $Arguments) -eq (Get-GitLine $script:originFetchArguments) }
        function Get-Remedy([string]$Behind = $script:checkout.Behind) {
            $script:originBehind -f $Behind, $script:checkout.Default, ($script:originMergeRemedy -f $script:gateRepoPath, $script:checkout.Default)
        }
        function Get-MergeLine { Get-GitLine ($script:originMergeArguments + $script:checkout.Default) }
        function Get-FetchLine { Get-GitLine $script:originFetchArguments }
        function Get-MergeFailure { $script:originMergeFailed -f $script:checkout.Default, $script:checkout.MergeExit, $script:checkout.MergeOutput }
    }
    BeforeEach {
        $script:ownerName = Get-Name
        $script:variables = @{ $script:gateOwnerVariable = $script:ownerName }
        $script:gateRepoPath = Join-Path $TestDrive (Get-Name)
        $script:gateOriginStep = Get-Name
        $script:gateOriginFastForward = $null
        $script:gateOriginCatchUpFailed = $false
        $script:gateOriginChecked = $false
        Set-Checkout
        $script:gitLines = [Collections.Generic.List[string]]::new()
        $fakeGit = {
            $line = Get-GitLine $Arguments
            $script:gitLines.Add($line)
            $exit = $script:commandSucceeded
            $out = @()
            if (Test-FetchLine $Arguments) { $exit = $script:checkout.FetchExit; $out = @($script:checkout.FetchOutput) }
            elseif ($line -eq (Get-GitLine $script:originDefaultArguments)) { $exit = if ($script:checkout.Default) { $script:commandSucceeded } else { $script:commandFailed }; $out = @($script:checkout.Default) }
            elseif ($line -eq (Get-GitLine $script:originBranchArguments)) { $out = @($script:checkout.Branch) }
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
        $script:rows = [Collections.Generic.List[string]]::new()
        Mock Write-Row { $script:rows.Add("$verdict $detail") }
        Mock Stop-GateRun { throw $detail }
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
        It 'must-fail: a fetch that fails fails the probe, since the checkout cannot be shown current' {
            Set-Checkout @{ FetchExit = (Get-GeneratedNumber) }
            Assert-OriginCatchUp $script:gateRepoPath |
                Should -Be ($script:originGateFailed -f ($script:originFetchFailed -f $script:checkout.FetchExit, $script:checkout.FetchOutput))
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
        It 'must-skip: once checked, the gate body''s own catch-up fetches nothing again' {
            $null = Assert-OriginCatchUp $script:gateRepoPath
            Invoke-OriginFastForward $script:gateRepoPath
            $script:gitLines | Where-Object { $_ -eq (Get-FetchLine) } | Should -Be (Get-FetchLine)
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
