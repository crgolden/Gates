Set-StrictMode -Version Latest
function ConvertTo-RuleFindingRow($Entry, [int]$RuleNumber, $Finding) {
    ConvertTo-CodeStyleRow -repo $Entry.Repo -relPath $Entry.Rel -lineNum $Finding.Line -area $Entry.Area -ruleNum $RuleNumber -category $Finding.Category -disposition $Finding.Disposition -snippet $Finding.Raw
}

function Get-CatalogLineRow([string]$Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines, [int[]]$Rules, $Contexts, $LineFacts) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        $findings = @()
        if ($Extension -eq $script:csharpSourceExtension) {
            $findings += @(Get-CSharpCatalogLineFinding -Raw $raw -Area $Area -Rules $Rules -Continuation $Contexts.Continuation[$i] -MandatedLoggerParameters $LineFacts.Logger -StatementPrefix $Contexts.PrefixBefore[$i] -TypeName $LineFacts.TypeName -Facts $LineFacts.StringFacts -ParsedLocals $LineFacts.ParsedLocals)
        }
        elseif ($script:scriptExtensions -contains $Extension) {
            $findings += @(Get-TypeScriptLineFinding -Raw $raw -Rules $Rules)
            if ($Rules -contains $script:styleRule) { $findings += @(Get-ComponentInlineStyleFinding -Raw $raw -Area $Area | ForEach-Object { [pscustomobject]@{ Rule = $script:styleRule; Category = $_.Category; Disposition = $_.Disposition } }) }
        }
        if ($Rules -contains $script:timeoutRule) { $findings += @(Get-TimeoutFinding -Area $Area -Raw $raw -Extension $Extension | ForEach-Object { [pscustomobject]@{ Rule = $script:timeoutRule; Category = $_.Category; Disposition = $_.Disposition } }) }
        foreach ($finding in $findings) {
            ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum ($i + $script:firstLineNumber) -area $Area -ruleNum $finding.Rule -category $finding.Category -disposition $finding.Disposition -snippet $raw
        }
    }
}

function Get-JudgedCode([string]$Extension, [string[]]$Lines) {
    if ($Extension -eq $script:astroExtension) { return [pscustomobject]@{ Extension = $script:typeScriptExtension; Lines = Get-AstroScriptLine -Lines $Lines } }
    [pscustomobject]@{ Extension = $Extension; Lines = $Lines }
}

function Get-CatalogFileRow([string]$Repo, [string]$Rel, [string]$Area, [string]$FullName, [string]$Extension, [string]$Text, [int[]]$Rules, [scriptblock]$StringFacts) {
    $judged = Get-JudgedCode -Extension $Extension -Lines ($Text -split "`r?`n")
    $lines = $judged.Lines
    $Extension = $judged.Extension
    foreach ($finding in @(Get-TestBodyFinding -Rules $Rules -Area $Area -Extension $Extension -Lines $lines)) {
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $finding.Line -area $finding.Area -ruleNum $finding.Rule -category $finding.Category -disposition $finding.Disposition -snippet $finding.Raw
    }
    $rawMap = Initialize-TestDataFileState -FullName $FullName -Extension $Extension -Rel $Rel -Area $Area -Text $Text -Lines $lines -SweepsTestData ($Area -ne $script:scanProductionArea)
    $csharp = $Extension -eq $script:csharpSourceExtension
    $contexts = if ($csharp) { Get-CSharpLineContextTable -Lines $lines }
    $lineFacts = [pscustomobject]@{
        Logger       = Get-BasePassThroughLoggerParameterSet -text $Text
        TypeName     = [IO.Path]::GetFileNameWithoutExtension($Rel)
        StringFacts  = if ($csharp -and $Rules -contains $script:stringTypeRule) { & $StringFacts }
        ParsedLocals = if ($csharp) { Get-ParsedStringLocalTable -Text $Text }
    }
    Get-CatalogLineRow -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $lines -Rules $Rules -Contexts $contexts -LineFacts $lineFacts
    Get-TestDataFileFinding -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $lines -RawMap $rawMap -Contexts $contexts -Rules $Rules
}

function Get-PythonCatalogRow([string]$Repo, [string]$Rel, [string[]]$Lines, [int[]]$Rules) {
    foreach ($finding in @(Get-TestBodyFinding -Rules $Rules -Area (Get-CopyScanArea -relPath $Rel) -Extension $script:pythonModuleExtension -Lines $Lines)) {
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $finding.Line -area $finding.Area -ruleNum $finding.Rule -category $finding.Category -disposition $finding.Disposition -snippet $finding.Raw
    }
    if ($Rules -contains $script:testDataRule) { Get-TestDataFileFinding -Repo $Repo -Rel $Rel -Area (Get-ScanArea -RelativePath $Rel) -Extension $script:pythonModuleExtension -Lines $Lines -RawMap $null -Contexts $null -Rules $script:testDataRule }
}

function Get-StyleFileRow([object[]]$Entries, [scriptblock]$ReadText) {
    $extensions = Get-MarkupScanExtension
    foreach ($entry in $Entries) {
        if ($extensions -notcontains $entry.File.Extension -or (Test-VendoredStylePath -Path $entry.File.FullName)) { continue }
        foreach ($finding in @(Get-StyleFileFinding -Extension $entry.File.Extension -Text (& $ReadText $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:styleRule -Finding $finding }
    }
}

function Get-FleetManifestRow([AllowNull()][string]$Manifest, [scriptblock]$Entries, [scriptblock]$RepoEntries, [scriptblock]$ReadLines) {
    if ([string]::IsNullOrWhiteSpace($Manifest)) {
        Show-GateConsoleLine ($script:fleetManifestUnnamed -f $script:fleetManifestVariable)
        return
    }
    if (-not (Test-GateFile -Path $Manifest)) { throw ($script:fleetManifestAbsent -f $Manifest) }
    $terms = ConvertTo-FleetTerm (Read-GateFileText -Path $Manifest | ConvertFrom-Json)
    Get-FleetLiteralRow -Entries @(& $Entries) -RepoEntries @(& $RepoEntries) -Terms $terms -ReadLines $ReadLines
}

function Get-FleetLiteralRow([object[]]$Entries, [object[]]$RepoEntries, $Terms, [scriptblock]$ReadLines) {
    $pathsByRepo = @{}
    foreach ($group in @($RepoEntries | Group-Object Repo)) {
        $pathsByRepo[$group.Name] = Get-FleetRepoPath -Paths @($group.Group | ForEach-Object { [IO.Path]::GetRelativePath($_.RepoRoot, $_.File.FullName) })
    }
    foreach ($entry in $Entries) {
        if (-not (Test-FleetPublicRepo -Terms $Terms -Repo $entry.Repo)) { continue }
        $folder = [IO.Path]::GetRelativePath($entry.RepoRoot, $entry.File.DirectoryName)
        foreach ($finding in @(Get-FleetFileFinding -Lines @(& $ReadLines $entry) -Terms $Terms -RelativeFolder $folder -Extension $entry.File.Extension -RepoPaths $pathsByRepo[$entry.Repo])) {
            ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:fleetLiteralRule -Finding $finding
        }
    }
}

function Get-WhereItRunsRow([object[]]$Entries, [int[]]$Rules, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:machineBranchExtensions -notcontains $entry.File.Extension -or -not (Test-RuleJudgesFile -Rule $script:repoClimbRule -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        $judged = Get-JudgedCode -Extension $entry.File.Extension -Lines @(& $ReadLines $entry)
        if ($Rules -contains $script:repoClimbRule) {
            $depth = Get-FolderDepth -RelativeFolder ([IO.Path]::GetRelativePath($entry.RepoRoot, $entry.File.DirectoryName))
            foreach ($finding in @(Get-RepoClimbFinding -Lines $judged.Lines -Depth $depth -Extension $judged.Extension)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:repoClimbRule -Finding $finding }
        }
        if ($Rules -contains $script:machineBranchRule) {
            foreach ($finding in @(Get-MachineBranchFinding -Lines $judged.Lines -Extension $judged.Extension)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:machineBranchRule -Finding $finding }
        }
    }
}

function Get-RetiredWordRow([object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadLines) {
    $cache = @{}
    foreach ($entry in $Entries) {
        if (-not (Test-RetiredWordFile -Path $entry.File.FullName)) { continue }
        $words = @(Get-RepoSettingsData -Cache $cache -Entry $entry -FileName $script:codeStyleSettingsFile -Convert { param($Settings) ConvertTo-RetiredWord $Settings } -Exists $Exists -Read $Read)
        if (-not $words.Count) { continue }
        $lines = @(& $ReadLines $entry)
        foreach ($word in $words) {
            foreach ($finding in @(Get-RetiredWordLine -Lines $lines -Word $word)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:retiredWordRule -Finding $finding }
        }
    }
}

function Get-PesterParallelRow([object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadLines) {
    $cache = @{}
    foreach ($entry in $Entries) {
        if (-not $entry.File.Name.EndsWith("$script:pesterSuiteMark$script:powerShellScriptExtension", [StringComparison]::OrdinalIgnoreCase)) { continue }
        $steps = @(Get-RepoSettingsData -Cache $cache -Entry $entry -FileName $script:pesterManifestFile -Convert { param($Manifest) Get-PesterParallelStep $Manifest } -Exists $Exists -Read $Read)
        if (-not $steps.Count) { continue }
        $suite = [IO.Path]::GetRelativePath($entry.RepoRoot, $entry.File.FullName).Replace('\', '/')
        foreach ($finding in @(Get-PesterParallelFinding -Suite $suite -Lines @(& $ReadLines $entry) -Steps $steps)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:pesterParallelRule -Finding $finding }
    }
}

function Get-HostOutputRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:powerShellExtensions -notcontains $entry.File.Extension) { continue }
        foreach ($finding in @(Get-HostOutputFinding -Lines @(& $ReadLines $entry) -IsTest $entry.IsTest)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:hostOutputRule -Finding $finding }
    }
}

function Get-ConstantAliasRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:constantAliasExtensions -notcontains $entry.File.Extension) { continue }
        $judged = Get-JudgedCode -Extension $entry.File.Extension -Lines @(& $ReadLines $entry)
        foreach ($finding in @(Get-ConstantAliasFinding -Lines $judged.Lines -Extension $judged.Extension)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:constantAliasRule -Finding $finding }
    }
}

function Get-EmptyStringRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:emptyStringFileExtensions -notcontains $entry.File.Extension -or (Test-VendoredStylePath -Path $entry.File.FullName)) { continue }
        foreach ($finding in @(Get-EmptyStringFileFinding -Lines @(& $ReadLines $entry) -Extension $entry.File.Extension)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:emptyStringRule -Finding $finding }
    }
}

function Get-LoggingRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:loggingFileExtensions -notcontains $entry.File.Extension) { continue }
        $judged = Get-JudgedCode -Extension $entry.File.Extension -Lines @(& $ReadLines $entry)
        $adapter = Test-ConsoleAdapterFile -Extension $entry.File.Extension -Name $entry.File.Name -RelPath $entry.Rel
        foreach ($finding in @(Get-LoggingFinding -Lines $judged.Lines -Extension $judged.Extension -Adapter $adapter)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:adHocLoggingRule -Finding $finding }
    }
}

function Get-RecordedLoggingPath([object[]]$Records, [string]$RepoRoot, [scriptblock]$Exists, [scriptblock]$ReadText) {
    foreach ($record in $Records) {
        $doc = Join-Path $RepoRoot $record.Doc
        if (-not (& $Exists $doc)) { continue }
        $text = & $ReadText $doc
        $record.Files | Where-Object { Test-RecordedInDoc -Text $text -File $_ }
    }
}

function Select-UnrecordedLoggingRow([object[]]$Rows, [object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadText) {
    $settings = @{}
    $recorded = @{}
    $entryOf = @{}
    foreach ($entry in $Entries) { $entryOf[$entry.Rel] = $entry }
    foreach ($row in $Rows) {
        if ($row.Category -ne $script:loggingCallCategory) { $row; continue }
        $entry = $entryOf[$row.Path]
        if (-not $recorded.ContainsKey($entry.Repo)) {
            $records = @(Get-RepoSettingsData -Cache $settings -Entry $entry -FileName $script:codeStyleSettingsFile -Convert { param($Settings) ConvertTo-RecordedLogging $Settings } -Exists $Exists -Read $Read)
            $recorded[$entry.Repo] = @(Get-RecordedLoggingPath -Records $records -RepoRoot $entry.RepoRoot -Exists $Exists -ReadText $ReadText)
        }
        $path = [IO.Path]::GetRelativePath($entry.RepoRoot, $entry.File.FullName).Replace('\', '/')
        if ($recorded[$entry.Repo] -cnotcontains $path) { $row }
    }
}

function Get-TimeoutFileRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:timeoutFileExtensions -notcontains $entry.File.Extension) { continue }
        foreach ($finding in @(Get-TimeoutFileFinding -Lines @(& $ReadLines $entry) -Extension $entry.File.Extension -Area $entry.Area)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:timeoutRule -Finding $finding }
    }
}

function Get-PowerShellTestDataRow([object[]]$Entries, [scriptblock]$ReadLines, [string[]]$Extensions = $script:powerShellExtensions) {
    foreach ($entry in $Entries) {
        if ($Extensions -notcontains $entry.File.Extension) { continue }
        $production = (Test-ProductionDataArea -Area $entry.Area) -and -not $entry.IsTest
        foreach ($finding in @(Get-PowerShellTestDataFinding -Lines @(& $ReadLines $entry) -RelPath $entry.Rel -Production:$production)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:testDataRule -Finding $finding }
    }
}

function Get-RepoNameIndex([object[]]$Entries, $Repo, [scriptblock]$ReadLines) {
    $production = @($Entries | Where-Object {
            $script:powerShellExtensions -contains $_.File.Extension -and $_.Area -eq $script:scanProductionArea -and -not $_.IsTest -and [string]$_.Repo -eq [string]$Repo })
    @($production | ForEach-Object { Get-PowerShellRepoName -Lines @(& $ReadLines $_) }) | Sort-Object -Unique
}

function Get-UnitTestSource([string[]]$Lines, [object[]]$Known, $Repo, [scriptblock]$ReadLines) {
    $sources = @{}
    $read = {
        param($Name)
        $match = Select-RepoFileByName -Entries $Known -Name $Name -Repo $Repo
        if ($match) { & $ReadLines $match }
    }
    foreach ($source in @(Get-PowerShellDotSourceWalk -Lines $Lines -Lookup $read)) { $sources[$source.Name] = $source.Lines }
    return $sources
}

function Get-UnitIsolationRow([object[]]$Entries, [scriptblock]$ReadLines, [object[]]$Lookup = $Entries) {
    $judged = @($Entries | Where-Object { $script:unitIsolationExtensions -contains $_.File.Extension })
    $known = @($Lookup | Where-Object { $script:unitIsolationExtensions -contains $_.File.Extension })
    $repoNames = @{}
    foreach ($entry in $judged) {
        $code = Get-JudgedCode -Extension $entry.File.Extension -Lines @(& $ReadLines $entry)
        $kind = Get-UnitIsolationKind -Extension $code.Extension -Name $entry.File.Name -Area $entry.Area -IsTest $entry.IsTest -RelPath $entry.Rel
        if (-not $kind) { continue }
        $lines = $code.Lines
        $names = @()
        $sources = @{}
        if ($kind.StartsWith($script:powerShellKindPrefix)) {
            if (-not $repoNames.ContainsKey([string]$entry.Repo)) { $repoNames[[string]$entry.Repo] = @(Get-RepoNameIndex -Entries $known -Repo $entry.Repo -ReadLines $ReadLines) }
            $names = $repoNames[[string]$entry.Repo]
        }
        if ($kind -eq $script:powerShellUnitTestKind) {
            $sources = Get-UnitTestSource -Lines $lines -Known $known -Repo $entry.Repo -ReadLines $ReadLines
            $names = @($names) + @($sources.Values | ForEach-Object { Get-PowerShellRepoName -Lines @($_) })
        }
        $findings = @(Get-UnitIsolationLine -Kind $kind -Lines $lines -RepoNames $names)
        if ($kind -eq $script:powerShellUnitTestKind) { $findings += @(Get-PowerShellAdapterReachFinding -Lines $lines -Sources $sources) }
        foreach ($finding in $findings) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:unitIsolationRule -Finding $finding }
    }
}

function Get-OnePlaceRow([object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadLines) {
    $cache = @{}
    foreach ($entry in $Entries) {
        $path = $entry.File.FullName
        $values = @(Get-RepoSettingsData -Cache $cache -Entry $entry -FileName $script:codeStyleSettingsFile -Convert { param($Settings) ConvertTo-OnePlaceValue $Settings } -Exists $Exists -Read $Read |
                Where-Object { Test-OnePlaceFile -Path $path -Value $_ })
        if (-not $values.Count -or -not (Test-RuleJudgesFile -Rule $script:onePlaceRule -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        $lines = @(& $ReadLines $entry)
        foreach ($value in $values) {
            foreach ($finding in @(Get-OnePlaceSpellingLine -Lines $lines -Value $value)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:onePlaceRule -Finding $finding }
        }
    }
}

function Get-LocalRunRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-LocalRunFile -Path $entry.File.FullName)) { continue }
        foreach ($finding in @(Get-LocalRunFileFinding -RelPath $entry.Rel -Name $entry.File.Name -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:localRunRule -Finding $finding }
    }
}

function Get-TestSkipRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-TestSkipExtension -Extension $entry.File.Extension) -or -not (Test-RuleJudgesFile -Rule $script:testSkipRule -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        foreach ($finding in @(Get-TestSkipLine -Extension $entry.File.Extension -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:testSkipRule -Finding $finding }
    }
}

function Get-TestLanguageRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-TestLanguageExtension -Extension $entry.File.Extension) -or -not (Test-RuleJudgesFile -Rule $script:testLanguageRule -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        foreach ($finding in @(Get-TestLanguageFileFinding -Extension $entry.File.Extension -Area $entry.Area -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:testLanguageRule -Finding $finding }
    }
}

function Get-RepoPythonModuleIndex([object[]]$Entries, [string]$Repo) {
    ConvertTo-PythonModuleIndex -Modules @($Entries | Where-Object { $_.Repo -eq $Repo -and $_.File.Extension -eq $script:pythonModuleExtension } | ForEach-Object {
            [pscustomobject]@{ Name = ConvertTo-PythonModuleName -RelativePath $_.File.FullName.Substring($_.RepoRoot.Length); Handle = $_ }
        })
}

function Get-TestTierRow([object[]]$Entries, [scriptblock]$ReadLines, [object[]]$Lookup = $Entries) {
    $indexes = @{}
    $memos = @{}
    foreach ($entry in $Entries) {
        if (-not (Test-ProcessLaunchExtension -Extension $entry.File.Extension) -or -not (Test-RuleJudgesFile -Rule $script:testTierRule -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        if (-not $indexes.ContainsKey($entry.Repo)) {
            $indexes[$entry.Repo] = Get-RepoPythonModuleIndex -Entries $Lookup -Repo $entry.Repo
            $memos[$entry.Repo] = @{}
        }
        $tier = @{ Extension = $entry.File.Extension; Name = $entry.File.Name; Area = $entry.Area; Lines = @(& $ReadLines $entry); Modules = $indexes[$entry.Repo]; ReadLines = $ReadLines; Memo = $memos[$entry.Repo] }
        foreach ($finding in @(Get-TestTierFinding @tier)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:testTierRule -Finding $finding }
    }
}
