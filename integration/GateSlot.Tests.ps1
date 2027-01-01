#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    $script:library = Split-Path -Parent $PSScriptRoot
    $script:modules = @((Get-Command Exit-GateFailure, Publish-GateLine, Get-GateSettingsPath, Read-GateFileText, Write-GateFileText, Invoke-GateCommand, Use-GateVariable, Get-GateSetting, Get-GateVariable, Get-GateTempFolder, Get-GateProcess, Get-GateOwner, Enter-GateSlotForGate).ScriptBlock.File) -join [IO.Path]::PathSeparator
    $script:child = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
    Set-Content -LiteralPath $script:child -Encoding utf8 -Value @'
param([string]$Modules, [string]$Repo)
$InformationPreference = [Management.Automation.ActionPreference]::Continue
foreach ($module in $Modules.Split([IO.Path]::PathSeparator)) { . $module }
$slot = Enter-GateSlotForGate $Repo
Write-Host (Get-GateSlotHolder).owner
Exit-GateSlot -Slot $slot
'@
    $script:queueService = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
    Set-Content -LiteralPath $script:queueService -Encoding utf8 -Value @'
$calls, $answer, $given = $args
Add-Content -LiteralPath $calls -Value ([string]$given)
Get-Content -LiteralPath $answer
'@
    function Invoke-SlotChild([string]$Repo) {
        Use-GateVariable -Environment $script:environment -Body {
            $output = @(& pwsh -NoProfile -File $script:child -Modules $script:modules -Repo $Repo 2>&1 | ForEach-Object { "$_" })
            [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $output }
        }
    }
    function Invoke-ContendedChild([string]$Holder) {
        $held = Use-GateVariable -Environment $script:environment -Body { Enter-GateSlot -Owner $Holder }
        try { Invoke-SlotChild -Repo (Get-UppercaseToken) }
        finally { Use-GateVariable -Environment $script:environment -Body { Exit-GateSlot -Slot $held } }
    }
}

Describe 'The gate slot across processes' {
    BeforeEach {
        $script:environment = @{
            GATE_STATE_ROOT             = (Join-Path $TestDrive (Get-LowercaseToken))
            GATE_SLOT_TOKEN             = $null
            GATE_OWNER_VARIABLE         = $null
            GATE_QUEUE_COMMAND          = $null
            GATE_OWNER_PROCESS_VARIABLE = $null
            GATE_RUN_KIND               = $null
        }
    }
    It 'must-take: a gate in its own process takes the free slot and names itself the holder' {
        $repo = Get-UppercaseToken
        $result = Invoke-SlotChild -Repo $repo
        $owner, $more = @($result.Output -like ($script:gateSlotOwnerFormat -f $repo, '*', '*'))
        $result.ExitCode | Should -Be $script:commandSucceeded -Because ($result.Output -join [Environment]::NewLine)
        $more | Should -BeNullOrEmpty
        $owner | Should -BeLike ($script:gateSlotOwnerFormat -f $repo, '*', '*')
    }
    It 'must-refuse: a gate in another process is refused while one holds the slot, naming the holder' {
        $holder = Get-LowercaseToken
        $result = Invoke-ContendedChild -Holder $holder
        $refusal = $script:gateSlotHeldRefusal -f ($script:gateSlotHolderFormat -f $holder, '*', '*')
        $result.ExitCode | Should -Be $script:commandFailed -Because ($result.Output -join [Environment]::NewLine)
        @($result.Output -like "*$refusal*") | Should -Not -BeNullOrEmpty
    }
    It 'must-tell: a gate reports its start and its end to the queue command and keeps the order it answers' {
        $repo, $waiting = (Get-UppercaseToken), (Get-LowercaseToken)
        $calls, $answer = (Join-Path $TestDrive (Get-LowercaseToken)), (Join-Path $TestDrive (Get-LowercaseToken))
        Set-Content -LiteralPath $answer -Encoding utf8 -Value (ConvertTo-FixtureJson @{ queue = @{ active = $null; waiting = @(@{ sessionId = $waiting; repository = $repo; joinedAt = Get-LowercaseToken; headSince = $null }) } })
        $script:environment[$script:gateQueueCommandVariable] = ConvertTo-FixtureJson -InputObject (@($script:childPowerShell) + $script:childPowerShellFileArguments + @($script:queueService, $calls, $answer))

        $result = Invoke-SlotChild -Repo $repo

        $result.ExitCode | Should -Be $script:commandSucceeded -Because ($result.Output -join [Environment]::NewLine)
        Get-Content -LiteralPath $calls | Should -Be @("$script:queueActionStart $script:queueOptionRepository $repo", $script:queueActionHandOver)
        (Get-Content -LiteralPath (Join-Path $script:environment[$script:gateStateVariable] $script:gateQueueFile) -Raw | ConvertFrom-Json).sessionId | Should -Be $waiting
    }
}
