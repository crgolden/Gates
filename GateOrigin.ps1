Set-StrictMode -Version Latest
$script:gateOriginModule = Split-Path -Leaf $PSCommandPath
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
$script:originRemote = 'origin'
$script:originRemotePrefix = "$($script:originRemote)/"
$script:originQuietEnvironment = @{ GIT_TERMINAL_PROMPT = '0'; GCM_INTERACTIVE = 'never' }
$script:originFetchArguments = @('fetch', '--quiet', $script:originRemote)
$script:originDefaultArguments = @('symbolic-ref', '--quiet', '--short', "refs/remotes/$($script:originRemote)/HEAD")
$script:originBranchArguments = @('symbolic-ref', '--quiet', '--short', 'HEAD')
$script:originStagedArguments = @('diff', '--cached', '--quiet')
$script:originMergeArguments = @('merge', '--ff-only', '--quiet')
$script:originCountArguments = @('rev-list', '--count')
$script:originBehindRange = 'HEAD..{0}'
$script:originAheadRange = '{0}..HEAD'
$script:originGateFailed = 'GATE: FAILED (Current with origin: {0})'
$script:originNoDefault = "$($script:originRemote)/HEAD is not set, so the default branch is unknown: run git -C `"{0}`" remote set-head $($script:originRemote) --auto"
$script:originNoCompare = 'could not compare HEAD with {0}'
$script:originMergeRemedy = 'git -C "{0}" merge --ff-only {1}'
$script:originDivergedRemedy = 'HEAD also holds {0} commit(s) {1} lacks, so merge or rebase onto {1}'
$script:originBehind = '{0} commit(s) behind {1}: set uncommitted edits aside, {2}, reapply them, then gate'
$script:originFetchFailed = "git fetch $($script:originRemote) failed (exit {0}), so this checkout cannot be shown current: {1}"
$script:originFastForwarded = 'fast-forwarded {0} commit(s) to {1}'
$script:originMergeFailed = 'git merge --ff-only {0} failed (exit {1}): {2}'
$script:originOutputJoin = ' '
$script:originFetchedNow = 'fetched now'
$script:originTriageRefs = 'against the refs the triage runner fetched for this job'
$script:originPassDetail = 'HEAD contains {0} ({1})'
$script:originLevel = 0
$script:originSourceJoin = '; '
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
    Use-GateModule $script:gateOriginModule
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

function Get-OriginCount([string]$RepoPath, [string]$Range) {
    Get-GateGitValue -RepoPath $RepoPath -Arguments ($script:originCountArguments + $Range)
}

function Invoke-OriginFetch([string]$repoPath) {
    $fetched = Use-GateVariable -Environment $script:originQuietEnvironment -Body { Invoke-GateGitWithError -RepoPath $repoPath -Arguments $script:originFetchArguments }
    [pscustomobject]@{ ExitCode = $fetched.ExitCode; Output = ($fetched.Output -join $script:originOutputJoin).Trim() }
}

$script:gateOriginChecked = $false
$script:gateOriginFastForward = $null
$script:gateOriginCatchUpFailed = $false
$script:gateOriginFetchFailure = $null

function Assert-OriginCatchUp([string]$repoPath) {
    Invoke-OriginFastForward $repoPath
    $script:gateOriginChecked = $true
    if ($script:gateOriginCatchUpFailed) { return $script:originGateFailed -f $script:gateOriginFastForward }
    if ([string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable)) -and $script:gateOriginFetchFailure) { return $script:originGateFailed -f $script:gateOriginFetchFailure }
    $problem = (Get-OriginCurrency $repoPath).Problem
    if ($problem) { return $script:originGateFailed -f $problem }
    return $null
}

function Get-OriginCurrency([string]$repoPath) {
    $default = Get-GateGitValue -RepoPath $repoPath -Arguments $script:originDefaultArguments
    if ($null -eq $default) {
        return [pscustomobject]@{ Default = $null; Problem = $script:originNoDefault -f $repoPath }
    }
    $behind = Get-OriginCount -RepoPath $repoPath -Range ($script:originBehindRange -f $default)
    if ($null -eq $behind) { return [pscustomobject]@{ Default = $default; Problem = $script:originNoCompare -f $default } }
    if ([int]$behind -eq $script:originLevel) { return [pscustomobject]@{ Default = $default; Problem = $null } }
    if ($script:gateOriginCatchUpFailed) { return [pscustomobject]@{ Default = $default; Problem = $script:gateOriginFastForward } }
    $ahead = Get-OriginCount -RepoPath $repoPath -Range ($script:originAheadRange -f $default)
    $remedy = if ([int]$ahead -eq $script:originLevel) { $script:originMergeRemedy -f $repoPath, $default }
        else { $script:originDivergedRemedy -f $ahead, $default }
    [pscustomobject]@{ Default = $default; Problem = $script:originBehind -f $behind, $default, $remedy }
}

function Invoke-OriginFastForward([string]$repoPath) {
    if ($script:gateOriginChecked) { return }
    $script:gateOriginFastForward = $null
    $script:gateOriginCatchUpFailed = $false
    $script:gateOriginFetchFailure = $null
    if (-not [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))) { return }
    $fetch = Invoke-OriginFetch -repoPath $repoPath
    if ($fetch.ExitCode -ne $script:commandSucceeded) {
        $script:gateOriginFetchFailure = $script:originFetchFailed -f $fetch.ExitCode, $fetch.Output
        return
    }
    $default = Get-GateGitValue -RepoPath $repoPath -Arguments $script:originDefaultArguments
    if ($null -eq $default) { return }
    $branch = Get-GateGitValue -RepoPath $repoPath -Arguments $script:originBranchArguments
    if ($null -eq $branch) { return }
    $onDefault = [string]::Equals($script:originRemotePrefix + $branch, $default, [StringComparison]::Ordinal)
    $owner = Get-GateOwner
    $onSession = -not [string]::IsNullOrWhiteSpace($owner) -and
        [string]::Equals($branch, $owner, [StringComparison]::Ordinal)
    if (-not $onDefault -and -not $onSession) { return }
    $behind = Get-OriginCount -RepoPath $repoPath -Range ($script:originBehindRange -f $default)
    if ($null -eq $behind -or [int]$behind -eq $script:originLevel) { return }
    $ahead = Get-OriginCount -RepoPath $repoPath -Range ($script:originAheadRange -f $default)
    if ($null -eq $ahead) { return }
    if ((Invoke-GateGit -RepoPath $repoPath -Arguments $script:originStagedArguments).ExitCode -ne $script:commandSucceeded) { return }
    if ([int]$ahead -ne $script:originLevel) { return }
    $merged = Invoke-GateGitWithError -RepoPath $repoPath -Arguments ($script:originMergeArguments + $default)
    if ($merged.ExitCode -eq $script:commandSucceeded) { $script:gateOriginFastForward = $script:originFastForwarded -f $behind, $default; return }
    $script:gateOriginCatchUpFailed = $true
    $script:gateOriginFastForward = $script:originMergeFailed -f $default, $merged.ExitCode, ($merged.Output -join $script:originOutputJoin).Trim()
}

function Get-OriginRefsSource([string]$step, [string]$repoPath) {
    $kind = Get-GateVariable $script:gateRunKindVariable
    if ([string]::IsNullOrWhiteSpace($kind)) {
        $fetch = Invoke-OriginFetch -repoPath $repoPath
        if ($fetch.ExitCode -ne $script:commandSucceeded) {
            Stop-GateRun $step ($script:originFetchFailed -f $fetch.ExitCode, $fetch.Output)
        }
        return $script:originFetchedNow
    }
    if ([string]::Equals($kind, $script:gateTriageRunKind, [StringComparison]::Ordinal)) {
        return $script:originTriageRefs
    }
    Stop-GateRun $step ($script:gateRunKindRefusal -f $script:gateRunKindVariable, $kind, $script:gateTriageRunKind)
}

function Invoke-OriginCurrencyStep {
    Use-GateModule $script:gateOriginModule
    $step = $script:gateOriginStep
    $repoPath = $script:gateRepoPath
    $source = Get-OriginRefsSource -step $step -repoPath $repoPath
    $currency = Get-OriginCurrency $repoPath
    if ($currency.Problem) { Stop-GateRun $step $currency.Problem }
    $sources = @($source, $script:gateOriginFastForward) | Where-Object { $_ }
    Write-Row $step $script:gatePassVerdict ($script:originPassDetail -f $currency.Default, ($sources -join $script:originSourceJoin))
}
