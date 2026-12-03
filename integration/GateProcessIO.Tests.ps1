#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    $script:script = Join-Path $TestDrive "script-$(New-Guid).ps1"
    Set-Content -LiteralPath $script:script -Value @'
param([string]$Word, [int]$Code)
Write-Output "out:$Word"
Write-Information "info:$Word" -InformationAction Continue
[Console]::Error.WriteLine("err:$Word")
exit $Code
'@
}

Describe 'Invoke-GateCommand' {
    It 'returns the command''s standard output and its exit code' {
        $word = (New-Guid).Guid
        $result = Invoke-GateCommand -Command 'pwsh' -Arguments @('-NoProfile', '-File', $script:script, '-Word', $word, '-Code', '3')
        $result.ExitCode | Should -Be 3
        $result.Output | Should -Contain "out:$word"
    }
    It 'control: leaves the command''s error stream out of the output' {
        $word = (New-Guid).Guid
        $result = Invoke-GateCommand -Command 'pwsh' -Arguments @('-NoProfile', '-File', $script:script, '-Word', $word, '-Code', '0')
        $result.Output | Should -Not -Contain "err:$word"
    }
}

Describe 'Find-GateCommandPath' {
    It 'returns the full path of an application on PATH' {
        Find-GateCommandPath -Name 'pwsh' | Should -BeLike '*\pwsh.exe'
    }
    It 'control: a name on no PATH folder returns nothing' {
        Find-GateCommandPath -Name "missing-$(New-Guid)" | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateCommandWithError' {
    It 'must-capture: returns the command''s output and error stream together, with its exit code' {
        $word = (New-Guid).Guid
        $result = Invoke-GateCommandWithError -Command 'pwsh' -Arguments @('-NoProfile', '-File', $script:script, '-Word', $word, '-Code', '4')
        $result.ExitCode | Should -Be 4
        $result.Output | Should -Contain "out:$word"
        $result.Output | Should -Contain "err:$word"
    }
}

Describe 'Invoke-GateStreamedCommand over the real process adapter' {
    It 'must-pass: the child runs in the folder named, reads the variable it is handed and leaves its exit code, and neither the folder nor the variable outlives it' {
        $folder = Join-Path $TestDrive "folder-$(New-Guid)"
        New-Item -ItemType Directory -Path $folder | Out-Null
        $name, $value = "GATE_IO_$(New-Guid)".Replace('-', ''), (New-Guid).Guid
        $code = Get-Random -Minimum 2 -Maximum 99
        $before = (Get-Location).Path
        $printed = @(Invoke-GateStreamedCommand -Command 'pwsh' -Arguments @('-NoProfile', '-Command', "(Get-Location).Path; `$env:$name; exit $code") -WorkingDirectory $folder -Environment @{ $name = $value })
        ($printed + @($global:LASTEXITCODE, (Get-Location).Path, [Environment]::GetEnvironmentVariable($name))) | Should -Be @($folder, $value, $code, $before, $null)
    }
}

Describe 'Invoke-GateCommandInFolder over the real process adapter' {
    It 'must-capture: the command''s error stream is part of the output it returns' {
        $word = (New-Guid).Guid
        Invoke-GateCommandInFolder -Command 'pwsh' -Arguments @('-NoProfile', '-File', $script:script, '-Word', $word, '-Code', '1') -WorkingDirectory $TestDrive | Should -Contain "err:$word"
    }
}

Describe 'Invoke-GateScriptToLog' {
    It 'must-log: every stream the script writes lands in the log, and its exit code comes back' {
        $word = (New-Guid).Guid
        $log = Join-Path $TestDrive "log-$(New-Guid).log"
        Invoke-GateScriptToLog -Script $script:script -Arguments @('-Word', $word, '-Code', '5') -LogPath $log | Should -Be 5
        $text = Get-Content -LiteralPath $log -Raw
        $text | Should -Match "out:$word"
        $text | Should -Match "info:$word"
        $text | Should -Match "err:$word"
    }
}
