#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
}

Describe 'Test-GateFile' {
    It 'must-find: a file that exists' {
        $file = Join-Path $TestDrive "file-$(New-Guid).txt"
        Set-Content -LiteralPath $file -Value (New-Guid).Guid
        Test-GateFile -Path $file | Should -BeTrue
    }
    It 'control: a folder is no file' {
        Test-GateFile -Path $TestDrive | Should -BeFalse
    }
    It 'control: a path that does not exist' {
        Test-GateFile -Path (Join-Path $TestDrive "missing-$(New-Guid).txt") | Should -BeFalse
    }
}

Describe 'Read-GateFileText' {
    It 'reads the whole file as one string' {
        $file = Join-Path $TestDrive "file-$(New-Guid).txt"
        $lines = @((New-Guid).Guid, (New-Guid).Guid)
        Set-Content -LiteralPath $file -Value $lines
        (Read-GateFileText -Path $file).TrimEnd() | Should -BeExactly ($lines -join [Environment]::NewLine)
    }
}

Describe 'Get-GateFileHash' {
    It 'is the SHA-256 of the file''s bytes, in hex' {
        $file = Join-Path $TestDrive "hash-$(New-Guid).txt"
        Set-Content -LiteralPath $file -Value (New-Guid).Guid -NoNewline
        Get-GateFileHash -Path $file | Should -BeExactly (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    }
}

Describe 'Get-GateFileStamp' {
    It 'is the length and write time of the file a listing found, and moves when the file is written again' {
        $file = Join-Path $TestDrive "stamp-$(New-Guid).txt"
        Set-Content -LiteralPath $file -Value (New-Guid).Guid -NoNewline
        $item = @(Find-GateFileItem -Root $TestDrive -Filter (Split-Path -Leaf $file))[0]
        $before = Get-GateFileStamp -Item $item
        $before | Should -BeExactly "$((Get-Item -LiteralPath $file).Length):$((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)"
        Set-Content -LiteralPath $file -Value "$((New-Guid).Guid)$((New-Guid).Guid)" -NoNewline
        Get-GateFileStamp -Item ([IO.FileInfo]::new($file)) | Should -Not -Be $before
    }
}

Describe 'Test-GatePath' {
    It 'must-find: a folder that exists' {
        Test-GatePath -Path $TestDrive | Should -BeTrue
    }
    It 'control: a path that does not exist' {
        Test-GatePath -Path (Join-Path $TestDrive "missing-$(New-Guid)") | Should -BeFalse
    }
}

Describe 'Read-GateFileLine' {
    It 'reads the file as one string per line' {
        $file = Join-Path $TestDrive "lines-$(New-Guid).txt"
        $lines = @((New-Guid).Guid, (New-Guid).Guid)
        Set-Content -LiteralPath $file -Value $lines
        @(Read-GateFileLine -Path $file) | Should -BeExactly $lines
    }
}

Describe 'The folder listings' {
    BeforeAll {
        $script:root = Join-Path $TestDrive "tree-$(New-Guid)"
        $script:child = Join-Path $script:root 'child'
        New-Item -ItemType Directory -Force -Path (Join-Path $script:child 'deep') | Out-Null
        Set-Content -LiteralPath (Join-Path $script:root 'nuget.config') -Value (New-Guid).Guid
        Set-Content -LiteralPath (Join-Path $script:root 'other.txt') -Value (New-Guid).Guid
        Set-Content -LiteralPath (Join-Path $script:child 'deep\package.json') -Value (New-Guid).Guid
    }
    It 'Get-GateChildDirectory lists the full path of each folder directly inside' {
        @(Get-GateChildDirectory -Path $script:root) | Should -Be @($script:child)
    }
    It 'Get-GateChildFile lists the full path of each file directly inside that the filter matches' {
        @(Get-GateChildFile -Path $script:root -Filter 'nuget.config') | Should -Be @(Join-Path $script:root 'nuget.config')
    }
    It 'Find-GateFile lists the full path of each file at any depth that an include matches' {
        @(Find-GateFile -Root $script:root -Include @('package.json', '*.csproj')) | Should -Be @(Join-Path $script:child 'deep\package.json')
    }
    It 'control: a folder that does not exist lists nothing and does not throw' {
        @(Get-GateChildDirectory -Path (Join-Path $TestDrive "missing-$(New-Guid)")).Count | Should -Be 0
    }
    It 'must-list: Get-GateChildDirectory -Hidden lists a hidden folder too' {
        $folder = Join-Path $TestDrive "hidden-tree-$(New-Guid)"
        $hidden = Join-Path $folder 'secret'
        New-Item -ItemType Directory -Force -Path $hidden | Out-Null
        (Get-Item -LiteralPath $hidden).Attributes = [IO.FileAttributes]::Directory -bor [IO.FileAttributes]::Hidden
        @(Get-GateChildDirectory -Path $folder -Hidden) | Should -Be @($hidden)
        @(Get-GateChildDirectory -Path $folder).Count | Should -Be 0
    }
}

Describe 'Read-GateDataFile' {
    It 'reads a PowerShell data file as its table' {
        $file = Join-Path $TestDrive "data-$(New-Guid).psd1"
        $value = (New-Guid).Guid
        Set-Content -LiteralPath $file -Value "@{ Value = '$value' }"
        (Read-GateDataFile -Path $file).Value | Should -BeExactly $value
    }
}

Describe 'Remove-GatePath' {
    It 'removes a folder and everything in it' {
        $folder = Join-Path $TestDrive "removed-$(New-Guid)"
        New-Item -ItemType File -Force -Path (Join-Path $folder 'inner\file.txt') | Out-Null
        Remove-GatePath -Path $folder
        Test-Path -LiteralPath $folder | Should -BeFalse
    }
}

Describe 'Open-GateLockFile and Write-GateFileInPlace' {
    It 'must-refuse: a second open of a held lock fails as a sharing violation, and opens again once released' {
        $lock = Join-Path $TestDrive "lock-$(New-Guid).lock"
        $held = Open-GateLockFile -Path $lock
        try {
            $thrown = $null
            try { Open-GateLockFile -Path $lock } catch [IO.IOException] { $thrown = $_.Exception }
            $thrown.HResult -band 0xFFFF | Should -Be 32
        }
        finally { $held.Dispose() }
        $again = Open-GateLockFile -Path $lock
        $again.Dispose()
    }
    It 'must-truncate: a shorter write replaces a longer one in place, readable while written' {
        $file = Join-Path $TestDrive "record-$(New-Guid).json"
        $short = (New-Guid).Guid
        Write-GateFileInPlace -Path $file -Bytes ([Text.Encoding]::UTF8.GetBytes("$short$short"))
        Write-GateFileInPlace -Path $file -Bytes ([Text.Encoding]::UTF8.GetBytes($short))
        Get-Content -LiteralPath $file -Raw | Should -BeExactly $short
    }
}

Describe 'Test-GateDirectory, Get-GateChildName, Get-GateTreeFile and Get-GateItemPath' {
    BeforeAll {
        $script:tree = Join-Path $TestDrive "listing-$(New-Guid)"
        $script:deep = Join-Path $script:tree 'Inner\deep.ps1'
        New-Item -ItemType File -Force -Path $script:deep | Out-Null
    }
    It 'tells a folder from a file' {
        Test-GateDirectory -Path $script:tree | Should -BeTrue
        Test-GateDirectory -Path $script:deep | Should -BeFalse
    }
    It 'names the first child the filter matches, in its own spelling' {
        Get-GateChildName -Path $script:tree -Filter 'inn*' | Should -BeExactly 'Inner'
    }
    It 'lists every file at any depth and gives a folder''s full path' {
        @(Get-GateTreeFile -Root $script:tree) | Should -Be @($script:deep)
        Get-GateItemPath -Path $script:tree | Should -Be $script:tree
    }
}

Describe 'Read-GateCsv and Write-GateFileLine' {
    It 'writes one line per value and reads a CSV back as rows' {
        $file = Join-Path $TestDrive "rows-$(New-Guid).csv"
        $value = (New-Guid).Guid
        Write-GateFileLine -Path $file -Lines @('name,value', "row,$value")
        $rows = @(Read-GateCsv -Path $file)
        $rows.Count | Should -Be 1
        $rows[0].value | Should -BeExactly $value
    }
}

Describe 'Write-GateFileText, Copy-GateFile and Move-GateFile' {
    It 'writes the text, copies it beside, and moves the copy over a file already there' {
        $folder = Join-Path $TestDrive "moves-$(New-Guid)"
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        $source, $copy, $target = (Join-Path $folder 'a.json'), (Join-Path $folder 'b.json'), (Join-Path $folder 'c.json')
        $text = (New-Guid).Guid
        Write-GateFileText -Path $source -Text $text
        Copy-GateFile -Path $source -Destination $copy
        Set-Content -LiteralPath $target -Value (New-Guid).Guid
        Move-GateFile -Path $copy -Destination $target
        (Get-Content -LiteralPath $target -Raw).TrimEnd() | Should -BeExactly $text
        Test-Path -LiteralPath $copy | Should -BeFalse
    }
}

Describe 'Remove-GateTree' {
    It 'must-remove: a tree holding a read-only file, the shape of a git object store, leaves nothing' {
        $tree = Join-Path $TestDrive "tree-$(New-Guid)"
        $file = Join-Path $tree "objects\$(New-Guid)"
        New-Item -ItemType File -Force -Path $file | Out-Null
        Set-ItemProperty -LiteralPath $file -Name IsReadOnly -Value $true
        @(Remove-GateTree -Path $tree).Count | Should -Be 0
        Test-Path -LiteralPath $tree | Should -BeFalse
    }
    It 'control: a path that does not exist removes nothing and does not throw' {
        @(Remove-GateTree -Path (Join-Path $TestDrive "absent-$(New-Guid)")).Count | Should -Be 0
    }
}

Describe 'Remove-GateFile and New-GateDirectory' {
    It 'removes the file it is given' {
        $file = Join-Path $TestDrive "gone-$(New-Guid).txt"
        Set-Content -LiteralPath $file -Value (New-Guid).Guid
        Remove-GateFile -Path $file
        Test-Path -LiteralPath $file | Should -BeFalse
    }
    It 'creates a nested folder, and a second call on it does not throw' {
        $folder = Join-Path $TestDrive "made-$(New-Guid)\inner"
        New-GateDirectory -Path $folder
        New-GateDirectory -Path $folder
        Test-Path -LiteralPath $folder -PathType Container | Should -BeTrue
    }
}

Describe 'Clear-GateDirectory' {
    It 'must-empty: removes every file in the folder, a hidden one included' {
        $folder = Join-Path $TestDrive "folder-$(New-Guid)"
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        Set-Content -LiteralPath (Join-Path $folder 'stale.bin') -Value (New-Guid).Guid
        $hidden = Join-Path $folder 'hidden.bin'
        Set-Content -LiteralPath $hidden -Value (New-Guid).Guid
        (Get-Item -LiteralPath $hidden).Attributes = [IO.FileAttributes]::Hidden
        Clear-GateDirectory -Path $folder
        @(Get-ChildItem -Force -LiteralPath $folder).Count | Should -Be 0
    }
    It 'creates a folder that did not exist' {
        $folder = Join-Path $TestDrive "new-$(New-Guid)"
        Clear-GateDirectory -Path $folder
        Test-Path -LiteralPath $folder -PathType Container | Should -BeTrue
    }
}
