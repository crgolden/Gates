Set-StrictMode -Version Latest
$script:dependencyPresent = 'present'
$script:dependencyInstalled = 'installed'
$script:dependencyFailed = 'failed'
$script:dependencyScope = 'CurrentUser'
$script:dependencyRepository = 'PSGallery'

function Get-GateDependency([string]$Path = (Get-GateDependenciesPath)) {
    return @((Read-GateFileText -Path $Path | ConvertFrom-Json).powershellModules)
}

function Install-GateDependency {
    param([Parameter(Mandatory, ValueFromPipeline)]$Module)
    process {
        $version = [string]$Module.version
        $have = @(Get-Module -ListAvailable -Name $Module.name | Where-Object { [string]$_.Version -eq $version })
        if ($have.Count) {
            return [pscustomobject]@{ Name = $Module.name; Version = $version; State = $script:dependencyPresent; Detail = $null }
        }
        try {
            Install-Module -Name $Module.name -RequiredVersion $version -Scope $script:dependencyScope -Repository $script:dependencyRepository `
                -Force -SkipPublisherCheck -AllowClobber -ErrorAction Stop
            [pscustomobject]@{ Name = $Module.name; Version = $version; State = $script:dependencyInstalled; Detail = $null }
        } catch {
            [pscustomobject]@{ Name = $Module.name; Version = $version; State = $script:dependencyFailed; Detail = $_.Exception.Message }
        }
    }
}
