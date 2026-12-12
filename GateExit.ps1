Set-StrictMode -Version Latest
$script:gateExitModule = Split-Path -Leaf $PSCommandPath
$script:commandNeverRan = 'command never ran'
$script:commandExited = 'exit {0}'

function Assert-StepExit([string]$name) {
    Use-GateModule $script:gateExitModule
    if ($null -eq $global:LASTEXITCODE) { Stop-GateRun $name $script:commandNeverRan }
    if ($global:LASTEXITCODE -ne $script:commandSucceeded) { Stop-GateRun $name ($script:commandExited -f $global:LASTEXITCODE) }
    Write-Row $name $script:gatePassVerdict $null
}
