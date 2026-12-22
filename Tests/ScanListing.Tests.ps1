Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanScopeHelper.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanListing.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')

    function Get-Leaf { "$(Get-LowercaseToken)$script:pythonModuleExtension" }
    function ConvertTo-FileItem([string]$Path) { ConvertTo-ScanFile -Path $Path }
}

Describe 'Get-ScanItem' {
    BeforeAll {
        Mock Test-GatePath { $Path -eq (Join-Path $script:root $script:gitFolder) }
        Mock Get-GateChildDirectory { throw [InvalidOperationException]::new() }
        Mock Get-GateRepoFile { $script:listedLeaf }
        Mock Get-GateFileItem { $Path | ForEach-Object { ConvertTo-FileItem $_ } }
        Mock Find-GateFileItem { @((ConvertTo-FileItem $script:listedPath), (ConvertTo-FileItem (Join-Path $script:root $script:ignoredLeaf))) }
        Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
        Mock Invoke-GateGitWithError { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:scanItemListings = @{}
        $script:root = Join-Path $TestDrive (Get-LowercaseToken)
        $script:listedLeaf = Get-Leaf
        $script:ignoredLeaf = Get-Leaf
        $script:listedPath = Join-Path $script:root $script:listedLeaf
    }

    It 'must keep: a repo root yields exactly the files git lists' {
        @(Get-ScanItem -ScanRoot $script:root | ForEach-Object FullName) | Should -Be @($script:listedPath)
    }
    It 'must skip: a repo root git lists files for is never walked' {
        $null = Get-ScanItem -ScanRoot $script:root
        Should -Not -Invoke Find-GateFileItem
    }
    It 'must filter: a listed file whose name the filter does not match is left out' {
        @(Get-ScanItem -ScanRoot $script:root -Filter "*$(Get-LowercaseToken)") | Should -BeNullOrEmpty
    }
    It 'must skip: a listed path that no longer holds a file is left out' {
        Mock Get-GateFileItem { }
        @(Get-ScanItem -ScanRoot $script:root) | Should -BeNullOrEmpty
    }
    It 'must ask git once: a root read twice is listed once' {
        $script:asked = [Collections.Generic.List[string]]::new()
        Mock Get-GateRepoFile { $script:asked.Add($RepoPath); $script:listedLeaf }
        $null = Get-ScanItem -ScanRoot $script:root
        $null = Get-ScanItem -ScanRoot $script:root
        $script:asked | Should -Be $script:root
    }
    It 'must walk: a repo git lists nothing for is walked whole' {
        Mock Get-GateRepoFile { }
        @(Get-ScanItem -ScanRoot $script:root | ForEach-Object FullName) | Should -Be @($script:listedPath, (Join-Path $script:root $script:ignoredLeaf))
    }
    It 'must merge: a folder of repos yields each repo''s listed files and the walked files outside every repo' {
        $repo = Join-Path $script:root (Get-LowercaseToken)
        $looseLeaf = Get-Leaf
        Mock Test-GatePath { $Path -eq (Join-Path $repo $script:gitFolder) }
        Mock Get-GateChildDirectory { $repo }
        Mock Find-GateFileItem { @((ConvertTo-FileItem (Join-Path $repo $script:ignoredLeaf)), (ConvertTo-FileItem (Join-Path $script:root $looseLeaf))) }
        @(Get-ScanItem -ScanRoot $script:root | ForEach-Object FullName) | Should -Be @((Join-Path $repo $script:listedLeaf), (Join-Path $script:root $looseLeaf))
    }
}

Describe 'Test-UnderListedRoot' {
    BeforeAll {
        $script:listRoot = Join-Path $TestDrive (Get-LowercaseToken)
        $script:listing = ConvertTo-RepoListing -Root $script:listRoot -Listed @(Get-Leaf)
    }
    It 'must report: a path inside a listed root is under it' {
        Test-UnderListedRoot -Path (Join-Path $script:listRoot (Get-Leaf)) -Listings @($script:listing) | Should -BeTrue
    }
    It 'control: a sibling folder whose name starts with the root''s is not under it' {
        Test-UnderListedRoot -Path (Join-Path "$script:listRoot$(Get-LowercaseToken)" (Get-Leaf)) -Listings @($script:listing) | Should -BeFalse
    }
}

Describe 'ConvertTo-RepoListing' {
    It 'must resolve: a listed forward-slash path becomes the full path under its root' {
        $root = Join-Path $TestDrive (Get-LowercaseToken)
        $folder = Get-LowercaseToken
        $leaf = Get-Leaf
        (ConvertTo-RepoListing -Root $root -Listed @("$folder/$leaf")).Paths | Should -Be @(Join-Path (Join-Path $root $folder) $leaf)
    }
    It 'must drop: every listed file under a folder holding a generated collection marker, the marker included' -ForEach $script:generatedCollectionMarkers {
        $root = Join-Path $TestDrive (Get-LowercaseToken)
        $collection = Get-LowercaseToken
        $kept = Get-Leaf
        $listed = @("$collection/$_", "$collection/$(Get-LowercaseToken)/$(Get-Leaf)", "$collection/$(Get-Leaf)", $kept)
        (ConvertTo-RepoListing -Root $root -Listed $listed).Paths | Should -Be @(Join-Path $root $kept)
    }
    It 'must drop: a marker spelled in another case still marks its folder' -ForEach $script:generatedCollectionMarkers {
        $root = Join-Path $TestDrive (Get-LowercaseToken)
        $collection = Get-LowercaseToken
        (ConvertTo-RepoListing -Root $root -Listed @("$collection/$($_.ToUpperInvariant())", "$collection/$(Get-Leaf)")).Paths | Should -BeNullOrEmpty
    }
    It 'control: a sibling folder whose name starts with the collection folder''s is kept' -ForEach $script:generatedCollectionMarkers {
        $root = Join-Path $TestDrive (Get-LowercaseToken)
        $collection = Get-LowercaseToken
        $sibling = "$collection$(Get-LowercaseToken)/$(Get-Leaf)"
        (ConvertTo-RepoListing -Root $root -Listed @("$collection/$_", $sibling)).Paths | Should -Be @([IO.Path]::GetFullPath([IO.Path]::Combine($root, $sibling)))
    }
    It 'control: a file whose name only ends with a marker marks nothing' -ForEach $script:generatedCollectionMarkers {
        $root = Join-Path $TestDrive (Get-LowercaseToken)
        $listed = "$(Get-LowercaseToken)/$(Get-LowercaseToken)$_"
        (ConvertTo-RepoListing -Root $root -Listed @($listed)).Paths | Should -Be @([IO.Path]::GetFullPath([IO.Path]::Combine($root, $listed)))
    }
}
