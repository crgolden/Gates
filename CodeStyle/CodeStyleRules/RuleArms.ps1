$script:everyLanguagePhrase = 'every language'
$script:testFilesPhrase = 'in test files'
$script:bindingLanguageWords = [ordered]@{
    'C#'         = 'CSharp'
    'TypeScript' = 'TypeScript'
    'JavaScript' = 'JavaScript'
    'Astro'      = 'Astro'
    'Python'     = 'Python'
    'PowerShell' = 'PowerShell'
    'Shell'      = 'Shell'
    'SQL'        = $script:sqlLanguage
    'YAML'       = 'Yaml'
    'CSS'        = 'Css'
}
$script:bindingLanguageSeparator = ', '
$script:ruleStartPattern = [regex]'^(?<rule>\d+)\. \*\*'
$script:ruleSectionMark = '## '
$script:bindingWordPattern = (@($script:bindingLanguageWords.Keys) | ForEach-Object { [regex]::Escape($_) }) -join '|'
$script:bindingLead = 'Binds'
$script:bindingPattern = [regex]::new(
    '\b' + $script:bindingLead + ' (?<languages>' + [regex]::Escape($script:everyLanguagePhrase) + '|(?:' + $script:bindingWordPattern + ')(?:' +
    [regex]::Escape($script:bindingLanguageSeparator) + '(?:' + $script:bindingWordPattern + '))*)(?<tests>' +
    [regex]::Escape($script:bindingLanguageSeparator + $script:testFilesPhrase) + ')?\.')
$script:externalRuleEnforcers = @{ 6 = 'the comment catalog'; 15 = 'the ESLint plugin'; 16 = 'the ESLint plugin' }
$script:lineScanExtensions = @($script:csharpSourceExtension) + $script:scriptExtensions + @($script:astroExtension)
$script:codeStyleDocument = 'CODE-STYLE.md'
$script:armProblemJoin = '; '
$script:unboundRule ='rule {0} states no binding: its text in CODE-STYLE.md holds no "Binds ..." sentence'
$script:unarmedRule = 'rule {0} binds {1}, and no arm of the rule reads the {2} files the scanned tree holds'

function Get-RuleBinding([string[]]$Lines) {
    $texts = [Collections.Generic.SortedDictionary[int, Text.StringBuilder]]::new()
    $current = $null
    foreach ($line in $Lines) {
        $start = $script:ruleStartPattern.Match($line)
        if ($start.Success) {
            $current = [int]$start.Groups['rule'].Value
            $texts[$current] = [Text.StringBuilder]::new()
        }
        elseif ($line.StartsWith($script:ruleSectionMark, [StringComparison]::Ordinal)) { $current = $null }
        if ($null -ne $current) { [void]$texts[$current].Append($line).Append(' ') }
    }
    foreach ($rule in $texts.Keys) {
        $found = $script:bindingPattern.Match($texts[$rule].ToString())
        $named = $found.Groups['languages'].Value
        $languages = if (-not $found.Success) { @() }
        elseif ($named -eq $script:everyLanguagePhrase) { @($script:bindingLanguageWords.Values) }
        else { @($named.Split($script:bindingLanguageSeparator) | ForEach-Object { $script:bindingLanguageWords[$_] }) }
        [pscustomobject]@{ Rule = $rule; Stated = $found.Success; Languages = $languages; TestsOnly = $found.Groups['tests'].Success }
    }
}

function Get-RuleArmExtension([int]$Rule) {
    $markup = Get-MarkupScanExtension
    $every = @((Get-ScanExtensionMap).Keys) + $markup
    switch ($Rule) {
        1 { return $script:emptyStringFileExtensions }
        2 { return @($script:csharpSourceExtension) }
        3 { return @($script:csharpSourceExtension) }
        4 { return @($script:csharpSourceExtension) }
        5 { return @($script:csharpSourceExtension) }
        7 { return @((Get-ScanExtensionMap).Keys) }
        8 { return @($script:csharpSourceExtension) }
        9 { return $script:lineScanExtensions }
        10 { return $script:lineScanExtensions }
        11 { return $script:copyScanExtensions + $script:powerShellExtensions }
        12 { return $script:lineScanExtensions + @($script:pythonModuleExtension) + $script:powerShellExtensions }
        13 { return @($script:csharpSourceExtension) + $script:loggingFileExtensions }
        14 { return $markup }
        17 { return $script:lineScanExtensions + $script:timeoutFileExtensions }
        18 { return @($script:csharpSourceExtension) }
        19 { return @($script:testLanguageLaunch.Keys) }
        20 { return @($script:processLaunch.Keys) }
        21 { return @($script:testSkip.Keys) }
        22 { return $script:powerShellExtensions + $script:scriptExtensions }
        23 { return $script:onePlaceExtensions }
        24 { return $script:unitIsolationExtensions }
        25 { return $script:powerShellExtensions }
        26 { return $script:retiredWordExtensions }
        27 { return $script:repoClimbExtensions }
        28 { return $script:machineBranchExtensions }
        29 { return $every }
        30 { return $script:powerShellExtensions }
        31 { return $script:constantAliasExtensions }
    }
    return @()
}

function Get-UnarmedExtensionProblem($Binding, [string[]]$Judged, $LanguageOf) {
    $armed = @(Get-RuleArmExtension -Rule $Binding.Rule)
    foreach ($extension in @($Judged | Where-Object { $_ -and $LanguageOf.ContainsKey($_) } | Sort-Object -Unique)) {
        if ($Binding.Languages -contains $LanguageOf[$extension] -and $armed -notcontains $extension) { $script:unarmedRule -f $Binding.Rule, $LanguageOf[$extension], $extension }
    }
}

function Get-RuleArmProblem([object[]]$Bindings, [string[]]$Present, [string[]]$PresentInTests, [int[]]$Rules) {
    $map = Get-ScanExtensionMap
    foreach ($binding in @($Bindings | Where-Object { $Rules -contains $_.Rule })) {
        if (-not $binding.Stated) { $script:unboundRule -f $binding.Rule; continue }
        if ($script:externalRuleEnforcers.ContainsKey($binding.Rule)) { continue }
        $judged = if ($binding.TestsOnly) { $PresentInTests } else { $Present }
        Get-UnarmedExtensionProblem -Binding $binding -Judged $judged -LanguageOf $map
    }
}
