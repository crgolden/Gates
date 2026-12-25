Set-StrictMode -Version Latest
$script:powerShellScriptExtension = '.ps1'
$script:powerShellModuleExtension = '.psm1'
$script:pythonModuleExtension = '.py'
$script:csharpSourceExtension = '.cs'
$script:typeScriptExtension = '.ts'
$script:typeScriptExtensions = @($script:typeScriptExtension, '.tsx', '.mts', '.cts')
$script:javaScriptExtension = '.js'
$script:javaScriptModuleExtension = '.mjs'
$script:javaScriptExtensions = @($script:javaScriptExtension, $script:javaScriptModuleExtension, '.cjs')
$script:scriptExtensions = $script:typeScriptExtensions + $script:javaScriptExtensions
$script:astroExtension = '.astro'
$script:powerShellExtensions = @($script:powerShellScriptExtension, $script:powerShellModuleExtension)
$script:shellExtension = '.sh'
$script:yamlLongExtension = '.yaml'
$script:cssExtension = '.css'
$script:sqlExtension = '.sql'
$script:yamlExtension = '.yml'
$script:sqlLanguage = 'Sql'
$script:scanProductionArea = 'prod'
$script:scanUnitArea = 'test-unit'
$script:scanIntegrationArea = 'test-integration'
$script:scanE2EArea = 'test-e2e'
$script:scanOtherTestArea = 'test-other'
$script:scanConfigArea = 'test-config'
$script:pythonTestFolders = @('test', 'tests')
$script:e2eFolder = 'e2e'
$script:playwrightTestFolder = 'tests'
$script:pythonTestPrefix = 'test_'
$script:pythonTestSuffix = '_test'
$script:pythonFixtureModule = 'conftest'
$script:pesterTestFolder = 'Tests'
$script:pesterSuiteMark = '.Tests'
$script:harnessScriptPrefix = 'Test-'
$script:integrationFolder = 'integration'
$script:loadTestProjectMark = '.Tests.Load'
$script:unitTestProjectMark = '.Tests.Unit'
$script:walkerFolder = 'synthetic-walker'
$script:walkerEnrollmentFile = 'enroll-passkey.ts'
$script:specMarks = @('.spec', '.test')
$script:testRunnerConfigs = @('playwright', 'vitest')
$script:testRunnerConfigMark = '.config'
$script:firstLineIndex = 0
$script:firstLineNumber = 1
$script:firstCharacterIndex = 0
$script:firstItemIndex = 0
$script:notFoundIndex = -1
$script:noLinesCounted = 0
$script:balancedDepth = 0
$script:scanCSharpLanguage = 'CSharp'
$script:scanAstroLanguage = 'Astro'
$script:scanCssLanguage = 'Css'
$script:scanPythonLanguage = 'Python'
$script:scanShellLanguage = 'Shell'
$script:scanYamlLanguage = 'Yaml'
$script:scanTypeScriptLanguage = 'TypeScript'
$script:scanJavaScriptLanguage = 'JavaScript'
$script:scanPowerShellLanguage = 'PowerShell'
$script:htmlExtension = '.html'
$script:cshtmlExtension = '.cshtml'
$script:razorExtension = '.razor'
$script:csprojExtension = '.csproj'
$script:editorConfigExtension = '.editorconfig'
$script:scanCodeStyleCatalog = 'Code-style catalog'
$script:scanProjectFilter = '*' + $script:csprojExtension
$script:codeStyleSettingsFile = 'code-style.psd1'
$script:localRunInputPatterns = [string[]]@('gate.ps1', 'gate.steps.psd1', 'package.json', '*/package.json', 'angular.json', '*/angular.json')
$script:scanAnyNamePrefix = '*'
$script:scanAlternativeOpen = '(?:'
$script:scanAlternativeSeparator = '|'
$script:scanAlternativeClose = ')'
$script:scanAreaPatternIndex = 0
$script:scanAreaNameIndex = 1
$script:scriptSpecTail = '\.[cm]?[jt]sx?$'

function Join-ScanAlternative([string[]]$Literals) {
    $script:scanAlternativeOpen + (@($Literals | ForEach-Object { [regex]::Escape($_) }) -join $script:scanAlternativeSeparator) + $script:scanAlternativeClose
}

function Get-ScanExtensionMap {
    $map = @{
        ($script:csharpSourceExtension) = $script:scanCSharpLanguage
        ($script:astroExtension)        = $script:scanAstroLanguage
        ($script:cssExtension)          = $script:scanCssLanguage
        ($script:pythonModuleExtension) = $script:scanPythonLanguage
        ($script:shellExtension)        = $script:scanShellLanguage
        ($script:sqlExtension)          = $script:sqlLanguage
        ($script:yamlExtension)         = $script:scanYamlLanguage
        ($script:yamlLongExtension)     = $script:scanYamlLanguage
    }
    foreach ($extension in $script:typeScriptExtensions) { $map[$extension] = $script:scanTypeScriptLanguage }
    foreach ($extension in $script:javaScriptExtensions) { $map[$extension] = $script:scanJavaScriptLanguage }
    foreach ($extension in $script:powerShellExtensions) { $map[$extension] = $script:scanPowerShellLanguage }
    return $map
}

function Get-MarkupScanExtension {
    return @($script:cssExtension, $script:htmlExtension, $script:cshtmlExtension, $script:razorExtension, $script:astroExtension)
}

function Get-CatalogScanExtension {
    param([Parameter(Mandatory)][ValidateSet('Code-style catalog', 'Comment catalog')][string]$Catalog)

    $extensions = @((Get-ScanExtensionMap).Keys)
    if ($Catalog -eq $script:scanCodeStyleCatalog) { $extensions += Get-MarkupScanExtension }
    return [string[]]@($extensions | Sort-Object -Unique)
}

function ConvertTo-ScanFile([string]$Path) {
    [pscustomobject]@{ FullName = $Path; Name = [IO.Path]::GetFileName($Path); Extension = [IO.Path]::GetExtension($Path); DirectoryName = [IO.Path]::GetDirectoryName($Path) }
}

function Test-CatalogScanFile {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][ValidateSet('Code-style catalog', 'Comment catalog')][string]$Catalog
    )

    return (Get-CatalogScanExtension -Catalog $Catalog) -contains [IO.Path]::GetExtension($Path)
}

function Get-ProjectFileFilter {
    return $script:scanProjectFilter
}

function Get-LocalRunInputPattern {
    return $script:localRunInputPatterns
}

function Get-CatalogInputPattern {
    param([Parameter(Mandatory)][ValidateSet('Code-style catalog', 'Comment catalog')][string]$Catalog)

    $files = if ($Catalog -eq $script:scanCodeStyleCatalog) { @(Get-ProjectFileFilter) + @(Get-LocalRunInputPattern) + @($script:codeStyleSettingsFile) } else { @() }
    return [string[]]@(@(Get-CatalogScanExtension -Catalog $Catalog | ForEach-Object { $script:scanAnyNamePrefix + $_ }) + $files)
}

$script:typeScriptTail = (Join-ScanAlternative $script:typeScriptExtensions) + '$'
$script:pythonTail = [regex]::Escape($script:pythonModuleExtension) + '$'
$script:powerShellTail = [regex]::Escape($script:powerShellScriptExtension) + '$'
$script:scanAreas = @(
    , @(('\.Tests\.E2E\\|\\' + [regex]::Escape($script:e2eFolder) + '\\'), $script:scanE2EArea)
    , @(('(^|\\)' + [regex]::Escape($script:playwrightTestFolder) + '\\(.+\\)?[^\\]+\.spec' + $script:typeScriptTail), $script:scanE2EArea)
    , @(('\.Tests\.Integration\\|' + [regex]::Escape($script:loadTestProjectMark) + '\\|^[^\\]+\\' + [regex]::Escape($script:integrationFolder) + '\\'), $script:scanIntegrationArea)
    , @(([regex]::Escape($script:unitTestProjectMark) + '\\'), $script:scanUnitArea)
    , @(('(^|\\)' + (Join-ScanAlternative $script:pythonTestFolders) + '\\.*' + $script:pythonTail + '|(^|\\)(' + [regex]::Escape($script:pythonTestPrefix) + '\w+|\w+' + [regex]::Escape($script:pythonTestSuffix) + '|' + [regex]::Escape($script:pythonFixtureModule) + ')' + $script:pythonTail), $script:scanUnitArea)
    , @(([regex]::Escape($script:pesterSuiteMark) + $script:powerShellTail + '|(^|\\)' + [regex]::Escape($script:pesterTestFolder) + '\\[^\\]+' + $script:powerShellTail), $script:scanUnitArea)
    , @('\.Tests?\\|Tests?\.cs$', $script:scanOtherTestArea)
    , @(((Join-ScanAlternative $script:specMarks) + $script:typeScriptTail), $script:scanUnitArea)
    , @(('\\' + [regex]::Escape($script:walkerFolder) + '\\(?!' + [regex]::Escape($script:walkerEnrollmentFile) + '$)'), $script:scanE2EArea)
    , @(('(^|\\)' + (Join-ScanAlternative $script:testRunnerConfigs) + [regex]::Escape($script:testRunnerConfigMark) + $script:typeScriptTail), $script:scanConfigArea)
)

function Get-ScanArea {
    param([Parameter(Mandatory)][string]$RelativePath)

    foreach ($area in $script:scanAreas) {
        if ($RelativePath -match $area[$script:scanAreaPatternIndex]) { return $area[$script:scanAreaNameIndex] }
    }
    return $script:scanProductionArea
}

function Test-TestFileName([string]$Name, [string]$Extension, [string]$Area) {
    switch ($Extension) {
        $script:pythonModuleExtension {
            return $Name -like "$script:pythonTestPrefix*$script:pythonModuleExtension" -or $Name -like "*$script:pythonTestSuffix$script:pythonModuleExtension" -or
                $Name -eq "$script:pythonFixtureModule$script:pythonModuleExtension"
        }
        $script:powerShellScriptExtension { return $Name -like "$script:harnessScriptPrefix*$script:powerShellScriptExtension" -or $Name -like "*$script:pesterSuiteMark$script:powerShellScriptExtension" }
        $script:csharpSourceExtension { return $Area -ne $script:scanProductionArea }
        default { return $Name -match ((Join-ScanAlternative $script:specMarks) + $script:scriptSpecTail) }
    }
}

function Get-ScanPathSet {
    param([Parameter(Mandatory)][string]$Root, [string[]]$Paths)

    if (-not $Paths) { return $null }
    $full = [string[]]@($Paths | ForEach-Object { [IO.Path]::GetFullPath([IO.Path]::Combine($Root, $_)) })
    return [Collections.Generic.HashSet[string]]::new($full, [StringComparer]::OrdinalIgnoreCase)
}

function Select-ScanPath {
    param([object[]]$Items, [AllowNull()][Collections.Generic.HashSet[string]]$PathSet)

    if ($null -eq $PathSet) { return $Items }
    return @($Items | Where-Object { $PathSet.Contains($_.FullName) })
}

$script:generatedCollectionMarkers = @('opencollection.yml')

function Get-GeneratedCollectionFolder([string[]]$Paths) {
    @($Paths | Where-Object { $script:generatedCollectionMarkers -contains [IO.Path]::GetFileName($_) } |
            ForEach-Object { [IO.Path]::GetDirectoryName($_) + [IO.Path]::DirectorySeparatorChar })
}

function Test-InGeneratedCollection([string]$Path, [string[]]$Folders) {
    [bool]@($Folders | Where-Object { $Path.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }).Count
}

function ConvertTo-RepoListing([string]$Root, [string[]]$Listed) {
    $full = [string[]]@($Listed | ForEach-Object { [IO.Path]::GetFullPath([IO.Path]::Combine($Root, $_)) })
    $generated = [string[]]@(Get-GeneratedCollectionFolder -Paths $full)
    $kept = [string[]]@($full | Where-Object { -not (Test-InGeneratedCollection -Path $_ -Folders $generated) })
    [pscustomobject]@{ Root = $Root.TrimEnd([IO.Path]::DirectorySeparatorChar); Paths = $kept }
}

function Test-UnderListedRoot([string]$Path, [object[]]$Listings) {
    [bool]@($Listings | Where-Object { $Path.StartsWith($_.Root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) }).Count
}

$script:repoCSharpInputExtensions = @($script:csharpSourceExtension, $script:csprojExtension, $script:editorConfigExtension)

function Add-RepoCSharpScanPath {
    param([AllowNull()][Collections.Generic.HashSet[string]]$PathSet, [object[]]$Items)

    if ($null -eq $PathSet) { return $null }
    $touched = @($PathSet | Where-Object { $script:repoCSharpInputExtensions -contains [IO.Path]::GetExtension($_).ToLowerInvariant() })
    $grown = [Collections.Generic.HashSet[string]]::new($PathSet, [StringComparer]::OrdinalIgnoreCase)
    if ($touched.Count) {
        foreach ($item in $Items) { if ([IO.Path]::GetExtension($item.FullName) -ieq $script:csharpSourceExtension) { [void]$grown.Add($item.FullName) } }
    }
    Write-Output -NoEnumerate -InputObject $grown
}
