#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRun.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateIsolation.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    $extension = [IO.Path]::GetExtension($PSCommandPath)
    $script:script = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
    Set-Content -LiteralPath $script:script -Value @'
param([string]$Out, [string]$Info, [string]$Err, [int]$Code)
Write-Output $Out
Write-Information $Info -InformationAction Continue
[Console]::Error.WriteLine($Err)
exit $Code
'@
    $script:probe = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
    Set-Content -LiteralPath $script:probe -Value @'
param([string]$Name, [int]$Code)
(Get-Location).Path
[Environment]::GetEnvironmentVariable($Name)
exit $Code
'@
    $script:waiting = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
    Set-Content -LiteralPath $script:waiting -Value @'
$null = [Console]::In.ReadLine()
'@
    function Get-ChildArgument([string]$File, [object[]]$Values) {
        @($script:childPowerShellFileArguments) + @($File) + @($Values)
    }
}

Describe 'Invoke-GateCommand' {
    It 'returns the command''s standard output and its exit code' {
        $out, $code = (Get-LowercaseToken), (Get-GeneratedNumber)
        $result = Invoke-GateCommand -Command $script:childPowerShell -Arguments (Get-ChildArgument -File $script:script -Values @($out, (Get-LowercaseToken), (Get-LowercaseToken), $code))
        @($result.ExitCode, ($result.Output -contains $out)) | Should -Be @($code, $true)
    }
    It 'control: leaves the command''s error stream out of the output' {
        $err = Get-LowercaseToken
        $result = Invoke-GateCommand -Command $script:childPowerShell -Arguments (Get-ChildArgument -File $script:script -Values @((Get-LowercaseToken), (Get-LowercaseToken), $err, $script:commandSucceeded))
        $result.Output | Should -Not -Contain $err
    }
}

Describe 'Invoke-GateEntry' {
    BeforeAll {
        $script:entry = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $script:entry -Value @'
param([string]$Value)
Write-Output $Value
'@
    }
    It 'must-clear: an exit code an earlier command left, so a script that runs no command reports none' {
        $global:LASTEXITCODE = Get-GeneratedNumber
        $null = Invoke-GateEntry -Path $script:entry -Parameters @{ Value = Get-LowercaseToken }
        $global:LASTEXITCODE | Should -BeNullOrEmpty
    }
}

Describe 'Find-GateCommandPath' {
    It 'returns the full path of an application on PATH' {
        $path = Find-GateCommandPath -Name $script:childPowerShell
        @([IO.Path]::IsPathRooted($path), [IO.Path]::GetFileNameWithoutExtension($path)) | Should -Be @($true, $script:childPowerShell)
    }
    It 'control: a name on no PATH folder returns nothing' {
        Find-GateCommandPath -Name (Get-LowercaseToken) | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateCommandWithError' {
    It 'must-capture: returns the command''s output and error stream together, with its exit code' {
        $out, $err, $code = (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $result = Invoke-GateCommandWithError -Command $script:childPowerShell -Arguments (Get-ChildArgument -File $script:script -Values @($out, (Get-LowercaseToken), $err, $code))
        @($result.ExitCode, ($result.Output -contains $out), ($result.Output -contains $err)) | Should -Be @($code, $true, $true)
    }
}

Describe 'Invoke-GateStreamedCommand over the real process adapter' {
    It 'must-pass: the child runs in the folder named, reads the variable it is handed and leaves its exit code, and neither the folder nor the variable outlives it' {
        $folder = Join-Path $TestDrive (Get-LowercaseToken)
        New-Item -ItemType Directory -Path $folder | Out-Null
        $name, $value, $code = (Get-UppercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $before = (Get-Location).Path
        $printed = @(Invoke-GateStreamedCommand -Command $script:childPowerShell -Arguments (Get-ChildArgument -File $script:probe -Values @($name, $code)) -WorkingDirectory $folder -Environment @{ $name = $value })
        ($printed + @($global:LASTEXITCODE, (Get-Location).Path, [Environment]::GetEnvironmentVariable($name))) | Should -Be @($folder, $value, $code, $before, $null)
    }
}

Describe 'Get-GateProcessAge' {
    It 'must-measure: the time since this process started, which a process running these tests has spent' {
        Get-GateProcessAge | Should -BeGreaterThan ([TimeSpan]::Zero)
    }
}

Describe 'Get-GateProcess' {
    It 'must-read: this process, with its start time' {
        $process = Get-GateProcess -Id $PID
        @($process.Id, ($null -ne $process.StartTime)) | Should -Be @($PID, $true)
    }
    It 'control: an id no process holds returns nothing' {
        Get-GateProcess -Id ([int]::MaxValue) | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateCimInstance' {
    It 'must-read: every processor of this machine' {
        Get-GateCimInstance -ClassName $script:cimProcessorClass | Should -Not -BeNullOrEmpty
    }
    It 'control: a class that does not exist throws' {
        { Get-GateCimInstance -ClassName (Get-LowercaseToken) } | Should -Throw
    }
}

Describe 'Get-GateProcessorCount' {
    It 'must-count: every logical processor the processor class reports' {
        Get-GateProcessorCount | Should -Be (@(Get-GateCimInstance -ClassName $script:cimProcessorClass) | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum
    }
}

Describe 'Get-GateCommandLookupAction and Set-GateCommandLookupAction' {
    It 'must-run: the action set runs after each command lookup, and the action found before is put back' {
        $runsBare = @(Get-Command -Name $script:powerShellPureCommands -CommandType Cmdlet -ErrorAction Ignore | Where-Object { -not @($_.Parameters.Values.Attributes | Where-Object { $_ -is [Parameter] -and $_.Mandatory }) })
        $command = [Linq.Enumerable]::First([object[]]$runsBare).Name
        $previous = Get-GateCommandLookupAction
        $script:looked = [Collections.Generic.List[string]]::new()
        try {
            Set-GateCommandLookupAction -Action { param([string]$Name) $script:looked.Add($Name) }
            $null = & $command
            $installed = Get-GateCommandLookupAction
        }
        finally { Set-GateCommandLookupAction -Action $previous }
        $installed | Should -Not -BeNullOrEmpty
        $script:looked | Should -Contain $command
        Get-GateCommandLookupAction | Should -Be $previous
    }
}

Describe 'New-GateCommandLookupDispatch' {
    BeforeAll {
        $runsBare = @(Get-Command -Name $script:powerShellPureCommands -CommandType Cmdlet -ErrorAction Ignore | Where-Object { -not @($_.Parameters.Values.Attributes | Where-Object { $_ -is [Parameter] -and $_.Mandatory }) })
        $script:bareCommand = [Linq.Enumerable]::First([object[]]$runsBare).Name
        $script:loadedScript = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $script:loadedScript -Value (Get-GeneratedNumber)
        function Get-DispatchedName([bool]$Verdict, [string]$Command) {
            $judged = [Collections.Generic.Dictionary[object, bool]]::new([Collections.Generic.ReferenceEqualityComparer]::Instance)
            $seen = [Collections.Generic.List[object]]::new()
            $previous = Get-GateCommandLookupAction
            try {
                Set-GateCommandLookupAction -Action (New-GateCommandLookupDispatch -Judged $judged -Action { param([string]$Name, $Lookup) $seen.Add([pscustomobject]@{ Name = $Name; Command = $Lookup.Command.Name }); $judged[$Lookup.Command] = $Verdict }.GetNewClosure())
                $null = & $Command
                $null = & $Command
            }
            finally { Set-GateCommandLookupAction -Action $previous }
            @($seen | Where-Object { $_.Command -eq (Split-Path -Leaf $Command) -and -not [string]::IsNullOrWhiteSpace($_.Name) })
        }
    }
    It 'must-skip: a command the action judged harmless reaches the action only on its first lookup' {
        @(Get-DispatchedName -Verdict $false -Command $script:bareCommand).Count | Should -Be @($script:bareCommand).Count
    }
    It 'control: a command the action judged refusable reaches it on every lookup' {
        @(Get-DispatchedName -Verdict $true -Command $script:bareCommand).Count | Should -Be @($script:bareCommand, $script:bareCommand).Count
    }
    It 'must-pass: a script file reaches the action on every lookup, whatever its verdict' {
        @(Get-DispatchedName -Verdict $false -Command $script:loadedScript).Count | Should -Be @($script:loadedScript, $script:loadedScript).Count
    }
}

Describe 'Test-GateDependencyPresent over the real module path' {
    BeforeAll {
        $library = Split-Path -Parent $PSScriptRoot
        . (Join-Path $library 'GatePaths.ps1')
        . (Join-Path $library 'GateFileIO.ps1')
        . (Join-Path $library 'GateFileWriteIO.ps1')
        . (Join-Path $library 'GateDependencies.ps1')
    }
    It 'must-find: the Pester this run loaded, at its version' {
        $loaded = Get-Module -Name $script:pesterModuleName
        Test-GateDependencyPresent -Module ([pscustomobject]@{ name = $loaded.Name; version = [string]$loaded.Version }) | Should -BeTrue
    }
    It 'control: a module name nothing installs is absent' {
        Test-GateDependencyPresent -Module ([pscustomobject]@{ name = (Get-LowercaseToken); version = [string]([version]::new((Get-GeneratedNumber), (Get-GeneratedNumber))) }) | Should -BeFalse
    }
}

Describe 'Start-GateHiddenProcess' {
    BeforeAll {
        $library = Split-Path -Parent $PSScriptRoot
        . (Join-Path $library 'GatePaths.ps1')
        . (Join-Path $library 'GateFileIO.ps1')
        . (Join-Path $library 'GateFileWriteIO.ps1')
        . (Join-Path $library 'GateSettings.ps1')
        . (Join-Path $library 'GatePipeIO.ps1')
        $script:server = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $script:server -Value @'
param([string]$PipeName, [string]$Line)
$server = [IO.Pipes.NamedPipeServerStream]::new($PipeName)
$server.WaitForConnection()
$writer = [IO.StreamWriter]::new($server)
$writer.WriteLine($Line)
$writer.Flush()
$server.Dispose()
'@
    }
    It 'must-start: the program with its arguments, running on past the call''s return, and hand back its process' {
        $pipe, $line = "$(Get-LowercaseToken)$(Get-HexToken)", (Get-LowercaseToken)
        $started = Start-GateHiddenProcess -FilePath $script:childPowerShell -Folder (Get-GateTempFolder) -Arguments ("{0} `"{1}`" {2} {3}" -f ($script:childPowerShellFileArguments -join ' '), $script:server, $pipe, $line)
        $client = Connect-GatePipe -Name $pipe -Until (Wait-GateProcessExit -Process $started)
        try { Read-GatePipeLine -Reader (New-GatePipeReader -Stream $client) | Should -BeExactly $line }
        finally { if ($client) { Close-GatePipe -Stream $client } }
        (Wait-GateProcessExit -Process $started).Wait()
        $started.HasExited | Should -BeTrue
    }
}

Describe 'Stop-GateProcess and Wait-GateProcessExit' {
    It 'must-stop: a running process, whose exit the wait then sees' {
        $start = [Diagnostics.ProcessStartInfo]::new($script:childPowerShell)
        foreach ($argument in Get-ChildArgument -File $script:waiting -Values @()) { $start.ArgumentList.Add($argument) }
        $start.RedirectStandardInput = $true
        $running = [Diagnostics.Process]::Start($start)
        $exit = Wait-GateProcessExit -Process $running
        $exit.IsCompleted | Should -BeFalse
        Stop-GateProcess -Process $running
        $exit.Wait()
        $running.HasExited | Should -BeTrue
    }
}

Describe 'Invoke-GateScriptToLog' {
    It 'must-log: every stream the script writes lands in the log, and its exit code comes back' {
        $out, $info, $err, $code = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $log = Join-Path $TestDrive (Get-LowercaseToken)
        Invoke-GateScriptToLog -Script $script:script -Arguments @($out, $info, $err, $code) -LogPath $log | Should -Be $code
        $text = Get-Content -LiteralPath $log -Raw
        @(($text -match $out), ($text -match $info), ($text -match $err)) | Should -Be @($true, $true, $true)
    }
    It 'must-stream: every line the script writes is published as it arrives, beside the log' {
        $out, $info, $err, $code = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $log = Join-Path $TestDrive (Get-LowercaseToken)
        $streamed = @(Invoke-GateScriptToLog -Script $script:script -Arguments @($out, $info, $err, $code) -LogPath $log 6>&1)
        $text = @($streamed | Where-Object { $_ -is [Management.Automation.InformationRecord] } | ForEach-Object { "$($_.MessageData)" }) -join [Environment]::NewLine
        @(($text -match $out), ($text -match $info), ($text -match $err)) | Should -Be @($true, $true, $true)
    }
}
