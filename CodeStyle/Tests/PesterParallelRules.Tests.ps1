BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Number { Get-GeneratedNumber }
    function Get-WriteCount([string[]]$Lines) { @(Get-PesterStateWriteLine -Lines $Lines).Count }
    function Get-LineNumber([string[]]$Lines, [string]$Line) { [array]::IndexOf($Lines, $Line) + 1 }
    function Get-EnvPath([string]$Drive = $script:pesterEnvDrive) { "$Drive$($script:pesterDriveSeparator)$(Get-Name)" }
    function Get-EnvReference { "`$$(Get-EnvPath)" }
    function Get-EnvWrite { "$(Get-EnvReference) = $(Get-Number)" }
    function Get-LocationWrite { "$(Get-Random -InputObject $script:pesterLocationCommands) `$$(Get-Word)" }
    function Get-ItemCommand { Get-Random -InputObject $script:pesterItemCommands }
    function Get-PesterStepFixture([string[]]$Paths = @("$(Get-Name)/*"), [bool]$Parallel = $true) {
        [pscustomobject]@{ Name = (Get-Name); Paths = $Paths; Parallel = $Parallel }
    }
}

Describe 'Get-PesterStateWriteLine' {
    It 'must-flag: an environment variable assigned directly' {
        Get-WriteCount -Lines (Get-EnvWrite) | Should -Be 1
    }
    It 'must-flag: an environment variable assigned through a cast' {
        Get-WriteCount -Lines "[$(Get-Word)]$(Get-EnvWrite)" | Should -Be 1
    }
    It 'must-flag: an Environment write on the short type name' {
        Get-WriteCount -Lines "[$($script:pesterEnvironmentType)]::$(Get-Random -InputObject $script:pesterEnvironmentWrites)('$(Get-Name)', `$$(Get-Word))" | Should -Be 1
    }
    It 'must-flag: an Environment write on the full type name' {
        Get-WriteCount -Lines "[$($script:pesterSystemNamespace)$($script:pesterEnvironmentType)]::$(Get-Random -InputObject $script:pesterEnvironmentWrites)('$(Get-Name)', `$$(Get-Word))" | Should -Be 1
    }
    It 'must-flag: the current directory set through Directory' {
        Get-WriteCount -Lines "[$(Get-Random -InputObject $script:pesterDirectoryTypes)]::$($script:pesterDirectoryWrite)(`$$(Get-Word))" | Should -Be 1
    }
    It 'must-flag: a location command' {
        Get-WriteCount -Lines (Get-LocationWrite) | Should -Be 1
    }
    It 'must-flag: an item command on the env drive named in lower case' {
        $line = @"
$(Get-ItemCommand) -Path $(Get-EnvPath)
"@
        Get-WriteCount -Lines $line | Should -Be 1
    }
    It 'must-flag: an item command on the env drive named in upper case' {
        Get-WriteCount -Lines "$(Get-ItemCommand) $(Get-EnvPath -Drive $script:pesterEnvDrive.ToUpperInvariant())" | Should -Be 1
    }
    It 'control: an environment variable read' {
        Get-WriteCount -Lines "`$$(Get-Word) = $(Get-EnvReference)" | Should -Be 0
    }
    It 'control: another member of Environment' {
        Get-WriteCount -Lines "[$($script:pesterEnvironmentType)]::$(Get-Name)('$(Get-Name)')" | Should -Be 0
    }
    It 'control: a variable of another drive assigned' {
        Get-WriteCount -Lines "`$$(Get-Word):$(Get-Word) = $(Get-Number)" | Should -Be 0
    }
    It 'control: an item command on a path that only opens with the drive name' {
        $line = @"
$(Get-ItemCommand) -Path $($script:pesterEnvDrive)$(Get-Word)
"@
        Get-WriteCount -Lines $line | Should -Be 0
    }
    It 'control: an env assignment inside a string' {
        Get-WriteCount -Lines "`$$(Get-Word) = '$(Get-EnvWrite)'" | Should -Be 0
    }
    It 'control: an env assignment in a comment' {
        Get-WriteCount -Lines "<# $(Get-EnvWrite) #>" | Should -Be 0
    }
    It 'control: another command' {
        Get-WriteCount -Lines "$(Get-Name)-$(Get-Name) `$$(Get-Word)" | Should -Be 0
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
        $steps.Count | Should -Be 1
        $steps[0].Paths | Should -Be $paths
        $steps[0].Parallel | Should -BeTrue
    }
    It 'must-read: a Pester step whose Parallel is false runs its files one at a time' {
        @(Get-PesterParallelStep @{ Steps = @(@{ Name = (Get-Name); $script:pesterStepKey = @{ $script:pesterPathsKey = @("$(Get-Name)/*"); $script:pesterParallelKey = $false } }) })[0].Parallel | Should -BeFalse
    }
    It 'control: a manifest with no Pester step names none' {
        @(Get-PesterParallelStep @{ Steps = @(@{ Name = (Get-Name); Run = @((Get-Word), (Get-Word)) }) }).Count | Should -Be 0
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
        $found.Line | Should -Be @(1)
    }
    It 'control: the same suite run by a step whose files run one at a time' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths $script:folderPattern -Parallel $false)).Count | Should -Be 0
    }
    It 'control: a suite no Pester step runs' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture)).Count | Should -Be 0
    }
    It 'control: a suite a ! pattern takes out of its parallel step' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths @($script:folderPattern, "$($script:pesterExcludeMark)$($script:suite)"))).Count | Should -Be 0
    }
    It 'must-flag: a suite one parallel step runs, though a sequential step runs it too' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines $script:writing -Steps @((Get-PesterStepFixture -Paths $script:folderPattern -Parallel $false), (Get-PesterStepFixture -Paths $script:folderPattern))).Count | Should -Be 1
    }
    It 'control: a suite that writes no process state' {
        @(Get-PesterParallelFinding -Suite $script:suite -Lines "`$$(Get-Word) = $(Get-Number)" -Steps @(Get-PesterStepFixture -Paths $script:folderPattern)).Count | Should -Be 0
    }
}
