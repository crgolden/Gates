#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateDependencies.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePipeIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProbeKey.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProbeHost.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Start-GatePipeWait { throw [InvalidOperationException]::new() }
    Mock Add-GateWarmRunspace { throw [InvalidOperationException]::new() }
    Mock Get-GateWarmRunspaceCount { throw [InvalidOperationException]::new() }
    Mock Get-GateVariableTable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateFolder { throw [InvalidOperationException]::new() }
    Mock Get-GateTempFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateRunspaceRelay { throw [InvalidOperationException]::new() }
    Mock New-GatePipeServer { throw [InvalidOperationException]::new() }
    Mock Wait-GatePipeClient { throw [InvalidOperationException]::new() }
    Mock New-GatePipeReader { throw [InvalidOperationException]::new() }
    Mock New-GatePipeWriter { throw [InvalidOperationException]::new() }
    Mock Read-GatePipeLine { throw [InvalidOperationException]::new() }
    Mock Write-GatePipeLine { throw [InvalidOperationException]::new() }
    Mock Close-GatePipe { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Install-GateModule { throw [InvalidOperationException]::new() }
    Mock Get-GateProcess { throw [InvalidOperationException]::new() }
    Mock Wait-GateProcessExit { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
}

Describe 'ConvertTo-ProbeHostLine' {
    It 'must-encode: one line the client reads back as the same text, a line break and a number-like text included' {
        $text = @((Get-GeneratedNumber), (Get-Word), (ConvertTo-Json -InputObject (Get-Word))) -join "`n"
        $line = ConvertTo-ProbeHostLine -Text $text
        $line.Contains("`n") | Should -BeFalse
        ConvertFrom-Json -InputObject $line | Should -BeExactly $text
    }
}

Describe 'Get-ProbeHostVariableChange' {
    It 'must-remove: a variable the client''s environment lacks, in any case of its name, is cleared' {
        $gone, $kept = (Get-Word), (Get-Word)
        $changes = @(Get-ProbeHostVariableChange -Current @{ $gone = Get-Word; $kept = Get-Word } -Requested @{ ($kept.ToUpperInvariant()) = Get-Word })
        @($changes | Where-Object { $null -eq $_.Value }).Name | Should -Be @($gone)
    }
    It 'must-set: every variable of the client''s environment to the client''s value' {
        $name, $value = (Get-Word), (Get-Word)
        $changes = @(Get-ProbeHostVariableChange -Current @{} -Requested @{ $name = $value })
        $changes.Name | Should -Be @($name)
        $changes.Value | Should -Be @($value)
    }
}

Describe 'Set-ProbeHostEnvironment' {
    It 'must-set: the host''s process environment to exactly the client''s, clearing what the client lacks' {
        $gone, $name, $value = (Get-Word), (Get-Word), (Get-Word)
        $script:set = @{}
        Mock Get-GateVariableTable { @{ $gone = Get-Word } }
        Mock Set-GateVariable { $script:set[$Name] = $Value }
        Set-ProbeHostEnvironment -Requested @{ $name = $value }
        $script:set[$gone] | Should -BeNullOrEmpty
        $script:set.ContainsKey($gone) | Should -BeTrue
        $script:set[$name] | Should -BeExactly $value
    }
}

Describe 'Get-ProbeHostCode' {
    It 'must-return: the one exit code the probe''s runspace left' {
        $code = Get-GeneratedNumber
        Get-ProbeHostCode -Output @($code) | Should -Be $code
    }
    It 'must-fail: no code at all fails the probe' {
        Get-ProbeHostCode -Output @() | Should -Be $script:probeHostNoCode
    }
    It 'must-fail: more than one value fails the probe' {
        Get-ProbeHostCode -Output @($script:commandSucceeded, $script:commandSucceeded) | Should -Be $script:probeHostNoCode
    }
    It 'must-fail: a value that is no exit code fails the probe' {
        Get-ProbeHostCode -Output @("$script:commandSucceeded") | Should -Be $script:probeHostNoCode
    }
}

Describe 'Get-ProbeHostBefore' {
    It 'must-keep: each phase the client sent, in order, then the host''s take-up under its own name' {
        $first, $second = [ordered]@{ Name = Get-Word; Seconds = Get-GeneratedNumber }, [ordered]@{ Name = Get-Word; Seconds = Get-GeneratedNumber }
        $takeUp = [TimeSpan]::FromSeconds((Get-GeneratedNumber))
        $before = @(Get-ProbeHostBefore -Phases @($first, $second) -TakeUp $takeUp)
        $before.Name | Should -Be @($first.Name, $second.Name, $script:probeHostTakeUpPhase)
        $before.Elapsed | Should -Be @([TimeSpan]::FromSeconds($first.Seconds), [TimeSpan]::FromSeconds($second.Seconds), $takeUp)
    }
}

Describe 'Invoke-ProbeHostRequest' {
    BeforeAll {
        Mock New-GatePipeWriter { }
        Mock New-GatePipeReader { }
        Mock Read-GatePipeLine { $script:request | ConvertTo-Json -Compress }
        Mock Write-GatePipeLine { $script:written.Add($Text) }
        Mock Get-GateVariableTable { @{} }
        Mock Set-GateVariable { }
        Mock Get-GateTempFolder { $script:temp }
        Mock Set-GateFolder { $script:folders.Add($Path) }
        Mock Invoke-GateRunspaceRelay { $script:relayed.Add([pscustomobject]@{ Entry = $Entry; Parameters = $Parameters }); $script:code }
    }
    BeforeEach {
        $script:written = [Collections.Generic.List[string]]::new()
        $script:folders = [Collections.Generic.List[string]]::new()
        $script:temp = Join-Path $TestDrive (Get-Word)
        $script:library = Join-Path $TestDrive (Get-Word)
        $script:handed = [ordered]@{ Name = Get-Word; Seconds = Get-GeneratedNumber }
        $script:request = [ordered]@{ RepoPath = Get-Word; Only = Get-Word; Directory = Join-Path $TestDrive (Get-Word); Environment = @{ (Get-Word) = Get-Word }; Phases = @($script:handed) }
        $script:code = Get-GeneratedNumber
        $script:relayed = [Collections.Generic.List[object]]::new()
    }
    It 'must-run: the probe entry beside the library, with the client''s repo, target and phases, then the host''s own take-up, and end on its code' {
        Invoke-ProbeHostRequest -Stream $null -LibraryRoot $script:library
        $script:relayed.Entry | Should -Be @(Join-Path $script:library $script:probeHostEntryName)
        $script:relayed.Parameters.RepoPath | Should -Be @($script:request.RepoPath)
        $script:relayed.Parameters.Only | Should -Be @($script:request.Only)
        $script:relayed.Parameters.Before.Name | Should -Be @($script:handed.Name, $script:probeHostTakeUpPhase)
        $script:relayed.Parameters.Before.Elapsed | Should -Contain ([TimeSpan]::FromSeconds($script:handed.Seconds))
        $script:written | Should -Be @("$script:code")
    }
    It 'must-enter: the client''s folder for the probe, then the temp folder, so the host holds no repo''s folder between probes' {
        Invoke-ProbeHostRequest -Stream $null -LibraryRoot $script:library
        $script:folders | Should -Be @($script:request.Directory, $script:temp)
    }
    It 'must-fail: a probe that stops on an error says so and ends on the failing code' {
        $script:reason = Get-Word
        Mock Invoke-GateRunspaceRelay { throw [InvalidOperationException]::new($script:reason) }
        Invoke-ProbeHostRequest -Stream $null -LibraryRoot $script:library
        $script:written | Should -Be @((ConvertTo-ProbeHostLine -Text ($script:probeHostStoppedLine -f $script:reason)), "$script:probeHostNoCode")
        $script:folders | Should -Be @($script:request.Directory, $script:temp)
    }
}

Describe 'Invoke-ProbeHostLoop' {
    BeforeAll {
        Mock Get-GateOwnerProcessId { $script:ownerId }
        Mock Get-GateProcess { if ($Id -eq $script:ownerId) { $script:ownerProcess } }
        Mock Wait-GateProcessExit { if ($Process -eq $script:ownerProcess) { $script:ownerExit } }
        Mock Get-GateOwner { $script:ownerName }
        Mock Get-ProbeHostRecordPath { if ($Owner -eq $script:ownerName) { $script:recordPath } }
        Mock Write-ProbeHostRecord { $script:events.Add("$script:recordEvent $Path $PipeName") }
        Mock Get-GateTempFolder { Join-Path $TestDrive (Get-Word) }
        Mock Set-GateFolder { }
        Mock Get-GateDependency { $script:modules }
        Mock New-GatePipeServer { $server = [pscustomobject]@{ Pipe = $Name; Name = $script:names.Dequeue() }; $script:events.Add("$script:openEvent $($server.Name)"); $server }
        Mock Start-GatePipeWait { $Server.Name }
        Mock Wait-GatePipeClient { $script:untils.AddRange($Until); $script:waits.Dequeue() }
        Mock Close-GatePipe { $script:events.Add("$script:closeEvent $($Stream.Name)") }
        Mock Invoke-ProbeHostRequest { $script:events.Add("$script:serveEvent $($Stream.Name)") }
        Mock Update-ProbeHostWarmRunspace { $script:events.Add("$script:warmEvent $($Modules.name) $Count") }
    }
    BeforeEach {
        $script:waits = [Collections.Generic.Queue[bool]]::new()
        $script:names = [Collections.Generic.Queue[string]]::new()
        $script:events = [Collections.Generic.List[string]]::new()
        $script:untils = [Collections.Generic.List[object]]::new()
        $script:openEvent, $script:serveEvent, $script:closeEvent, $script:warmEvent, $script:recordEvent = (Get-Word), (Get-Word), (Get-Word), (Get-Word), (Get-Word)
        $script:modules = @([pscustomobject]@{ name = Get-Word; version = Get-Word })
        $script:ownerId, $script:ownerName, $script:recordPath = (Get-GeneratedNumber), (Get-Word), (Join-Path $TestDrive (Get-Word))
        $script:ownerProcess, $script:ownerExit = [pscustomobject]@{ Id = $script:ownerId }, [pscustomobject]@{ Name = Get-Word }
    }
    It 'must-serve: each client in turn, recording itself once its first pipe is open, opening the next pipe before serving one and warming the pinned modules'' runspaces between probes, until its owner''s process exits' {
        $true, $true, $false | ForEach-Object { $script:waits.Enqueue($_) }
        $first, $second, $third = (Get-Word), (Get-Word), (Get-Word)
        $first, $second, $third | ForEach-Object { $script:names.Enqueue($_) }
        $pipe = Get-Word
        $warm = "$script:warmEvent $($script:modules.name) $script:probeHostThreadsPerProbe"
        Invoke-ProbeHostLoop -PipeName $pipe -LibraryRoot (Get-Word)
        $script:events | Should -Be @(
            "$script:openEvent $first", "$script:recordEvent $script:recordPath $pipe", $warm,
            "$script:openEvent $second", "$script:serveEvent $first", "$script:closeEvent $first", $warm,
            "$script:openEvent $third", "$script:serveEvent $second", "$script:closeEvent $second", $warm,
            "$script:closeEvent $third")
        $script:untils | Should -Be @($script:ownerExit, $script:ownerExit, $script:ownerExit)
    }
    It 'must-skip: with no owner process, it opens no pipe and serves nothing' {
        Mock Get-GateOwnerProcessId { }
        Invoke-ProbeHostLoop -PipeName (Get-Word) -LibraryRoot (Get-Word)
        Should -Not -Invoke New-GatePipeServer
        Should -Not -Invoke Write-ProbeHostRecord
    }
    It 'must-skip: with an owner process that has already exited, it opens no pipe and serves nothing' {
        Mock Get-GateProcess { }
        Invoke-ProbeHostLoop -PipeName (Get-Word) -LibraryRoot (Get-Word)
        Should -Not -Invoke New-GatePipeServer
        Should -Not -Invoke Write-ProbeHostRecord
    }
    It 'must-close: the pipe a request failed on, and stop' {
        $script:waits.Enqueue($true)
        $first, $second = (Get-Word), (Get-Word)
        $first, $second | ForEach-Object { $script:names.Enqueue($_) }
        Mock Invoke-ProbeHostRequest { throw [IO.IOException]::new() }
        { Invoke-ProbeHostLoop -PipeName (Get-Word) -LibraryRoot (Get-Word) } | Should -Throw -ExceptionType ([IO.IOException])
        $script:events | Should -Contain "$script:closeEvent $first"
        $script:events | Should -Not -Contain "$script:closeEvent $second"
    }
}

Describe 'Update-ProbeHostWarmRunspace' {
    BeforeAll {
        Mock Add-GateWarmRunspace { $script:added.Add("$($Modules.name)") }
        Mock Get-GateWarmRunspaceCount { $script:held }
    }
    BeforeEach {
        $script:modules = @([pscustomobject]@{ name = Get-Word; version = Get-Word })
        $script:added = [Collections.Generic.List[string]]::new()
        $script:held = Get-GeneratedCount
    }
    It 'must-add: a runspace with the pinned modules for each one short of the count' {
        $missing = Get-GeneratedCount
        Update-ProbeHostWarmRunspace -Modules $script:modules -Count ($script:held + $missing)
        $script:added.Count | Should -Be $missing
        $script:added | Select-Object -Unique | Should -Be @("$($script:modules.name)")
    }
    It 'control: none while the count is already held' {
        Update-ProbeHostWarmRunspace -Modules $script:modules -Count $script:held
        $script:added | Should -BeNullOrEmpty
    }
}
