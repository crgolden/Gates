$script:gateDeclaredSteps = @()
$script:gateStepInputs = @{}
$script:gateVolatileSteps = @()
$script:gateProbeSteps = $null
$script:gateOriginStep = 'Current with origin'
$script:gateDependencyOrderStep = 'Dependency order'
$script:gateCatalogSteps = @('Code-style catalog', 'Comment catalog')
. (Join-Path $PSScriptRoot 'Shared\ScanScopeHelper.ps1')

function Register-GateStep {
    param([Parameter(Mandatory, Position = 0, ValueFromPipeline)][string[]]$Name)
    process {
        foreach ($step in $Name) {
            if (@($script:gateDeclaredSteps) -ccontains $step) { throw "Gate step '$step' is already registered" }
            $script:gateDeclaredSteps = @($script:gateDeclaredSteps) + $step
        }
    }
}

function Register-VolatileStep {
    param([Parameter(Mandatory, Position = 0, ValueFromPipeline)][string[]]$Name)
    process { $script:gateVolatileSteps = @($script:gateVolatileSteps) + $Name }
}

function Test-VolatileStep([string]$name) {
    [bool](Get-LongestStepPrefix -Name $name -candidates @($script:gateVolatileSteps))
}

function Register-StepInput {
    param([Parameter(Mandatory, Position = 0)][string]$Step, [Parameter(Mandatory, Position = 1)][AllowEmptyCollection()][string[]]$Pattern)
    $script:gateStepInputs[$Step] = $Pattern
}

function Test-StepInputMatch([string]$file, [string[]]$patterns) {
    $included = $false
    foreach ($pattern in $patterns) {
        if ($pattern.StartsWith('!')) {
            if ($file -like $pattern.Substring(1)) { return $false }
        } elseif ($file -like $pattern) {
            $included = $true
        }
    }
    return $included
}

function Get-LongestStepPrefix([string]$name, [string[]]$candidates) {
    @($candidates | Where-Object { $name.StartsWith($_, [StringComparison]::Ordinal) } | Sort-Object Length -Descending)[0]
}

function Get-StepInputPattern([string]$name) {
    $declared = Get-LongestStepPrefix -Name $name -candidates @($script:gateStepInputs.Keys)
    if ($declared) { return $script:gateStepInputs[$declared] }
    if ($script:gateCatalogSteps -contains $name) { return Get-CatalogInputPattern -Catalog $name }
    return @('*')
}

function Test-ProbedStep([string]$name) {
    @($script:gateProbeSteps | Where-Object { $_ -and $name.StartsWith($_, [StringComparison]::Ordinal) }).Count -gt 0
}
