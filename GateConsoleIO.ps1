Set-StrictMode -Version Latest
function Publish-GateRow([string]$Name, [string]$Verdict, [string]$Detail, $Seconds = $null) {
    Write-Information -MessageData ([GateRow]::new($Name, $Verdict, $Detail, $Seconds)) -Tags $script:gateRowTag
}

function Publish-GateLine([AllowEmptyString()][string]$Text) {
    Write-Information -MessageData $Text -Tags $script:gateLineTag
}

function Show-GateConsoleLine([string]$Text) {
    Write-Host $Text
}
