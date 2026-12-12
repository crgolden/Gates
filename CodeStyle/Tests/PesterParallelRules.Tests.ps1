Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Number { Get-GeneratedNumber }
    function Get-WriteFound([string[]]$Lines) { @(Get-PesterStateWriteLine -Lines $Lines | ForEach-Object Raw) }
    function Get-LineNumber([string[]]$Lines, [string]$Line) {
        $through = foreach ($each in $Lines) {
            $each
            if ($each -ceq $Line) { break }
        }
        @($through).Count
    }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-EnvPath([string]$Drive = $script:pesterEnvDrive) { "$Drive$($script:pesterDriveSeparator)$(Get-Name)" }
    function Get-EnvReference { "`$$(Get-EnvPath)" }
    function Get-EnvWrite { "$(Get-EnvReference) = $(Get-Number)" }
    function Get-LocationWrite { "$(Get-First $script:pesterLocationCommands) `$$(Get-Word)" }
    function Get-ItemCommand { Get-First $script:pesterItemCommands }
    function Get-PesterStepFixture([string[]]$Paths = @("$(Get-Name)/*"), [bool]$Parallel = $true) {
        [pscustomobject]@{ Name = (Get-Name); Paths = $Paths; Parallel = $Parallel }
    }
}

Describe 'Get-PesterStateWriteLine' {
    It 'must-flag: an environment variable assigned directly' {
        Get-WriteFound -Lines ($fixture = (Get-EnvWrite)) | Should -Be $fixture.Trim()
    }
    It 'must-flag: an environment variable assigned through a cast' {
        Get-WriteFound -Lines ($fixture = "[$(Get-Word)]$(Get-EnvWrite)") | Should -Be $fixture.Trim()
    }
    It 'must-flag: an Environment write on the short type name (<_>)' -ForEach @($script:pesterEnvironmentWrites) {
        Get-WriteFound -Lines ($fixture = "[$($script:pesterEnvironmentType)]::$($_)('$(Get-Name)', `$$(Get-Word))") | Should -Be $fixture.Trim()
    }
    It 'must-flag: an Environment write on the full type name (<_>)' -ForEach @($script:pesterEnvironmentWrites) {
        Get-WriteFound -Lines ($fixture = "[$($script:pesterSystemNamespace)$($script:pesterEnvironmentType)]::$($_)('$(Get-Name)', `$$(Get-Word))") | Should -Be $fixture.Trim()
    }
    It 'must-flag: the current directory set through Directory (<_>)' -ForEach @($script:pesterDirectoryTypes) {
        Get-WriteFound -Lines ($fixture = "[$($_)]::$($script:pesterDirectoryWrite)(`$$(Get-Word))") | Should -Be $fixture.Trim()
    }
    It 'must-flag: a location command' {
        Get-WriteFound -Lines ($fixture = (Get-LocationWrite)) | Should -Be $fixture.Trim()
    }
    It 'must-flag: an item command on the env drive named in lower case' {
        $line = @"
$(Get-ItemCommand) -Path $(Get-EnvPath)
"@
        Get-WriteFound -Lines $line | Should -Be $line.Trim()
    }
    It 'must-flag: an item command on the env drive named in upper case' {
        Get-WriteFound -Lines ($fixture = "$(Get-ItemCommand) $(Get-EnvPath -Drive $script:pesterEnvDrive.ToUpperInvariant())") | Should -Be $fixture.Trim()
    }
    It 'control: an environment variable read' {
        Get-WriteFound -Lines "`$$(Get-Word) = $(Get-EnvReference)" | Should -BeNullOrEmpty
    }
    It 'control: another member of Environment' {
        Get-WriteFound -Lines "[$($script:pesterEnvironmentType)]::$(Get-Name)('$(Get-Name)')" | Should -BeNullOrEmpty
    }
    It 'control: a variable of another drive assigned' {
        Get-WriteFound -Lines "`$$(Get-Word):$(Get-Word) = $(Get-Number)" | Should -BeNullOrEmpty
    }
    It 'control: an item command on a path that only opens with the drive name' {
        $line = @"
$(Get-ItemCommand) -Path $($script:pesterEnvDrive)$(Get-Word)
"@
        Get-WriteFound -Lines $line | Should -BeNullOrEmpty
    }
    It 'control: an env assignment inside a string' {
        Get-WriteFound -Lines "`$$(Get-Word) = '$(Get-EnvWrite)'" | Should -BeNullOrEmpty
    }
    It 'control: an env assignment in a comment' {
        Get-WriteFound -Lines "<# $(Get-EnvWrite) #>" | Should -BeNullOrEmpty
    }
    It 'control: another command' {
        Get-WriteFound -Lines "$(Get-Name)-$(Get-Name) `$$(Get-Word)" | Should -BeNullOrEmpty
    }
    It 'must-locate: a write is reported at its own line, once per line' {
        $twice = "$(Get-EnvWrite); $(Get-EnvWrite)"
        $location = Get-LocationWrite
        $lines = @("`$$(Get-Word) = $(Get-EnvReference)", $twice, $location)
        @(Get-PesterStateWriteLine -Lines $lines).Line | Should -Be @((Get-LineNumber -Lines $lines -Line $twice), (Get-LineNumber -Lines $lines -Line $location))
    }
}

Describe 'Get-PesterParallelStep' {
    It 'must-read: a Pester step with its paths, run in parallel when it names no Parallel, and no other step' {
        $paths = @("$(Get-Name)/*")
        $steps = @(Get-PesterParallelStep @{ Steps = @(
                    @{ Name = (Get-Name); Run = @((Get-Word), (Get-Word)) }
                    @{ Name = (Get-Name); $script:pesterStepKey = @{ $script:pesterPathsKey = $paths } }
                ) })
        $step, $more = $steps
        $more | Should -BeNullOrEmpty
        $step.Paths | Should -Be $paths
        $step.Parallel | Should -BeTrue
    }
    It 'must-read: a Pester step whose Parallel is false runs its files one at a time' {
        @(Get-PesterParallelStep @{ Steps = @(@{ Name = (Get-Name); $script:pesterStepKey = @{ $script:pesterPathsKey = @("$(Get-Name)/*"); $script:pesterParallelKey = $false } }) }).Parallel | Should -Be @($false)
    }
    It 'control: a manifest with no Pester step names none' {
        @(Get-PesterParallelStep @{ Steps = @(@{ Name = (Get-Name); Run = @((Get-Word), (Get-Word)) }) }) | Should -BeNullOrEmpty
    }
}

Describe 'Get-PesterParallelFinding' {
    BeforeAll {
        $script:folder = Get-Name
        $script:suite = "$($script:folder)/$(Get-Word)"
        $script:folderPattern = "$($script:folder)/*"
        $script:writing = @(Get-EnvWrite)
    }
    It 'must-flag: a suite writing the environment that its step runs in parallel' {
        $found = @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths $script:folderPattern))
        $found.Category | Should -Be @($script:pesterParallelCategory)
        $found.Disposition | Should -Be @($script:pesterParallelDisposition)
        $found.Line | Should -Be @($script:writing.Count)
    }
    It 'control: the same suite run by a step whose files run one at a time' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths $script:folderPattern -Parallel $false)) | Should -BeNullOrEmpty
    }
    It 'control: a suite no Pester step runs' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture)) | Should -BeNullOrEmpty
    }
    It 'control: a suite a ! pattern takes out of its parallel step' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths @($script:folderPattern, "$($script:pesterExcludeMark)$($script:suite)"))) | Should -BeNullOrEmpty
    }
    It 'must-flag: a suite one parallel step runs, though a sequential step runs it too' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @((Get-PesterStepFixture -Paths $script:folderPattern -Parallel $false), (Get-PesterStepFixture -Paths $script:folderPattern))).Category | Should -Be @($script:pesterParallelCategory)
    }
    It 'control: a suite that writes no process state' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines "`$$(Get-Word) = $(Get-Number)" -Steps @(Get-PesterStepFixture -Paths $script:folderPattern)) | Should -BeNullOrEmpty
    }
}
