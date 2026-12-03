#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateLanding.ps1')
    function Write-Landing([string]$Verdict = 'LANDED', $LandedAtMs = 2000) {
        $script:gateLandingFile = 'C:\w\records\App.PC.last.json'
        $script:landingText = @{ verdict = $Verdict; landedAtMs = $LandedAtMs; head = 'abcdef0123456789' } | ConvertTo-Json
    }
}

Describe 'Get-GateSupersedingLanding' {
    BeforeEach {
        $script:gateStartedAtMs = 1000
        Mock Test-LandingHoldsCheckout { $true }
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq $script:gateLandingFile }
        Mock Test-GateFile { $false }
        Mock Read-GateFileText { $script:landingText } -ParameterFilter { $Path -eq $script:gateLandingFile }
    }

    It 'returns a landing written after this gate started' {
        Write-Landing
        (Get-GateSupersedingLanding)['head'] | Should -Be 'abcdef0123456789'
    }
    It 'must-not-supersede: ignores a landing that does not hold the tree this gate checks' {
        Mock Test-LandingHoldsCheckout { $false }
        Write-Landing
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'ignores a landing from before this gate started' {
        Write-Landing -LandedAtMs 999
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'ignores a record that is not a landing' {
        Write-Landing -Verdict 'PASSED'
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'ignores a landing with no numeric time' {
        Write-Landing -LandedAtMs 'soon'
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'ignores a file that is not JSON' {
        Write-Landing
        $script:landingText = 'not json'
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'reads nothing before the gate has a start time' {
        Write-Landing
        $script:gateStartedAtMs = $null
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
}

Describe 'Test-LandingHoldsCheckout' {
    BeforeEach {
        $script:gateLeftoverPattern = '^StrykerOutput/'
        $script:status = @()
        $script:ancestorExit = 0
        $script:statusExit = 0
        Mock Invoke-GateGit { throw "unexpected git $($Arguments -join ' ')" }
        Mock Invoke-GateGit { [pscustomobject]@{ ExitCode = $script:statusExit; Output = [string[]]$script:status } } -ParameterFilter { $Arguments[0] -eq 'status' }
        Mock Invoke-GateGit { [pscustomobject]@{ ExitCode = $script:ancestorExit; Output = [string[]]@() } } -ParameterFilter { $Arguments[0] -eq 'merge-base' -and $Arguments[-1] -eq 'abcdef0123456789' }
    }

    It 'must-not-supersede: a worktree holding its own uncommitted change whose HEAD the landing contains' {
        $script:status = @(' M src/GateSlot.ps1')
        Test-LandingHoldsCheckout -RepoPath $TestDrive -Head 'abcdef0123456789' | Should -BeFalse
    }
    It 'control: a clean checkout whose HEAD the landing contains is held by it' {
        Test-LandingHoldsCheckout -RepoPath $TestDrive -Head 'abcdef0123456789' | Should -BeTrue
    }
    It 'counts the gate''s own leftovers as clean' {
        $script:status = @('?? StrykerOutput/report.html')
        Test-LandingHoldsCheckout -RepoPath $TestDrive -Head 'abcdef0123456789' | Should -BeTrue
    }
    It 'must-not-supersede: a clean checkout whose HEAD the landing does not contain' {
        $script:ancestorExit = 1
        Test-LandingHoldsCheckout -RepoPath $TestDrive -Head 'abcdef0123456789' | Should -BeFalse
    }
    It 'must-not-supersede: git status failing' {
        $script:statusExit = 128
        Test-LandingHoldsCheckout -RepoPath $TestDrive -Head 'abcdef0123456789' | Should -BeFalse
    }
    It 'must-not-supersede: no checkout path or no landed head' {
        Test-LandingHoldsCheckout -RepoPath '' -Head 'abcdef0123456789' | Should -BeFalse
        Test-LandingHoldsCheckout -RepoPath $TestDrive -Head '' | Should -BeFalse
    }
}

Describe 'Stop-SupersededGate' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
        function Save-GateRun([string]$verdict) { }
        function Exit-GateSlot($Slot) { }
        function Exit-GateRun([int]$Code) { }
    }
    BeforeEach {
        $script:gateRepoName = 'App'
        $script:gateDeclaredSteps = @('First step', 'Second step', 'Third step')
        $script:gateReportedSteps = @('First step')
        $script:gateSlot = 'held slot'
        $script:gateLandingFile = 'C:\w\records\App.PC.last.json'
        $script:gateRecordFile = 'C:\w\records\wt\App.PC.last.json'
        Mock Add-GateRunRow { }
        Mock Publish-GateRow { }
        Mock Publish-GateLine { }
        Mock Save-GateRun { }
        Mock Exit-GateSlot { }
        Mock Exit-GateRun { }
    }
    It 'must-release: a superseded gate marks each unreported step NOT REACHED, saves SUPERSEDED, frees the slot and ends 1' {
        Stop-SupersededGate @{ head = 'abcdef0123456789' }
        Should -Invoke Add-GateRunRow -Times 2 -Exactly -ParameterFilter { $verdict -eq 'NOT REACHED' -and $name -in 'Second step', 'Third step' -and $detail -like '*landed abcdef012345 on main*' }
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'SUPERSEDED' }
        Should -Invoke Exit-GateSlot -Times 1 -Exactly -ParameterFilter { $Slot -eq 'held slot' }
        Should -Invoke Exit-GateRun -Times 1 -Exactly -ParameterFilter { $Code -eq 1 }
        $script:gateSlot | Should -BeNullOrEmpty
    }
    It 'must-keep: a superseded gate whose record is the landing saves nothing over it' {
        $script:gateRecordFile = $script:gateLandingFile
        Stop-SupersededGate @{ head = 'abcdef0123456789' }
        Should -Invoke Save-GateRun -Times 0
    }
}

Describe 'Test-GateRecordIsLanding' {
    It 'is true when the record and the landing file are one path, case aside' {
        $script:gateLandingFile = 'C:\Records\App.PC.last.json'
        $script:gateRecordFile = 'c:\records\app.pc.last.json'
        Test-GateRecordIsLanding | Should -BeTrue
    }
    It 'is false for two different files' {
        $script:gateLandingFile = 'C:\Records\App.PC.last.json'
        $script:gateRecordFile = 'C:\Records\wt\App.PC.last.json'
        Test-GateRecordIsLanding | Should -BeFalse
    }
    It 'is false with no landing file' {
        $script:gateLandingFile = $null
        Test-GateRecordIsLanding | Should -BeFalse
    }
}
