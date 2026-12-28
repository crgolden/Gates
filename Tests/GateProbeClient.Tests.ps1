#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePipeIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProbeKey.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProbeClient.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    $script:shown = [Collections.Generic.List[string]]::new()
    Mock Show-GateConsoleLine { $script:shown.Add($Text) }
    Mock Publish-GateLine { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateVariableTable { throw [InvalidOperationException]::new() }
    Mock Get-GateFolder { throw [InvalidOperationException]::new() }
    Mock Get-GateProcessAge { throw [InvalidOperationException]::new() }
    Mock Get-GateTempFolder { throw [InvalidOperationException]::new() }
    Mock Start-GateHiddenProcess { throw [InvalidOperationException]::new() }
    Mock Stop-GateProcess { throw [InvalidOperationException]::new() }
    Mock Wait-GateProcessExit { throw [InvalidOperationException]::new() }
    Mock Get-GateProcess { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Connect-GatePipe { throw [InvalidOperationException]::new() }
    Mock New-GatePipeReader { throw [InvalidOperationException]::new() }
    Mock New-GatePipeWriter { throw [InvalidOperationException]::new() }
    Mock Read-GatePipeLine { throw [InvalidOperationException]::new() }
    Mock Write-GatePipeLine { throw [InvalidOperationException]::new() }
    Mock Close-GatePipe { throw [InvalidOperationException]::new() }
}

Describe 'Get-ProbeHostRequest' {
    It 'must-carry: the repo, the target, the client''s folder and environment, and its phases so far' {
        $script:name, $script:value = (Get-Word), (Get-Word)
        $script:folder, $script:variables = (Get-Word), @{ $script:name = $script:value }
        Mock Get-GateFolder { $script:folder }
        Mock Get-GateVariableTable { $script:variables }
        $repo, $only = (Get-Word), (Get-Word)
        $phases = @((Get-ProbeClientPhase -Elapsed ([TimeSpan]::FromSeconds((Get-GeneratedNumber))) -Name (Get-Word)), (Get-ProbeClientPhase -Elapsed ([TimeSpan]::FromSeconds((Get-GeneratedNumber))) -Name (Get-Word)))
        $request = Get-ProbeHostRequest -RepoPath $repo -Only $only -Phases $phases | ConvertFrom-Json -AsHashtable
        $request.RepoPath | Should -BeExactly $repo
        $request.Only | Should -BeExactly $only
        $request.Directory | Should -BeExactly $script:folder
        $request.Environment[$script:name] | Should -BeExactly $script:value
        $request.Phases.Name | Should -Be $phases.Name
        $request.Phases.Seconds | Should -Be $phases.Seconds
    }
}

Describe 'Get-ProbeClientPhase' {
    It 'must-carry: a phase''s name and its time in seconds' {
        $name, $seconds = (Get-Word), (Get-GeneratedNumber)
        $phase = Get-ProbeClientPhase -Elapsed ([TimeSpan]::FromSeconds($seconds)) -Name $name
        $phase.Name | Should -BeExactly $name
        $phase.Seconds | Should -Be $seconds
    }
}

Describe 'Connect-ProbeHost' {
    BeforeAll {
        Mock Get-GateOwner { $script:owner }
        Mock Get-ProbeHostRecordPath { if ($Owner -eq $script:owner -and $LibraryRoot -eq $script:root) { $script:recordPath } }
        Mock Get-GateTempFolder { $script:temp }
        Mock Start-GateHiddenProcess { $script:started.Add([pscustomobject]@{ FilePath = $FilePath; Folder = $Folder; Arguments = $Arguments }); $script:startedProcess }
        Mock Stop-GateProcess { $script:stopped.Add($Process) }
        Mock Wait-GateProcessExit { if ($Process -eq $script:running) { $script:runningExit } elseif ($Process -eq $script:startedProcess) { $script:startedExit } }
        Mock Get-ProbeHostRunning { }
    }
    BeforeEach {
        $script:shown.Clear()
        $script:stream = [pscustomobject]@{ Name = Get-Word }
        $script:pipe, $script:root, $script:temp = (Get-Word), (Join-Path $TestDrive (Get-Word)), (Join-Path $TestDrive (Get-Word))
        $script:owner, $script:recordPath = (Get-Word), (Join-Path $TestDrive (Get-Word))
        $script:running = [pscustomobject]@{ Name = Get-Word }
        $script:runningExit, $script:startedExit = [pscustomobject]@{ Name = Get-Word }, [pscustomobject]@{ Name = Get-Word }
        $script:startedProcess = [pscustomobject]@{ Name = Get-Word }
        $script:started = [Collections.Generic.List[object]]::new()
        $script:stopped = [Collections.Generic.List[object]]::new()
        $script:connects = [Collections.Generic.List[string]]::new()
    }
    It 'must-attach: to the running host its record names on this pipe, waiting until that host exits, starting none' {
        Mock Get-ProbeHostRunning { if ($Path -eq $script:recordPath) { [pscustomobject]@{ Process = $script:running; Pipe = $script:pipe } } }
        Mock Connect-GatePipe { $script:connects.Add("$Name $($Until.Name)"); $script:stream }
        $connection = Connect-ProbeHost -PipeName $script:pipe -LibraryRoot $script:root
        $connection.Stream | Should -Be $script:stream
        $connection.Phase | Should -BeExactly $script:probeHostAttachPhase
        $script:connects | Should -Be @("$script:pipe $($script:runningExit.Name)")
        Should -Not -Invoke Start-GateHiddenProcess
        Should -Not -Invoke Stop-GateProcess
    }
    It 'must-start: a hidden host on the pipe in the temp folder when no running host is recorded, waiting until it exits' {
        Mock Connect-GatePipe { $script:connects.Add("$Name $($Until.Name)"); $script:stream }
        $connection = Connect-ProbeHost -PipeName $script:pipe -LibraryRoot $script:root
        $connection.Stream | Should -Be $script:stream
        $connection.Phase | Should -BeExactly $script:probeHostStartedPhase
        $script:connects | Should -Be @("$script:pipe $($script:startedExit.Name)")
        $script:started | ForEach-Object { "$($_.FilePath) $($_.Folder)" } | Should -Be @("$script:childPowerShell $script:temp")
        $script:started.Arguments | Should -BeLike "*$(Join-Path $script:root $script:probeHostScript)*$script:pipe"
    }
    It 'must-replace: a running host on another pipe, the one an edit to the host''s code left behind, by stopping it and starting one' {
        Mock Get-ProbeHostRunning { [pscustomobject]@{ Process = $script:running; Pipe = Get-Word } }
        Mock Connect-GatePipe { $script:connects.Add("$Name $($Until.Name)"); $script:stream }
        $connection = Connect-ProbeHost -PipeName $script:pipe -LibraryRoot $script:root
        $connection.Phase | Should -BeExactly $script:probeHostStartedPhase
        $script:stopped | Should -Be @($script:running)
        $script:connects | Should -Be @("$script:pipe $($script:startedExit.Name)")
    }
    It 'must-start: a host when the recorded one exits before it answers' {
        Mock Get-ProbeHostRunning { [pscustomobject]@{ Process = $script:running; Pipe = $script:pipe } }
        Mock Connect-GatePipe { $script:connects.Add("$Name $($Until.Name)"); if ($Until -contains $script:startedExit) { $script:stream } }
        $connection = Connect-ProbeHost -PipeName $script:pipe -LibraryRoot $script:root
        $connection.Phase | Should -BeExactly $script:probeHostStartedPhase
        $script:connects | Should -Be @("$script:pipe $($script:runningExit.Name)", "$script:pipe $($script:startedExit.Name)")
        Should -Not -Invoke Stop-GateProcess
    }
    It 'must-fail: when the host it started exits before it answers, saying so' {
        Mock Connect-GatePipe { }
        Connect-ProbeHost -PipeName $script:pipe -LibraryRoot $script:root | Should -BeNullOrEmpty
        $script:shown | Should -Be @($script:probeHostUnreachedLine -f $script:pipe)
    }
}

Describe 'Receive-ProbeHostResult' {
    BeforeAll {
        Mock New-GatePipeReader { }
        Mock Read-GatePipeLine { if ($script:lines.Count) { $script:lines.Dequeue() } }
    }
    BeforeEach {
        $script:shown.Clear()
        $script:lines = [Collections.Generic.Queue[string]]::new()
    }
    It 'must-relay: every line the host sends, in order, then return its exit code' {
        $texts = @((Get-Word), "$(Get-GeneratedNumber)")
        $code = Get-GeneratedNumber
        $texts | ForEach-Object { $script:lines.Enqueue((ConvertTo-Json -Compress -InputObject $_)) }
        $script:lines.Enqueue("$code")
        Receive-ProbeHostResult -Stream $null | Should -Be $code
        $script:shown | Should -Be $texts
    }
    It 'must-fail: a pipe that closes before the exit code, saying so' {
        $script:lines.Enqueue((ConvertTo-Json -Compress -InputObject (Get-Word)))
        Receive-ProbeHostResult -Stream $null | Should -Be $script:probeClientFailed
        @($script:shown)[-1] | Should -Be $script:probeHostClosedLine
    }
}

Describe 'Invoke-ProbeHostClient' {
    BeforeAll {
        Mock Get-GateVariable { Get-Word }
        Mock Get-ProbeHostPipeName { Get-Word }
        Mock Get-ProbeHostRequest { $script:requested.Add($Phases); $script:request }
        Mock New-GatePipeWriter { }
        Mock Write-GatePipeLine { $script:written.Add($Text) }
        Mock Close-GatePipe { $script:closed.Add($Stream) }
    }
    BeforeEach {
        $script:stream = [pscustomobject]@{ Name = Get-Word }
        $script:request = Get-Word
        $script:requested = [Collections.Generic.List[object]]::new()
        $script:written = [Collections.Generic.List[string]]::new()
        $script:closed = [Collections.Generic.List[object]]::new()
    }
    It 'must-send: the request with the client''s start, its load and its connection as phases, return the host''s code and close the pipe' {
        $script:code, $script:phase = (Get-GeneratedNumber), (Get-Word)
        $script:age, $script:loaded = [TimeSpan]::FromSeconds((Get-GeneratedNumber)), [TimeSpan]::FromSeconds((Get-GeneratedNumber))
        Mock Get-GateProcessAge { $script:age }
        Mock Connect-ProbeHost { [pscustomobject]@{ Stream = $script:stream; Phase = $script:phase } }
        Mock Receive-ProbeHostResult { $script:code }
        Invoke-ProbeHostClient -RepoPath (Get-Word) -Only (Get-Word) -LibraryRoot (Get-Word) -Loaded $script:loaded | Should -Be $script:code
        $phases, $more = @($script:requested)
        $more | Should -BeNullOrEmpty
        "$($phases.Name)" | Should -BeExactly "$script:probeClientStartPhase $script:probeClientLoadPhase $script:phase"
        $phases[0].Seconds | Should -Be ($script:age - $script:loaded).TotalSeconds
        $phases[1].Seconds | Should -Be $script:loaded.TotalSeconds
        $script:written | Should -Be @($script:request)
        $script:closed | Should -Be @($script:stream)
    }
    It 'must-fail: with no host to send to' {
        Mock Get-GateProcessAge { [TimeSpan]::Zero }
        Mock Connect-ProbeHost { }
        Invoke-ProbeHostClient -RepoPath (Get-Word) -Only (Get-Word) -LibraryRoot (Get-Word) -Loaded ([TimeSpan]::Zero) | Should -Be $script:probeClientFailed
        Should -Not -Invoke Write-GatePipeLine
    }
}
