#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $library 'GateFileIO.ps1')
    . (Join-Path $library 'GateSlot.ps1')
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
}

Describe 'Test-GateFile' {
    It 'must-find: a file that exists' {
        $file = Get-Folder
        Set-Content -LiteralPath $file -Value (Get-Word)
        Test-GateFile -Path $file | Should -BeTrue
    }
    It 'control: a folder is no file' {
        Test-GateFile -Path $TestDrive | Should -BeFalse
    }
    It 'control: a path that does not exist' {
        Test-GateFile -Path (Get-Folder) | Should -BeFalse
    }
}

Describe 'Read-GateFileText' {
    It 'reads the whole file as one string' {
        $file = Get-Folder
        $lines = @((Get-Word), (Get-Word))
        Set-Content -LiteralPath $file -Value $lines
        (Read-GateFileText -Path $file).TrimEnd() | Should -BeExactly ($lines -join [Environment]::NewLine)
    }
}

Describe 'Get-GateFileHash' {
    It 'is the SHA-256 of the file''s bytes, in hex' {
        $file = Get-Folder
        Set-Content -LiteralPath $file -Value (Get-Word) -NoNewline
        Get-GateFileHash -Path $file | Should -BeExactly (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    }
}

Describe 'Get-GateFileStamp' {
    It 'is the length and write time of the file a listing found, and moves when the file is written again' {
        $file = Get-Folder
        Set-Content -LiteralPath $file -Value (Get-Word) -NoNewline
        $item, $null = @(Find-GateFileItem -Root $TestDrive -Filter (Split-Path -Leaf $file))
        $before = Get-GateFileStamp -Item $item
        $before | Should -BeExactly "$((Get-Item -LiteralPath $file).Length):$((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)"
        Set-Content -LiteralPath $file -Value "$(Get-Word)$(Get-Word)" -NoNewline
        Get-GateFileStamp -Item ([IO.FileInfo]::new($file)) | Should -Not -Be $before
    }
}

Describe 'Get-GateFileItem' {
    It 'must-list: the file at a path, leaving out a folder at another' {
        $file = Get-Folder
        Set-Content -LiteralPath $file -Value (Get-Word)
        $folder = Get-Folder
        New-Item -ItemType Directory -Path $folder | Out-Null
        @(Get-GateFileItem -Path @($file, $folder) | ForEach-Object FullName) | Should -Be @($file)
    }
}

Describe 'Test-GatePath' {
    It 'must-find: a folder that exists' {
        Test-GatePath -Path $TestDrive | Should -BeTrue
    }
    It 'control: a path that does not exist' {
        Test-GatePath -Path (Get-Folder) | Should -BeFalse
    }
}

Describe 'Read-GateFileLine' {
    It 'reads the file as one string per line' {
        $file = Get-Folder
        $lines = @((Get-Word), (Get-Word))
        Set-Content -LiteralPath $file -Value $lines
        @(Read-GateFileLine -Path $file) | Should -BeExactly $lines
    }
}

Describe 'The folder listings' {
    BeforeAll {
        $script:root = Get-Folder
        $script:child = Join-Path $script:root (Get-Word)
        $script:deepFolder = Join-Path $script:child (Get-Word)
        $script:topFile = Join-Path $script:root "$(Get-Word).$(Get-Word)"
        $script:deepFile = Join-Path $script:deepFolder "$(Get-Word).$(Get-Word)"
        New-Item -ItemType Directory -Force -Path $script:deepFolder | Out-Null
        Set-Content -LiteralPath $script:topFile -Value (Get-Word)
        Set-Content -LiteralPath (Join-Path $script:root (Get-Word)) -Value (Get-Word)
        Set-Content -LiteralPath $script:deepFile -Value (Get-Word)
    }
    It 'Get-GateChildDirectory lists the full path of each folder directly inside' {
        @(Get-GateChildDirectory -Path $script:root) | Should -Be @($script:child)
    }
    It 'Get-GateChildFile lists the full path of each file directly inside that the filter matches' {
        @(Get-GateChildFile -Path $script:root -Filter (Split-Path -Leaf $script:topFile)) | Should -Be @($script:topFile)
    }
    It 'Find-GateFile lists the full path of each file at any depth that an include matches' {
        @(Find-GateFile -Root $script:root -Include @((Split-Path -Leaf $script:deepFile), "*.$(Get-Word)")) | Should -Be @($script:deepFile)
    }
    It 'control: a folder that does not exist lists nothing and does not throw' {
        @(Get-GateChildDirectory -Path (Get-Folder)) | Should -BeNullOrEmpty
    }
    It 'must-list: Get-GateChildDirectory -Hidden lists a hidden folder too' {
        $folder = Get-Folder
        $hidden = Join-Path $folder (Get-Word)
        New-Item -ItemType Directory -Force -Path $hidden | Out-Null
        (Get-Item -LiteralPath $hidden).Attributes = [IO.FileAttributes]::Directory -bor [IO.FileAttributes]::Hidden
        @(Get-GateChildDirectory -Path $folder -Hidden) | Should -Be @($hidden)
        @(Get-GateChildDirectory -Path $folder) | Should -BeNullOrEmpty
    }
}

Describe 'Read-GateDataFile' {
    It 'reads a PowerShell data file as its table' {
        $file = Get-Folder
        $key, $value = (Get-UppercaseToken), (Get-Word)
        Set-Content -LiteralPath $file -Value "@{ $key = '$value' }"
        (Read-GateDataFile -Path $file).$key | Should -BeExactly $value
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

Describe 'Test-GateDirectory, Get-GateChildName, Get-GateTreeFile and Get-GateItemPath' {
    BeforeAll {
        $script:tree = Get-Folder
        $script:inner = Get-UppercaseToken
        $script:deep = Join-Path (Join-Path $script:tree $script:inner) (Get-Word)
        New-Item -ItemType File -Force -Path $script:deep | Out-Null
    }
    It 'tells a folder from a file' {
        Test-GateDirectory -Path $script:tree | Should -BeTrue
        Test-GateDirectory -Path $script:deep | Should -BeFalse
    }
    It 'names the first child the filter matches, in its own spelling' {
        Get-GateChildName -Path $script:tree -Filter $script:inner.ToLowerInvariant() | Should -BeExactly $script:inner
    }
    It 'lists every file at any depth and gives a folder''s full path' {
        @(Get-GateTreeFile -Root $script:tree) | Should -Be @($script:deep)
        Get-GateItemPath -Path $script:tree | Should -Be $script:tree
    }
}

Describe 'Read-GateCsv and Write-GateFileLine' {
    It 'writes one line per value and reads a CSV back as rows' {
        $file = Get-Folder
        $column, $value = (Get-Word), (Get-Word)
        Write-GateFileLine -Path $file -Lines @($column, $value)
        $row, $more = @(Read-GateCsv -Path $file)
        $more | Should -BeNullOrEmpty
        $row.$column | Should -BeExactly $value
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

Describe 'Read-GateSharedText and Move-GateFileOver' {
    It 'must-replace: a staged file takes a record''s place, and the record reads back as the staged text' {
        $folder = Get-Folder
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        $staging, $record = (Join-Path $folder (Get-Word)), (Join-Path $folder (Get-Word))
        $text = Get-Word
        Set-Content -LiteralPath $record -Value (Get-Word) -NoNewline
        Set-Content -LiteralPath $staging -Value $text -NoNewline
        Move-GateFileOver -Path $staging -Destination $record
        Read-GateSharedText -Path $record | Should -BeExactly $text
        Test-Path -LiteralPath $staging | Should -BeFalse
    }
}

Describe 'Lock-GateFile and Wait-GateFileLock on a held lock' {
    BeforeEach {
        $script:lockPath = Get-Folder
        $script:holder = Open-GateLockFile -Path $script:lockPath
        Lock-GateFile -Stream $script:holder
        $script:waiter = Open-GateLockFile -Path $script:lockPath
    }
    AfterEach {
        $script:holder.Dispose()
        $script:waiter.Dispose()
    }
    It 'must-refuse: a read of the lock''s first byte, so a reader tests the lock without taking it' {
        { Read-GateSharedText -Path $script:lockPath } | Should -Throw
    }
    It 'must-refuse: a second take, as a lock violation' {
        $refused = { Lock-GateFile -Stream $script:waiter } | Should -Throw -PassThru
        Get-GateWin32Error $refused.Exception | Should -Be $script:errorLockViolation
    }
    It 'must-grant: a blocking take once the holder closes the lock' {
        $take = Invoke-BlockingTake -Stream $script:waiter
        $script:holder.Dispose()
        Complete-BlockingTake -Take $take | Should -BeFalse
        { Read-GateSharedText -Path $script:lockPath } | Should -Throw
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
        { Lock-GateFile -Stream $script:holder } | Should -Not -Throw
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
