#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateIsolation.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateCommandLookupAction { throw [InvalidOperationException]::new() }
    Mock Set-GateCommandLookupAction { throw [InvalidOperationException]::new() } -RemoveParameterType Action
    Mock New-GateCommandLookupDispatch { throw [InvalidOperationException]::new() }
    Mock Import-GateModule { throw [InvalidOperationException]::new() }
    Mock Invoke-GatePester { throw [InvalidOperationException]::new() }
    Mock Get-GateFolder { throw [InvalidOperationException]::new() }
    Mock Set-GateFolder { throw [InvalidOperationException]::new() }
    Mock Get-GateImportedModule { throw [InvalidOperationException]::new() }
    Mock New-GatePesterContainer { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { "$(Get-UppercaseToken)-$(Get-UppercaseToken)" }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function ConvertTo-FakeModule([string]$Name, [string]$Base) { [pscustomobject]@{ Name = $Name; ModuleBase = $Base } }
    function ConvertTo-FakeCommand([string]$Type, [string]$Name = (Get-Name), $Module = $null, $Resolved = $null) {
        [pscustomobject]@{ CommandType = $Type; Name = $Name; Module = $Module; ResolvedCommand = $Resolved }
    }
    function ConvertTo-FakeLookup($Command) { [pscustomobject]@{ Command = $Command; CommandScriptBlock = $null } }
    function ConvertTo-FakeScript([string]$Path, [string]$Contents) {
        [pscustomobject]@{ CommandType = $script:isolationScriptType; Path = $Path; ScriptContents = $Contents }
    }
    $script:functionType = Get-First $script:isolationFunctionTypes
    $script:testFolder = Split-Path -Parent $PSCommandPath
}

Describe 'Get-GateIsolationState' {
    It 'must-root: the full path it is given, ending in one separator' {
        $root = Get-Folder
        (Get-GateIsolationState -RepoRoot "$root$([IO.Path]::DirectorySeparatorChar)").Root | Should -BeExactly "$root$([IO.Path]::DirectorySeparatorChar)"
    }
    It 'control: a fresh state for each run, with nothing judged, held or refused' {
        $state = Get-GateIsolationState -RepoRoot (Get-Folder)
        @($state.Judged.Keys) | Should -BeNullOrEmpty
        @($state.Held.Keys) | Should -BeNullOrEmpty
        @($state.Refusals) | Should -BeNullOrEmpty
        $state.Busy | Should -BeFalse
    }
}

Describe 'Test-GateIsolationPath' {
    BeforeEach {
        $script:root = Get-Folder
        $script:state = Get-GateIsolationState -RepoRoot $script:root
    }
    It 'must-match: a file under the root' {
        Test-GateIsolationPath -Path (Join-Path $script:root (Get-Word)) -State $script:state | Should -BeTrue
    }
    It 'control: a folder beside the root whose name starts with the root''s' {
        Test-GateIsolationPath -Path (Join-Path "$($script:root)$(Get-Word)" (Get-Word)) -State $script:state | Should -BeFalse
    }
    It 'control: no path, as a lookup made from no file' {
        Test-GateIsolationPath -Path $null -State $script:state | Should -BeFalse
    }
}

Describe 'Test-GateIsolationCommand' {
    BeforeEach {
        $script:root = Get-Folder
        $script:state = Get-GateIsolationState -RepoRoot $script:root
    }
    It 'must-refuse: a native application' {
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $script:isolationApplicationType) -State $script:state | Should -BeTrue
    }
    It 'must-refuse: a cmdlet the pure command list does not name' {
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $script:isolationCmdletType) -State $script:state | Should -BeTrue
    }
    It 'control: a cmdlet the pure command list names (<_>)' -ForEach @($script:powerShellPureCommands) {
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $script:isolationCmdletType $_) -State $script:state | Should -BeFalse
    }
    It 'must-refuse: an alias that stands for a cmdlet the pure command list does not name' {
        $alias = ConvertTo-FakeCommand $script:isolationAliasType -Resolved (ConvertTo-FakeCommand $script:isolationCmdletType)
        Test-GateIsolationCommand -Command $alias -State $script:state | Should -BeTrue
    }
    It 'control: an alias that stands for a function of no module, as a Mock''s stand-in does' {
        $alias = ConvertTo-FakeCommand $script:isolationAliasType -Resolved (ConvertTo-FakeCommand $script:functionType)
        Test-GateIsolationCommand -Command $alias -State $script:state | Should -BeFalse
    }
    It 'must-refuse: a function of a module outside the repo that is not Pester (<_>)' -ForEach @($script:isolationFunctionTypes) {
        $module = ConvertTo-FakeModule -Name (Get-Name) -Base (Get-Folder)
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $_ -Module $module) -State $script:state | Should -BeTrue
    }
    It 'control: a function of Pester' {
        $module = ConvertTo-FakeModule -Name $script:pesterModule -Base (Get-Folder)
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $script:functionType -Module $module) -State $script:state | Should -BeFalse
    }
    It 'control: a function of a module under the repo root' {
        $module = ConvertTo-FakeModule -Name (Get-Name) -Base (Join-Path $script:root (Get-Word))
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $script:functionType -Module $module) -State $script:state | Should -BeFalse
    }
    It 'control: a function of no module, as a dot-sourced one' {
        Test-GateIsolationCommand -Command (ConvertTo-FakeCommand $script:functionType) -State $script:state | Should -BeFalse
    }
}

Describe 'Use-GateIsolationHold' {
    BeforeEach {
        $script:state = Get-GateIsolationState -RepoRoot (Get-Folder)
        $script:path = Get-Folder
        $script:contents = Get-Word
        $script:first = ConvertTo-FakeLookup (ConvertTo-FakeScript $script:path $script:contents)
        Use-GateIsolationHold -Lookup $script:first -State $script:state
    }
    It 'must-hold: a script looked up again with the same text runs the script its first lookup found' {
        $held = $script:first.Command
        $again = ConvertTo-FakeLookup (ConvertTo-FakeScript $script:path $script:contents)
        Use-GateIsolationHold -Lookup $again -State $script:state
        [object]::ReferenceEquals($again.Command, $held) | Should -BeTrue
    }
    It 'must-scope: a held script still runs as a script, in a script scope of its own, never as a block' {
        $again = ConvertTo-FakeLookup (ConvertTo-FakeScript $script:path $script:contents)
        Use-GateIsolationHold -Lookup $again -State $script:state
        $again.CommandScriptBlock | Should -BeNullOrEmpty
    }
    It 'must-refresh: a script whose text changed since it was held runs as its own new script' {
        $file = ConvertTo-FakeScript $script:path (Get-Word)
        $changed = ConvertTo-FakeLookup $file
        Use-GateIsolationHold -Lookup $changed -State $script:state
        [object]::ReferenceEquals($changed.Command, $file) | Should -BeTrue
    }
    It 'control: another script with the same text runs as itself' {
        $file = ConvertTo-FakeScript (Get-Folder) $script:contents
        $other = ConvertTo-FakeLookup $file
        Use-GateIsolationHold -Lookup $other -State $script:state
        [object]::ReferenceEquals($other.Command, $file) | Should -BeTrue
    }
}

Describe 'Get-GateIsolationAction' {
    BeforeEach {
        $script:name = Get-Name
        $script:lookup = ConvertTo-FakeLookup (ConvertTo-FakeCommand $script:isolationCmdletType $script:name)
        $script:state = Get-GateIsolationState -RepoRoot $script:testFolder
        $script:action = Get-GateIsolationAction -State $script:state
    }
    It 'must-divert: an unlisted cmdlet looked up from a file under the root throws in its place, naming it' {
        & $script:action $script:name $script:lookup
        { & $script:lookup.CommandScriptBlock } | Should -Throw "*'$($script:name)'*"
        $script:state.Refusals | Should -BeLike "*'$($script:name)'*"
    }
    It 'control: the same cmdlet looked up from a file outside the root runs' {
        $outside = Get-GateIsolationState -RepoRoot (Get-Folder)
        $outsideAction = Get-GateIsolationAction -State $outside
        & $outsideAction $script:name $script:lookup
        $script:lookup.CommandScriptBlock | Should -BeNullOrEmpty
        $outside.Refusals | Should -BeNullOrEmpty
    }
    It 'must-divert: a command judged refusable again on its next lookup' {
        & $script:action $script:name $script:lookup
        $script:lookup.CommandScriptBlock = $null
        & $script:action $script:name $script:lookup
        { & $script:lookup.CommandScriptBlock } | Should -Throw "*'$($script:name)'*"
    }
    It 'control: a command already judged runnable is not judged again' {
        $script:state.Judged[$script:lookup.Command] = $false
        & $script:action $script:name $script:lookup
        $script:lookup.CommandScriptBlock | Should -BeNullOrEmpty
        $script:state.Refusals | Should -BeNullOrEmpty
    }
    It 'must-fail-closed: a judgment that throws is a refusal naming the command' {
        $script:state.Judge = { throw [InvalidOperationException]::new() }
        & $script:action $script:name $script:lookup
        $script:state.Refusals | Should -BeLike "*'$($script:name)'*"
        $script:state.Busy | Should -BeFalse
    }
    It 'must-hold: a script file a test loads runs as the script held for the run, and is never judged' {
        $file = ConvertTo-FakeScript (Get-Folder) (Get-Word)
        $lookup = ConvertTo-FakeLookup $file
        & $script:action $script:name $lookup
        [object]::ReferenceEquals($script:state.Held[$file.Path].Command, $file) | Should -BeTrue
        $lookup.CommandScriptBlock | Should -BeNullOrEmpty
        $script:state.Judged.ContainsKey($lookup.Command) | Should -BeFalse
        $script:state.Refusals | Should -BeNullOrEmpty
    }
    It 'must-fail-closed: a hold that throws is a refusal naming the script' {
        $script:state.Hold = { throw [InvalidOperationException]::new() }
        & $script:action $script:name (ConvertTo-FakeLookup (ConvertTo-FakeScript (Get-Folder) (Get-Word)))
        $script:state.Refusals | Should -BeLike "*'$($script:name)'*"
        $script:state.Busy | Should -BeFalse
    }
    It 'control: a lookup made while the action itself runs is left alone' {
        $script:state.Busy = $true
        & $script:action $script:name $script:lookup
        $script:lookup.CommandScriptBlock | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateIsolated' {
    BeforeAll {
        Mock Get-GateCommandLookupAction { $script:previous }
        Mock Set-GateCommandLookupAction { $script:actions.Add($Action) }
        Mock New-GateCommandLookupDispatch { $script:dispatched.Add([pscustomobject]@{ Judged = $Judged; Action = $Action }); $script:compiled }
    }
    BeforeEach {
        $script:actions = [Collections.Generic.List[object]]::new()
        $script:dispatched = [Collections.Generic.List[object]]::new()
        $script:previous = Get-Word
        $script:compiled = Get-Word
        $script:name = Get-Name
        $script:lookup = ConvertTo-FakeLookup (ConvertTo-FakeCommand $script:isolationCmdletType $script:name)
    }
    It 'must-install: the compiled front around the body, then the action it found, and returns what the body returned' {
        $value = Get-Word
        $result = Invoke-GateIsolated -RepoRoot (Get-Folder) -Body { $value }
        $result.Value | Should -Be $value
        $installed, $restored = $script:actions
        $installed | Should -Be $script:compiled
        $restored | Should -Be $script:previous
    }
    It 'must-dispatch: through the compiled front, handed the commands the run''s action judges' {
        $null = Invoke-GateIsolated -RepoRoot $script:testFolder -Body {
            $handed = Get-First $script:dispatched
            & $handed.Action $script:name $script:lookup
        }
        @($script:dispatched).Count | Should -Be @($script:lookup).Count
        (Get-First $script:dispatched).Judged.ContainsKey($script:lookup.Command) | Should -BeTrue
    }
    It 'must-restore: the action it found, when the body throws' {
        { Invoke-GateIsolated -RepoRoot (Get-Folder) -Body { throw [InvalidOperationException]::new() } } | Should -Throw
        $null, $restored = $script:actions
        $restored | Should -Be $script:previous
    }
    It 'must-report: each refused call once, judged against the root it is given' {
        $result = Invoke-GateIsolated -RepoRoot $script:testFolder -Body {
            $handed = Get-First $script:dispatched
            & $handed.Action $script:name $script:lookup
            & $handed.Action $script:name $script:lookup
        }
        @($result.Refusals).Count | Should -Be @($script:name).Count
        $result.Refusals | Should -BeLike "*'$($script:name)'*"
    }
    It 'control: a refusal of an earlier run is not reported again' {
        $null = Invoke-GateIsolated -RepoRoot $script:testFolder -Body {
            $handed = Get-First $script:dispatched
            & $handed.Action $script:name $script:lookup
        }
        $script:dispatched.Clear()
        (Invoke-GateIsolated -RepoRoot $script:testFolder -Body { }).Refusals | Should -BeNullOrEmpty
    }
}

Describe 'Add-GateIsolationVerdict' {
    BeforeEach {
        $script:label = Get-Name
        $script:result = ConvertTo-GatePesterResult -ExitCode $script:commandSucceeded -Lines @(Get-Word)
    }
    It 'control: a run with no refusal keeps its result' {
        Add-GateIsolationVerdict -Result $script:result -Refusals @() -Label $script:label | Should -Be $script:result
    }
    It 'must-fail: a refused call fails the run, naming the call and then the count' {
        $call = Get-Word
        $refused = @($call)
        $verdict = Add-GateIsolationVerdict -Result $script:result -Refusals $refused -Label $script:label
        $verdict.ExitCode | Should -Be $script:commandFailed
        $verdict.Lines | Should -Be (@($script:result.Lines) + @($script:pesterFailMark + $call) + @($script:isolationFailedLine -f $script:label, $refused.Count))
    }
}
