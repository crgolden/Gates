$script:unitIsolationExtensions = @('.py', '.cs', '.ts', '.tsx', '.mts', '.cts', '.ps1', '.psm1')

function ConvertTo-RuleFindingRow($Entry, [int]$RuleNumber, $Finding) {
    ConvertTo-CodeStyleRow -repo $Entry.Repo -relPath $Entry.Rel -lineNum $Finding.Line -area $Entry.Area -ruleNum $RuleNumber -category $Finding.Category -disposition $Finding.Disposition -snippet $Finding.Raw
}

function Get-CatalogLineRow([string]$Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines, [int[]]$Rules, $Contexts, $LineFacts) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        $findings = @()
        if ($Extension -eq '.cs') {
            $findings += @(Get-CSharpCatalogLineFinding -Raw $raw -Area $Area -Rules $Rules -Continuation $Contexts.Continuation[$i] -MandatedLoggerParameters $LineFacts.Logger -StatementPrefix $Contexts.PrefixBefore[$i] -TypeName $LineFacts.TypeName -Facts $LineFacts.StringFacts -ParsedLocals $LineFacts.ParsedLocals)
        }
        elseif ($typeScriptExtensions -contains $Extension) {
            $findings += @(Get-TypeScriptLineFinding -Raw $raw -Rules $Rules)
            if ($Rules -contains 14) { $findings += @(Get-ComponentInlineStyleFinding -Raw $raw -Area $Area | ForEach-Object { [pscustomobject]@{ Rule = 14; Category = $_.Category; Disposition = $_.Disposition } }) }
        }
        if ($Rules -contains 17) { $findings += @(Get-TimeoutFinding -Area $Area -Raw $raw -Extension $Extension | ForEach-Object { [pscustomobject]@{ Rule = 17; Category = $_.Category; Disposition = $_.Disposition } }) }
        foreach ($finding in $findings) {
            ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -ruleNum $finding.Rule -category $finding.Category -disposition $finding.Disposition -snippet $raw
        }
    }
}

function Get-CatalogFileRow([string]$Repo, [string]$Rel, [string]$Area, [string]$FullName, [string]$Extension, [string]$Text, [int[]]$Rules, [scriptblock]$StringFacts) {
    $lines = $Text -split "`r?`n"
    foreach ($finding in @(Get-TestBodyFinding -Rules $Rules -Area $Area -Extension $Extension -Lines $lines)) {
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $finding.Line -area $finding.Area -ruleNum $finding.Rule -category $finding.Category -disposition $finding.Disposition -snippet $finding.Raw
    }
    $rawMap = Initialize-TestDataFileState -FullName $FullName -Extension $Extension -Rel $Rel -Area $Area -Text $Text -Lines $lines -SweepsTestData ($Area -ne 'prod')
    $csharp = $Extension -eq '.cs'
    $contexts = if ($csharp) { Get-CSharpLineContextTable -Lines $lines }
    $lineFacts = [pscustomobject]@{
        Logger       = Get-BasePassThroughLoggerParameterSet -text $Text
        TypeName     = [IO.Path]::GetFileNameWithoutExtension($Rel)
        StringFacts  = if ($csharp -and $Rules -contains 2) { & $StringFacts }
        ParsedLocals = if ($csharp) { Get-ParsedStringLocalTable -Text $Text }
    }
    Get-CatalogLineRow -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $lines -Rules $Rules -Contexts $contexts -LineFacts $lineFacts
    Get-TestDataFileFinding -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $lines -RawMap $rawMap -Contexts $contexts -Rules $Rules
}

function Get-PythonCatalogRow([string]$Repo, [string]$Rel, [string[]]$Lines, [int[]]$Rules) {
    foreach ($finding in @(Get-TestBodyFinding -Rules $Rules -Area (Get-CopyScanArea -relPath $Rel) -Extension '.py' -Lines $Lines)) {
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $finding.Line -area $finding.Area -ruleNum $finding.Rule -category $finding.Category -disposition $finding.Disposition -snippet $finding.Raw
    }
    if ($Rules -contains 11) { Get-TestDataFileFinding -Repo $Repo -Rel $Rel -Area (Get-ScanArea -RelativePath $Rel) -Extension '.py' -Lines $Lines -RawMap $null -Contexts $null -Rules 11 }
}

function Get-StyleFileRow([object[]]$Entries, [scriptblock]$ReadText) {
    $extensions = Get-MarkupScanExtension
    foreach ($entry in $Entries) {
        if ($extensions -notcontains $entry.File.Extension -or (Test-VendoredStylePath -Path $entry.File.FullName)) { continue }
        foreach ($finding in @(Get-StyleFileFinding -Extension $entry.File.Extension -Text (& $ReadText $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 14 -Finding $finding }
    }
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
            ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 29 -Finding $finding
        }
    }
}

function Get-WhereItRunsRow([object[]]$Entries, [int[]]$Rules, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:machineBranchExtensions -notcontains $entry.File.Extension -or -not (Test-RuleJudgesFile -Rule 27 -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        $lines = @(& $ReadLines $entry)
        if ($Rules -contains 27) {
            $depth = Get-FolderDepth -RelativeFolder ([IO.Path]::GetRelativePath($entry.RepoRoot, $entry.File.DirectoryName))
            foreach ($finding in @(Get-RepoClimbFinding -Lines $lines -Depth $depth -Extension $entry.File.Extension)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 27 -Finding $finding }
        }
        if ($Rules -contains 28) {
            foreach ($finding in @(Get-MachineBranchFinding -Lines $lines -Extension $entry.File.Extension)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 28 -Finding $finding }
        }
    }
}

function Get-RetiredWordRow([object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadLines) {
    $cache = @{}
    foreach ($entry in $Entries) {
        if (-not (Test-RetiredWordFile -File $entry.File)) { continue }
        $words = @(Get-RepoSettingsData -Cache $cache -Entry $entry -FileName $script:retiredWordSettingsFile -Convert { ConvertTo-RetiredWord $args[0] } -Exists $Exists -Read $Read)
        if (-not $words.Count) { continue }
        $lines = @(& $ReadLines $entry)
        foreach ($word in $words) {
            foreach ($finding in @(Get-RetiredWordLine -Lines $lines -Word $word)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 26 -Finding $finding }
        }
    }
}

function Get-PesterParallelRow([object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadLines) {
    $cache = @{}
    foreach ($entry in $Entries) {
        if ($entry.File.Name -notlike '*.Tests.ps1') { continue }
        $steps = @(Get-RepoSettingsData -Cache $cache -Entry $entry -FileName $script:pesterManifestFile -Convert { Get-PesterParallelStep $args[0] } -Exists $Exists -Read $Read)
        if (-not $steps.Count) { continue }
        $suite = [IO.Path]::GetRelativePath($entry.RepoRoot, $entry.File.FullName).Replace('\', '/')
        foreach ($finding in @(Get-PesterParallelFinding -Suite $suite -Lines @(& $ReadLines $entry) -Steps $steps)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 25 -Finding $finding }
    }
}

function Get-HostOutputRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if ($script:hostOutputExtensions -notcontains $entry.File.Extension) { continue }
        foreach ($finding in @(Get-HostOutputFinding -Lines @(& $ReadLines $entry) -IsTest $entry.IsTest)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 30 -Finding $finding }
    }
}

function Get-UnitIsolationRow([object[]]$Entries, [scriptblock]$ReadLines) {
    $judged = @($Entries | Where-Object { $script:unitIsolationExtensions -contains $_.File.Extension })
    foreach ($entry in $judged) {
        $kind = Get-UnitIsolationKind -Extension $entry.File.Extension -Name $entry.File.Name -Area $entry.Area -IsTest $entry.IsTest -RelPath $entry.Rel
        if (-not $kind) { continue }
        $lines = @(& $ReadLines $entry)
        $findings = @(Get-UnitIsolationLine -Kind $kind -Lines $lines)
        if ($kind -eq 'powershell-unit-test') {
            $sources = @{}
            foreach ($source in @(Get-PowerShellDotSource -Lines $lines)) {
                $match = Select-RepoFileByName -Entries $judged -Name $source.Name -Repo $entry.Repo
                if ($match) { $sources[$source.Name] = @(& $ReadLines $match) }
            }
            $findings += @(Get-PowerShellAdapterReachFinding -Lines $lines -Sources $sources)
        }
        foreach ($finding in $findings) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 24 -Finding $finding }
    }
}

function Get-OnePlaceRow([object[]]$Entries, [scriptblock]$Exists, [scriptblock]$Read, [scriptblock]$ReadLines) {
    $cache = @{}
    foreach ($entry in $Entries) {
        $file = $entry.File
        $values = @(Get-RepoSettingsData -Cache $cache -Entry $entry -FileName $script:onePlaceSettingsFile -Convert { ConvertTo-OnePlaceValue $args[0] } -Exists $Exists -Read $Read |
                Where-Object { Test-OnePlaceFile -File $file -Value $_ })
        if (-not $values.Count -or -not (Test-RuleJudgesFile -Rule 23 -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        $lines = @(& $ReadLines $entry)
        foreach ($value in $values) {
            foreach ($finding in @(Get-OnePlaceSpellingLine -Lines $lines -Value $value)) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 23 -Finding $finding }
        }
    }
}

function Get-LocalRunRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-LocalRunFile -File $entry.File)) { continue }
        foreach ($finding in @(Get-LocalRunFileFinding -RelPath $entry.Rel -Name $entry.File.Name -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 22 -Finding $finding }
    }
}

function Get-TestSkipRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-TestSkipExtension -Extension $entry.File.Extension) -or -not (Test-RuleJudgesFile -Rule 21 -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        foreach ($finding in @(Get-TestSkipLine -Extension $entry.File.Extension -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 21 -Finding $finding }
    }
}

function Get-TestLanguageRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-TestLanguageExtension -Extension $entry.File.Extension) -or -not (Test-RuleJudgesFile -Rule 19 -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        foreach ($finding in @(Get-TestLanguageFileFinding -Extension $entry.File.Extension -Area $entry.Area -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 19 -Finding $finding }
    }
}

function Get-TestTierRow([object[]]$Entries, [scriptblock]$ReadLines) {
    foreach ($entry in $Entries) {
        if (-not (Test-ProcessLaunchExtension -Extension $entry.File.Extension) -or -not (Test-RuleJudgesFile -Rule 20 -Area $entry.Area -IsTest $entry.IsTest)) { continue }
        foreach ($finding in @(Get-TestTierFinding -Extension $entry.File.Extension -Name $entry.File.Name -Area $entry.Area -Lines @(& $ReadLines $entry))) { ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 20 -Finding $finding }
    }
}
