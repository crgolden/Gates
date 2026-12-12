#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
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

Describe 'Invoke-GateCommandInFolder over the real process adapter' {
    It 'must-capture: the command''s error stream is part of the output it returns' {
        $err = Get-LowercaseToken
        Invoke-GateCommandInFolder -Command $script:childPowerShell -Arguments (Get-ChildArgument -File $script:script -Values @((Get-LowercaseToken), (Get-LowercaseToken), $err, $script:commandFailed)) -WorkingDirectory $TestDrive | Should -Contain $err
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
}
