Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Disposition([string]$Area, [string]$Raw, [string]$Extension) { @(Get-TimeoutFinding -Area $Area -Raw $Raw -Extension $Extension | ForEach-Object Disposition) }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Number { Get-GeneratedNumber }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-TypeScript { Get-First $script:typeScriptExtensions }
    function ConvertTo-PascalWord([string]$Word) { [cultureinfo]::InvariantCulture.TextInfo.ToTitleCase($Word) }
    $script:timeoutProperty = ConvertTo-PascalWord $script:timeoutKey
}

Describe 'Get-TimeoutFinding by area' {
    It 'control: a production client timeout' {
        $client = Get-Word
        Get-Disposition -Area $script:scanProductionArea -Extension $script:csharpSourceExtension -Raw @"
    public void $(Get-Name)(HttpClient $client) => $client.$($script:timeoutProperty) = $($script:timeSpanType).FromSeconds($(Get-Number));
"@ | Should -BeNullOrEmpty
    }
    It 'control: a production socket timeout' {
        Get-Disposition -Area $script:scanProductionArea -Extension (Get-TypeScript) -Raw @"
  const $(Get-Word) = { $(Get-Word)$($script:timeoutProperty): $(Get-Number), $($script:timeoutKey): $(Get-Number) };
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: the same client timeout in an integration test' {
        Get-Disposition -Area $script:scanIntegrationArea -Extension $script:csharpSourceExtension -Raw @"
        $(Get-Word).$($script:timeoutProperty) = $($script:timeSpanType).FromSeconds($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: vi.setConfig raising a timeout in a unit spec (<_>)' -ForEach @($script:callTimeoutKeys) {
        Get-Disposition -Area $script:scanUnitArea -Extension (Get-TypeScript) -Raw @"
  $($script:viSetConfigCall)({ $($_): $(Get-Number) });
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a call timeout key in a unit spec (<_>)' -ForEach @($script:perCallTimeoutKeys) {
        Get-Disposition -Area $script:scanUnitArea -Extension (Get-TypeScript) -Raw @"
  { $($_): $(Get-Number) }
"@ | Should -Be $script:removeTimeoutDisposition
    }
}

Describe 'Get-TimeoutFinding in a TypeScript test' {
    It 'must-fire: a timeout option on an assertion' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  await $($script:expectKey)(page.locator('#$(Get-Word)')).$(Get-Word)({ $($script:timeoutKey): $(Get-Number) });
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a timeout held in a named constant' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  await page.$(Get-Word)('**/$(Get-Word)', { $($script:timeoutKey): $(Get-Name) });
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a page default timeout setter (<_>)' -ForEach @($script:defaultTimeoutSetters) {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  page.$($_)($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: the timeout setter of the test function <_>' -ForEach @($script:testFunctions) {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $($_).$(Get-First $script:testTimeoutSetters)($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: the test function timeout setter <_>' -ForEach @($script:testTimeoutSetters) {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $(Get-First $script:testFunctions).$($_)($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: waitForTimeout is a wall-clock sleep' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  await page.$($script:waitForTimeoutCall)($(Get-Number));
"@ | Should -Be $script:awaitConditionDisposition
    }
    It 'must-fire: a Promise wrapped around setTimeout is a wall-clock sleep' {
        $resolve = Get-Word
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  await $($script:newKeyword) $($script:promiseType)<void>($resolve => $($script:setTimeoutCall)($resolve, $(Get-Number)));
"@ | Should -Be $script:awaitConditionDisposition
    }
    It 'must-fire: a TypeScript helper that accepts a timeout' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
async function $(Get-Word)(page: Page, $(Get-Word)$($script:timeoutProperty)$(Get-Name): $($script:numberType)): $($script:promiseType)<void> {
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'control: the word timeout inside copy' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  await $($script:expectKey)(page.locator('#$(Get-Word)')).$(Get-Word)('$($script:timeoutKey): $(Get-Word)');
"@ | Should -BeNullOrEmpty
    }
    It 'control: a setTimeout that schedules a callback' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $($script:setTimeoutCall)(() => {
"@ | Should -BeNullOrEmpty
    }
    It 'control: the delay line of that schedule' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  }, $(Get-Number));
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TimeoutFinding in a C# test' {
    It 'must-fire: a Playwright options Timeout' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        await Assertions.Expect(page).$(Get-Name)Async(new Regex("/$(Get-Word)"), new $(Get-Name)Options { $($script:timeoutProperty) = $(Get-Number) });
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: an options Timeout held in a named constant' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        await page.Locator("#$(Get-Word)").$(Get-Name)Async(new $(Get-Name)Options { $($script:timeoutProperty) = $(Get-Name) });
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: an options Timeout alone on a wrapped line' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
                $($script:timeoutProperty) = $(Get-Number)
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: SetDefaultTimeout (<_>)' -ForEach @($script:defaultTimeoutSetters) {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        page.$(ConvertTo-PascalWord ($_))($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a sleep call is a wall-clock sleep (<_>)' -ForEach @($script:csharpSleepCalls) {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        await $($_)($(Get-Number));
"@ | Should -Be $script:awaitConditionDisposition
    }
    It 'must-fire: a Task.Delay with no TimeProvider is a wall-clock sleep' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        await $($script:taskDelayCall)($(Get-Number));
"@ | Should -Be $script:awaitConditionDisposition
    }
    It 'must-fire: a C# helper that accepts a timeout' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
    public async Task<string> $(Get-Name)Async(string $(Get-Word), $($script:timeSpanType)? $(Get-Word)$($script:timeoutProperty) = null)
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a Fact attribute setting Timeout' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
    [Fact($($script:timeoutProperty) = $(Get-Number))]
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a CancellationTokenSource built with a delay' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        using var $(Get-Word) = $($script:newKeyword) $($script:cancellationSourceType)($($script:timeSpanType).FromMilliseconds($(Get-Number)));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: CancelAfter' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        $(Get-Word).$($script:cancelAfterCall)($($script:timeSpanType).FromSeconds($(Get-Number)));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: WaitAsync(TimeSpan)' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        await $(Get-Word).$($script:waitAsyncCall)($($script:timeSpanType).FromSeconds($(Get-Number)));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'control: the word Timeout inside a string' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        var $(Get-Word) = "$($script:timeoutProperty) = $(Get-Number)";
"@ | Should -BeNullOrEmpty
    }
    It 'control: catching TimeoutException' {
        $caught = Get-Word
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        catch (Exception $caught) when ($caught is $($script:timeoutProperty)Exception or $(Get-Name)Exception)
"@ | Should -BeNullOrEmpty
    }
    It 'control: the declaration of a timeout constant, whose uses report' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
    private const float $(Get-Name)$($script:timeoutProperty)$(Get-Name) = $(Get-Number);
"@ | Should -BeNullOrEmpty
    }
    It 'control: a CancellationTokenSource with no delay' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        using var $(Get-Word) = $($script:newKeyword) $($script:cancellationSourceType)();
"@ | Should -BeNullOrEmpty
    }
    It 'control: WaitAsync on the test cancellation token' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        await $(Get-Word).$($script:waitAsyncCall)($(Get-Name).$(Get-Name).CancellationToken);
"@ | Should -BeNullOrEmpty
    }
    It 'control: a Task.Delay driven by a fake clock' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        await $($script:taskDelayCall)($($script:timeSpanType).FromMinutes($(Get-Number)), $(Get-Word)$(ConvertTo-PascalWord $script:timeProviderWord), $(Get-Name).Current.CancellationToken);
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TimeoutFinding in a test config by key' {
    It 'must-fire: a config key raises a default (<_>)' -ForEach @($script:configTimeoutKeys) {
        Get-Disposition -Area $script:scanConfigArea -Extension (Get-TypeScript) -Raw @"
    $($_): $(Get-Number),
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'control: a config key ending in timeout that raises no default' {
        Get-Disposition -Area $script:scanConfigArea -Extension (Get-TypeScript) -Raw @"
    $(Get-Word)$($script:timeoutProperty): $(Get-Number),
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TimeoutFinding in a test config' {
    It 'must-fire: expect.timeout raises a default' {
        Get-Disposition -Area $script:scanConfigArea -Extension (Get-TypeScript) -Raw @"
  $($script:expectKey): { $($script:timeoutKey): $(Get-Number) },
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'control: the whole-test budget a config may hold' {
        Get-Disposition -Area $script:scanConfigArea -Extension (Get-TypeScript) -Raw @"
  $($script:timeoutKey): $(Get-Number) * $(Get-Number),
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: the same bare timeout outside a config is a per-call timeout' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $($script:timeoutKey): $(Get-Number) * $(Get-Number),
"@ | Should -Be $script:removeTimeoutDisposition
    }
}

Describe 'Get-TimeoutFinding in production code' {
    It 'control: a production C# sleep call is no row, since rule 17 judges tests only' {
        Get-Disposition -Area $script:scanProductionArea -Extension $script:csharpSourceExtension -Raw @"
        $(Get-First $script:csharpSleepCalls)($(Get-Number));
"@ | Should -BeNullOrEmpty
    }
    It 'control: a production promise around setTimeout is no row' {
        Get-Disposition -Area $script:scanProductionArea -Extension (Get-TypeScript) -Raw @"
  await $($script:newKeyword) $($script:promiseType)(($(Get-Word)) => $($script:setTimeoutCall)($(Get-Word), $(Get-Number)));
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TimeoutFileFinding' {
    BeforeAll {
        function Get-FileCategory([string]$Source, [string]$Extension, [string]$Area = $script:scanUnitArea) {
            @(Get-TimeoutFileFinding -Lines ($Source -split "`n") -Extension $Extension -Area $Area | ForEach-Object Category)
        }
    }
    It 'must-fire: a Python sleep in a test (<_>)' -ForEach @($script:pythonSleepCalls) {
        Get-FileCategory -Extension $script:pythonModuleExtension -Source @"
    $($_)($(Get-Number))
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a Python timeout keyword in a test' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Source @"
    $(Get-Word)($(Get-Word), $($script:timeoutKey)=$(Get-Number))
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'must-fire: a Python timeout keyword on a continuation line of a call in a test' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Source @"
    $(Get-Word)(
        $($script:timeoutKey)=$(Get-Number),
    )
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'control: a Python variable named timeout at the start of a statement in a test' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Source @"
    $($script:timeoutKey) = $(Get-Word)($(Get-Word))
"@ | Should -BeNullOrEmpty
    }
    It 'control: a Python variable named timeout among the targets of a tuple assignment in a test' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Source @"
    $(Get-Word), $($script:timeoutKey) = $(Get-Word)(), $(Get-Number)
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a Python sleep handed on by reference in a test (<_>)' -ForEach @($script:pythonSleepCalls) {
        Get-FileCategory -Extension $script:pythonModuleExtension -Source @"
    $(Get-Word)($(Get-Word)=$($_))
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a pytest timeout mark in a test' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Source @"
@$($script:pythonTimeoutMarker)($(Get-Number))
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'control: a Python timeout keyword in production is no row' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Area $script:scanProductionArea -Source @"
    $(Get-Word)($(Get-Word), $($script:timeoutKey)=$(Get-Number))
"@ | Should -BeNullOrEmpty
    }
    It 'control: a Python sleep inside a triple-quoted string' {
        $sleep = @"
    $(Get-First $script:pythonSleepCalls)($(Get-Number))
"@
        Get-FileCategory -Extension $script:pythonModuleExtension -Source (@('"""', $sleep, '"""') -join "`n") | Should -BeNullOrEmpty
    }
    It 'control: a Python sleep in a comment' {
        Get-FileCategory -Extension $script:pythonModuleExtension -Source @"
    $($script:hashCommentMark) $(Get-First $script:pythonSleepCalls)($(Get-Number))
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: an indented Start-Sleep in a Pester test (<_>)' -ForEach @($script:powerShellExtensions) {
        Get-FileCategory -Extension ($_) -Source @"
        $($script:powerShellSleepCommand) -Seconds $(Get-Number)
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: the sleep alias after a pipe' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Source @"
    $(Get-Word) | $($script:powerShellSleepAlias) $(Get-Number)
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: Thread.Sleep from PowerShell' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Source @"
    [System.$($script:powerShellThreadSleep)($(Get-Number))
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a timeout parameter in a Pester test (<_>)' -ForEach @($script:powerShellTimeoutParameters) {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea -Source @"
        Invoke-$(Get-Name) -Uri `$$(Get-Word) -$($_) $(Get-Number)
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'must-fire: WaitForExit with a bound in a Pester test' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea -Source @"
        `$$(Get-Word).$($script:waitForExitCall)($(Get-Number))
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'control: WaitForExit with no bound waits on the exit itself' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea -Source @"
        `$$(Get-Word).$($script:waitForExitCall)()
"@ | Should -BeNullOrEmpty
    }
    It 'control: a timeout parameter in production PowerShell is no row' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Area $script:scanProductionArea -Source @"
        Invoke-$(Get-Name) -Uri `$$(Get-Word) -$(Get-First $script:powerShellTimeoutParameters) $(Get-Number)
"@ | Should -BeNullOrEmpty
    }
    It 'control: Start-Sleep inside a here-string' {
        $sleep = @"
$($script:powerShellSleepCommand) -Seconds $(Get-Number)
"@
        Get-FileCategory -Extension $script:powerShellScriptExtension -Source (@("`$$(Get-Word) = @'", $sleep, "'@") -join "`n") | Should -BeNullOrEmpty
    }
    It 'control: a hashtable key named like the sleep alias' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Source @"
    [pscustomobject]@{ $($script:powerShellSleepAlias) = `$$(Get-Word) }
"@ | Should -BeNullOrEmpty
    }
    It 'control: a command whose name only starts with sleep' {
        Get-FileCategory -Extension $script:powerShellScriptExtension -Source @"
    $($script:powerShellSleepAlias)-$(Get-Name)
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: an indented shell sleep in a test' {
        Get-FileCategory -Extension $script:shellExtension -Source @"
    $($script:shellSleepCommand) $(Get-Number)
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a shell sleep after then' {
        Get-FileCategory -Extension $script:shellExtension -Source @"
if $(Get-Word); then $($script:shellSleepCommand) `$$(Get-Name); fi
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'control: sleep infinity keeps a process alive and waits on nothing' {
        Get-FileCategory -Extension $script:shellExtension -Source @"
$($script:shellSleepCommand) infinity
"@ | Should -BeNullOrEmpty
    }
    It 'control: a shell sleep in a string' {
        Get-FileCategory -Extension $script:shellExtension -Source @"
echo "$($script:shellSleepCommand) $(Get-Number)"
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: the timeout command in a shell test' {
        Get-FileCategory -Extension $script:shellExtension -Area $script:scanUnitArea -Source @"
$($script:shellTimeoutCommand) $(Get-Number) $(Get-Word)
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'must-fire: a client timeout option in a shell test (<_>)' -ForEach @($script:shellTimeoutOptions) {
        Get-FileCategory -Extension $script:shellExtension -Area $script:scanUnitArea -Source @"
$(Get-Word) $($_) $(Get-Number) $(Get-Word)
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'must-fire: a bounded read in a shell test' {
        Get-FileCategory -Extension $script:shellExtension -Area $script:scanUnitArea -Source @"
$($script:shellReadCommand) -r $($script:shellReadTimeoutOption) $(Get-Number) $(Get-Word)
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'must-fire: a SQL sleep call (<_>)' -ForEach @($script:sqlSleepCalls) {
        Get-FileCategory -Extension $script:sqlExtension -Source @"
SELECT $($_)($(Get-Number));
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: WAITFOR DELAY in lower case' {
        Get-FileCategory -Extension $script:sqlExtension -Source @"
$(($script:sqlWaitWords -join ' ').ToLowerInvariant()) '$(Get-Word)';
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a statement timeout set in a SQL test (<_>)' -ForEach @($script:sqlTimeoutSettings) {
        Get-FileCategory -Extension $script:sqlExtension -Area $script:scanUnitArea -Source @"
$($script:sqlSetWord) $($script:sqlLocalWord) $($_) = $(Get-Number);
"@ | Should -Be $script:perCallTimeoutCategory
    }
    It 'control: a statement timeout set in production SQL is no row' {
        Get-FileCategory -Extension $script:sqlExtension -Area $script:scanProductionArea -Source @"
$($script:sqlSetWord) $(Get-First $script:sqlTimeoutSettings) = $(Get-Number);
"@ | Should -BeNullOrEmpty
    }
    It 'control: a SQL sleep in a line comment' {
        Get-FileCategory -Extension $script:sqlExtension -Source @"
$($script:sqlLineCommentMark) $(Get-First $script:sqlSleepCalls)($(Get-Number))
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a workflow step that runs a sleep (<_>)' -ForEach @(@($script:yamlExtension, $script:yamlLongExtension)) {
        Get-FileCategory -Extension ($_) -Source @"
      - $($script:yamlRunKey) $($script:shellSleepCommand) $(Get-Number)
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a sleep on a block scalar line' {
        Get-FileCategory -Extension $script:yamlExtension -Source @"
          $($script:shellSleepCommand) $(Get-Number)
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'must-fire: a PowerShell step that runs Start-Sleep' {
        Get-FileCategory -Extension $script:yamlExtension -Source @"
        $($script:yamlRunKey) $($script:powerShellSleepCommand.ToLowerInvariant()) -Seconds $(Get-Number)
"@ | Should -Be $script:wallClockSleepCategory
    }
    It 'control: a job budget in a workflow' {
        Get-FileCategory -Extension $script:yamlExtension -Area $script:scanUnitArea -Source @"
    $($script:timeoutKey)-minutes: $(Get-Number)
"@ | Should -BeNullOrEmpty
    }
    It 'control: the word sleep in prose' {
        Get-FileCategory -Extension $script:yamlExtension -Source @"
    $(Get-Word): $($script:shellSleepCommand) $(Get-Word)
"@ | Should -BeNullOrEmpty
    }
    It 'must-read: the line of a sleep after earlier lines' {
        $sleep = @"
    $($script:shellSleepCommand) $(Get-Number)
"@
        $lines = @((Get-Word), (Get-Word), $sleep)
        @(Get-TimeoutFileFinding -Lines $lines -Extension $script:shellExtension -Area $script:scanUnitArea).Line | Should -Be $lines.Count
    }
    It 'control: a sleep in an unattended production script is no row, since rule 17 judges tests only' {
        Get-FileCategory -Extension (Get-First $script:powerShellExtensions) -Area $script:scanProductionArea -Source @"
        $($script:powerShellSleepCommand) -Seconds $(Get-Number)
"@ | Should -BeNullOrEmpty
    }
    It 'control: an extension rule 17 reads through the line arms' {
        Get-FileCategory -Extension $script:csharpSourceExtension -Source @"
        $($script:taskDelayCall)($(Get-Number));
"@ | Should -BeNullOrEmpty
    }
    It 'control: a file holding no keyword of its language is never read line by line' {
        Mock Get-LaunchScanLineIndex { throw [InvalidOperationException]::new() }
        Get-FileCategory -Extension $script:pythonModuleExtension -Source (Get-Word) | Should -BeNullOrEmpty
    }
}

Describe 'Test-TextHoldsKeyword' {
    It 'must-hold: a line holding a keyword in another case' {
        $keyword = Get-Word
        Test-TextHoldsKeyword -Lines @((Get-Word), "$(Get-Word)$($keyword.ToUpperInvariant())$(Get-Word)") -Keywords @((Get-Name), $keyword) | Should -BeTrue
    }
    It 'control: lines holding no keyword' {
        Test-TextHoldsKeyword -Lines @((Get-Word), (Get-Word)) -Keywords @((Get-Number).ToString()) | Should -BeFalse
    }
    It 'must-hold: every Python sleep call and the timeout marker hold a Python keyword' {
        @($script:pythonSleepCalls + $script:pythonTimeoutMarker | Where-Object { -not (Test-TextHoldsKeyword -Lines @($_) -Keywords $script:pythonTimeoutKeywords) }) | Should -BeNullOrEmpty
    }
    It 'must-hold: every PowerShell sleep command and timeout parameter hold a PowerShell keyword' {
        @($script:powerShellSleepCommands + $script:powerShellThreadSleep + $script:powerShellTimeoutParameters | Where-Object { -not (Test-TextHoldsKeyword -Lines @($_) -Keywords $script:powerShellTimeoutKeywords) }) | Should -BeNullOrEmpty
    }
    It 'must-hold: every SQL sleep call and timeout setting hold a SQL keyword' {
        @($script:sqlSleepCalls + $script:sqlTimeoutSettings | Where-Object { -not (Test-TextHoldsKeyword -Lines @($_) -Keywords $script:sqlTimeoutKeywords) }) | Should -BeNullOrEmpty
    }
}
