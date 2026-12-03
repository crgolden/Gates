$script:gateVerdicts = @{}
$script:gateFingerprint = $null
$script:gateManifest = $null
$script:gateToolHashes = $null
$script:gateUsedModules = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
$script:gateLeftoverPattern = '(^|/)(StrykerOutput|\.sonarqube)/'
$script:gateLibraryRoot = $PSScriptRoot
$script:gateLibraryPrefix = 'library/'
$script:gateCarryDecisions = [ordered]@{}
$script:gatePreviousManifest = $null
$script:gatePreviousToolHashes = $null
$script:gateCarryChangedInputsShown = 20

function Test-VerdictCarry([string]$name, $verdict) {
    $modules = Get-RecordedModuleList -verdict $verdict
    $verdict -and $null -ne $modules -and $verdict.verdict -eq 'PASS' -and $verdict.fingerprint -eq (Get-StepFingerprint -Name $name -modules $modules)
}

function Get-CarriedVerdict([string]$name) {
    $own = $script:gateVerdicts[$name]
    if (Test-VerdictCarry -Name $name -verdict $own) { return $own }
    return $null
}

function Get-ChangedStepInput([string]$name, [AllowNull()][string[]]$modules, $baseline = (Get-OwnRunBaseline)) {
    if ($null -eq $baseline -or $null -eq $baseline.manifest) { return @() }
    $changes = @(Get-ChangedManifestInput -patterns (Get-StepInputPattern -Name $name) -manifest $baseline.manifest)
    if ($null -ne $baseline.tools) {
        $changes += @(Get-StepToolFile -Name $name -modules $modules | Where-Object { $script:gateToolHashes[$_] -ne $baseline.tools[$_] } |
                ForEach-Object { "$script:gateLibraryPrefix$_ (changed)" })
    }
    return $changes
}

function Get-ChangedManifestInput([string[]]$patterns, $manifest) {
    $files = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
    foreach ($file in @($script:gateManifest.Keys) + @($manifest.Keys)) { [void]$files.Add([string]$file) }
    foreach ($file in $files) {
        $now = $script:gateManifest[$file]
        $before = $manifest[$file]
        if ($now -ne $before -and (Test-StepInputMatch -file $file -patterns $patterns)) {
            "$file ($(if ($null -eq $before) { 'added' } elseif ($null -eq $now) { 'removed' } else { 'changed' }))"
        }
    }
}

function Get-OwnRunBaseline {
    [ordered]@{ manifest = $script:gatePreviousManifest; tools = $script:gatePreviousToolHashes }
}

function Get-OwnStepPass([string]$name) {
    $own = $script:gateVerdicts[$name]
    if ($own -is [Collections.IDictionary] -and $own['verdict'] -eq 'PASS' -and $null -ne (Get-RecordedModuleList -verdict $own)) { return $own }
    return $null
}

function Get-StepCarryDecision([string]$name) {
    if (Test-VolatileStep $name) { return [ordered]@{ decision = 'owed'; reason = 'volatile: it runs every time' } }
    $carried = Get-CarriedVerdict $name
    if ($carried) { return [ordered]@{ decision = 'carried'; passedAt = $carried.at } }
    $own = $script:gateVerdicts[$name]
    $pass = Get-OwnStepPass -Name $name
    $decision = [ordered]@{ decision = 'owed'; reason = (Get-OwedReason -own $own -pass $pass) }
    if ($null -eq $pass) { return $decision }
    $changed = @(Get-ChangedStepInput -Name $name -modules (Get-RecordedModuleList -verdict $pass))
    if ($changed.Count) { $decision['changedInputs'] = $changed }
    return $decision
}

function Get-OwedReason($own, $pass) {
    if (-not $own) { return 'no PASS recorded for it' }
    if ($own.verdict -ne 'PASS') { return "its own last verdict was $($own.verdict)" }
    if ($null -eq $pass) { return 'its PASS was recorded before verdicts named their modules' }
    return 'its inputs changed since its PASS'
}

function Format-CarryDecision($decision) {
    if ($decision.decision -ceq 'carried') { return "carries the PASS of $($decision.passedAt)" }
    $changed = @($decision['changedInputs'] | Where-Object { $_ })
    if (-not $changed.Count) { return $decision.reason }
    $shown = @($changed | Select-Object -First $script:gateCarryChangedInputsShown)
    $more = if ($changed.Count -gt $shown.Count) { " and $($changed.Count - $shown.Count) more" } else { '' }
    return "$($decision.reason): $($shown -join ', ')$more"
}

function Use-GateModule([string]$module) {
    [void]$script:gateUsedModules.Add($module)
}

function Get-RecordedModuleList($verdict) {
    if ($verdict -is [Collections.IDictionary] -and $verdict.Contains('modules')) { return , [string[]]@($verdict['modules']) }
    return $null
}

$script:gateAdapterPattern = 'IO\.ps1$'

function Get-StepToolFile([string]$name, [AllowNull()][string[]]$modules, [AllowNull()][Collections.IDictionary]$tools = $script:gateToolHashes) {
    $files = @()
    foreach ($catalog in @($script:gateCatalogToolFiles.Keys)) {
        if ($name.StartsWith($catalog, [StringComparison]::Ordinal)) { $files += $script:gateCatalogToolFiles[$catalog] }
    }
    $files += @($modules)
    if ($tools) { $files += @($tools.Keys | Where-Object { $_ -cmatch $script:gateAdapterPattern }) }
    return @($files | Where-Object { $_ } | Sort-Object -Unique)
}

$script:gateStepBlockHashes = @{}

function Resolve-ExpandableStepName([Management.Automation.Language.ExpandableStringExpressionAst]$Ast) {
    $text = $Ast.Value
    foreach ($nested in $Ast.NestedExpressions) {
        if ($nested -isnot [Management.Automation.Language.VariableExpressionAst]) { return $null }
        $value = $ExecutionContext.SessionState.PSVariable.GetValue($nested.VariablePath.UserPath)
        if ($null -eq $value) { return $null }
        $text = $text.Replace($nested.Extent.Text, [string]$value)
    }
    return $text
}

function Resolve-GateStepName($Ast, [Collections.IDictionary]$Assignments, [int]$Depth = 0) {
    if ($Depth -gt 3 -or $null -eq $Ast) { return $null }
    if ($Ast -is [Management.Automation.Language.StringConstantExpressionAst]) { return $Ast.Value }
    if ($Ast -is [Management.Automation.Language.ExpandableStringExpressionAst]) { return Resolve-ExpandableStepName -Ast $Ast }
    if ($Ast -isnot [Management.Automation.Language.VariableExpressionAst]) { return $null }
    $key = $Ast.VariablePath.UserPath.ToLowerInvariant()
    if (-not $Assignments.Contains($key)) { return $null }
    return Resolve-GateStepName -Ast $Assignments[$key] -Assignments $Assignments -Depth ($Depth + 1)
}

function Get-GateScriptAssignment($Ast) {
    $assignments = [Collections.Specialized.OrderedDictionary]::new()
    $found = $Ast.FindAll({
            $args[0] -is [Management.Automation.Language.AssignmentStatementAst] -and
            $args[0].Left -is [Management.Automation.Language.VariableExpressionAst] -and
            $args[0].Right -is [Management.Automation.Language.CommandExpressionAst]
        }, $true)
    foreach ($assignment in $found) {
        $key = $assignment.Left.VariablePath.UserPath.ToLowerInvariant()
        if (-not $assignments.Contains($key)) { $assignments[$key] = $assignment.Right.Expression }
    }
    return , $assignments
}

function Get-StepNameArgument($Call) {
    $elements = @($Call.CommandElements)
    for ($index = 1; $index -lt $elements.Count; $index++) {
        $element = $elements[$index]
        if ($element -isnot [Management.Automation.Language.CommandParameterAst] -or $element.ParameterName -ne 'Name') { continue }
        if ($element.Argument) { return $element.Argument }
        if ($index + 1 -lt $elements.Count) { return $elements[$index + 1] }
        return $null
    }
    return $null
}

function Get-GateStepCall($Ast) {
    $assignments = Get-GateScriptAssignment -Ast $Ast
    $calls = $Ast.FindAll({ $args[0] -is [Management.Automation.Language.CommandAst] -and $args[0].GetCommandName() -eq 'Invoke-GateStep' }, $true)
    foreach ($call in $calls) {
        $name = Resolve-GateStepName -Ast (Get-StepNameArgument -Call $call) -Assignments $assignments
        if ($name) { [pscustomobject]@{ Name = $name; Start = $call.Extent.StartOffset; Text = $call.Extent.Text } }
    }
}

function Get-GateStepBlockHash([string]$Path, [string]$FileHash) {
    if ($script:gateStepBlockHashes.Contains($FileHash)) { return $script:gateStepBlockHashes[$FileHash] }
    $hashes = @{}
    $errors = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput((Read-GateFileText -Path $Path), [ref]$null, [ref]$errors)
    if (-not $errors) {
        $unique = @(Get-GateStepCall -Ast $ast | Group-Object Name | Where-Object Count -EQ 1 | ForEach-Object { $_.Group[0] })
        $prelude = $ast.Extent.Text
        foreach ($call in @($unique | Sort-Object Start -Descending)) {
            $prelude = $prelude.Remove($call.Start - $ast.Extent.StartOffset, $call.Text.Length)
        }
        $sha = [Security.Cryptography.SHA256]::Create()
        foreach ($call in $unique) {
            $hashes[$call.Name] = [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("$prelude`n$($call.Text)")))
        }
    }
    $script:gateStepBlockHashes[$FileHash] = $hashes
    return $hashes
}

function Get-ManifestEntryHash([string]$Name, [string]$File, [string]$Hash) {
    if ($File -cne $script:gateScriptName -or -not $script:gateRepoPath) { return $Hash }
    $path = Join-Path $script:gateRepoPath $script:gateScriptName
    if (-not (Test-GateFile -Path $path)) { return $Hash }
    $own = (Get-GateStepBlockHash -Path $path -FileHash $Hash)[$Name]
    if ($own) { return $own }
    return $Hash
}

$script:gateScriptName = 'gate.ps1'

function Get-StepFingerprint([string]$name, $manifest = $script:gateManifest, $tools = $script:gateToolHashes, [AllowNull()][string[]]$modules = $null) {
    $patterns = @(Get-StepInputPattern -Name $name)
    $declared = Get-LongestStepPrefix -Name $name -candidates @($script:gateStepInputs.Keys)
    $unmatched = [Collections.Generic.List[string]]::new()
    foreach ($pattern in $patterns) { if ($declared -and $pattern -ne '*') { $unmatched.Add($pattern) } }
    $builder = [Text.StringBuilder]::new()
    foreach ($file in $manifest.Keys) {
        for ($index = $unmatched.Count - 1; $index -ge 0; $index--) {
            if ($file -like $unmatched[$index].TrimStart('!')) { $unmatched.RemoveAt($index) }
        }
        if (Test-StepInputMatch -file $file -patterns $patterns) {
            [void]$builder.Append($file).Append(':').Append((Get-ManifestEntryHash -Name $name -File $file -Hash $manifest[$file])).Append("`n")
        }
    }
    if ($unmatched.Count -gt 0) {
        Stop-GateRun 'Step inputs declared' ("'{0}' input '{1}' matches no file the gate fingerprints" -f $name, ($unmatched -join "', '"))
    }
    foreach ($file in Get-StepToolFile -Name $name -modules $modules -tools $tools) {
        [void]$builder.Append($script:gateLibraryPrefix).Append($file).Append(':').Append($tools[$file]).Append("`n")
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    return [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($builder.ToString())))
}

function Get-GateManifest([string]$repoPath) {
    $files = [string[]]@(Get-GateRepoFile -RepoPath $repoPath |
        Where-Object { $_ -notmatch '(?i)\.md$' -and $_ -notmatch '^\.github/' -and $_ -notmatch $script:gateLeftoverPattern })
    [Array]::Sort($files, [StringComparer]::Ordinal)
    $manifest = [ordered]@{}
    foreach ($file in $files) {
        $full = Join-Path $repoPath $file
        if (Test-GateFile -Path $full) { $manifest[$file] = Get-GateFileHash -Path $full }
    }
    return $manifest
}

function Get-GateToolManifest {
    $names = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
    foreach ($file in Get-GateChildFile -Path $script:gateLibraryRoot -Filter 'Gate*.ps1') { [void]$names.Add([IO.Path]::GetFileName($file)) }
    foreach ($files in @($script:gateCatalogToolFiles.Values)) { foreach ($file in $files) { [void]$names.Add($file) } }
    $hashes = [ordered]@{}
    foreach ($file in $names) {
        $full = Join-Path $script:gateLibraryRoot $file
        if (Test-GateFile -Path $full) { $hashes[$file] = Get-GateFileHash -Path $full }
    }
    return $hashes
}

function Get-GateFingerprint([string]$repoPath, $manifest = $null, $tools = $null) {
    if ($null -eq $manifest) { $manifest = Get-GateManifest $repoPath }
    if ($null -eq $tools) { $tools = Get-GateToolManifest }
    $builder = [Text.StringBuilder]::new()
    foreach ($file in $manifest.Keys) { [void]$builder.Append($file).Append(':').Append($manifest[$file]).Append("`n") }
    foreach ($file in $tools.Keys) { [void]$builder.Append($script:gateLibraryPrefix).Append($file).Append(':').Append($tools[$file]).Append("`n") }
    $sha = [Security.Cryptography.SHA256]::Create()
    return [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($builder.ToString())))
}

function Save-StepVerdict([string]$name, [string]$verdict) {
    if (-not $script:gateVerdictsFile) { return }
    $modules = [string[]]@($script:gateUsedModules)
    $script:gateVerdicts[$name] = @{ verdict = $verdict; fingerprint = (Get-StepFingerprint -Name $name -modules $modules); modules = $modules; at = (Get-Date).ToString('o') }
    Write-GateStateFile $script:gateVerdictsFile ($script:gateVerdicts | ConvertTo-Json -Depth 4)
}

function Get-GateDrift {
    if (-not $script:gateVerdictsFile) { return $null }
    $manifestNow = Get-GateManifest $script:gateRepoPath
    $toolsNow = Get-GateToolManifest
    if ((Get-GateFingerprint -repoPath $script:gateRepoPath -manifest $manifestNow -tools $toolsNow) -eq $script:gateFingerprint) { return $null }
    $moved = foreach ($name in @($script:gateVerdicts.Keys)) {
        $modules = Get-RecordedModuleList -verdict $script:gateVerdicts[$name]
        $atStart = Get-StepFingerprint -Name $name -modules $modules
        if ($script:gateVerdicts[$name].fingerprint -eq $atStart -and (Get-StepFingerprint -Name $name -manifest $manifestNow -tools $toolsNow -modules $modules) -ne $atStart) { $name }
    }
    [pscustomobject]@{ Steps = @($moved) }
}

function Revoke-StepVerdict {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(ValueFromPipeline)][string]$Name)
    begin { $revoked = 0 }
    process {
        if ($Name -and $PSCmdlet.ShouldProcess($Name, 'Revoke step verdict')) {
            $script:gateVerdicts.Remove($Name)
            $revoked++
        }
    }
    end {
        if ($PSCmdlet.ShouldProcess($script:gateVerdictsFile, 'Write step verdicts')) {
            Write-GateStateFile $script:gateVerdictsFile ($script:gateVerdicts | ConvertTo-Json -Depth 4)
        }
        Publish-GateLine -Text "INPUTS CHANGED DURING THE GATE: $revoked step verdict(s) whose inputs moved will not be carried"
    }
}
