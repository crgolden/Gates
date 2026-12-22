#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRun.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateIsolation.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
}

Describe 'Start-GateScriptJob and Receive-GateJob' {
    BeforeEach {
        $script:command, $script:prefix = (Get-UppercaseToken), (Get-LowercaseToken)
        $script:loader = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $script:loader -Value @"
function $($script:command)([string]`$Value) { '$($script:prefix)' + `$Value }
"@
    }
    It 'must-run: the command the loader defines, on a thread of its own, with the parameters handed it' {
        $value = Get-LowercaseToken
        Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{ Value = $value }) | Should -Be ($script:prefix + $value)
    }
    It 'control: the caller''s own session gains nothing the loader defines' {
        Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{}) | Should -Be $script:prefix
        Get-Command -Name $script:command -ErrorAction Ignore | Should -BeNullOrEmpty
    }
    It 'must-fail: a job whose command does not exist throws when it is received, never returning nothing' {
        { Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command (Get-UppercaseToken) -Parameters @{}) } | Should -Throw
    }
    It 'must-load: a job handed two loaders runs a command that calls a function from each' {
        $inner, $value = (Get-UppercaseToken), (Get-LowercaseToken)
        $second = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $second -Value @"
function $inner([string]`$Value) { $($script:command) -Value `$Value }
"@
        Receive-GateJob -Job (Start-GateScriptJob -Loader @($script:loader, $second) -Command $inner -Parameters @{ Value = $value }) | Should -Be ($script:prefix + $value)
    }
    It 'control: a job handed only the second loader cannot reach the first loader''s function' {
        $inner = Get-UppercaseToken
        $second = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $second -Value @"
function $inner([string]`$Value) { $($script:command) -Value `$Value }
"@
        { Receive-GateJob -Job (Start-GateScriptJob -Loader @($second) -Command $inner -Parameters @{ Value = (Get-LowercaseToken) }) } | Should -Throw
    }
    It 'must-relay: what the job''s command writes to the host, as information the caller''s capture holds' {
        $text = Get-LowercaseToken
        Set-Content -LiteralPath $script:loader -Value @"
function $($script:command) { Write-Host '$text' }
"@
        $relayed = @(Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{}) 6>&1)
        "$relayed" | Should -BeExactly $text
    }
    It 'must-relay: a warning written by a call a loaded file makes, naming that file' {
        $text, $writer = (Get-LowercaseToken), (Get-UppercaseToken)
        Set-Content -LiteralPath $script:loader -Value @"
function $writer { Write-Warning '$text' }
function $($script:command) { $writer }
"@
        $relayed = "$(Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{}) 3>&1)"
        $relayed | Should -BeLike "$text*"
        $relayed | Should -BeLike "*$([WildcardPattern]::Escape($script:loader))*"
    }
    It 'control: a warning written by the job''s own call, which no file makes, is relayed as its text alone' {
        $text = Get-LowercaseToken
        Set-Content -LiteralPath $script:loader -Value @"
function $($script:command) { Write-Warning '$text' }
"@
        "$(Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{}) 3>&1)" | Should -BeExactly $text
    }
    It 'must-enter: the caller''s folder, so a job taking a runspace readied elsewhere still runs where its caller stands' {
        $folder = Join-Path $TestDrive (Get-LowercaseToken)
        New-Item -ItemType Directory -Path $folder | Out-Null
        Set-Content -LiteralPath $script:loader -Value @"
function $($script:command) { (Get-Location).ProviderPath }
"@
        Push-Location -LiteralPath $folder
        try { $job = Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{} }
        finally { Pop-Location }
        Receive-GateJob -Job $job | Should -Be $folder
    }
    It 'must-warm: a job takes a runspace readied with the modules handed, already imported, and leaves none behind' {
        $pester = Get-Module -Name Pester
        Set-Content -LiteralPath $script:loader -Value @"
function $($script:command) { [string](Get-Module -Name '$($pester.Name)').Version }
"@
        (Get-GateWarmRunspaceQueue).IsEmpty | Should -BeTrue
        $before = Get-GateWarmRunspaceCount
        Add-GateWarmRunspace -Modules @([pscustomobject]@{ name = $pester.Name; version = [string]$pester.Version })
        Get-GateWarmRunspaceCount | Should -BeGreaterThan $before
        Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{}) | Should -Be ([string]$pester.Version)
        Get-GateWarmRunspaceCount | Should -Be $before
    }
    It 'control: with no runspace readied, a job''s runspace holds no module it did not import' {
        (Get-GateWarmRunspaceQueue).IsEmpty | Should -BeTrue
        Set-Content -LiteralPath $script:loader -Value @"
function $($script:command) { Get-Module -Name Pester }
"@
        Receive-GateJob -Job (Start-GateScriptJob -Loader $script:loader -Command $script:command -Parameters @{}) | Should -BeNullOrEmpty
    }
}

Describe 'the probe lint on a thread loaded with only its own modules' {
    BeforeAll {
        $library = Split-Path -Parent $PSScriptRoot
        . (Join-Path $library 'GatePaths.ps1')
        . (Join-Path $library 'GateFileIO.ps1')
        . (Join-Path $library 'GateFileWriteIO.ps1')
        . (Join-Path $library 'GateDependencies.ps1')
        . (Join-Path $library 'GateManifest.ps1')
        $script:lintLoaders = @($script:probeLintModules | ForEach-Object { Join-Path $library $_ })
        $script:analyzerVersion = [string]([Linq.Enumerable]::First([object[]]@(Get-GateDependency | Where-Object name -EQ $script:analyzerModule))).version
    }
    It 'must-find: an unapproved verb in the probed file comes back as the analyzer''s finding' {
        $file = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $file -Value @"
function $(Get-UppercaseToken)-$(Get-UppercaseToken) { }
"@
        Receive-GateJob -Job (Start-GateScriptJob -Loader $script:lintLoaders -Command $script:probeLintCommand -Parameters @{ file = $file; analyzerVersion = $script:analyzerVersion }) |
            Should -BeLike "*$file*"
    }
    It 'control: a file the analyzer finds nothing in comes back with no finding' {
        $file = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        Set-Content -LiteralPath $file -Value "'$(Get-LowercaseToken)'"
        Receive-GateJob -Job (Start-GateScriptJob -Loader $script:lintLoaders -Command $script:probeLintCommand -Parameters @{ file = $file; analyzerVersion = $script:analyzerVersion }) |
            Should -BeNullOrEmpty
    }
}

Describe 'New-GatePesterContainer' {
    It 'must-hold: a Pester container whose item is the block handed it, read from the file it was parsed under' {
        $path = Join-Path $TestDrive ((Get-LowercaseToken) + [IO.Path]::GetExtension($PSCommandPath))
        $block = Get-PesterProbeBlock -Text "`$$(Get-LowercaseToken) = '$(Get-LowercaseToken)'" -Path $path
        $container = New-GatePesterContainer -ScriptBlock $block
        @($container.Item, (Get-PesterContainerPath -Container $container)) | Should -Be @($block, $path)
    }
    It 'must-bind: the block handed Pester is bound to a session state, which Pester requires of a container block' {
        $block = Get-PesterProbeBlock -Text "`$$(Get-LowercaseToken) = '$(Get-LowercaseToken)'" -Path (Join-Path $TestDrive (Get-LowercaseToken))
        $null = New-GatePesterContainer -ScriptBlock $block
        $script:scriptBlockSessionState.GetValue($block) | Should -Not -BeNullOrEmpty
    }
    It 'control: a block parsed from text and never handed over is unbound' {
        $block = Get-PesterProbeBlock -Text "`$$(Get-LowercaseToken) = '$(Get-LowercaseToken)'" -Path (Join-Path $TestDrive (Get-LowercaseToken))
        $script:scriptBlockSessionState.GetValue($block) | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateImportedModule' {
    It 'must-list: a module this session imported, by its name' {
        (Get-GateImportedModule -Name $script:pesterModuleName).Name | Should -Be $script:pesterModuleName
    }
    It 'control: a module never imported is not listed' {
        Get-GateImportedModule -Name (Get-UppercaseToken) | Should -BeNullOrEmpty
    }
}

Describe 'Import-GateModule' {
    BeforeAll {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateDependencies.ps1')
    }
    It 'must-import: the module named, at the version required' {
        $name = Get-UppercaseToken
        $folder = New-Item -ItemType Directory -Path (Join-Path $TestDrive $name)
        $version = [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber))
        New-ModuleManifest -Path (Join-Path $folder.FullName ($script:moduleManifestFormat -f $name)) -ModuleVersion $version
        Import-GateModule -Name $folder.FullName -RequiredVersion $version
        (Get-Module -Name $name).Version | Should -Be $version
        Remove-Module -Name $name
    }
}

Describe 'Invoke-GateRunspaceRelay' {
    BeforeAll {
        $extension = [IO.Path]::GetExtension($PSCommandPath)
        $script:relayed = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
        Set-Content -LiteralPath $script:relayed -Value @'
param([string]$Out, [string]$Info, [string]$HostLine, [string]$Shell, [string]$ErrorScript, [string]$Err, [int]$Code)
Write-Output $Out
Write-Information $Info -InformationAction Continue
Write-Host $HostLine
& $Shell -NoProfile -File $ErrorScript $Err
exit $Code
'@
        $script:errorScript = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
        Set-Content -LiteralPath $script:errorScript -Value @'
param([string]$Line)
[Console]::Error.WriteLine($Line)
'@
        $script:module = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
        $script:loader = Join-Path $TestDrive ((Get-LowercaseToken) + $extension)
        Set-Content -LiteralPath $script:loader -Value @"
. '$script:module'
Write-Output (Get-FixtureText)
Write-Output (`$null -ne `$global:fixtureLoaded)
`$global:fixtureLoaded = `$true
"@
        function Get-Relayed([string]$Entry, [hashtable]$Parameters) {
            $writer = [IO.StringWriter]::new()
            $code = Invoke-GateRunspaceRelay -Entry $Entry -Parameters $Parameters -Writer $writer
            [pscustomobject]@{ Code = $code; Lines = @($writer.ToString() -split '\r?\n' | Where-Object { $_ } | ForEach-Object { (ConvertFrom-Json -InputObject $_).Trim() }) }
        }
    }
    It 'must-relay: the entry''s output, information, host and native error lines in order, one JSON text a line, and return its exit code' {
        $parameters = @{
            Out = Get-LowercaseToken; Info = Get-LowercaseToken; HostLine = Get-LowercaseToken; Shell = $script:childPowerShell; ErrorScript = $script:errorScript
            Err = Get-LowercaseToken; Code = Get-GeneratedCount
        }
        $relayed = Get-Relayed -Entry $script:relayed -Parameters $parameters
        $relayed.Lines | Should -Be @($parameters.Out, $parameters.Info, $parameters.HostLine, $parameters.Err)
        $relayed.Code | Should -Be $parameters.Code
    }
    It 'must-load: an edited file''s new code, and nothing an earlier run left, in each run''s own runspace' {
        $before, $after = (Get-LowercaseToken), (Get-LowercaseToken)
        Set-Content -LiteralPath $script:module -Value @"
function Get-FixtureText { '$before' }
"@
        $first = Get-Relayed -Entry $script:loader -Parameters @{}
        Set-Content -LiteralPath $script:module -Value @"
function Get-FixtureText { '$after' }
"@
        $second = Get-Relayed -Entry $script:loader -Parameters @{}
        $first.Lines | Should -Be @($before, "$false")
        $second.Lines | Should -Be @($after, "$false")
    }
}

Describe 'a Pester probe of a data-driven It on the runner thread the library starts' {
    BeforeAll {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommon.ps1')
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePesterSuites.ps1')
        $script:suiteName = (Get-LowercaseToken) + $script:pesterSuiteSuffix
        $script:title = "$(Get-LowercaseToken) <_>"
        $script:firstRow, $script:secondRow = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:rows = @($script:firstRow, $script:secondRow)
        Set-Content -LiteralPath (Join-Path $TestDrive $script:suiteName) -Value @"
Describe '$(Get-LowercaseToken)' {
    It '$($script:title)' -ForEach @('$($script:firstRow)', '$($script:secondRow)') {
        `$_ | Should -Not -BeNullOrEmpty
    }
    It '$(Get-LowercaseToken)' {
        throw [InvalidOperationException]::new()
    }
}
"@
        $script:probeLoader = @($script:probePesterModules | ForEach-Object { Join-Path (Split-Path -Parent $PSScriptRoot) $_ })
        function Invoke-Probe([string]$Title) {
            $job = Start-GateScriptJob -Loader $script:probeLoader -Command $script:probePesterCommand -Parameters @{ RepoPath = "$TestDrive"; OnlyFile = $script:suiteName; Only = $Title }
            $output = @(Receive-GateJob -Job $job *>&1)
            [pscustomobject]@{ ExitCode = @($output | Where-Object { $_ -is [int] })[-1]; Output = @($output | ForEach-Object { "$_" }) }
        }
    }
    It 'must-run: every row of the It named, and no other test of its file' {
        $result = Invoke-Probe -Title $script:title
        $pattern = $script:pesterProbePassedLine -f '*', $script:rows.Count, '*'
        $passed, $more = @($result.Output | Where-Object { $_ -like $pattern })
        $result.ExitCode | Should -Be $script:commandSucceeded
        $more | Should -BeNullOrEmpty
        $passed | Should -BeLike $pattern
    }
}
