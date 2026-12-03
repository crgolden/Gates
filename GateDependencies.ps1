function Get-GateDependency([string]$Path = (Get-GateDependenciesPath)) {
    return @((Read-GateFileText -Path $Path | ConvertFrom-Json).powershellModules)
}

function Install-GateDependency {
    param([Parameter(Mandatory, ValueFromPipeline)]$Module)
    process {
        $version = [string]$Module.version
        $have = @(Get-Module -ListAvailable -Name $Module.name | Where-Object { [string]$_.Version -eq $version })
        if ($have.Count) {
            return [pscustomobject]@{ Name = $Module.name; Version = $version; State = 'present'; Detail = $null }
        }
        try {
            Install-Module -Name $Module.name -RequiredVersion $version -Scope CurrentUser -Repository PSGallery `
                -Force -SkipPublisherCheck -AllowClobber -ErrorAction Stop
            [pscustomobject]@{ Name = $Module.name; Version = $version; State = 'installed'; Detail = $null }
        } catch {
            [pscustomobject]@{ Name = $Module.name; Version = $version; State = 'failed'; Detail = $_.Exception.Message }
        }
    }
}

function Test-ManifestUsesPowerShellModule($Manifest) {
    if (@($Manifest.Steps | Where-Object { $_.ContainsKey('Pester') }).Count) { return $true }
    $roots = $Manifest.Probe.Roots
    return $roots -is [hashtable] -and @($roots.Values | Where-Object { [string]::Equals([string]$_, 'pester', [StringComparison]::Ordinal) }).Count -gt 0
}
