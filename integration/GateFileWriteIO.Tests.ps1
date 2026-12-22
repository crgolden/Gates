#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $library 'GateFileIO.ps1')
    . (Join-Path $library 'GateFileWriteIO.ps1')
    . (Join-Path $library 'GateOwner.ps1')
    . (Join-Path $library 'GateSlot.ps1')
    . (Join-Path $library 'GateProcessIO.ps1')
    . (Join-Path $library 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    $script:adapter = (Get-Command Open-GateLockFile).ScriptBlock.File
    function Invoke-BlockingTake($Stream) {
        $shell = [powershell]::Create()
        $null = $shell.AddScript({ param($Adapter, $Stream) . $Adapter; Wait-GateFileLock -Stream $Stream }).AddArgument($script:adapter).AddArgument($Stream)
        [pscustomobject]@{ Shell = $shell; Pending = $shell.BeginInvoke() }
    }
    function Complete-BlockingTake($Take) {
        try {
            $null = $Take.Shell.EndInvoke($Take.Pending)
            $Take.Shell.HadErrors
        }
        finally { $Take.Shell.Dispose() }
    }
    $script:holderScript = Join-Path $TestDrive ((Get-Word) + [IO.Path]::GetExtension($PSCommandPath))
    Set-Content -LiteralPath $script:holderScript -Value @'
param([string]$Adapter, [string]$Lock, [string]$Ready, [int]$Refused)
Set-StrictMode -Version Latest
. $Adapter
$stream = Open-GateLockFile -Path $Lock
if (-not (Lock-GateFile -Stream $stream)) { exit $Refused }
[Console]::Out.WriteLine($Ready)
[Console]::Out.Flush()
$null = [Console]::In.ReadLine()
'@
    function Open-LockHolder([string]$Path, [string]$Ready) {
        $start = [Diagnostics.ProcessStartInfo]::new($script:childPowerShell)
        foreach ($argument in @($script:childPowerShellFileArguments) + @($script:holderScript, $script:adapter, $Path, $Ready, $script:commandFailed)) { $start.ArgumentList.Add([string]$argument) }
        $start.RedirectStandardInput = $true
        $start.RedirectStandardOutput = $true
        $start.UseShellExecute = $false
        [Diagnostics.Process]::Start($start)
    }
    function Close-LockHolder($Holder) {
        $Holder.StandardInput.Close()
        $Holder.WaitForExit()
    }
}

Describe 'Remove-GatePath' {
    It 'removes a folder and everything in it' {
        $folder = Get-Folder
        New-Item -ItemType File -Force -Path (Join-Path (Join-Path $folder (Get-Word)) (Get-Word)) | Out-Null
        Remove-GatePath -Path $folder
        Test-Path -LiteralPath $folder | Should -BeFalse
    }
}

Describe 'Write-GateFileInPlace' {
    It 'must-truncate: a shorter write replaces a longer one in place, readable while written' {
        $file = Get-Folder
        $short = Get-Word
        Write-GateFileInPlace -Path $file -Bytes ([Text.Encoding]::UTF8.GetBytes("$short$short"))
        Write-GateFileInPlace -Path $file -Bytes ([Text.Encoding]::UTF8.GetBytes($short))
        Get-Content -LiteralPath $file -Raw | Should -BeExactly $short
    }
}

Describe 'Write-GateFileText, Copy-GateFile and Move-GateFile' {
    It 'writes the text, copies it beside, and moves the copy over a file already there' {
        $folder = Get-Folder
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        $source, $copy, $target = (Join-Path $folder (Get-Word)), (Join-Path $folder (Get-Word)), (Join-Path $folder (Get-Word))
        $text = Get-Word
        Write-GateFileText -Path $source -Text $text
        Copy-GateFile -Path $source -Destination $copy
        Set-Content -LiteralPath $target -Value (Get-Word)
        Move-GateFile -Path $copy -Destination $target
        (Get-Content -LiteralPath $target -Raw).TrimEnd() | Should -BeExactly $text
        Test-Path -LiteralPath $copy | Should -BeFalse
    }
}

Describe 'Lock-GateFile and Wait-GateFileLock on a lock another process holds' {
    BeforeEach {
        $script:lockPath = Get-Folder
        $ready = Get-Word
        $script:holder = Open-LockHolder -Path $script:lockPath -Ready $ready
        $script:holder.StandardOutput.ReadLine() | Should -Be $ready
        $script:waiter = Open-GateLockFile -Path $script:lockPath
    }
    AfterEach {
        Close-LockHolder -Holder $script:holder
        $script:holder.Dispose()
        $script:waiter.Dispose()
    }
    It 'must-refuse: a second take, as held' {
        Lock-GateFile -Stream $script:waiter | Should -BeFalse
    }
    It 'must-grant: a blocking take once the holder''s process ends' {
        $take = Invoke-BlockingTake -Stream $script:waiter
        Close-LockHolder -Holder $script:holder
        Complete-BlockingTake -Take $take | Should -BeFalse
    }
}

Describe 'Open-GateLockFile' {
    BeforeEach {
        $script:lockPath = Get-Folder
        $script:opened = [Collections.Generic.List[IDisposable]]::new()
    }
    AfterEach {
        $script:opened | ForEach-Object Dispose
    }
    It 'must-refuse: a lock file another handle opened with no sharing, as held' {
        $script:opened.Add([IO.File]::Open($script:lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None))
        Open-GateLockFile -Path $script:lockPath | Should -BeNullOrEmpty
    }
    It 'control: a lock file nobody holds opens for writing' {
        $stream = Open-GateLockFile -Path $script:lockPath
        $script:opened.Add($stream)
        $stream.CanWrite | Should -BeTrue
    }
}

Describe 'Lock-GateFile beside a reader' {
    BeforeEach {
        $script:lockPath = Get-Folder
        Set-Content -LiteralPath $script:lockPath -Value (Get-Word)
        $script:reader = [IO.File]::Open($script:lockPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $script:holder = Open-GateLockFile -Path $script:lockPath
    }
    AfterEach {
        $script:reader.Dispose()
        $script:holder.Dispose()
    }
    It 'must-take: a lock while a reader holds the file open' {
        Lock-GateFile -Stream $script:holder | Should -BeTrue
    }
}

Describe 'Remove-GateTree' {
    It 'must-remove: a tree holding a read-only file, the shape of a git object store, leaves nothing' {
        $tree = Get-Folder
        $file = Join-Path (Join-Path $tree (Get-Word)) (Get-Word)
        New-Item -ItemType File -Force -Path $file | Out-Null
        Set-ItemProperty -LiteralPath $file -Name IsReadOnly -Value $true
        @(Remove-GateTree -Path $tree) | Should -BeNullOrEmpty
        Test-Path -LiteralPath $tree | Should -BeFalse
    }
    It 'control: a path that does not exist removes nothing and does not throw' {
        @(Remove-GateTree -Path (Get-Folder)) | Should -BeNullOrEmpty
    }
}

Describe 'Remove-GateFile and New-GateDirectory' {
    It 'removes the file it is given' {
        $file = Get-Folder
        Set-Content -LiteralPath $file -Value (Get-Word)
        Remove-GateFile -Path $file
        Test-Path -LiteralPath $file | Should -BeFalse
    }
    It 'creates a nested folder, and a second call on it does not throw' {
        $folder = Join-Path (Get-Folder) (Get-Word)
        New-GateDirectory -Path $folder
        New-GateDirectory -Path $folder
        Test-Path -LiteralPath $folder -PathType Container | Should -BeTrue
    }
}

Describe 'Clear-GateDirectory' {
    It 'must-empty: removes every file in the folder, a hidden one included' {
        $folder = Get-Folder
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        Set-Content -LiteralPath (Join-Path $folder (Get-Word)) -Value (Get-Word)
        $hidden = Join-Path $folder (Get-Word)
        Set-Content -LiteralPath $hidden -Value (Get-Word)
        (Get-Item -LiteralPath $hidden).Attributes = [IO.FileAttributes]::Hidden
        Clear-GateDirectory -Path $folder
        @(Get-ChildItem -Force -LiteralPath $folder) | Should -BeNullOrEmpty
    }
    It 'creates a folder that did not exist' {
        $folder = Get-Folder
        Clear-GateDirectory -Path $folder
        Test-Path -LiteralPath $folder -PathType Container | Should -BeTrue
    }
}
