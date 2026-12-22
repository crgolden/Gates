Set-StrictMode -Version Latest
$script:dependencyPresent = 'present'
$script:dependencyInstalled = 'installed'
$script:dependencyFailed = 'failed'
$script:dependencyScope = 'CurrentUser'
$script:dependencyRepository = 'PSGallery'
$script:modulePathVariable = 'PSModulePath'
$script:moduleManifestFormat = '{0}.psd1'

function Get-GateDependency([string]$Path = (Get-GateDependenciesPath)) {
    return @((Read-GateFileText -Path $Path | ConvertFrom-Json).powershellModules)
}

function Test-GateDependencyPresent($Module) {
    $roots = @((Get-GateVariable -Name $script:modulePathVariable) -split [IO.Path]::PathSeparator | Where-Object { $_ })
    $manifest = $script:moduleManifestFormat -f $Module.name
    [bool]@($roots | Where-Object { Test-GateFile -Path (Join-Path (Join-Path (Join-Path $_ $Module.name) ([string]$Module.version)) $manifest) }).Count
}

function Install-GateDependency {
    param([Parameter(Mandatory, ValueFromPipeline)]$Module)
    process {
        $version = [string]$Module.version
        if (Test-GateDependencyPresent -Module $Module) {
            return [pscustomobject]@{ Name = $Module.name; Version = $version; State = $script:dependencyPresent; Detail = $null }
        }
        try {
            Install-GateModule -Name $Module.name -RequiredVersion $version -Scope $script:dependencyScope -Repository $script:dependencyRepository
            [pscustomobject]@{ Name = $Module.name; Version = $version; State = $script:dependencyInstalled; Detail = $null }
        } catch {
            [pscustomobject]@{ Name = $Module.name; Version = $version; State = $script:dependencyFailed; Detail = $_.Exception.Message }
        }
    }
}
