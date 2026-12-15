Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:everyBoundLanguage = @(
    $script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage, $script:scanAstroLanguage,
    $script:scanPythonLanguage, $script:scanPowerShellLanguage, $script:scanShellLanguage, $script:sqlLanguage,
    $script:scanYamlLanguage, $script:scanCssLanguage)
$script:sweptCodeLanguages = @(
    $script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage, $script:scanAstroLanguage,
    $script:scanPythonLanguage, $script:scanPowerShellLanguage, $script:scanShellLanguage)
$script:ruleBindings = @(
    [pscustomobject]@{ Rule = 1; Languages = $script:everyBoundLanguage; TestsOnly = $false }
    [pscustomobject]@{ Rule = 2; Languages = @($script:scanCSharpLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 3; Languages = @($script:scanCSharpLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 4; Languages = @($script:scanCSharpLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 5; Languages = @($script:scanCSharpLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 6; Languages = $script:everyBoundLanguage; TestsOnly = $false }
    [pscustomobject]@{ Rule = 7; Languages = $script:everyBoundLanguage; TestsOnly = $false }
    [pscustomobject]@{ Rule = 8; Languages = @($script:scanCSharpLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 9; Languages = @($script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanAstroLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 10; Languages = @($script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage); TestsOnly = $true }
    [pscustomobject]@{ Rule = 11; Languages = @($script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage, $script:scanPythonLanguage, $script:scanPowerShellLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 12; Languages = @($script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage, $script:scanAstroLanguage, $script:scanPythonLanguage); TestsOnly = $true }
    [pscustomobject]@{ Rule = 13; Languages = $script:sweptCodeLanguages; TestsOnly = $false }
    [pscustomobject]@{ Rule = 14; Languages = @($script:scanCssLanguage, $script:scanAstroLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 15; Languages = @($script:scanTypeScriptLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 16; Languages = @($script:scanTypeScriptLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 17; Languages = @($script:sweptCodeLanguages + @($script:sqlLanguage, $script:scanYamlLanguage)); TestsOnly = $true }
    [pscustomobject]@{ Rule = 18; Languages = @($script:scanCSharpLanguage); TestsOnly = $true }
    [pscustomobject]@{ Rule = 19; Languages = $script:everyBoundLanguage; TestsOnly = $true }
    [pscustomobject]@{ Rule = 20; Languages = $script:everyBoundLanguage; TestsOnly = $true }
    [pscustomobject]@{ Rule = 21; Languages = $script:everyBoundLanguage; TestsOnly = $true }
    [pscustomobject]@{ Rule = 22; Languages = @($script:scanPowerShellLanguage, $script:scanTypeScriptLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 23; Languages = $script:everyBoundLanguage; TestsOnly = $false }
    [pscustomobject]@{ Rule = 24; Languages = @($script:scanCSharpLanguage, $script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage, $script:scanAstroLanguage, $script:scanPythonLanguage, $script:scanPowerShellLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 25; Languages = @($script:scanPowerShellLanguage); TestsOnly = $true }
    [pscustomobject]@{ Rule = 26; Languages = $script:everyBoundLanguage; TestsOnly = $false }
    [pscustomobject]@{ Rule = 27; Languages = @($script:scanTypeScriptLanguage, $script:scanJavaScriptLanguage, $script:scanAstroLanguage, $script:scanPythonLanguage, $script:scanPowerShellLanguage, $script:scanShellLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 28; Languages = $script:sweptCodeLanguages; TestsOnly = $false }
    [pscustomobject]@{ Rule = 29; Languages = $script:everyBoundLanguage; TestsOnly = $false }
    [pscustomobject]@{ Rule = 30; Languages = @($script:scanPowerShellLanguage); TestsOnly = $false }
    [pscustomobject]@{ Rule = 31; Languages = $script:sweptCodeLanguages; TestsOnly = $false })
$script:externalRuleEnforcers = @{ 6 = 'the comment catalog'; 7 = 'review'; 15 = 'the ESLint plugin'; 16 = 'the ESLint plugin' }
$script:lineScanExtensions = @($script:csharpSourceExtension) + $script:scriptExtensions + @($script:astroExtension)
$script:armProblemJoin = '; '
$script:unboundRule = 'rule {0} has no row in the rule binding table ($script:ruleBindings in RuleArms.ps1)'
$script:unarmedRule = 'rule {0} binds {1}, and no arm of the rule reads the {2} files the scanned tree holds'

function Get-RuleBinding { $script:ruleBindings }

function Get-RuleArmMap {
    $markup = Get-MarkupScanExtension
    $csharp = @($script:csharpSourceExtension)
    @{
        $script:emptyStringRule        = $script:emptyStringFileExtensions
        $script:stringTypeRule         = $csharp
        $script:dateTimeRule           = $csharp
        $script:nullableCollectionRule = $csharp
        $script:isNullOrEmptyRule      = $csharp
        $script:stringComparisonRule   = $csharp
        $script:nullForgivingRule      = $script:lineScanExtensions
        $script:selectionRule          = $script:lineScanExtensions
        $script:testDataRule           = $script:copyScanExtensions + $script:powerShellExtensions
        $script:testLogicRule          = $script:lineScanExtensions + @($script:pythonModuleExtension)
        $script:adHocLoggingRule       = $csharp + $script:loggingFileExtensions
        $script:styleRule              = $markup
        $script:timeoutRule            = $script:lineScanExtensions + $script:timeoutFileExtensions
        $script:aaaRule                = $csharp
        $script:testLanguageRule       = @($script:testLanguageLaunch.Keys)
        $script:testTierRule           = @($script:processLaunch.Keys)
        $script:testSkipRule           = @($script:testSkip.Keys)
        $script:localRunRule           = $script:powerShellExtensions + $script:scriptExtensions
        $script:onePlaceRule           = $script:onePlaceExtensions
        $script:unitIsolationRule      = $script:unitIsolationExtensions
        $script:pesterParallelRule     = $script:powerShellExtensions
        $script:retiredWordRule        = $script:retiredWordExtensions
        $script:repoClimbRule          = $script:repoClimbExtensions
        $script:machineBranchRule      = $script:machineBranchExtensions
        $script:fleetLiteralRule       = @((Get-ScanExtensionMap).Keys) + $markup
        $script:hostOutputRule         = $script:powerShellExtensions
        $script:constantAliasRule      = $script:constantAliasExtensions
    }
}

function Get-RuleArmExtension([int]$Rule) {
    $arms = Get-RuleArmMap
    if ($arms.ContainsKey($Rule)) { return $arms[$Rule] }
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
    foreach ($rule in $Rules) {
        $found = @($Bindings | Where-Object { $_.Rule -eq $rule })
        if (-not $found.Count) { $script:unboundRule -f $rule; continue }
        if ($script:externalRuleEnforcers.ContainsKey($rule)) { continue }
        $binding, $null = $found
        $judged = if ($binding.TestsOnly) { $PresentInTests } else { $Present }
        Get-UnarmedExtensionProblem -Binding $binding -Judged $judged -LanguageOf $map
    }
}
