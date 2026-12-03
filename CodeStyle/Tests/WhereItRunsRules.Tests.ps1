BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\WhereItRunsRules.ps1')
}

Describe 'Get-FolderDepth' {
    It 'counts each folder of a backslash path' {
        Get-FolderDepth -RelativeFolder 'a\b\c' | Should -Be 3
    }
    It 'counts each folder of a forward-slash path' {
        Get-FolderDepth -RelativeFolder 'a/b' | Should -Be 2
    }
    It 'control: the repo root itself is no depth' {
        Get-FolderDepth -RelativeFolder '.' | Should -Be 0
    }
}

Describe 'Get-RepoClimbFinding' {
    It 'must-fire: a PowerShell path two folders up from one folder deep' {
        $Extension = '.ps1'
        $Line = '$hooks = Join-Path $PSScriptRoot ''..\..\Other\Hooks'''
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Category | Should -Be @('path-leaves-the-repo')
    }
    It 'must-fire: a Split-Path chain past the repo root' {
        $Extension = '.ps1'
        $Line = '$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Category | Should -Be @('path-leaves-the-repo')
    }
    It 'must-fire: a Python dirname chain past the repo root' {
        $Extension = '.py'
        $Line = 'ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Category | Should -Be @('path-leaves-the-repo')
    }
    It 'must-fire: a pathlib parents index past the repo root' {
        $Extension = '.py'
        $Line = 'ROOT = Path(__file__).resolve().parents[2]'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Category | Should -Be @('path-leaves-the-repo')
    }
    It 'must-fire: a sys.path entry into a sibling folder' {
        $Extension = '.py'
        $Line = 'sys.path.insert(0, os.path.join(os.path.dirname(__file__), ''..'', ''..'', ''Other''))'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Category | Should -Be @('path-leaves-the-repo')
    }
    It 'must-fire: a TypeScript path past the repo root' {
        $Extension = '.ts'
        $Line = 'const other = path.resolve(__dirname, ''../../other'');'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Category | Should -Be @('path-leaves-the-repo')
    }
    It 'control: a PowerShell path up to the repo root' {
        $Extension = '.ps1'
        $Line = '$manifest = Join-Path $PSScriptRoot ''..\gate.steps.psd1'''
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a Python dirname chain up to the repo root' {
        $Extension = '.py'
        $Line = 'ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a pathlib parent up to the repo root' {
        $Extension = '.py'
        $Line = 'ROOT = Path(__file__).parent.parent'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a Split-Path of a variable the caller set' {
        $Extension = '.ps1'
        $Line = '& (Join-Path (Split-Path -Parent $env:GATE_LIBRARY) ''Invoke-RepoGate.ps1'') -RepoPath $PSScriptRoot'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a parent step not anchored on the script''s own location' {
        $Extension = '.ps1'
        $Line = '$sibling = Join-Path $Root ''..\..\Other'''
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a comment line naming a climb' {
        $Extension = '.ps1'
        $Line = '# Join-Path $PSScriptRoot ''..\..\Other'''
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a C# file, which has no script-location anchor' {
        $Extension = '.cs'
        $Line = 'var other = Path.Combine(AppContext.BaseDirectory, "..", "..", "..");'
        @(Get-RepoClimbFinding -Lines @($Line) -Depth 1 -Extension $Extension).Count | Should -Be 0
    }
    It 'must-fire: a file at the repo root climbing one folder, on its own line' {
        @(Get-RepoClimbFinding -Lines @('param()', '$other = Join-Path $PSScriptRoot ''..\Other''') -Depth 0 -Extension '.ps1').Line | Should -Be @(2)
    }
}

Describe 'Get-MachineBranchFinding' {
    It 'must-fire: a PowerShell comparison of the machine name' {
        $Extension = '.ps1'
        $Line = 'if ($env:COMPUTERNAME -eq $server) { }'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Category | Should -Be @('branches-on-the-machine')
    }
    It 'must-fire: a PowerShell switch on the account name' {
        $Extension = '.ps1'
        $Line = 'switch ($env:USERNAME) {'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Category | Should -Be @('branches-on-the-machine')
    }
    It 'must-fire: a Python comparison of the host name' {
        $Extension = '.py'
        $Line = 'if socket.gethostname() == MASTER_HOST:'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Category | Should -Be @('branches-on-the-machine')
    }
    It 'must-fire: a Python membership test of the account name' {
        $Extension = '.py'
        $Line = 'if os.environ["USERNAME"] in (TRIAGE, OPERATOR):'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Category | Should -Be @('branches-on-the-machine')
    }
    It 'must-fire: a C# comparison of the machine name' {
        $Extension = '.cs'
        $Line = 'if (Environment.MachineName.Equals(server, StringComparison.Ordinal))'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Category | Should -Be @('branches-on-the-machine')
    }
    It 'must-fire: a TypeScript comparison of the host name' {
        $Extension = '.ts'
        $Line = 'const onServer = os.hostname() === server;'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Category | Should -Be @('branches-on-the-machine')
    }
    It 'control: a PowerShell read of the machine name with no comparison' {
        $Extension = '.ps1'
        $Line = '$machine = $env:COMPUTERNAME'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a C# telemetry attribute carrying the machine name' {
        $Extension = '.cs'
        $Line = 'attributes["host.name"] = Environment.MachineName;'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a comparison of a value the caller passed' {
        $Extension = '.ps1'
        $Line = 'if ($ComputerName -eq $Target) { }'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Count | Should -Be 0
    }
    It 'control: a comment line naming the host' {
        $Extension = '.py'
        $Line = '# if socket.gethostname() == MASTER_HOST:'
        @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension).Count | Should -Be 0
    }
}
