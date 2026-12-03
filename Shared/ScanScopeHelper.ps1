function Get-ScanExtensionMap {
    return @{
        '.cs'    = 'CSharp'
        '.ts'    = 'TypeScript'
        '.tsx'   = 'TypeScript'
        '.mts'   = 'TypeScript'
        '.cts'   = 'TypeScript'
        '.js'    = 'JavaScript'
        '.mjs'   = 'JavaScript'
        '.cjs'   = 'JavaScript'
        '.astro' = 'Astro'
        '.css'   = 'Css'
        '.py'    = 'Python'
        '.ps1'   = 'PowerShell'
        '.psm1'  = 'PowerShell'
        '.sh'    = 'Shell'
        '.sql'   = 'Sql'
        '.yml'   = 'Yaml'
        '.yaml'  = 'Yaml'
    }
}

function Get-MarkupScanExtension {
    return @('.css', '.html', '.cshtml', '.razor', '.astro')
}

function Get-CatalogScanExtension {
    param([Parameter(Mandatory)][ValidateSet('Code-style catalog', 'Comment catalog')][string]$Catalog)

    $extensions = @((Get-ScanExtensionMap).Keys)
    if ($Catalog -eq 'Code-style catalog') { $extensions += Get-MarkupScanExtension }
    return [string[]]@($extensions | Sort-Object -Unique)
}

function Test-CatalogScanFile {
    param(
        [Parameter(Mandatory)][System.IO.FileInfo]$File,
        [Parameter(Mandatory)][ValidateSet('Code-style catalog', 'Comment catalog')][string]$Catalog
    )

    return (Get-CatalogScanExtension -Catalog $Catalog) -contains $File.Extension
}

function Get-ProjectFileFilter {
    return '*.csproj'
}

function Get-LocalRunInputPattern {
    return [string[]]@('gate.ps1', 'gate.steps.psd1', 'package.json', '*/package.json', 'angular.json', '*/angular.json')
}

function Get-CatalogInputPattern {
    param([Parameter(Mandatory)][ValidateSet('Code-style catalog', 'Comment catalog')][string]$Catalog)

    $files = if ($Catalog -eq 'Code-style catalog') { @(Get-ProjectFileFilter) + @(Get-LocalRunInputPattern) } else { @() }
    return [string[]]@(@(Get-CatalogScanExtension -Catalog $Catalog | ForEach-Object { "*$_" }) + $files)
}

$script:scanAreas = @(
    , @('\.Tests\.E2E\\|\\e2e\\', 'test-e2e')
    , @('(^|\\)tests\\(.+\\)?[^\\]+\.spec\.(?:tsx?|mts|cts)$', 'test-e2e')
    , @('\.Tests\.(Integration|Load)\\|^[^\\]+\\integration\\', 'test-integration')
    , @('\.Tests\.Unit\\', 'test-unit')
    , @('(^|\\)tests?\\.*\.py$|(^|\\)(test_\w+|\w+_test|conftest)\.py$', 'test-unit')
    , @('\.Tests\.ps1$|(^|\\)Tests\\[^\\]+\.ps1$', 'test-unit')
    , @('\.Tests?\\|Tests?\.cs$', 'test-other')
    , @('\.(spec|test)\.(?:tsx?|mts|cts)$', 'test-unit')
    , @('\\synthetic-walker\\(?!enroll-passkey\.ts$)', 'test-e2e')
    , @('(^|\\)(playwright|vitest)\.config\.(?:tsx?|mts|cts)$', 'test-config')
)

function Get-ScanArea {
    param([Parameter(Mandatory)][string]$RelativePath)

    foreach ($area in $script:scanAreas) {
        if ($RelativePath -match $area[0]) { return $area[1] }
    }
    return 'prod'
}

function Test-TestFileName([string]$Name, [string]$Extension, [string]$Area) {
    switch ($Extension) {
        '.py' { return $Name -like 'test_*.py' -or $Name -like '*_test.py' -or $Name -eq 'conftest.py' }
        '.ps1' { return $Name -like 'Test-*.ps1' -or $Name -like '*.Tests.ps1' }
        '.cs' { return $Area -ne 'prod' }
        default { return $Name -match '\.(spec|test)\.[cm]?[jt]sx?$' }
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

$script:repoCSharpInputExtensions = @('.cs', '.csproj', '.editorconfig')

function Add-RepoCSharpScanPath {
    param([AllowNull()][Collections.Generic.HashSet[string]]$PathSet, [object[]]$Items)

    if ($null -eq $PathSet) { return $null }
    $touched = @($PathSet | Where-Object { $script:repoCSharpInputExtensions -contains [IO.Path]::GetExtension($_).ToLowerInvariant() })
    $grown = [Collections.Generic.HashSet[string]]::new($PathSet, [StringComparer]::OrdinalIgnoreCase)
    if ($touched.Count) {
        foreach ($item in $Items) { if ([IO.Path]::GetExtension($item.FullName) -ieq '.cs') { [void]$grown.Add($item.FullName) } }
    }
    Write-Output -NoEnumerate -InputObject $grown
}
