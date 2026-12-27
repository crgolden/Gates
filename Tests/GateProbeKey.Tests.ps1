#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePaths.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProbeKey.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock Get-GateProcess { throw [InvalidOperationException]::new() }
    Mock Get-GateStateRoot { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Expand-GateVariableText { throw [InvalidOperationException]::new() }
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    Mock Test-GatePath { throw [InvalidOperationException]::new() }
    Mock Write-GateFileInPlace { throw [InvalidOperationException]::new() }
    Mock Open-GateLockFile { throw [InvalidOperationException]::new() }
    Mock Lock-GateFile { throw [InvalidOperationException]::new() }
    Mock Wait-GateFileLock { throw [InvalidOperationException]::new() }
    Mock Get-GateAccountName { throw [InvalidOperationException]::new() }
}

Describe 'Get-ProbeHostRecordPath' {
    BeforeAll {
        Mock Get-GateStateRoot { $script:state }
        Mock Get-GateFileHash { Get-HexToken }
        Mock Get-GateSetting { $script:settings }
    }
    BeforeEach {
        $script:state = Join-Path $TestDrive (Get-Word)
        $script:settings = @{ $script:settingProbeHostKeyFilesKey = @(Get-Word); $script:settingProbeHostPipePrefixKey = Get-Word; $script:settingProbeHostKeyLengthKey = Get-GeneratedCount }
        $script:owner, $script:root = (Get-Word), (Join-Path $TestDrive (Get-Word))
    }
    It 'must-name: one record per session and library under the state root, whatever the host''s code' {
        $path = Get-ProbeHostRecordPath -Owner $script:owner -LibraryRoot $script:root
        Get-ProbeHostRecordPath -Owner $script:owner -LibraryRoot $script:root | Should -BeExactly $path
        Split-Path -Parent $path | Should -BeExactly $script:state
        $path | Should -BeLikeExactly "*$script:probeHostRecordSuffix"
        Should -Not -Invoke Get-GateFileHash
    }
    It 'must-change: with the session' {
        $path = Get-ProbeHostRecordPath -Owner $script:owner -LibraryRoot $script:root
        Get-ProbeHostRecordPath -Owner (Get-Word) -LibraryRoot $script:root | Should -Not -Be $path
    }
    It 'must-change: with the library''s root' {
        $path = Get-ProbeHostRecordPath -Owner $script:owner -LibraryRoot $script:root
        Get-ProbeHostRecordPath -Owner $script:owner -LibraryRoot (Join-Path $TestDrive (Get-Word)) | Should -Not -Be $path
    }
}

Describe 'Write-ProbeHostRecord and Get-ProbeHostRunning' {
    BeforeAll {
        Mock New-GateDirectory { $script:folders.Add($Path) }
        Mock Write-GateFileText { $script:files[$Path] = $Text }
        Mock Move-GateFile { $script:moves.Add("$Path $Destination"); $script:files[$Destination] = $script:files[$Path]; $script:files.Remove($Path) }
        Mock Test-GateFile { $script:files.ContainsKey($Path) }
        Mock Read-GateFileText { $script:files[$Path] }
        Mock Get-GateProcess { if ($Id -eq $PID) { $script:own } }
    }
    BeforeEach {
        $script:files = @{}
        $script:moves = [Collections.Generic.List[string]]::new()
        $script:folders = [Collections.Generic.List[string]]::new()
        $script:own = [pscustomobject]@{ Id = $PID; StartTime = [DateTime]::UtcNow.AddSeconds(-(Get-GeneratedNumber)) }
        $script:path, $script:pipe = (Join-Path $TestDrive (Get-Word)), (Get-Word)
    }
    It 'must-write: the host''s process, its start and its pipe, whole, by moving a written part over the record' {
        Write-ProbeHostRecord -Path $script:path -PipeName $script:pipe
        $script:moves | Should -Be @("$($script:path + $script:probeHostRecordPartSuffix) $script:path")
        $script:folders | Should -Be @(Split-Path -Parent $script:path)
        $running = Get-ProbeHostRunning -Path $script:path
        $running.Process | Should -Be $script:own
        $running.Pipe | Should -BeExactly $script:pipe
    }
    It 'must-skip: no record names no running host' {
        Get-ProbeHostRunning -Path $script:path | Should -BeNullOrEmpty
    }
    It 'must-skip: a record whose process has exited names no running host' {
        Write-ProbeHostRecord -Path $script:path -PipeName $script:pipe
        Mock Get-GateProcess { }
        Get-ProbeHostRunning -Path $script:path | Should -BeNullOrEmpty
    }
    It 'must-skip: a record whose process id another process took since names no running host' {
        Write-ProbeHostRecord -Path $script:path -PipeName $script:pipe
        $script:own = [pscustomobject]@{ Id = $PID; StartTime = $script:own.StartTime.AddSeconds((Get-GeneratedNumber)) }
        Get-ProbeHostRunning -Path $script:path | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProbeHostPipeName' {
    BeforeAll {
        Mock Get-GateFileHash { if (-not $script:hashes.ContainsKey($Path)) { $script:hashes[$Path] = Get-HexToken }; $script:hashes[$Path] }
        Mock Get-GateSetting { @{ $script:settingProbeHostKeyFilesKey = $script:keyFiles; $script:settingProbeHostPipePrefixKey = $script:prefix; $script:settingProbeHostKeyLengthKey = $script:length } }
    }
    BeforeEach {
        $script:hashes = @{}
        $script:keyFiles = @([string[]]::new((Get-GeneratedCount)) | ForEach-Object { Get-Word })
        $script:prefix = Get-Word
        $script:length = Get-GeneratedNumber -Maximum ([Security.Cryptography.SHA256]::HashSizeInBytes * $script:hexDigitsPerByte)
        $script:owner, $script:root = (Get-Word), (Join-Path $TestDrive (Get-Word))
    }
    It 'must-name: one pipe for one session, library and host code, under the settings'' prefix and key length' {
        $name = Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root
        Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root | Should -BeExactly $name
        $name | Should -BeLikeExactly "$script:prefix*"
        $name.Length | Should -Be ($script:prefix.Length + $script:length)
    }
    It 'must-name: the SHA-256 of the owner, the root and each key file''s hash, one per line, in lowercase hex' {
        $name = Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root
        $hashes = @($script:keyFiles | ForEach-Object { $script:hashes[(Join-Path $script:root $_)] })
        $key = (@($script:owner, $script:root) + $hashes) -join $script:probeHostKeyJoin
        $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
        $name | Should -BeExactly ($script:prefix + $digest.Substring($script:probeHostKeyStart, $script:length))
    }
    It 'must-change: with the session' {
        $name = Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root
        Get-ProbeHostPipeName -Owner (Get-Word) -LibraryRoot $script:root | Should -Not -Be $name
    }
    It 'must-change: with the library''s root' {
        $name = Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root
        Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot (Join-Path $TestDrive (Get-Word)) | Should -Not -Be $name
    }
    It 'must-change: with a key file the settings name, which a running host keeps from its start' {
        $name = Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root
        $first, $null = $script:keyFiles
        $script:hashes[(Join-Path $script:root $first)] = Get-HexToken
        Get-ProbeHostPipeName -Owner $script:owner -LibraryRoot $script:root | Should -Not -Be $name
    }
}
