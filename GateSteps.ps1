Set-StrictMode -Version Latest
$script:gateDeclaredSteps = @()
$script:gateStepInputs = @{}
$script:gateVolatileSteps = @()
$script:gateProbeSteps = $null
$script:gateOriginStep = 'Current with origin'
$script:gateDependencyOrderStep = 'Dependency order'
$script:gateCodeStyleCatalogStep = 'Code-style catalog'
$script:gateCommentCatalogStep = 'Comment catalog'
$script:gateCatalogSteps = @($script:gateCodeStyleCatalogStep, $script:gateCommentCatalogStep)
$script:gateStepRegisteredTwice = "Gate step '{0}' is already registered"
$script:gateStepInputsStep = 'Step inputs declared'
$script:gateInputExcludeMark = '!'
$script:gateEveryInput = '*'
. (Join-Path $PSScriptRoot 'Shared\ScanScopeHelper.ps1')

function Register-GateStep {
    param([Parameter(Mandatory, Position = 0, ValueFromPipeline)][string[]]$Name)
    process {
        foreach ($step in $Name) {
            if (@($script:gateDeclaredSteps) -ccontains $step) { throw ($script:gateStepRegisteredTwice -f $step) }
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
        if ($pattern.StartsWith($script:gateInputExcludeMark)) {
            if ($file -like $pattern.Substring($script:gateInputExcludeMark.Length)) { return $false }
        } elseif ($file -like $pattern) {
            $included = $true
        }
    }
    return $included
}

function Get-LongestStepPrefix([string]$name, [string[]]$candidates) {
    $longest, $null = @($candidates | Where-Object { $name.StartsWith($_, [StringComparison]::Ordinal) } | Sort-Object Length -Descending)
    $longest
}

function Get-StepInputPattern([string]$name) {
    $declared = Get-LongestStepPrefix -Name $name -candidates @($script:gateStepInputs.Keys)
    if ($declared) { return $script:gateStepInputs[$declared] }
    if ($script:gateCatalogSteps -contains $name) { return Get-CatalogInputPattern -Catalog $name }
    return @($script:gateEveryInput)
}

function Test-ProbedStep([string]$name) {
    [bool]@($script:gateProbeSteps | Where-Object { $_ -and $name.StartsWith($_, [StringComparison]::Ordinal) }).Count
}
