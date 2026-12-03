BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Disposition([string]$Area, [string]$Raw, [string]$Extension) { @(Get-TimeoutFinding -Area $Area -Raw $Raw -Extension $Extension | ForEach-Object Disposition) }
    function Get-Word { Get-LowercaseToken }
    function Get-Number { Get-GeneratedNumber }
}

Describe 'Get-TimeoutFinding by area' {
    It 'control: a production client timeout' {
        Get-Disposition -Area 'prod' -Raw ('    public void Configure(HttpClient {0}) => {0}.Timeout = TimeSpan.FromSeconds({1});' -f (Get-Word), (Get-Number)) -Extension '.cs' | Should -BeNullOrEmpty
    }
    It 'control: a production socket timeout' {
        Get-Disposition -Area 'prod' -Raw ('  const {0} = {{ connectTimeout: {1}, timeout: {1} }};' -f (Get-Word), (Get-Number)) -Extension '.ts' | Should -BeNullOrEmpty
    }
    It 'must-fire: the same client timeout in an integration test' {
        Get-Disposition -Area 'test-integration' -Raw ('        {0}.Timeout = TimeSpan.FromSeconds({1});' -f (Get-Word), (Get-Number)) -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: vi.setConfig raising a timeout in a unit spec' {
        Get-Disposition -Area 'test-unit' -Raw ('  vi.setConfig({{ testTimeout: {0} }});' -f (Get-Number)) -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: hookTimeout in a unit spec' {
        Get-Disposition -Area 'test-unit' -Raw ('  {{ hookTimeout: {0} }}' -f (Get-Number)) -Extension '.mts' | Should -Be 'remove-timeout'
    }
}

Describe 'Get-TimeoutFinding in a TypeScript test' {
    It 'must-fire: a timeout option on an assertion' {
        Get-Disposition -Area 'test-e2e' -Raw "  await expect(page.locator('#status-banner')).toBeVisible({ timeout: 10_000 });" -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: a timeout held in a named constant' {
        Get-Disposition -Area 'test-e2e' -Raw "  await page.waitForURL('**/done', { timeout: RENDER_TIMEOUT_MS });" -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: page.setDefaultTimeout' {
        Get-Disposition -Area 'test-e2e' -Raw '  page.setDefaultTimeout(60_000);' -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: test.setTimeout' {
        Get-Disposition -Area 'test-e2e' -Raw '  test.setTimeout(120_000);' -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: test.slow()' {
        Get-Disposition -Area 'test-e2e' -Raw '  test.slow();' -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: waitForTimeout is a wall-clock sleep' {
        Get-Disposition -Area 'test-e2e' -Raw '  await page.waitForTimeout(500);' -Extension '.ts' | Should -Be 'await-the-condition'
    }
    It 'must-fire: a Promise wrapped around setTimeout is a wall-clock sleep' {
        Get-Disposition -Area 'test-e2e' -Raw '  await new Promise<void>(resolve => setTimeout(resolve, 250));' -Extension '.ts' | Should -Be 'await-the-condition'
    }
    It 'must-fire: a helper that accepts a timeout' {
        Get-Disposition -Area 'test-e2e' -Raw 'async function waitForRender(page: Page, renderTimeoutMs: number): Promise<void> {' -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'control: the word timeout inside copy' {
        Get-Disposition -Area 'test-e2e' -Raw "  await expect(page.locator('#result-panel')).toContainText('timeout: none');" -Extension '.ts' | Should -HaveCount 0
    }
    It 'control: a setTimeout that schedules a callback' {
        Get-Disposition -Area 'test-e2e' -Raw '  setTimeout(() => {' -Extension '.ts' | Should -HaveCount 0
    }
    It 'control: the delay line of that schedule' {
        Get-Disposition -Area 'test-e2e' -Raw '  }, 300);' -Extension '.ts' | Should -HaveCount 0
    }
}

Describe 'Get-TimeoutFinding in a C# test' {
    It 'must-fire: a Playwright options Timeout' {
        Get-Disposition -Area 'test-e2e' -Raw '        await Assertions.Expect(page).ToHaveURLAsync(new Regex("/home"), new PageAssertionsToHaveURLOptions { Timeout = 60_000 });' -Extension '.cs' |
            Should -Be 'remove-timeout'
    }
    It 'must-fire: an options Timeout held in a named constant' {
        Get-Disposition -Area 'test-e2e' -Raw '        await page.Locator("#sign-in").ClickAsync(new LocatorClickOptions { Timeout = CeremonyTimeoutMs });' -Extension '.cs' |
            Should -Be 'remove-timeout'
    }
    It 'must-fire: an options Timeout alone on a wrapped line' {
        Get-Disposition -Area 'test-e2e' -Raw '                Timeout = 10_000' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: SetDefaultTimeout' {
        Get-Disposition -Area 'test-e2e' -Raw '        page.SetDefaultTimeout(60_000);' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: WaitForTimeoutAsync is a wall-clock sleep' {
        Get-Disposition -Area 'test-e2e' -Raw '        await page.WaitForTimeoutAsync(500);' -Extension '.cs' | Should -Be 'await-the-condition'
    }
    It 'must-fire: a Task.Delay with no TimeProvider is a wall-clock sleep' {
        Get-Disposition -Area 'test-unit' -Raw '        await Task.Delay(100);' -Extension '.cs' | Should -Be 'await-the-condition'
    }
    It 'must-fire: a helper that accepts a timeout' {
        Get-Disposition -Area 'test-e2e' -Raw '    public async Task<string> WaitForMailAsync(string toAddress, TimeSpan? timeout = null)' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: a Fact attribute setting Timeout' {
        Get-Disposition -Area 'test-unit' -Raw '    [Fact(Timeout = 5000)]' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: a CancellationTokenSource built with a delay' {
        Get-Disposition -Area 'test-unit' -Raw '        using var expiry = new CancellationTokenSource(TimeSpan.FromMilliseconds(300));' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: CancelAfter' {
        Get-Disposition -Area 'test-unit' -Raw '        deadlineSource.CancelAfter(TimeSpan.FromSeconds(1));' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'must-fire: WaitAsync(TimeSpan)' {
        Get-Disposition -Area 'test-unit' -Raw '        await work.WaitAsync(TimeSpan.FromSeconds(5));' -Extension '.cs' | Should -Be 'remove-timeout'
    }
    It 'control: the word Timeout inside a string' {
        Get-Disposition -Area 'test-e2e' -Raw '        var timeoutLabel = "Timeout = 5";' -Extension '.cs' | Should -HaveCount 0
    }
    It 'control: catching TimeoutException' {
        Get-Disposition -Area 'test-e2e' -Raw '        catch (Exception exception) when (exception is TimeoutException or PlaywrightException)' -Extension '.cs' | Should -HaveCount 0
    }
    It 'control: the declaration of a timeout constant, whose uses report' {
        Get-Disposition -Area 'test-e2e' -Raw '    private const float CeremonyTimeoutMs = 30_000;' -Extension '.cs' | Should -HaveCount 0
    }
    It 'control: a CancellationTokenSource with no delay' {
        Get-Disposition -Area 'test-unit' -Raw '        using var deadlineSource = new CancellationTokenSource();' -Extension '.cs' | Should -HaveCount 0
    }
    It 'control: WaitAsync on the test cancellation token' {
        Get-Disposition -Area 'test-unit' -Raw '        await work.WaitAsync(TestContext.Current.CancellationToken);' -Extension '.cs' | Should -HaveCount 0
    }
    It 'control: a Task.Delay driven by a fake clock' {
        Get-Disposition -Area 'test-unit' -Raw '        await Task.Delay(TimeSpan.FromMinutes(1), fakeTimeProvider, TestContext.Current.CancellationToken);' -Extension '.cs' |
            Should -HaveCount 0
    }
}

Describe 'Get-TimeoutFinding in a test config by key' {
    It 'must-fire: navigationTimeout raises a default' {
        Get-Disposition -Area 'test-config' -Raw ('    navigationTimeout: {0},' -f (Get-Number)) -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: testTimeout raises a default' {
        Get-Disposition -Area 'test-config' -Raw ('    testTimeout: {0},' -f (Get-Number)) -Extension '.mts' | Should -Be 'remove-timeout'
    }
    It 'control: a config key ending in timeout that raises no default' {
        Get-Disposition -Area 'test-config' -Raw ('    {0}Timeout: {1},' -f (Get-Word), (Get-Number)) -Extension '.ts' | Should -BeNullOrEmpty
    }
}

Describe 'Get-TimeoutFinding in a test config' {
    It 'must-fire: expect.timeout raises a default' {
        Get-Disposition -Area 'test-config' -Raw '  expect: { timeout: 15_000 },' -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'must-fire: actionTimeout raises a default' {
        Get-Disposition -Area 'test-config' -Raw '    actionTimeout: 30_000,' -Extension '.ts' | Should -Be 'remove-timeout'
    }
    It 'control: the whole-test budget a config may hold' {
        Get-Disposition -Area 'test-config' -Raw '  timeout: 10 * 60_000,' -Extension '.ts' | Should -HaveCount 0
    }
    It 'must-fire: the same bare timeout outside a config is a per-call timeout' {
        Get-Disposition -Area 'test-e2e' -Raw '  timeout: 10 * 60_000,' -Extension '.ts' | Should -Be 'remove-timeout'
    }
}
