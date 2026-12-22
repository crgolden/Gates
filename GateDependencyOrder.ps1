Set-StrictMode -Version Latest
$script:gateDependencyOrderModule = Split-Path -Leaf $PSCommandPath
$script:dotNetProjectFilter = '*.csproj'
$script:dotNetProjectExtensions = @('csproj', 'props')
$script:packageSkippedFolders = @('node_modules', 'bin', 'obj')
$script:npmRcFile = '.npmrc'
$script:npmRegistryKey = ':registry'
$script:npmPublicRegistry = 'registry.npmjs.org'
$script:npmDependencySections = @('dependencies', 'devDependencies')
$script:npmPackageName = 'name'
$script:npmPackageVersion = 'version'
$script:nuGetConfigFile = 'nuget.config'
$script:nuGetPublicSource = 'api.nuget.org'
$script:nuGetWildcard = '*'
$script:nuGetSourcePath = '/configuration/packageSources/add'
$script:nuGetMappingPath = '/configuration/packageSourceMapping/packageSource'
$script:nuGetPackageElement = 'package'
$script:nuGetKeyAttribute = 'key'
$script:nuGetValueAttribute = 'value'
$script:nuGetPatternAttribute = 'pattern'
$script:dependencyNone = 'pins no shared package'
$script:dependencyNoSource = "{0} pins {1} {2}, but the package's source is not in the workspace, so the order cannot be checked"
$script:dependencyNotPlain = '{0} pins {1} {2} against local {3}, and one of them is not a plain version'
$script:dependencyBehind = '{0} pins {1} {2} but the local package is at {3}'
$script:dependencyListing = '    {0}'
$script:dependencyRemedy = "gate and publish the package, bump this repo's pin to it, then gate this repo"
$script:dependencyCurrent = '{0} pin(s) current with the local package'
$script:packageSourcePatternFormat = '(^|/)({0}|[^/]+\.csproj)$'
$script:packageIdPattern = [regex]::new('<PackageId>\s*([^<\s]+)\s*</PackageId>', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
$script:packageVersionPattern = [regex]::new('<Version>\s*([^<\s]+)\s*</Version>', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
$script:packageValueGroup = 1
$script:repoPathSeparator = '/'
$script:fileNameSegmentCount = 1
$script:npmScopePatternFormat = '^\s*(@[^:\s]+){0}\s*=\s*(\S+)'
$script:npmScopeGroup = 1
$script:npmRegistryGroup = 2
$script:packageReferencePattern = '<PackageReference\s+Include="([^"]+)"\s+Version="([^"]+)"'
$script:packageReferenceNameGroup = 1
$script:packageReferenceVersionGroup = 2

function Get-PackageSourceFile([string]$directory) {
    $manifest = [regex]::Escape($script:nodePackageManifest)
    if (Test-GatePath -Path (Join-Path $directory $script:gitFolder)) {
        $sourcePattern = $script:packageSourcePatternFormat -f $manifest
        return @(Get-GateRepoFile -RepoPath $directory | Where-Object { $_ -match $sourcePattern })
    }
    $skipped = ($script:packageSkippedFolders | ForEach-Object { [regex]::Escape($_) }) -join '|'
    $files = Find-GateFile -Root $directory -Include @($script:nodePackageManifest, $script:dotNetProjectFilter)
    return @($files | ForEach-Object { [IO.Path]::GetRelativePath($directory, $_) -replace '\\', '/' } |
            Where-Object { $_ -notmatch "(^|/)($skipped)/" })
}

function Test-NpmManifestPath([string]$File) {
    $File -match ('(^|/)' + [regex]::Escape($script:nodePackageManifest) + '$')
}

function Get-WorkspacePackageVersionTable([string]$workspace) {
    $versions = @{}
    foreach ($directory in @(Get-GateChildDirectory -Path $workspace)) {
        foreach ($file in Get-PackageSourceFile -directory $directory) {
            $full = Join-Path $directory $file
            $package = $null
            if (Test-GateFile -Path $full) {
                try { $package = Get-PackageIdentity -file $file -text (Read-GateFileText -Path $full) }
                catch [ArgumentException] { $package = $null }
            }
            if ($package) { $versions[$package.Id] = $package.Version }
        }
    }
    return $versions
}

function Get-PackageIdentity([string]$file, [string]$text) {
    if (Test-NpmManifestPath $file) {
        $manifest = $text | ConvertFrom-Json -AsHashtable
        if ($manifest[$script:npmPackageName] -and $manifest[$script:npmPackageVersion]) {
            return [pscustomobject]@{ Id = $manifest[$script:npmPackageName]; Version = $manifest[$script:npmPackageVersion] }
        }
        return $null
    }
    $id = $script:packageIdPattern.Match($text)
    if (-not $id.Success) { return $null }
    $version = $script:packageVersionPattern.Match($text)
    if ($version.Success) { return [pscustomobject]@{ Id = $id.Groups[$script:packageValueGroup].Value; Version = $version.Groups[$script:packageValueGroup].Value } }
    return $null
}

function Get-AncestorDirectory([string]$repoPath, [string]$file) {
    $directories = [Collections.Generic.List[string]]::new()
    $directories.Add($repoPath)
    $current = $repoPath
    $segments = @($file -split $script:repoPathSeparator)
    foreach ($segment in @([Linq.Enumerable]::SkipLast([string[]]$segments, $script:fileNameSegmentCount))) {
        $current = Join-Path $current $segment
        $directories.Add($current)
    }
    return $directories
}

function Get-PrivateNpmScopeList([string]$repoPath, [string]$file) {
    $scopes = [Collections.Generic.List[string]]::new()
    $pattern = [regex]::new(($script:npmScopePatternFormat -f [regex]::Escape($script:npmRegistryKey)), [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    foreach ($directory in Get-AncestorDirectory -repoPath $repoPath -file $file) {
        $npmrc = Join-Path $directory $script:npmRcFile
        if (-not (Test-GateFile -Path $npmrc)) { continue }
        foreach ($line in Read-GateFileLine -Path $npmrc) {
            $scope = $pattern.Match($line)
            if ($scope.Success -and -not $scope.Groups[$script:npmRegistryGroup].Value.Contains($script:npmPublicRegistry, [StringComparison]::OrdinalIgnoreCase)) { $scopes.Add($scope.Groups[$script:npmScopeGroup].Value) }
        }
    }
    return , $scopes
}

function Get-PrivateNuGetPatternList([string]$repoPath, [string]$file) {
    $patterns = [Collections.Generic.List[string]]::new()
    foreach ($directory in Get-AncestorDirectory -repoPath $repoPath -file $file) {
        foreach ($config in @(Get-GateChildFile -Path $directory -Filter $script:nuGetConfigFile)) {
            foreach ($pattern in @(Get-NuGetConfigPrivatePattern -Path $config)) { $patterns.Add($pattern) }
        }
    }
    return , $patterns
}

function Get-NuGetConfigPrivatePattern([string]$path) {
    [xml]$doc = Read-GateFileText -Path $path
    $sources = @{}
    foreach ($add in @($doc.SelectNodes($script:nuGetSourcePath))) {
        $key = $add.GetAttribute($script:nuGetKeyAttribute)
        if ($key) { $sources[$key] = $add.GetAttribute($script:nuGetValueAttribute) }
    }
    foreach ($source in @($doc.SelectNodes($script:nuGetMappingPath))) {
        $key = $source.GetAttribute($script:nuGetKeyAttribute)
        if ($key -and $sources.ContainsKey($key) -and -not "$($sources[$key])".Contains($script:nuGetPublicSource, [StringComparison]::OrdinalIgnoreCase)) {
            @($source.SelectNodes($script:nuGetPackageElement)) | ForEach-Object { $_.GetAttribute($script:nuGetPatternAttribute) } | Where-Object { $_ }
        }
    }
}

function Test-NuGetPatternMatch([string]$name, [string[]]$patterns) {
    foreach ($pattern in $patterns) {
        if ([string]::Equals($name, $pattern, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        if ($pattern.EndsWith($script:nuGetWildcard) -and $name.StartsWith($pattern.TrimEnd($script:nuGetWildcard), [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Get-SharedPackagePinList([string]$repoPath) {
    $pins = [Collections.Generic.List[object]]::new()
    $projects = '\.(' + (($script:dotNetProjectExtensions | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')$'
    foreach ($file in @(Get-GateRepoFile -RepoPath $repoPath)) {
        $full = Join-Path $repoPath $file
        if (-not (Test-GateFile -Path $full)) { continue }
        $found = if (Test-NpmManifestPath $file) { Get-NpmSharedPin -repoPath $repoPath -file $file -full $full }
            elseif ($file -match $projects) { Get-NuGetSharedPin -repoPath $repoPath -file $file -full $full }
        foreach ($pin in @($found | Where-Object { $null -ne $_ })) { $pins.Add($pin) }
    }
    return , $pins
}

function Get-NpmSharedPin([string]$repoPath, [string]$file, [string]$full) {
    $scopes = Get-PrivateNpmScopeList -repoPath $repoPath -file $file
    if (-not $scopes.Count) { return }
    $manifest = Read-GateFileText -Path $full | ConvertFrom-Json -AsHashtable
    foreach ($section in $script:npmDependencySections) {
        if ($manifest[$section] -isnot [Collections.IDictionary]) { continue }
        foreach ($package in @($manifest[$section].Keys | Where-Object { $_ })) {
            if ($scopes | Where-Object { $package.StartsWith("$_/") }) {
                [ordered]@{ package = $package; pin = $manifest[$section][$package]; file = $file }
            }
        }
    }
}

function Get-NuGetSharedPin([string]$repoPath, [string]$file, [string]$full) {
    $patterns = Get-PrivateNuGetPatternList -repoPath $repoPath -file $file
    if (-not $patterns.Count) { return }
    foreach ($match in [regex]::Matches((Read-GateFileText -Path $full), $script:packageReferencePattern)) {
        $package = $match.Groups[$script:packageReferenceNameGroup].Value
        if (Test-NuGetPatternMatch -Name $package -patterns $patterns) {
            [ordered]@{ package = $package; pin = $match.Groups[$script:packageReferenceVersionGroup].Value; file = $file }
        }
    }
}

function Invoke-DependencyOrderStep {
    Use-GateModule $script:gateDependencyOrderModule
    $pins = Get-SharedPackagePinList -repoPath $script:gateRepoPath
    if (-not $pins.Count) { Write-Row $script:gateDependencyOrderStep $script:gatePassVerdict $script:dependencyNone; return }
    $localVersions = Get-WorkspacePackageVersionTable -workspace (Split-Path -Parent $script:gateRepoPath)
    $behind = [Collections.Generic.List[string]]::new()
    foreach ($pin in $pins) {
        $local = $localVersions[$pin.package]
        if ($null -eq $local) {
            $behind.Add(($script:dependencyNoSource -f $pin.file, $pin.package, $pin.pin))
            continue
        }
        $pinned = $null
        $current = $null
        if (-not [version]::TryParse($pin.pin, [ref]$pinned) -or -not [version]::TryParse($local, [ref]$current)) {
            $behind.Add(($script:dependencyNotPlain -f $pin.file, $pin.package, $pin.pin, $local))
            continue
        }
        if ($current -gt $pinned) {
            $behind.Add(($script:dependencyBehind -f $pin.file, $pin.package, $pin.pin, $local))
        }
    }
    if ($behind.Count) {
        $behind | ForEach-Object { Publish-GateLine -Text ($script:dependencyListing -f $_) }
        Stop-GateRun $script:gateDependencyOrderStep $script:dependencyRemedy
    }
    Write-Row $script:gateDependencyOrderStep $script:gatePassVerdict ($script:dependencyCurrent -f $pins.Count)
}
