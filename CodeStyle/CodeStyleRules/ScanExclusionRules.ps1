Set-StrictMode -Version Latest
$script:excludedFolderNames = @(
    'bin', 'obj', 'node_modules', 'dist', 'dist-test', 'dist-integration', '.angular', 'venv', '.venv', '__pycache__',
    '.git', '.vs', '.idea', 'Migrations', 'coverage', '.astro', 'TestResults',
    'playwright-report', 'cucumber-report', '.features-gen', 'test-results', 'StrykerOutput'
)
$script:virtualEnvironmentPrefix = 'venv'
$script:excludedFolderPattern = '^\.?' + [regex]::Escape($script:virtualEnvironmentPrefix)
$script:excludedPathFragments = @('\build\lib\')
$script:excludedFileSuffixes = @('.g.cs', '.Designer.cs', '.generated.cs', 'AssemblyInfo.cs', 'GlobalUsings.cs')

function Test-ExcludedFolderPath([string]$Path) {
    [bool]@($Path.Split([IO.Path]::DirectorySeparatorChar) | Where-Object { $script:excludedFolderNames -contains $_ -or $_ -match $script:excludedFolderPattern }).Count
}

function Test-ExcludedScanPath([string]$Path) {
    if (Test-ExcludedFolderPath -Path $Path) { return $true }
    foreach ($fragment in $script:excludedPathFragments) {
        if ($Path -like "*$fragment*") { return $true }
    }
    $name = [IO.Path]::GetFileName($Path)
    [bool]@($script:excludedFileSuffixes | Where-Object { $name.EndsWith($_) }).Count
}
