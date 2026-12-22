#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateNode.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateDependencyOrder.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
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
    BeforeAll {
        Mock Get-GateChildFile { Join-Path $script:pinRepo $script:nuGetConfigFile } -ParameterFilter { $Path -eq $script:pinRepo -and $Filter -eq $script:nuGetConfigFile }
        Mock Get-GateRepoFile { $script:listed }
    }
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
    BeforeAll {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }
        Mock Stop-GateRun { throw $detail }
    }
    BeforeEach {
        $script:gateRepoPath = Join-Path $TestDrive (Get-Name)
        $script:gateDependencyOrderStep = Get-Name
        $script:package = Get-Name
        $script:major, $script:minor = (Get-GeneratedNumber), (Get-GeneratedNumber)
    }

    It 'passes a repo that pins no shared package' {
        Mock Get-SharedPackagePinList { , [Collections.Generic.List[object]]::new() }
        Invoke-DependencyOrderStep
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq $script:dependencyNone }
    }
    It 'must-name: the step records its own module, so a change to it alone owes the step again' {
        Mock Get-SharedPackagePinList { , [Collections.Generic.List[object]]::new() }
        $script:used = [Collections.Generic.List[string]]::new()
        Mock Use-GateModule { $script:used.Add($module) }
        Invoke-DependencyOrderStep
        @($script:used | Where-Object { $_ -eq $script:gateDependencyOrderModule }) | Should -Be @($script:gateDependencyOrderModule)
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
