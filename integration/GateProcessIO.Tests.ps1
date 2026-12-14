#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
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

Describe 'Get-GateFolder and Set-GateFolder' {
    BeforeEach { $script:before = Get-GateFolder }
    AfterEach { Set-GateFolder -Path $script:before }
    It 'must-move: the folder set is the folder read back' {
        $folder = Join-Path $TestDrive (Get-LowercaseToken)
        New-Item -ItemType Directory -Path $folder | Out-Null
        Set-GateFolder -Path $folder
        Get-GateFolder | Should -Be $folder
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

Describe 'Get-GateTempFolder' {
    It 'must-name: a folder that exists on this machine' {
        Test-Path -LiteralPath (Get-GateTempFolder) -PathType Container | Should -BeTrue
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

Describe 'Get-GateAvailableModule and Import-GateModule' {
    It 'must-list: the module this run already loaded, at its version' {
        $loaded = Get-Module -Name $script:pesterModuleName
        @(Get-GateAvailableModule -Name $script:pesterModuleName).Version | Should -Contain $loaded.Version
    }
    It 'must-import: the module named, at the version required' {
        $name = Get-UppercaseToken
        $folder = New-Item -ItemType Directory -Path (Join-Path $TestDrive $name)
        $version = [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber))
        $manifestExtension = [IO.Path]::GetExtension([Linq.Enumerable]::First([object[]]@(Get-GateAvailableModule -Name $script:pesterModuleName)).Path)
        New-ModuleManifest -Path (Join-Path $folder.FullName ($name + $manifestExtension)) -ModuleVersion $version
        Import-GateModule -Name $folder.FullName -RequiredVersion $version
        (Get-Module -Name $name).Version | Should -Be $version
        Remove-Module -Name $name
    }
    It 'control: a module name nothing installs lists nothing' {
        Get-GateAvailableModule -Name (Get-LowercaseToken) | Should -BeNullOrEmpty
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
