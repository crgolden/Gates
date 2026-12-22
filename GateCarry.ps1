Set-StrictMode -Version Latest
$script:gateVerdicts = @{}
$script:gateFingerprint = $null
$script:gateManifest = $null
$script:gateToolHashes = $null
$script:gateUsedModules = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
$script:gateLeftoverFolders = @('StrykerOutput', '.sonarqube')
$script:gateLeftoverPattern = '(^|/)(' + (@($script:gateLeftoverFolders | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')/'
$script:gateLibraryRoot = $PSScriptRoot
$script:gateLibraryPrefix = 'library/'
$script:gateCarryDecisions = [ordered]@{}
$script:gatePreviousManifest = $null
$script:gatePreviousToolHashes = $null
$script:gateCarryChangedInputsShown = 20
$script:scriptRootVariable = '$PSScriptRoot'
$script:joinPathCommand = 'Join-Path'
$script:RE_SCRIPT_ROOT_PATH = [regex]::new([regex]::Escape($script:scriptRootVariable) + '[\\/](?<path>[^"''\s)]+)|' + [regex]::Escape($script:joinPathCommand) + '\s+' + [regex]::Escape($script:scriptRootVariable) + '\s+''(?<path>[^'']+)''')
$script:gateCatalogToolFiles = $null
$script:carryScriptExtension = '.ps1'
$script:carryPathGroup = 'path'
$script:carryNameRootDepth = 0
$script:carryNameMaxDepth = 3
$script:carryNameDepthStep = 1
$script:carryFirstArgumentIndex = 1
$script:carryParameterValueOffset = 1
$script:carrySoleStep = 1
$script:carryLineBreak = "`n"
$script:carryVerdictJsonDepth = 6
$script:carryNoneRevoked = 0
$script:carryRevokeAction = 'Revoke step verdict'
$script:carryWriteAction = 'Write step verdicts'

function Get-ScriptLibraryFile([string]$script, [string]$libraryRoot) {
    $found = [Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $pending = [Collections.Generic.Queue[string]]::new()
    $pending.Enqueue([IO.Path]::GetFullPath($script))
    while ($pending.Count) {
        $current = $pending.Dequeue()
        $relative = [IO.Path]::GetRelativePath($libraryRoot, $current).Replace('\', '/')
        if (-not $found.Add($relative)) { continue }
        if (-not $current.EndsWith($script:carryScriptExtension, [StringComparison]::OrdinalIgnoreCase)) { continue }
        foreach ($match in $script:RE_SCRIPT_ROOT_PATH.Matches((Read-GateFileText -Path $current))) {
            $target = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $current) $match.Groups[$script:carryPathGroup].Value))
            if ((Test-GateFile -Path $target) -and $target.StartsWith($libraryRoot, [StringComparison]::OrdinalIgnoreCase)) { $pending.Enqueue($target) }
        }
    }
    return [string[]]@($found)
}

function Get-GateCatalogToolFileMap {
    if ($null -ne $script:gateCatalogToolFiles) { return $script:gateCatalogToolFiles }
    $map = [ordered]@{}
    if ($null -eq ${function:Get-GateCatalogScriptMap}) { return $map }
    $catalogScripts = Get-GateCatalogScriptMap
    $catalogLibraryRoot = [IO.Path]::GetFullPath($PSScriptRoot)
    foreach ($catalogStep in $catalogScripts.Keys) {
        $map[$catalogStep] = Get-ScriptLibraryFile -script $catalogScripts[$catalogStep] -libraryRoot $catalogLibraryRoot
    }
    $script:gateCatalogToolFiles = $map
    return $map
}
$script:gateCarriedDecision = 'carried'
$script:verdictVerdictKey = 'verdict'
$script:verdictModulesKey = 'modules'
$script:verdictAtKey = 'at'
$script:verdictFingerprintKey = 'fingerprint'
$script:verdictInputsKey = 'inputs'
$script:verdictToolInputsKey = 'toolInputs'
$script:verdictLastPassKey = 'lastPass'
$script:decisionChangedInputsKey = 'changedInputs'
$script:decisionPassBaselineKey = 'fromPass'
$script:gateOwedDecision = 'owed'
$script:gateInputAdded = 'added'
$script:gateInputRemoved = 'removed'
$script:gateInputChanged = 'changed'
$script:gateChangedInputFormat = '{0} ({1})'
$script:gateVolatileReason = 'volatile: it runs every time'
$script:gateNoPassReason = 'no PASS recorded for it'
$script:gateOwnVerdictReasonFormat = 'its own last verdict was {0}'
$script:gateUnnamedModulesReason = 'its PASS was recorded before verdicts named their modules'
$script:gateInputsChangedReason = 'its inputs changed since its PASS'
$script:gateCarriesFormat = 'carries the PASS of {0}'
$script:gateMoreInputsFormat = ' and {0} more'
$script:gateChangedInputsJoin = ', '
$script:gateReasonInputsFormat = '{0}: {1}{2}'

function ConvertTo-StepVerdict($Verdict, $Fingerprint, [AllowNull()][string[]]$Modules, $At, [AllowNull()][Collections.IDictionary]$Inputs, [AllowNull()][Collections.IDictionary]$ToolInputs, [AllowNull()][Collections.IDictionary]$LastPass) {
    $entry = @{ $script:verdictVerdictKey = $Verdict; $script:verdictFingerprintKey = $Fingerprint; $script:verdictModulesKey = $Modules; $script:verdictAtKey = $At }
    if ($null -ne $Inputs) { $entry[$script:verdictInputsKey] = $Inputs }
    if ($null -ne $ToolInputs) { $entry[$script:verdictToolInputsKey] = $ToolInputs }
    if ($null -ne $LastPass) { $entry[$script:verdictLastPassKey] = $LastPass }
    $entry
}

function ConvertTo-StepVerdictEntry([Collections.IDictionary]$Entry) {
    $lastPass = $Entry[$script:verdictLastPassKey]
    $kept = if ($lastPass -is [Collections.IDictionary]) { ConvertTo-StepVerdictEntry -Entry $lastPass } else { $null }
    $inputs = $Entry[$script:verdictInputsKey] -as [Collections.IDictionary]
    $toolInputs = $Entry[$script:verdictToolInputsKey] -as [Collections.IDictionary]
    ConvertTo-StepVerdict -Verdict $Entry[$script:verdictVerdictKey] -Fingerprint $Entry[$script:verdictFingerprintKey] -Modules $Entry[$script:verdictModulesKey] -At $Entry[$script:verdictAtKey] -Inputs $inputs -ToolInputs $toolInputs -LastPass $kept
}

function ConvertTo-StepVerdictTable($Parsed) {
    $table = @{}
    if ($Parsed -isnot [Collections.IDictionary]) { return $table }
    foreach ($name in @($Parsed.Keys)) {
        $entry = $Parsed[$name]
        if ($entry -isnot [Collections.IDictionary]) { continue }
        $table[$name] = ConvertTo-StepVerdictEntry -Entry $entry
    }
    $table
}

function Test-VerdictCarry([string]$name, [AllowNull()][Collections.IDictionary]$verdict) {
    $modules = Get-RecordedModuleList -verdict $verdict
    $null -ne $modules -and $verdict[$script:verdictVerdictKey] -eq $script:gatePassVerdict -and $verdict[$script:verdictFingerprintKey] -eq (Get-StepFingerprint -Name $name -modules $modules)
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
                ForEach-Object { $script:gateChangedInputFormat -f "$script:gateLibraryPrefix$_", $script:gateInputChanged })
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
            $kind = if ($null -eq $before) { $script:gateInputAdded } elseif ($null -eq $now) { $script:gateInputRemoved } else { $script:gateInputChanged }
            $script:gateChangedInputFormat -f $file, $kind
        }
    }
}

function Get-OwnRunBaseline {
    [ordered]@{ manifest = $script:gatePreviousManifest; tools = $script:gatePreviousToolHashes }
}

function Get-OwnStepPass([string]$name) {
    $own = $script:gateVerdicts[$name]
    if ($null -ne $own -and $own[$script:verdictVerdictKey] -ne $script:gatePassVerdict) { $own = $own[$script:verdictLastPassKey] }
    if ($null -ne $own -and $own[$script:verdictVerdictKey] -eq $script:gatePassVerdict -and $null -ne $own[$script:verdictModulesKey]) { return $own }
    return $null
}

function Get-PassBaseline([Collections.IDictionary]$pass) {
    if ($null -eq $pass[$script:verdictInputsKey]) { return $null }
    [ordered]@{ manifest = $pass[$script:verdictInputsKey]; tools = $pass[$script:verdictToolInputsKey] }
}

function Get-StepInputHash([string]$name) {
    $patterns = @(Get-StepInputPattern -Name $name)
    $inputs = [ordered]@{}
    foreach ($file in @($script:gateManifest.Keys)) {
        if (Test-StepInputMatch -file $file -patterns $patterns) { $inputs[$file] = $script:gateManifest[$file] }
    }
    $inputs
}

function Get-StepToolHash([string]$name, [AllowNull()][string[]]$modules) {
    $hashes = [ordered]@{}
    if ($null -eq $script:gateToolHashes) { return $hashes }
    foreach ($file in Get-StepToolFile -Name $name -modules $modules) { $hashes[$file] = $script:gateToolHashes[$file] }
    $hashes
}

function Get-StepCarryDecision([string]$name) {
    if (Test-VolatileStep $name) { return [ordered]@{ decision = $script:gateOwedDecision; reason = $script:gateVolatileReason } }
    $carried = Get-CarriedVerdict $name
    if ($carried) { return [ordered]@{ decision = $script:gateCarriedDecision; passedAt = $carried[$script:verdictAtKey] } }
    $own = $script:gateVerdicts[$name]
    $pass = Get-OwnStepPass -Name $name
    $decision = [ordered]@{ decision = $script:gateOwedDecision; reason = (Get-OwedReason -own $own -pass $pass) }
    if ($null -eq $pass) { return $decision }
    $baseline = Get-PassBaseline -pass $pass
    if ($null -eq $baseline) { $baseline = Get-OwnRunBaseline } else { $decision[$script:decisionPassBaselineKey] = $true }
    $changed = @(Get-ChangedStepInput -Name $name -modules (Get-RecordedModuleList -verdict $pass) -baseline $baseline)
    if ($changed.Count) { $decision[$script:decisionChangedInputsKey] = $changed }
    return $decision
}

function Get-OwedReason([AllowNull()][Collections.IDictionary]$own, [AllowNull()][Collections.IDictionary]$pass) {
    if ($null -eq $own) { return $script:gateNoPassReason }
    if ($own[$script:verdictVerdictKey] -ne $script:gatePassVerdict) { return $script:gateOwnVerdictReasonFormat -f $own[$script:verdictVerdictKey] }
    if ($null -eq $pass) { return $script:gateUnnamedModulesReason }
    return $script:gateInputsChangedReason
}

function Format-CarryDecision($decision) {
    if ($decision.decision -ceq $script:gateCarriedDecision) { return $script:gateCarriesFormat -f $decision.passedAt }
    $changed = @($decision[$script:decisionChangedInputsKey] | Where-Object { $_ })
    if (-not $changed.Count) { return $decision.reason }
    $shown = @($changed | Select-Object -First $script:gateCarryChangedInputsShown)
    $more = if ($changed.Count -gt $shown.Count) { $script:gateMoreInputsFormat -f ($changed.Count - $shown.Count) }
    return $script:gateReasonInputsFormat -f $decision.reason, ($shown -join $script:gateChangedInputsJoin), $more
}

function Use-GateModule([string]$module) {
    [void]$script:gateUsedModules.Add($module)
}

function Get-RecordedModuleList([AllowNull()][Collections.IDictionary]$verdict) {
    if ($null -eq $verdict -or $null -eq $verdict[$script:verdictModulesKey]) { return $null }
    return , [string[]]@($verdict[$script:verdictModulesKey])
}

$script:gateAdapterSuffix = 'IO.ps1'
$script:gateAdapterPattern = [regex]::Escape($script:gateAdapterSuffix) + '$'
$script:gateModuleFilter = 'Gate*.ps1'
$script:gateMarkdownExtension = '.md'
$script:gateWorkflowFolder = '.github/'
$script:gateRevokedFormat = 'INPUTS CHANGED DURING THE GATE: {0} step verdict(s) whose inputs moved will not be carried'

function Get-StepToolFile([string]$name, [AllowNull()][string[]]$modules, [AllowNull()][Collections.IDictionary]$tools = $script:gateToolHashes) {
    $files = @()
    $catalogFiles = Get-GateCatalogToolFileMap
    foreach ($catalog in @($catalogFiles.Keys)) {
        if ($name.StartsWith($catalog, [StringComparison]::Ordinal)) { $files += $catalogFiles[$catalog] }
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

function Resolve-GateStepName($Ast, [Collections.IDictionary]$Assignments, [int]$Depth = $script:carryNameRootDepth) {
    if ($Depth -gt $script:carryNameMaxDepth -or $null -eq $Ast) { return $null }
    if ($Ast -is [Management.Automation.Language.StringConstantExpressionAst]) { return $Ast.Value }
    if ($Ast -is [Management.Automation.Language.ExpandableStringExpressionAst]) { return Resolve-ExpandableStepName -Ast $Ast }
    if ($Ast -isnot [Management.Automation.Language.VariableExpressionAst]) { return $null }
    $key = $Ast.VariablePath.UserPath.ToLowerInvariant()
    if (-not $Assignments.Contains($key)) { return $null }
    return Resolve-GateStepName -Ast $Assignments[$key] -Assignments $Assignments -Depth ($Depth + $script:carryNameDepthStep)
}

function Get-GateScriptAssignment($Ast) {
    $assignments = [Collections.Specialized.OrderedDictionary]::new()
    $found = $Ast.FindAll({ param($Node)
            $Node -is [Management.Automation.Language.AssignmentStatementAst] -and
            $Node.Left -is [Management.Automation.Language.VariableExpressionAst] -and
            $Node.Right -is [Management.Automation.Language.CommandExpressionAst]
        }, $true)
    foreach ($assignment in $found) {
        $key = $assignment.Left.VariablePath.UserPath.ToLowerInvariant()
        if (-not $assignments.Contains($key)) { $assignments[$key] = $assignment.Right.Expression }
    }
    return , $assignments
}

function Get-StepNameArgument($Call) {
    $elements = @($Call.CommandElements)
    for ($index = $script:carryFirstArgumentIndex; $index -lt $elements.Count; $index++) {
        $element = $elements[$index]
        if ($element -isnot [Management.Automation.Language.CommandParameterAst] -or $element.ParameterName -ne $script:gateStepNameParameter) { continue }
        if ($element.Argument) { return $element.Argument }
        $valueIndex = $index + $script:carryParameterValueOffset
        if ($valueIndex -lt $elements.Count) { return $elements[$valueIndex] }
        return $null
    }
    return $null
}

function Get-GateStepCall($Ast) {
    $assignments = Get-GateScriptAssignment -Ast $Ast
    $calls = $Ast.FindAll({ param($Node) $Node -is [Management.Automation.Language.CommandAst] -and $Node.GetCommandName() -eq $script:gateStepCommand }, $true)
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
        $unique = @(Get-GateStepCall -Ast $ast | Group-Object Name | Where-Object { $_.Count -eq $script:carrySoleStep } | ForEach-Object { $_.Group })
        $prelude = $ast.Extent.Text
        foreach ($call in @($unique | Sort-Object Start -Descending)) {
            $prelude = $prelude.Remove($call.Start - $ast.Extent.StartOffset, $call.Text.Length)
        }
        $sha = [Security.Cryptography.SHA256]::Create()
        foreach ($call in $unique) {
            $hashes[$call.Name] = [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($prelude + $script:carryLineBreak + $call.Text)))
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
$script:gateStepCommand = 'Invoke-GateStep'
$script:gateStepNameParameter = 'Name'
$script:gateDeadInputFormat = "'{0}' input '{1}' matches no file the gate fingerprints"
$script:gateDeadInputJoin = "', '"

function Test-AnyFileLike([string[]]$Files, [string]$Pattern) {
    foreach ($file in $Files) { if ($file -like $Pattern) { return $true } }
    $false
}

function Get-UnmatchedStepInput([string]$Name, [string[]]$Patterns, [string[]]$Files) {
    if (-not (Get-LongestStepPrefix -Name $Name -candidates @($script:gateStepInputs.Keys))) { return , [string[]]@() }
    , [string[]]@($Patterns | Where-Object {
            $_ -ne $script:gateEveryInput -and -not (Test-AnyFileLike -Files $Files -Pattern $_.TrimStart($script:gateInputExcludeMark))
        })
}

function Get-StepFingerprint([string]$name, $manifest = $script:gateManifest, $tools = $script:gateToolHashes, [AllowNull()][string[]]$modules = $null) {
    $patterns = @(Get-StepInputPattern -Name $name)
    $unmatched = Get-UnmatchedStepInput -Name $name -Patterns $patterns -Files @($manifest.Keys)
    $builder = [Text.StringBuilder]::new()
    foreach ($file in $manifest.Keys) {
        if (Test-StepInputMatch -file $file -patterns $patterns) {
            [void]$builder.Append($file).Append(':').Append((Get-ManifestEntryHash -Name $name -File $file -Hash $manifest[$file])).Append("`n")
        }
    }
    if ($unmatched.Count) {
        Stop-GateRun $script:gateStepInputsStep ($script:gateDeadInputFormat -f $name, ($unmatched -join $script:gateDeadInputJoin))
    }
    foreach ($file in Get-StepToolFile -Name $name -modules $modules -tools $tools) {
        [void]$builder.Append($script:gateLibraryPrefix).Append($file).Append(':').Append($(if ($tools) { $tools[$file] })).Append("`n")
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    return [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($builder.ToString())))
}

function Get-GateManifest([string]$repoPath) {
    $files = [string[]]@(Get-GateRepoFile -RepoPath $repoPath |
        Where-Object { -not $_.EndsWith($script:gateMarkdownExtension, [StringComparison]::OrdinalIgnoreCase) -and -not $_.StartsWith($script:gateWorkflowFolder, [StringComparison]::OrdinalIgnoreCase) -and $_ -notmatch $script:gateLeftoverPattern })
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
    foreach ($file in Get-GateChildFile -Path $script:gateLibraryRoot -Filter $script:gateModuleFilter) { [void]$names.Add([IO.Path]::GetFileName($file)) }
    foreach ($files in @((Get-GateCatalogToolFileMap).Values)) { foreach ($file in $files) { [void]$names.Add($file) } }
    foreach ($file in @($script:gateManifestAnalyzerToolFiles | Where-Object { $_ })) { [void]$names.Add($file) }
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
    $kept = if ($verdict -ne $script:gatePassVerdict) { Get-OwnStepPass -Name $name } else { $null }
    $script:gateVerdicts[$name] = ConvertTo-StepVerdict -Verdict $verdict -Fingerprint (Get-StepFingerprint -Name $name -modules $modules) -Modules $modules -At (Get-Date).ToString($script:gateMomentFormat) -Inputs (Get-StepInputHash -Name $name) -ToolInputs (Get-StepToolHash -Name $name -modules $modules) -LastPass $kept
    Write-GateStateFile $script:gateVerdictsFile ($script:gateVerdicts | ConvertTo-Json -Depth $script:carryVerdictJsonDepth)
}

function Get-GateDrift {
    if (-not $script:gateVerdictsFile) { return $null }
    $manifestNow = Get-GateManifest $script:gateRepoPath
    $toolsNow = Get-GateToolManifest
    if ((Get-GateFingerprint -repoPath $script:gateRepoPath -manifest $manifestNow -tools $toolsNow) -eq $script:gateFingerprint) { return $null }
    $moved = foreach ($name in @($script:gateVerdicts.Keys)) {
        $modules = Get-RecordedModuleList -verdict $script:gateVerdicts[$name]
        $atStart = Get-StepFingerprint -Name $name -modules $modules
        if ($null -ne $modules -and $script:gateVerdicts[$name][$script:verdictFingerprintKey] -eq $atStart -and (Get-StepFingerprint -Name $name -manifest $manifestNow -tools $toolsNow -modules $modules) -ne $atStart) { $name }
    }
    [pscustomobject]@{ Steps = @($moved) }
}

function Revoke-StepVerdict {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(ValueFromPipeline)][string]$Name)
    begin { $revoked = $script:carryNoneRevoked }
    process {
        if ($Name -and $PSCmdlet.ShouldProcess($Name, $script:carryRevokeAction)) {
            $script:gateVerdicts.Remove($Name)
            $revoked++
        }
    }
    end {
        if ($PSCmdlet.ShouldProcess($script:gateVerdictsFile, $script:carryWriteAction)) {
            Write-GateStateFile $script:gateVerdictsFile ($script:gateVerdicts | ConvertTo-Json -Depth $script:carryVerdictJsonDepth)
        }
        Publish-GateLine -Text ($script:gateRevokedFormat -f $revoked)
    }
}
