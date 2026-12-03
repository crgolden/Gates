function Get-PackageSourceFile([string]$directory) {
    if (Test-GatePath -Path (Join-Path $directory '.git')) {
        return @(Get-GateRepoFile -RepoPath $directory | Where-Object { $_ -match '(^|/)(package\.json|[^/]+\.csproj)$' })
    }
    $files = Find-GateFile -Root $directory -Include @('package.json', '*.csproj')
    return @($files | ForEach-Object { [IO.Path]::GetRelativePath($directory, $_) -replace '\\', '/' } |
            Where-Object { $_ -notmatch '(^|/)(node_modules|bin|obj)/' })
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
    if ($file -match '(^|/)package\.json$') {
        $manifest = $text | ConvertFrom-Json -AsHashtable
        if ($manifest['name'] -and $manifest['version']) { return [pscustomobject]@{ Id = $manifest['name']; Version = $manifest['version'] } }
        return $null
    }
    if ($text -notmatch '<PackageId>\s*([^<\s]+)\s*</PackageId>') { return $null }
    $id = $Matches[1]
    if ($text -match '<Version>\s*([^<\s]+)\s*</Version>') { return [pscustomobject]@{ Id = $id; Version = $Matches[1] } }
    return $null
}

function Get-AncestorDirectory([string]$repoPath, [string]$file) {
    $directories = [Collections.Generic.List[string]]::new()
    $directories.Add($repoPath)
    $current = $repoPath
    foreach ($segment in @($file -split '/' | Select-Object -SkipLast 1)) {
        $current = Join-Path $current $segment
        $directories.Add($current)
    }
    return $directories
}

function Get-PrivateNpmScopeList([string]$repoPath, [string]$file) {
    $scopes = [Collections.Generic.List[string]]::new()
    foreach ($directory in Get-AncestorDirectory -repoPath $repoPath -file $file) {
        $npmrc = Join-Path $directory '.npmrc'
        if (-not (Test-GateFile -Path $npmrc)) { continue }
        foreach ($line in Read-GateFileLine -Path $npmrc) {
            if ($line -match '^\s*(@[^:\s]+):registry\s*=\s*(\S+)' -and $Matches[2] -notmatch 'registry\.npmjs\.org') { $scopes.Add($Matches[1]) }
        }
    }
    return , $scopes
}

function Get-PrivateNuGetPatternList([string]$repoPath, [string]$file) {
    $patterns = [Collections.Generic.List[string]]::new()
    foreach ($directory in Get-AncestorDirectory -repoPath $repoPath -file $file) {
        foreach ($config in @(Get-GateChildFile -Path $directory -Filter 'nuget.config')) {
            foreach ($pattern in @(Get-NuGetConfigPrivatePattern -Path $config)) { $patterns.Add($pattern) }
        }
    }
    return , $patterns
}

function Get-NuGetConfigPrivatePattern([string]$path) {
    [xml]$doc = Read-GateFileText -Path $path
    $sources = @{}
    foreach ($add in @($doc.configuration.packageSources.add)) { if ($add.key) { $sources[$add.key] = $add.value } }
    foreach ($source in @($doc.configuration.packageSourceMapping.packageSource)) {
        if ($source -and $sources.ContainsKey($source.key) -and "$($sources[$source.key])" -notmatch 'api\.nuget\.org') {
            @($source.package) | Where-Object { $_.pattern } | ForEach-Object { $_.pattern }
        }
    }
}

function Test-NuGetPatternMatch([string]$name, [string[]]$patterns) {
    foreach ($pattern in $patterns) {
        if ([string]::Equals($name, $pattern, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        if ($pattern.EndsWith('*') -and $name.StartsWith($pattern.TrimEnd('*'), [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Get-SharedPackagePinList([string]$repoPath) {
    $pins = [Collections.Generic.List[object]]::new()
    foreach ($file in @(Get-GateRepoFile -RepoPath $repoPath)) {
        $full = Join-Path $repoPath $file
        if (-not (Test-GateFile -Path $full)) { continue }
        $found = if ($file -match '(^|/)package\.json$') { Get-NpmSharedPin -repoPath $repoPath -file $file -full $full }
            elseif ($file -match '\.(csproj|props)$') { Get-NuGetSharedPin -repoPath $repoPath -file $file -full $full }
        foreach ($pin in @($found | Where-Object { $null -ne $_ })) { $pins.Add($pin) }
    }
    return , $pins
}

function Get-NpmSharedPin([string]$repoPath, [string]$file, [string]$full) {
    $scopes = Get-PrivateNpmScopeList -repoPath $repoPath -file $file
    if ($scopes.Count -eq 0) { return }
    $manifest = Read-GateFileText -Path $full | ConvertFrom-Json -AsHashtable
    foreach ($section in 'dependencies', 'devDependencies') {
        foreach ($package in @($manifest[$section].Keys | Where-Object { $_ })) {
            if ($scopes | Where-Object { $package.StartsWith("$_/") }) {
                [ordered]@{ package = $package; pin = $manifest[$section][$package]; file = $file }
            }
        }
    }
}

function Get-NuGetSharedPin([string]$repoPath, [string]$file, [string]$full) {
    $patterns = Get-PrivateNuGetPatternList -repoPath $repoPath -file $file
    if ($patterns.Count -eq 0) { return }
    foreach ($match in [regex]::Matches((Read-GateFileText -Path $full),'<PackageReference\s+Include="([^"]+)"\s+Version="([^"]+)"')) {
        if (Test-NuGetPatternMatch -Name $match.Groups[1].Value -patterns $patterns) {
            [ordered]@{ package = $match.Groups[1].Value; pin = $match.Groups[2].Value; file = $file }
        }
    }
}

function Invoke-DependencyOrderStep {
    Use-GateModule 'GateOrigin.ps1'
    $pins = Get-SharedPackagePinList -repoPath $script:gateRepoPath
    if ($pins.Count -eq 0) { Write-Row $script:gateDependencyOrderStep 'PASS' 'pins no shared package'; return }
    $localVersions = Get-WorkspacePackageVersionTable -workspace (Split-Path -Parent $script:gateRepoPath)
    $behind = [Collections.Generic.List[string]]::new()
    foreach ($pin in $pins) {
        $local = $localVersions[$pin.package]
        if ($null -eq $local) {
            $behind.Add("$($pin.file) pins $($pin.package) $($pin.pin), but the package's source is not in the workspace, so the order cannot be checked")
            continue
        }
        $pinned = $null
        $current = $null
        if (-not [version]::TryParse($pin.pin, [ref]$pinned) -or -not [version]::TryParse($local, [ref]$current)) {
            $behind.Add("$($pin.file) pins $($pin.package) $($pin.pin) against local $local, and one of them is not a plain version")
            continue
        }
        if ($current -gt $pinned) {
            $behind.Add("$($pin.file) pins $($pin.package) $($pin.pin) but the local package is at $local")
        }
    }
    if ($behind.Count -gt 0) {
        $behind | ForEach-Object { Publish-GateLine -Text "    $_" }
        Stop-GateRun $script:gateDependencyOrderStep 'gate and publish the package, bump this repo''s pin to it, then gate this repo'
    }
    Write-Row $script:gateDependencyOrderStep 'PASS' "$($pins.Count) pin(s) current with the local package"
}

function Invoke-OriginFetch([string]$repoPath) {
    $fetched = Use-GateVariable -Environment @{ GIT_TERMINAL_PROMPT = '0'; GCM_INTERACTIVE = 'never' } -Body { Invoke-GateGitWithError -RepoPath $repoPath -Arguments @('fetch', '--quiet', 'origin') }
    [pscustomobject]@{ ExitCode = $fetched.ExitCode; Output = ($fetched.Output -join ' ').Trim() }
}

$script:gateOriginChecked = $false

function Assert-OriginCatchUp([string]$repoPath) {
    Invoke-OriginFastForward $repoPath
    $script:gateOriginChecked = $true
    if ($script:gateOriginCatchUpFailed) { return "GATE: FAILED (Current with origin: $script:gateOriginFastForward)" }
    if ([string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND')) -and $script:gateOriginFetchFailure) { return "GATE: FAILED (Current with origin: $script:gateOriginFetchFailure)" }
    $problem = (Get-OriginCurrency $repoPath).Problem
    if ($problem) { return "GATE: FAILED (Current with origin: $problem)" }
    return $null
}

function Get-OriginGitValue([string]$repoPath, [string[]]$Arguments) {
    $result = Invoke-GateGit -RepoPath $repoPath -Arguments $Arguments
    [pscustomobject]@{ ExitCode = $result.ExitCode; Value = ($result.Output -join '').Trim() }
}

function Get-OriginCurrency([string]$repoPath) {
    $default = Get-OriginGitValue $repoPath @('symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD')
    if ($default.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($default.Value)) {
        return [pscustomobject]@{ Default = $null; Problem = "origin/HEAD is not set, so the default branch is unknown: run git -C `"$repoPath`" remote set-head origin --auto" }
    }
    $default = $default.Value
    $behind = Get-OriginGitValue $repoPath @('rev-list', '--count', "HEAD..$default")
    if ($behind.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($behind.Value)) { return [pscustomobject]@{ Default = $default; Problem = "could not compare HEAD with $default" } }
    $behind = $behind.Value
    if ([int]$behind -eq 0) { return [pscustomobject]@{ Default = $default; Problem = $null } }
    if ($script:gateOriginCatchUpFailed) { return [pscustomobject]@{ Default = $default; Problem = $script:gateOriginFastForward } }
    $ahead = (Get-OriginGitValue $repoPath @('rev-list', '--count', "$default..HEAD")).Value
    $remedy = if ([int]$ahead -eq 0) { "git -C `"$repoPath`" merge --ff-only $default" }
        else { "HEAD also holds $ahead commit(s) $default lacks, so merge or rebase onto $default" }
    [pscustomobject]@{ Default = $default; Problem = "$behind commit(s) behind ${default}: set uncommitted edits aside, $remedy, reapply them, then gate" }
}

function Invoke-OriginFastForward([string]$repoPath) {
    if ($script:gateOriginChecked) { return }
    $script:gateOriginFastForward = $null
    $script:gateOriginCatchUpFailed = $false
    $script:gateOriginFetchFailure = $null
    if (-not [string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND'))) { return }
    $fetch = Invoke-OriginFetch -repoPath $repoPath
    if ($fetch.ExitCode -ne 0) {
        $script:gateOriginFetchFailure = "git fetch origin failed (exit $($fetch.ExitCode)), so this checkout cannot be shown current: $($fetch.Output)"
        return
    }
    $default = Get-OriginGitValue $repoPath @('symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD')
    if ($default.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($default.Value)) { return }
    $default = $default.Value
    $branch = Get-OriginGitValue $repoPath @('symbolic-ref', '--quiet', '--short', 'HEAD')
    if ($branch.ExitCode -ne 0) { return }
    $branch = $branch.Value
    $onDefault = [string]::Equals("origin/$branch", $default, [StringComparison]::Ordinal)
    $owner = Get-GateOwner
    $onSession = -not [string]::IsNullOrWhiteSpace($owner) -and
        [string]::Equals($branch, $owner, [StringComparison]::Ordinal)
    if (-not $onDefault -and -not $onSession) { return }
    $behind = Get-OriginGitValue $repoPath @('rev-list', '--count', "HEAD..$default")
    if ($behind.ExitCode -ne 0 -or [int]$behind.Value -eq 0) { return }
    $behind = $behind.Value
    $ahead = Get-OriginGitValue $repoPath @('rev-list', '--count', "$default..HEAD")
    if ($ahead.ExitCode -ne 0) { return }
    if ((Invoke-GateGit -RepoPath $repoPath -Arguments @('diff', '--cached', '--quiet')).ExitCode -ne 0) { return }
    if ([int]$ahead.Value -ne 0) { return }
    $merged = Invoke-GateGitWithError -RepoPath $repoPath -Arguments @('merge', '--ff-only', '--quiet', $default)
    if ($merged.ExitCode -eq 0) { $script:gateOriginFastForward = "fast-forwarded $behind commit(s) to $default"; return }
    $script:gateOriginCatchUpFailed = $true
    $script:gateOriginFastForward = "git merge --ff-only $default failed (exit $($merged.ExitCode)): $(($merged.Output -join ' ').Trim())"
}

function Get-OriginRefsSource([string]$step, [string]$repoPath) {
    if ([string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND'))) {
        $fetch = Invoke-OriginFetch -repoPath $repoPath
        if ($fetch.ExitCode -ne 0) {
            Stop-GateRun $step "git fetch origin failed (exit $($fetch.ExitCode)), so this checkout cannot be shown current: $($fetch.Output)"
        }
        return 'fetched now'
    }
    if ([string]::Equals($(Get-GateVariable 'GATE_RUN_KIND'), 'triage', [StringComparison]::Ordinal)) {
        return 'against the refs the triage runner fetched for this job'
    }
    Stop-GateRun $step "GATE_RUN_KIND '$(Get-GateVariable 'GATE_RUN_KIND')' is neither unset nor triage"
}

function Invoke-OriginCurrencyStep {
    Use-GateModule 'GateOrigin.ps1'
    $step = $script:gateOriginStep
    $repoPath = $script:gateRepoPath
    $source = Get-OriginRefsSource -step $step -repoPath $repoPath
    $currency = Get-OriginCurrency $repoPath
    if ($currency.Problem) { Stop-GateRun $step $currency.Problem }
    Write-Row $step 'PASS' "HEAD contains $($currency.Default) ($source$(if ($script:gateOriginFastForward) { "; $script:gateOriginFastForward" }))"
}
