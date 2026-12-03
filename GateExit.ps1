function Assert-StepExit([string]$name) {
    Use-GateModule 'GateExit.ps1'
    if ($null -eq $global:LASTEXITCODE) { Stop-GateRun $name 'command never ran' }
    if ($global:LASTEXITCODE -ne 0) { Stop-GateRun $name "exit $global:LASTEXITCODE" }
    Write-Row $name 'PASS' ''
}
