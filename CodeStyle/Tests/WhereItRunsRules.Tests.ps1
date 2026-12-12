Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\WhereItRunsRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LineText.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\WhereItRunsRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LineText.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-FolderChain([string]$Separator) {
        $folders = @([string[]]::new((Get-GeneratedCount)) | ForEach-Object { Get-Word })
        [pscustomobject]@{ Count = $folders.Count; Path = ($folders -join $Separator) }
    }
    $script:noFolders = @()
    $script:oneFolderDeep = Get-FolderDepth -RelativeFolder (Get-Word)
    function Get-MachineVariable { Get-First $script:machineVariables }
    function Get-Climb([string]$Line, [string]$Extension) { @(Get-RepoClimbFinding -Lines @($Line) -Depth $script:oneFolderDeep -Extension $Extension) }
    function Get-Branch([string]$Line, [string]$Extension) { @(Get-MachineBranchFinding -Lines @($Line) -Extension $Extension) }
}

Describe 'Get-FolderDepth' {
    It 'counts each folder of a backslash path' {
        $folders = Get-FolderChain -Separator '\'
        Get-FolderDepth -RelativeFolder $folders.Path | Should -Be $folders.Count
    }
    It 'counts each folder of a forward-slash path' {
        $folders = Get-FolderChain -Separator '/'
        Get-FolderDepth -RelativeFolder $folders.Path | Should -Be $folders.Count
    }
    It 'control: the repo root itself is no depth' {
        Get-FolderDepth -RelativeFolder '.' | Should -Be $script:noFolders.Count
    }
}

Describe 'Get-RepoClimbFinding' {
    It 'must-fire: a PowerShell path two folders up from one folder deep' {
        (Get-Climb -Extension $script:powerShellScriptExtension -Line @"
`$$(Get-Word) = Join-Path `$PSScriptRoot '..\..\$(Get-Name)\$(Get-Name)'
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'must-fire: a Split-Path chain past the repo root' {
        (Get-Climb -Extension $script:powerShellScriptExtension -Line @"
`$$(Get-Word) = Split-Path -Parent (Split-Path -Parent `$PSScriptRoot)
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'must-fire: a Python dirname chain past the repo root' {
        (Get-Climb -Extension $script:pythonModuleExtension -Line @"
$(Get-Name) = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'must-fire: a pathlib parents index past the repo root' {
        (Get-Climb -Extension $script:pythonModuleExtension -Line @"
$(Get-Name) = Path(__file__).resolve().parents[$($script:oneFolderDeep + (Get-GeneratedNumber))]
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'must-fire: a sys.path entry into a sibling folder' {
        (Get-Climb -Extension $script:pythonModuleExtension -Line @"
sys.path.insert($(Get-GeneratedNumber), os.path.join(os.path.dirname(__file__), '..', '..', '$(Get-Name)'))
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'must-fire: a TypeScript path past the repo root' {
        (Get-Climb -Extension $script:typeScriptExtension -Line @"
const $(Get-Word) = path.resolve(__dirname, '../../$(Get-Word)');
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'control: a PowerShell path up to the repo root' {
        Get-Climb -Extension $script:powerShellScriptExtension -Line @"
`$$(Get-Word) = Join-Path `$PSScriptRoot '..\$(Get-Word).$(Get-Word)'
"@ | Should -BeNullOrEmpty
    }
    It 'control: a Python dirname chain up to the repo root' {
        Get-Climb -Extension $script:pythonModuleExtension -Line @"
$(Get-Name) = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
"@ | Should -BeNullOrEmpty
    }
    It 'control: a pathlib parent up to the repo root' {
        Get-Climb -Extension $script:pythonModuleExtension -Line @"
$(Get-Name) = Path(__file__).parent.parent
"@ | Should -BeNullOrEmpty
    }
    It 'control: a Split-Path of a variable the caller set' {
        Get-Climb -Extension $script:powerShellScriptExtension -Line @"
& (Join-Path (Split-Path -Parent `$env:$(Get-Name)) '$(Get-Name)$($script:powerShellScriptExtension)') -$(Get-Name) `$PSScriptRoot
"@ | Should -BeNullOrEmpty
    }
    It 'control: a parent step not anchored on the script''s own location' {
        Get-Climb -Extension $script:powerShellScriptExtension -Line @"
`$$(Get-Word) = Join-Path `$$(Get-Name) '..\..\$(Get-Name)'
"@ | Should -BeNullOrEmpty
    }
    It 'control: a comment line naming a climb' {
        Get-Climb -Extension $script:powerShellScriptExtension -Line @"
$($script:hashCommentMark) Join-Path `$PSScriptRoot '..\..\$(Get-Name)'
"@ | Should -BeNullOrEmpty
    }
    It 'control: a C# file, which has no script-location anchor' {
        Get-Climb -Extension $script:csharpSourceExtension -Line @"
var $(Get-Word) = Path.Combine(AppContext.BaseDirectory, "..", "..", "..");
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a file at the repo root climbing one folder, on its own line' {
        $climb = @"
`$$(Get-Word) = Join-Path `$PSScriptRoot '..\$(Get-Name)'
"@
        $lines = @("`$$(Get-Word) = $(Get-GeneratedNumber)", $climb)
        @(Get-RepoClimbFinding -Lines $lines -Depth $script:noFolders.Count -Extension $script:powerShellScriptExtension).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a shell dirname chain past the repo root' {
        (Get-Climb -Extension $script:shellExtension -Line @"
$(Get-Word)="`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "$($script:shellScriptPath)")")")"
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'must-fire: a dirname chain over BASH_SOURCE' {
        (Get-Climb -Extension $script:shellExtension -Line @"
$(Get-Word)="`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "`${BASH_SOURCE[$(Get-GeneratedNumber)]}")")")"
"@).Category | Should -Be @($script:repoClimbCategory)
    }
    It 'control: a shell dirname chain inside the repo' {
        Get-Climb -Extension $script:shellExtension -Line @"
$(Get-Word)="`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "$($script:shellScriptPath)")")"
"@ | Should -BeNullOrEmpty
    }
    It 'control: a commented shell climb' {
        Get-Climb -Extension $script:shellExtension -Line @"
$($script:hashCommentMark) $(Get-Word)="`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "`$($($script:shellDirectoryCommand) "$($script:shellScriptPath)")")")"
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-MachineBranchFinding' {
    It 'must-fire: a PowerShell comparison of the machine name' {
        (Get-Branch -Extension $script:powerShellScriptExtension -Line @"
if (`$env:$(Get-MachineVariable) -eq `$$(Get-Word)) { }
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a PowerShell switch on the account name' {
        (Get-Branch -Extension $script:powerShellScriptExtension -Line @"
switch (`$env:$(Get-MachineVariable)) {
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a Python comparison of the host name' {
        (Get-Branch -Extension $script:pythonModuleExtension -Line @"
if socket.gethostname() == $(Get-Name):
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a Python membership test of the account name' {
        (Get-Branch -Extension $script:pythonModuleExtension -Line @"
if os.environ["$(Get-MachineVariable)"] in ($(Get-Name), $(Get-Name)):
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a C# comparison of the machine name' {
        (Get-Branch -Extension $script:csharpSourceExtension -Line @"
if (Environment.MachineName.Equals($(Get-Word), StringComparison.Ordinal))
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a TypeScript comparison of the host name' {
        (Get-Branch -Extension $script:typeScriptExtension -Line @"
const $(Get-Word) = os.hostname() === $(Get-Word);
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'control: a PowerShell read of the machine name with no comparison' {
        Get-Branch -Extension $script:powerShellScriptExtension -Line @"
`$$(Get-Word) = `$env:$(Get-MachineVariable)
"@ | Should -BeNullOrEmpty
    }
    It 'control: a C# telemetry attribute carrying the machine name' {
        Get-Branch -Extension $script:csharpSourceExtension -Line @"
$(Get-Word)["$(Get-Word).$(Get-Word)"] = Environment.MachineName;
"@ | Should -BeNullOrEmpty
    }
    It 'control: a comparison of a value the caller passed' {
        Get-Branch -Extension $script:powerShellScriptExtension -Line @"
if (`$$(Get-Name) -eq `$$(Get-Name)) { }
"@ | Should -BeNullOrEmpty
    }
    It 'control: a comment line naming the host' {
        Get-Branch -Extension $script:pythonModuleExtension -Line @"
$($script:hashCommentMark) if socket.gethostname() == $(Get-Name):
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a shell test of a machine variable (<_>)' -ForEach @($script:shellMachineVariables) {
        (Get-Branch -Extension $script:shellExtension -Line @"
if [ "`$$($_)" = "$(Get-Name)" ]; then
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a shell case over a machine command (<_>)' -ForEach @($script:shellMachineCommands) {
        (Get-Branch -Extension $script:shellExtension -Line @"
case "`$($($_))" in
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'must-fire: a double-bracket inequality over a braced machine variable (<_>)' -ForEach @($script:shellMachineVariables) {
        (Get-Branch -Extension $script:shellExtension -Line @"
[[ `${$($_)} != $(Get-Name) ]] && $(Get-Word)
"@).Category | Should -Be @($script:machineBranchCategory)
    }
    It 'control: a lowercase shell variable of the same name' {
        Get-Branch -Extension $script:shellExtension -Line @"
if [ "`$$((Get-First $script:shellMachineVariables).ToLowerInvariant())" = "$(Get-Name)" ]; then
"@ | Should -BeNullOrEmpty
    }
    It 'control: a shell machine variable printed, never compared' {
        Get-Branch -Extension $script:shellExtension -Line @"
echo "`$$(Get-First $script:shellMachineVariables)"
"@ | Should -BeNullOrEmpty
    }
}
