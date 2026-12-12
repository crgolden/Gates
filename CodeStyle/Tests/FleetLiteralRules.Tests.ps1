Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\FleetLiteralRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\FleetLiteralRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Get-FleetRow([string]$Repo, [string]$Visibility, [string]$Guide) {
        [pscustomobject]@{ name = $Repo; visibility = $Visibility; agentGuide = $Guide }
    }

    function Get-FleetManifestData([object[]]$Rows, [object[]]$Machines, [object]$Urls) {
        [pscustomobject]@{ repos = $Rows; machines = $Machines; privateUrls = $Urls }
    }

    function Get-FleetWorld {
        $world = @{
            Repo   = Get-UppercaseToken
            Guide  = Get-UppercaseToken
            Host   = Get-UppercaseToken
            Url    = (Get-LowercaseToken) + $script:fleetSeparator
            File   = Get-LowercaseToken
            Folder = Get-LowercaseToken
            Name   = Get-LowercaseToken
        }
        $row = Get-FleetRow -Repo $world.Repo -Visibility $script:fleetPublicVisibility -Guide ($world.Guide + $script:fleetSeparator + $world.Name)
        $world.Terms = ConvertTo-FleetTerm (Get-FleetManifestData -Rows @($row) -Machines @([pscustomobject]@{ name = $world.Host }) -Urls @($world.Url))
        $world
    }

    function Get-FleetCategory($World, [string[]]$Lines, [string[]]$Held = @(), [string]$Folder, [string[]]$Names = @(), [switch]$Json) {
        $set = [Collections.Generic.HashSet[string]]::new([string[]]$Held, [StringComparer]::OrdinalIgnoreCase)
        $named = [Collections.Generic.HashSet[string]]::new([string[]]$Names, [StringComparer]::Ordinal)
        $holds = { param($Path) $set.Contains($Path) }.GetNewClosure()
        $folders = { param($Name) $named.Contains($Name) }.GetNewClosure()
        @(Get-FleetLiteralLine -Lines $Lines -Terms $World.Terms -Folder $Folder -Holds $holds -Names $folders -Json:$Json)
    }

    function Get-FleetUrl($World, [string]$Path) {
        $builder = [UriBuilder]::new([Uri]::UriSchemeHttps, $World.Name)
        $builder.Path = $Path
        $builder.Uri.AbsoluteUri
    }

    function Get-FleetProfileRoot {
        $drive, $null = (Get-UppercaseToken).ToCharArray()
        "$($drive):\$script:fleetProfileFolder"
    }

    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
}

Describe 'Get-FleetLiteralLine' {
    It 'must-fire: a path into a fleet repo the judged repo does not hold' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Name) $($world.Repo)/$($world.File)")).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: a backslash path into a fleet repo' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Repo)\$($world.File)")).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: a path into an agent guide''s folder' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Guide)/$($world.File)")).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: a climb out of the repo into a sibling, even where the repo holds the same path' {
        $world = Get-FleetWorld
        $held = @("$($world.Repo)/$($world.File)")
        (Get-FleetCategory $world @("..\$($world.Repo)\$($world.File)") -Held $held).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'control: a path the repo itself holds from its root' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Repo)/$($world.File)") -Held @("$($world.Repo)/$($world.File)") | Should -BeNullOrEmpty
    }
    It 'control: a path the repo holds beside the file' {
        $world = Get-FleetWorld
        $held = @("$($world.Folder)/$($world.Repo)/$($world.File)")
        Get-FleetCategory $world @("$($world.Repo)/$($world.File)") -Held $held -Folder $world.Folder | Should -BeNullOrEmpty
    }
    It 'control: a climb that stays inside the repo' {
        $world = Get-FleetWorld
        $held = @("$($world.Folder)/$($world.Repo)/$($world.File)")
        $line = "..\$($world.Repo)\$($world.File)"
        Get-FleetCategory $world @($line) -Held $held -Folder "$($world.Folder)/$($world.Name)" | Should -BeNullOrEmpty
    }
    It 'control: a held path followed by sentence punctuation' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Repo)/$($world.File).") -Held @("$($world.Repo)/$($world.File)") | Should -BeNullOrEmpty
    }
    It 'control: a repo name in another case' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Repo.ToLowerInvariant())/$($world.File)") | Should -BeNullOrEmpty
    }
    It 'control: a repo name run on from a longer word' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Name)$($world.Repo)/$($world.File)") | Should -BeNullOrEmpty
    }
    It 'control: a repo name as a word, not a path' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Name) $($world.Repo) $($world.File)") | Should -BeNullOrEmpty
    }
    It 'control: a path inside a URL is judged by the private URLs alone' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @(Get-FleetUrl $world "$($world.Name)/$($world.Repo)/$($world.File)") | Should -BeNullOrEmpty
    }
    It 'must-fire: a URL into a fleet repo under a private prefix' {
        $world = Get-FleetWorld
        $line = "$([Uri]::UriSchemeHttps)$([Uri]::SchemeDelimiter)$($world.Url)$($world.Repo)/$($world.File)"
        (Get-FleetCategory $world @($line)).Category | Should -Be @($script:fleetUrlCategory)
    }
    It 'must-fire: a path after a URL on the same line' {
        $world = Get-FleetWorld
        $line = "$(Get-FleetUrl $world $world.File) $($world.Repo)/$($world.File)"
        (Get-FleetCategory $world @($line)).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'control: a path under a folder of the same name the repo holds elsewhere' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Repo)/$($world.File)") -Names @($world.Repo) | Should -BeNullOrEmpty
    }
    It 'must-fire: a climb out of the repo while it holds a folder of that name' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("..\$($world.Repo)\$($world.File)") -Names @($world.Repo)).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: a folder the repo holds in another case does not make the path its own' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Repo)/$($world.File)") -Names @($world.Repo.ToLowerInvariant())).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'control: a workflow action reference into a fleet repo is judged by the private URLs alone' {
        $world = Get-FleetWorld
        $line = "      $($script:fleetActionKey): $($world.Name)/$($world.Repo)/$($world.Folder)/$($world.File)@$($world.Name)"
        Get-FleetCategory $world @($line) | Should -BeNullOrEmpty
    }
    It 'must-fire: a workflow action reference into a repo under a private prefix' {
        $world = Get-FleetWorld
        $prefix = $script:fleetActionHost + $world.Name + $script:fleetSeparator + $world.Repo + $script:fleetSeparator
        $row = Get-FleetRow -Repo $world.Repo -Visibility $script:fleetPublicVisibility -Guide $world.Guide
        $world.Terms = ConvertTo-FleetTerm (Get-FleetManifestData -Rows @($row) -Machines @([pscustomobject]@{ name = $world.Host }) -Urls @($prefix))
        $line = "      $($script:fleetActionKey): '$($world.Name)/$($world.Repo)/$($world.Folder)@$($world.File)'"
        (Get-FleetCategory $world @($line)).Category | Should -Be @($script:fleetUrlCategory)
    }
    It 'must-fire: a path after a workflow action reference on the same line' {
        $world = Get-FleetWorld
        $line = "$($script:fleetActionKey): $($world.Name)/$($world.Folder)@$($world.File) $($world.Repo)/$($world.File)"
        (Get-FleetCategory $world @($line)).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'control: a JSON escape after a repo name is no separator' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("`"$($world.Name) $($world.Repo)\n$($world.File)`"") -Json | Should -BeNullOrEmpty
    }
    It 'must-fire: an escaped backslash in JSON separates a path' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("`"$($world.Repo)\\$($world.File)`"") -Json).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: a fleet host in any case' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Name) $($world.Host.ToLowerInvariant())")).Category | Should -Be @($script:fleetHostCategory)
    }
    It 'control: a fleet host run on into a longer name' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$($world.Host)-$($world.Name)") | Should -BeNullOrEmpty
    }
    It 'must-fire: a private URL prefix' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Name) $($world.Url)$($world.File)")).Category | Should -Be @($script:fleetUrlCategory)
    }
    It 'must-fire: a profile path' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$(Get-FleetProfileRoot)\$($world.Name)\$($world.File)")).Category | Should -Be @($script:fleetProfileCategory)
    }
    It 'control: a profile path through a variable' {
        $world = Get-FleetWorld
        Get-FleetCategory $world @("$(Get-FleetProfileRoot)\`$$($world.Name)\$($world.File)", "$(Get-FleetProfileRoot)\%$($world.Name)%") | Should -BeNullOrEmpty
    }
    It 'must-fire: one finding a line, the path before the host' {
        $world = Get-FleetWorld
        (Get-FleetCategory $world @("$($world.Repo)/$($world.File) $($world.Host)")).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: the finding names its line, trimmed, and the disposition' {
        $world = Get-FleetWorld
        $line = "$($world.Repo)/$($world.File)"
        $lines = @($world.Name, " $line ")
        $finding = Get-FleetCategory $world $lines
        ($finding.Line, $finding.Raw, $finding.Disposition) | Should -Be @($lines.Count, $line, $script:fleetDisposition)
    }
}

Describe 'Get-FleetRepoPath' {
    It 'holds every path and every folder above it' {
        $world = Get-FleetWorld
        $paths = Get-FleetRepoPath -Paths @("$($world.Folder)\$($world.Name)\$($world.File)")
        @($paths.Held | Sort-Object) | Should -Be @(@($world.Folder, "$($world.Folder)/$($world.Name)", "$($world.Folder)/$($world.Name)/$($world.File)") | Sort-Object)
    }
    It 'names every folder and no file' {
        $world = Get-FleetWorld
        $paths = Get-FleetRepoPath -Paths @("$($world.Folder)\$($world.Name)\$($world.File)")
        @($paths.Names | Sort-Object) | Should -Be @(@($world.Folder, $world.Name) | Sort-Object)
    }
    It 'holds a path in any case' {
        $world = Get-FleetWorld
        (Get-FleetRepoPath -Paths @("$($world.Repo)\$($world.File)")).Held.Contains("$($world.Repo.ToLowerInvariant())/$($world.File)") | Should -BeTrue
    }
    It 'control: names a folder in its own case only' {
        $world = Get-FleetWorld
        (Get-FleetRepoPath -Paths @("$($world.Repo)\$($world.File)")).Names.Contains($world.Repo.ToLowerInvariant()) | Should -BeFalse
    }
    It 'control: a climb to a file the repo holds outside the judged file''s folder is its own path' {
        $world = Get-FleetWorld
        $paths = Get-FleetRepoPath -Paths @("$($world.Folder)\$($world.Name)", "$($world.Repo)\$($world.File)")
        $holds = { param($Path) $paths.Held.Contains($Path) }.GetNewClosure()
        $names = { param($Name) $paths.Names.Contains($Name) }.GetNewClosure()
        @(Get-FleetLiteralLine -Lines @("..\$($world.Repo)\$($world.File)") -Terms $world.Terms -Folder $world.Folder -Holds $holds -Names $names) | Should -BeNullOrEmpty
    }
}

Describe 'ConvertTo-FleetTerm' {
    It 'reads every repo name and agent guide folder as a path root' {
        $world = Get-FleetWorld
        $world.Terms.Roots | Should -Be @(@($world.Repo, $world.Guide) | Sort-Object)
    }
    It 'refuses a manifest with no repos' {
        { ConvertTo-FleetTerm (Get-FleetManifestData -Rows @() -Machines @([pscustomobject]@{ name = Get-UppercaseToken }) -Urls @()) } | Should -Throw $script:fleetNoReposRefusal
    }
    It 'refuses a repos row with no agentGuide' {
        $row = [pscustomobject]@{ name = Get-UppercaseToken; visibility = $script:fleetPublicVisibility; agentGuide = $null }
        { ConvertTo-FleetTerm (Get-FleetManifestData -Rows @($row) -Machines @([pscustomobject]@{ name = Get-UppercaseToken }) -Urls @()) } | Should -Throw $script:fleetRowFieldsRefusal
    }
    It 'refuses a manifest with no machines' {
        $row = Get-FleetRow -Repo (Get-UppercaseToken) -Visibility $script:fleetPublicVisibility -Guide (Get-UppercaseToken)
        { ConvertTo-FleetTerm (Get-FleetManifestData -Rows @($row) -Machines @() -Urls @()) } | Should -Throw $script:fleetMachinesRefusal
    }
    It 'refuses a manifest with no privateUrls' {
        $row = Get-FleetRow -Repo (Get-UppercaseToken) -Visibility $script:fleetPublicVisibility -Guide (Get-UppercaseToken)
        { ConvertTo-FleetTerm (Get-FleetManifestData -Rows @($row) -Machines @([pscustomobject]@{ name = Get-UppercaseToken }) -Urls $null) } | Should -Throw $script:fleetNoUrlsRefusal
    }
}

Describe 'Test-FleetPublicRepo' {
    It 'reads a public row in any case of its name' {
        $world = Get-FleetWorld
        Test-FleetPublicRepo -Terms $world.Terms -Repo $world.Repo.ToLowerInvariant() | Should -BeTrue
    }
    It 'control: a row of another visibility is not public' {
        $world = Get-FleetWorld
        $world.Terms.Visibility[$world.Repo] = Get-UppercaseToken
        Test-FleetPublicRepo -Terms $world.Terms -Repo $world.Repo | Should -BeFalse
    }
    It 'refuses a repo the manifest has no row for' {
        $world = Get-FleetWorld
        { Test-FleetPublicRepo -Terms $world.Terms -Repo $world.Name } | Should -Throw ($script:fleetNoRowRefusal -f $world.Name)
    }
}

Describe 'Get-FleetFileFinding' {
    It 'must-fire: a JSON escape in a script file is read as written' {
        $world = Get-FleetWorld
        $line = "`"$($world.Name) $($world.Repo)\n$($world.File)`""
        (Get-FleetFileFinding -Lines @($line) -Terms $world.Terms -RelativeFolder $world.Folder -Extension ".$(Get-LowercaseToken)" -RepoPaths (Get-FleetRepoPath -Paths @())).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'control: the same escape in a JSON file is decoded' {
        $world = Get-FleetWorld
        $line = "`"$($world.Name) $($world.Repo)\n$($world.File)`""
        Get-FleetFileFinding -Lines @($line) -Terms $world.Terms -RelativeFolder $world.Folder -Extension (Get-First $script:fleetJsonExtensions) -RepoPaths (Get-FleetRepoPath -Paths @()) | Should -BeNullOrEmpty
    }
    It 'control: a path the repo holds beside the file, its folder spelled with backslashes' {
        $world = Get-FleetWorld
        $folder = "$($world.Folder)\$($world.Name)"
        $paths = Get-FleetRepoPath -Paths @("$folder\$($world.Repo.ToLowerInvariant())\$($world.File)")
        Get-FleetFileFinding -Lines @("$($world.Repo)/$($world.File)") -Terms $world.Terms -RelativeFolder $folder -Extension ".$(Get-LowercaseToken)" -RepoPaths $paths | Should -BeNullOrEmpty
    }
    It 'control: a file holding a NUL character is read as no text' {
        $world = Get-FleetWorld
        Get-FleetFileFinding -Lines @("$($world.Repo)/$($world.File)" + $script:fleetBinaryMark) -Terms $world.Terms -RelativeFolder $world.Folder -Extension ".$(Get-LowercaseToken)" -RepoPaths (Get-FleetRepoPath -Paths @()) | Should -BeNullOrEmpty
    }
    It 'must-fire: a JSON file of one line is judged by its decoded text (<_>)' -ForEach @($script:fleetJsonExtensions) {
        $world = Get-FleetWorld
        $line = "`"$($world.Repo)\/$($world.File)`""
        (Get-FleetFileFinding -Lines @($line) -Terms $world.Terms -RelativeFolder $world.Folder -Extension ($_) -RepoPaths (Get-FleetRepoPath -Paths @())).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'must-fire: a script file of one line is judged whole' {
        $world = Get-FleetWorld
        (Get-FleetFileFinding -Lines @("$($world.Repo)/$($world.File)") -Terms $world.Terms -RelativeFolder $world.Folder -Extension ".$(Get-LowercaseToken)" -RepoPaths (Get-FleetRepoPath -Paths @())).Category | Should -Be @($script:fleetPathCategory)
    }
    It 'control: an empty file reads no row' {
        $world = Get-FleetWorld
        Get-FleetFileFinding -Lines @() -Terms $world.Terms -RelativeFolder $world.Folder -Extension (Get-First $script:fleetJsonExtensions) -RepoPaths (Get-FleetRepoPath -Paths @()) | Should -BeNullOrEmpty
    }
}

Describe 'Test-FleetTextHoldsTerm' {
    BeforeEach {
        $script:world = Get-FleetWorld
        $script:pattern = Get-FleetPathPattern -Terms $script:world.Terms
    }
    It 'must-hold: a path into a fleet repo on a later line' {
        $text = (Get-LowercaseToken) + "`n" + "$($script:world.Repo)/$($script:world.File)"
        Test-FleetTextHoldsTerm -Text $text -Terms $script:world.Terms -PathPattern $script:pattern | Should -BeTrue
    }
    It 'must-hold: a fleet host in another case' {
        Test-FleetTextHoldsTerm -Text "$(Get-LowercaseToken) $($script:world.Host.ToLowerInvariant())" -Terms $script:world.Terms -PathPattern $script:pattern | Should -BeTrue
    }
    It 'must-hold: a private URL prefix' {
        Test-FleetTextHoldsTerm -Text "$(Get-LowercaseToken) $($script:world.Url)" -Terms $script:world.Terms -PathPattern $script:pattern | Should -BeTrue
    }
    It 'must-hold: a profile path' {
        Test-FleetTextHoldsTerm -Text "$(Get-FleetProfileRoot)\$(Get-LowercaseToken)" -Terms $script:world.Terms -PathPattern $script:pattern | Should -BeTrue
    }
    It 'must-hold: an action reference' {
        $text = "$($script:fleetActionKey): $(Get-LowercaseToken)/$(Get-LowercaseToken)@$(Get-LowercaseToken)"
        Test-FleetTextHoldsTerm -Text $text -Terms $script:world.Terms -PathPattern $script:pattern | Should -BeTrue
    }
    It 'control: text naming no fleet term holds none' {
        Test-FleetTextHoldsTerm -Text ((Get-LowercaseToken) + "`n" + (Get-LowercaseToken)) -Terms $script:world.Terms -PathPattern $script:pattern | Should -BeFalse
    }
}

Describe 'Test-FleetTextLine' {
    It 'reads a file holding a NUL character as no text' {
        Test-FleetTextLine -Lines @((Get-LowercaseToken) + $script:fleetBinaryMark) | Should -BeFalse
    }
    It 'control: lines with no NUL character are text' {
        Test-FleetTextLine -Lines @((Get-LowercaseToken), (Get-LowercaseToken)) | Should -BeTrue
    }
}
