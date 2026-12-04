BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Disposition([string]$Area, [string]$Raw, [string]$Extension) { @(Get-TimeoutFinding -Area $Area -Raw $Raw -Extension $Extension | ForEach-Object Disposition) }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Number { Get-GeneratedNumber }
    function Get-TypeScript { Get-Random -InputObject $script:typeScriptExtensions }
    function ConvertTo-PascalWord([string]$Word) { $Word.Substring(0, 1).ToUpperInvariant() + $Word.Substring(1) }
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
    It 'must-fire: vi.setConfig raising a timeout in a unit spec' {
        Get-Disposition -Area $script:scanUnitArea -Extension (Get-TypeScript) -Raw @"
  $($script:viSetConfigCall)({ $(Get-Random -InputObject $script:callTimeoutKeys): $(Get-Number) });
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a call timeout key in a unit spec' {
        Get-Disposition -Area $script:scanUnitArea -Extension (Get-TypeScript) -Raw @"
  { $(Get-Random -InputObject $script:perCallTimeoutKeys): $(Get-Number) }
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
    It 'must-fire: a page default timeout setter' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  page.$(Get-Random -InputObject $script:defaultTimeoutSetters)($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a test function''s timeout setter' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $(Get-Random -InputObject $script:testFunctions).$(Get-Random -InputObject $script:testTimeoutSetters)($(Get-Number));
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
"@ | Should -HaveCount 0
    }
    It 'control: a setTimeout that schedules a callback' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $($script:setTimeoutCall)(() => {
"@ | Should -HaveCount 0
    }
    It 'control: the delay line of that schedule' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  }, $(Get-Number));
"@ | Should -HaveCount 0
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
    It 'must-fire: SetDefaultTimeout' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        page.$(ConvertTo-PascalWord (Get-Random -InputObject $script:defaultTimeoutSetters))($(Get-Number));
"@ | Should -Be $script:removeTimeoutDisposition
    }
    It 'must-fire: a sleep call is a wall-clock sleep' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        await $(Get-Random -InputObject $script:csharpSleepCalls)($(Get-Number));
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
"@ | Should -HaveCount 0
    }
    It 'control: catching TimeoutException' {
        $caught = Get-Word
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
        catch (Exception $caught) when ($caught is $($script:timeoutProperty)Exception or $(Get-Name)Exception)
"@ | Should -HaveCount 0
    }
    It 'control: the declaration of a timeout constant, whose uses report' {
        Get-Disposition -Area $script:scanE2EArea -Extension $script:csharpSourceExtension -Raw @"
    private const float $(Get-Name)$($script:timeoutProperty)$(Get-Name) = $(Get-Number);
"@ | Should -HaveCount 0
    }
    It 'control: a CancellationTokenSource with no delay' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        using var $(Get-Word) = $($script:newKeyword) $($script:cancellationSourceType)();
"@ | Should -HaveCount 0
    }
    It 'control: WaitAsync on the test cancellation token' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        await $(Get-Word).$($script:waitAsyncCall)($(Get-Name).$(Get-Name).CancellationToken);
"@ | Should -HaveCount 0
    }
    It 'control: a Task.Delay driven by a fake clock' {
        Get-Disposition -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Raw @"
        await $($script:taskDelayCall)($($script:timeSpanType).FromMinutes($(Get-Number)), $(Get-Word)$(ConvertTo-PascalWord $script:timeProviderWord), $(Get-Name).Current.CancellationToken);
"@ | Should -HaveCount 0
    }
}

Describe 'Get-TimeoutFinding in a test config by key' {
    It 'must-fire: a config key raises a default' {
        Get-Disposition -Area $script:scanConfigArea -Extension (Get-TypeScript) -Raw @"
    $(Get-Random -InputObject $script:configTimeoutKeys): $(Get-Number),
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
"@ | Should -HaveCount 0
    }
    It 'must-fire: the same bare timeout outside a config is a per-call timeout' {
        Get-Disposition -Area $script:scanE2EArea -Extension (Get-TypeScript) -Raw @"
  $($script:timeoutKey): $(Get-Number) * $(Get-Number),
"@ | Should -Be $script:removeTimeoutDisposition
    }
}
