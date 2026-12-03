#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    $script:library = Split-Path -Parent $PSScriptRoot
    $script:child = Join-Path $TestDrive 'take-slot.ps1'
    Set-Content -LiteralPath $script:child -Encoding utf8 -Value @'
param([string]$Library, [string]$Repo)
$InformationPreference = 'Continue'
. (Join-Path $Library 'GateOutput.ps1')
. (Join-Path $Library 'GatePaths.ps1')
. (Join-Path $Library 'GateFileIO.ps1')
. (Join-Path $Library 'GateProcessIO.ps1')
. (Join-Path $Library 'GateCommand.ps1')
. (Join-Path $Library 'GateSlot.ps1')
$slot = Enter-GateSlotForGate $Repo
Write-Host "TAKEN holder=$((Get-GateSlotHolder).owner)"
Exit-GateSlot -Slot $slot
'@
    function Invoke-SlotChild([string]$Repo) {
        Use-GateVariable -Environment $script:environment -Body {
            $output = @(& pwsh -NoProfile -File $script:child -Library $script:library -Repo $Repo 2>&1 | ForEach-Object { "$_" })
            [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $output }
        }
    }
    function Invoke-ContendedChild([string]$Holder) {
        $held = Use-GateVariable -Environment $script:environment -Body { Enter-GateSlot -Owner $Holder -TimeoutMinutes 0 }
        try { Invoke-SlotChild -Repo (New-Guid).ToString('N') }
        finally { Use-GateVariable -Environment $script:environment -Body { Exit-GateSlot -Slot $held } }
    }
}

Describe 'The gate slot across processes' {
    BeforeEach {
        $script:environment = @{
            GATE_STATE_ROOT             = (Join-Path $TestDrive "state-$(New-Guid)")
            CRGOLDEN_GATE_SLOT_TOKEN    = $null
            GATE_OWNER_VARIABLE         = $null
            GATE_OWNER_PROCESS_VARIABLE = $null
            GATE_RUN_KIND               = $null
        }
    }
    It 'must-take: a gate in its own process takes the free slot and names itself the holder' {
        $repo = "App$((New-Guid).ToString('N').Substring(0, 8))"
        $result = Invoke-SlotChild -Repo $repo
        @($result.ExitCode, [bool]($result.Output -like "TAKEN holder=gate $repo (*")) | Should -Be @(0, $true) -Because ($result.Output -join "`n")
    }
    It 'must-refuse: a gate in another process is refused while one holds the slot, naming the holder' {
        $holder = "holder $((New-Guid).ToString('N').Substring(0, 8))"
        $result = Invoke-ContendedChild -Holder $holder
        $text = $result.Output -join "`n"
        @($result.ExitCode, $text.Contains("gate slot is held by $holder"), $text.Contains('TAKEN')) | Should -Be @(1, $true, $false) -Because $text
    }
}
