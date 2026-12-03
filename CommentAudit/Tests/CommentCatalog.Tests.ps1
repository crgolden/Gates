#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    $script:root = "C:\w\comment-catalog-tests-$([guid]::NewGuid())"
    $outputPath = Join-Path $script:root 'catalog.csv'
    $vendorId = 'VENDOR' + (Get-Random -Minimum 100 -Maximum 999)

    $fixtures = [ordered]@{
        'App/src/one-line-doc.ts' = @'
/** A one-line doc block. */
export const x = 1;
// This narrative comment sits below the one-line block and must still be reported.
'@
        'App/src/one-line-plain.ts' = @'
/* A one-line plain block. */
export const y = 2;
'@
        'App/src/multi-line-plain.ts' = @'
/*
narrative line inside a plain block
*/
export const z = 3;
'@
        'App/src/multi-line-doc.ts' = @'
/**
 * A JSDoc block spanning several lines.
 */
export const w = 4;
'@
        'App/src/starred-plain.css' = @'
/*
 * A starred narrative line the fence row must now represent.
 */
.a { color: red; }
'@
        'App/src/globs.js' = @'
export default [
  { files: ['**/*.ts'] },
  { files: ['**/*.spec.ts'] },
];
// This narrative comment sits below the globs and must still be reported.
/* A real block comment must still be reported even on a line that also carries a string. */
'@
        'Worker/Worker/VendorExperimental.cs' = @"
public class VendorExperimental
{
#pragma warning disable $vendorId
    public void Uses() { }
#pragma warning restore $vendorId
#pragma warning disable $vendorId, CA1034
    public void Mixed() { }
#pragma warning restore $vendorId, CA1034
}
"@
        'Api/Api.Tests.Unit/Markers.cs' = @'
public class Markers
{
    public void Case()
    {
        // Arrange
        var a = 1;
        // Act + Assert
        var b = a;
#pragma warning disable CA1034 // roslyn-analyzers#7765: false positive
        var c = b;
#pragma warning restore CA1034
        var d = c; // trailing narrative
    }

    /// <summary>Doc.</summary>
    public int E { get; set; }
}
'@
        'Api/Api/StrykerDisable.cs' = @'
public class StrykerDisable
{
    public bool Reasoned(int id)
    {
        // Stryker disable once Equality : id is an identity column, never 0, so >= and > select the same rows
        return id > 0;
    }

    public bool Bare(int id)
    {
        // Stryker disable once Equality
        return id > 0;
    }

    public bool All(int id)
    {
        // Stryker disable all : every mutant in this file
        return id > 0;
    }
}
'@
        'Api/Api.Tests.E2E/E2ePhases.cs' = @'
public class E2ePhases
{
    public void Case()
    {
        // Arrange
        var a = 1;
    }
}
'@
        'Api/Api.Tests.Integration/IntegrationPhases.cs' = @'
public class IntegrationPhases
{
    public void Case()
    {
        // Arrange
        var a = 1;
    }
}
'@
        'Web/integration/IntegrationPhases.spec.ts' = @'
test('case', async () => {
  // Arrange
  const a = 1;
});
'@
        'Web/src/UnitPhases.spec.ts' = @'
it('case', () => {
  // Arrange
  const a = 1;
});
'@
        'PyService/tests/test_phases.py' = @'
def test_case():
    # Arrange
    a = 1
'@
        'Monitor/Monitor.Tests.Unit/Phases.Tests.ps1' = @'
It 'case' {
    # Arrange
    $a = 1
}
'@
        'Api/src/Banner.cs' = @'
public class Banner
{
    // ─────────────────────────
    public int F { get; set; }
}
'@
        'Ops/narrated.ps1' = @'
# A narrative comment in an ops repo.
$a = 1
Write-Output $a # noqa
'@
        'App/src/directives.ts' = @'
// @ts-nocheck
// @ts-ignore
const a: number = 'x' as never; // eslint-disable-line no-console
/* istanbul ignore next */
const pattern = '# noqa and eslint-disable inside a string';
'@
        'Api/Api/Attributed.cs' = @'
[SuppressMessage("Design", "CA1054")]
public class Attributed
{
    public int A() => 1; // NOSONAR
    public string B() => "SuppressMessage named inside a string";
}
'@
        'PyService/app/suppressed.py' = @'
import os  # noqa: F401
value = os.sep  # type: ignore[attr-defined]
other = 1  # pylint: disable=invalid-name
text = "a string naming # noqa is code"
'@
        'App/app/documented.py' = @'
"""A module docstring."""
import os


def documented(a,
               b):
    """A function docstring after a signature spanning two lines."""
    return a


class Documented:
    '''A class docstring.'''

    async def run(self) -> None:
        r"""A raw method docstring."""
        source = '''
def inner():
    """quoted fixture source, never a docstring"""
'''
        return source


def undocumented():
    value = "a string assigned, not a docstring"
    return value


def commented():
    # a comment before the body
    "a one-quote docstring after a comment"


def long():
    """The first line of a docstring spanning lines.

    "a body line opening with a quote"
    """
    return os.sep


def joined(values):
    ", ".join(values)
'@
        'Api/helped.ps1' = @'
<#
.SYNOPSIS
    Runs the widget.
#>
param([string]$Name)
<# A one-line block comment. #>
Write-Output $Name
'@
        'Ops/helped.ps1' = @'
<#
.SYNOPSIS
    Runs the tool.
#>
param()
'@
        'Api/herestring.ps1' = @"
`$text = @'
# noqa inside a here-string body
# A narrative line inside a here-string body
'@
# A narrative comment after the here-string closes.
"@
        'Api/attributed.ps1' = @'
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '')]
param()
# PSScriptAnalyzer disable PSUseApprovedVerbs
$pattern = '# noqa named inside a string'
'@
        'PyService/db/migrations/0001_thing.sql' = @'
-- Adds the thing.
-- Second header line, still part of the same block.
ALTER TABLE games ADD COLUMN thing text;
-- Running commentary below the first statement is not a header.
ALTER TABLE games ADD COLUMN other text; -- inline note
-- ============================================================
-- Section below the header
-- ============================================================
'@
        'PyService/db/seed.sql' = @'
-- Not a numbered migration.
INSERT INTO games DEFAULT VALUES;
-- ------------------------------
'@
        'Api/Migrations/20240101_Init.cs' = @'
public class Init
{
    // Generator narrative that must stay invisible.
}
'@
        'App/src/styles.css' = @'
/* Buttons */
.btn-primary {
  color: red;
}
/* A cataloged work's title - italicized the way a card catalog italicizes a title. */
.catalog-title {
  font-style: italic;
}
.thing {
  /* stylelint-disable-next-line declaration-property-value-allowed-list -- eslint-disable style tooling artifact */
  z-index: 3;
}
'@
        'Api/wwwroot/css/tabler.min.css' = @'
/*! Tabler v1.0 | @license MIT */
.a{color:red}
'@
        'App/.github/workflows/pinned.yml' = @'
steps:
  - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683 # v4.2.2
  - uses: azure/login@f5d393ae46f8fde4be8b75f32e3fc50e654ad0ca # v3.0.1 - revisit after the runner upgrade
  - uses: actions/setup-node@v4 # v4
    run: npm ci # install everything
'@
        'Site/directives.mjs' = @'
// @ts-check
// @ts-check because the config kept drifting
export default {};
'@
        'Packages/src/mirrored.ts' = @'
// An authored narrative comment in source.
export const a = 1;
'@
        'Packages/dist-test/mirrored.js' = @'
// The same comment, compiled into the test build output.
exports.a = 1;
'@
        'Packages/src/distribution/authored.ts' = @'
// A directory whose name merely starts with dist is authored source.
export const b = 2;
'@
        'Client/client/playwright-report/trace/assets/viewer.js' = @'
// A comment inside Playwright's generated HTML report bundle.
export const c = 3;
'@
        'Client/client/playwright-reporting/authored.ts' = @'
// A directory whose name merely starts with playwright-report is authored source.
export const d = 4;
'@
        'Client/client/cucumber-report/assets/report.js' = @'
// A comment inside the generated Cucumber HTML report bundle.
export const e = 5;
'@
        'Client/client/cucumber-reporting/authored.ts' = @'
// A directory whose name merely starts with cucumber-report is authored source.
export const f = 6;
'@
        'Client/client/.features-gen/chromium/e2e/features/generated.feature.spec.js' = @'
// Generated from: e2e/features/generated.feature
export const g = 7;
'@
        'Client/client/features-gen-notes/authored.ts' = @'
// A directory named like features-gen without the leading dot is authored source.
export const h = 8;
'@
        'Api/directives.ps1' = @'
#Requires -Version 7
#Requires -Version 7 so the ternary works
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }
#Requires -Modules @{ ModuleName = 'Pester' } since the suite needs it
Write-Output 'x'
$opener = @('<#', 'text', '#>')
<# a block comment beside no string #>
'@
    }
    $script:files = @{}
    foreach ($relative in $fixtures.Keys) {
        $script:files[(Join-Path $script:root $relative).Replace('/', '\')] = $fixtures[$relative] + [Environment]::NewLine
    }

    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CommentCatalog.ps1')
    Mock Get-GateItemPath { $Path }
    Mock Test-GateDirectory { $true }
    Mock Find-GateFileItem {
        @($script:files.Keys | Where-Object { $_.StartsWith("$Root\", [StringComparison]::OrdinalIgnoreCase) } | Sort-Object | ForEach-Object { [IO.FileInfo]::new($_) })
    }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { throw 'Read-GateFileLine is an adapter, which a unit test replaces' }
    Mock New-GateDirectory { }
    Mock Write-GateCsv { $script:written = @($Rows) }
    $script:exitCode = Invoke-CommentCatalog -WorkspaceRoot $script:root -VendorSuppressionIds @($vendorId) -OutputPath $outputPath 6>$null
    $script:rows = @($script:written)

    function Get-Row([string]$Fragment, [int]$Line) {
        @($script:rows | Where-Object { $_.Path -like "*$Fragment*" -and [int]$_.Line -eq $Line } | ForEach-Object { "$($_.Category)/$($_.Disposition)" })
    }
}

Describe 'Get-CommentCatalog' {
    It 'must flag: a @ts-check line carrying prose is an ordinary comment' {
        $Fragment = 'directives.mjs'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a #Requires line carrying prose is an ordinary comment' {
        $Fragment = 'directives.ps1'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a Requires module table carrying prose is an ordinary comment' {
        $Fragment = 'directives.ps1'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 4
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a one-line block comment after a string holding its opener is still reported' {
        $Fragment = 'directives.ps1'
        $Expected = 'block-comment/needs-triage'
        $Line = 7
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a version tag carrying prose is still a trailing comment' {
        $Fragment = 'pinned.yml'
        $Expected = 'trailing-comment/needs-triage'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a tag pin is not a SHA pin and stays reported' {
        $Fragment = 'pinned.yml'
        $Expected = 'trailing-comment/needs-triage'
        $Line = 4
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: an ordinary trailing comment in a workflow stays reported' {
        $Fragment = 'pinned.yml'
        $Expected = 'trailing-comment/needs-triage'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a one-line doc block does not swallow the rest of the file' {
        $Fragment = 'one-line-doc.ts'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a one-line plain block is reported' {
        $Fragment = 'one-line-plain.ts'
        $Expected = 'block-comment/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a multi-line plain block reports its body' {
        $Fragment = 'multi-line-plain.ts'
        $Expected = 'block-comment/needs-triage'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a multi-line plain block reports its opening fence' {
        $Fragment = 'multi-line-plain.ts'
        $Expected = 'block-comment/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a starred plain block is visible via its fence row' {
        $Fragment = 'starred-plain.css'
        $Expected = 'block-comment/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a multi-line JSDoc block is reported' {
        $Fragment = 'multi-line-doc.ts'
        $Expected = 'jsdoc-block/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a one-line JSDoc block is reported' {
        $Fragment = 'one-line-doc.ts'
        $Expected = 'jsdoc-block/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a bare AAA marker is reported in an integration test, since markers are unit-only' {
        $Fragment = 'IntegrationPhases.cs'
        $Expected = 'aaa-marker-outside-unit-tests/delete'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: the same marker is reported in an E2E test' {
        $Fragment = 'E2ePhases.cs'
        $Expected = 'aaa-marker-outside-unit-tests/delete'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a bare AAA marker is reported in a TypeScript integration spec' {
        $Fragment = 'IntegrationPhases.spec.ts'
        $Expected = 'aaa-marker-outside-csharp/delete'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a bare AAA marker is reported in a TypeScript unit spec' {
        $Fragment = 'UnitPhases.spec.ts'
        $Expected = 'aaa-marker-outside-csharp/delete'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a bare AAA marker is reported in a Python test' {
        $Fragment = 'test_phases.py'
        $Expected = 'aaa-marker-outside-csharp/delete'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a bare AAA marker is reported in a PowerShell file under a unit-test project' {
        $Fragment = 'Phases.Tests.ps1'
        $Expected = 'aaa-marker-outside-csharp/delete'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a combined AAA marker stays flagged' {
        $Fragment = 'Markers.cs'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 7
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a Stryker disable with a reason is a suppression to fix' {
        $Fragment = 'StrykerDisable.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a Stryker disable with no reason is a suppression to fix' {
        $Fragment = 'StrykerDisable.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 11
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a Stryker disable all is a suppression to fix' {
        $Fragment = 'StrykerDisable.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 17
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a pragma disable with a reason is a suppression to fix' {
        $Fragment = 'Markers.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 9
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a pragma mixing a vendor experimental id with one of ours is a suppression to fix' {
        $Fragment = 'VendorExperimental.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 6
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a stylelint disable in a CSS block is a suppression to fix' {
        $Fragment = 'styles.css'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 10
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a suppression in an ops repo is reported' {
        $Fragment = 'narrated.ps1'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a narrative comment in an ops repo is reported, since no repo is exempt' {
        $Fragment = 'narrated.ps1'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: @ts-nocheck is a suppression, not a tooling directive' {
        $Fragment = 'src\directives.ts'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: @ts-ignore is a suppression' {
        $Fragment = 'src\directives.ts'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a trailing eslint-disable-line is a suppression' {
        $Fragment = 'src\directives.ts'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: an istanbul ignore block is a suppression' {
        $Fragment = 'src\directives.ts'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 4
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a C# SuppressMessage attribute is a suppression' {
        $Fragment = 'Attributed.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a trailing NOSONAR is a suppression' {
        $Fragment = 'Attributed.cs'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 4
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a Python noqa is a suppression' {
        $Fragment = 'suppressed.py'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a Python type: ignore is a suppression' {
        $Fragment = 'suppressed.py'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 2
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a pylint disable is a suppression' {
        $Fragment = 'suppressed.py'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a module docstring' {
        $Fragment = 'documented.py'
        $Expected = 'docstring/migrate-and-delete'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a function docstring after a signature spanning two lines' {
        $Fragment = 'documented.py'
        $Expected = 'docstring/migrate-and-delete'
        $Line = 7
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a class docstring in single quotes' {
        $Fragment = 'documented.py'
        $Expected = 'docstring/migrate-and-delete'
        $Line = 12
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a raw docstring of an async method' {
        $Fragment = 'documented.py'
        $Expected = 'docstring/migrate-and-delete'
        $Line = 15
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a one-quote docstring after a comment' {
        $Fragment = 'documented.py'
        $Expected = 'docstring/migrate-and-delete'
        $Line = 30
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a docstring spanning lines, at its first line' {
        $Fragment = 'documented.py'
        $Expected = 'docstring/migrate-and-delete'
        $Line = 34
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a PowerShell SuppressMessageAttribute is a suppression' {
        $Fragment = 'attributed.ps1'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a PSScriptAnalyzer disable comment is a suppression' {
        $Fragment = 'attributed.ps1'
        $Expected = 'suppression-directive/fix-the-cause'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a comment after a here-string closes is reported' {
        $Fragment = 'herestring.ps1'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a comment-based help block is one row to migrate and delete' {
        $Fragment = 'Api\helped.ps1'
        $Expected = 'comment-based-help/migrate-and-delete'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a help block in an ops repo is reported' {
        $Fragment = 'Ops\helped.ps1'
        $Expected = 'comment-based-help/migrate-and-delete'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a one-line block comment is reported and does not swallow the lines after it' {
        $Fragment = 'Api\helped.ps1'
        $Expected = 'block-comment/needs-triage'
        $Line = 6
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a trailing comment is reported' {
        $Fragment = 'Markers.cs'
        $Expected = 'trailing-comment/needs-triage'
        $Line = 12
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: XML doc is migrate-or-delete' {
        $Fragment = 'Markers.cs'
        $Expected = 'xml-doc/delete-or-migrate'
        $Line = 15
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a section banner is delete' {
        $Fragment = 'Banner.cs'
        $Expected = 'section-banner/delete'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a glob does not silence the rest of the file' {
        $Fragment = 'globs.js'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a real block comment beside a string is still reported' {
        $Fragment = 'globs.js'
        $Expected = 'block-comment/needs-triage'
        $Line = 6
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a comment below a migration''s first statement still needs triage' {
        $Fragment = '0001_thing.sql'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 4
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a trailing SQL comment is reported' {
        $Fragment = '0001_thing.sql'
        $Expected = 'trailing-comment/needs-triage'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: an unnumbered .sql file gets no header exemption' {
        $Fragment = 'seed.sql'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a SQL banner in a migration is a banner, not narrative, and is not told to delete' {
        $Fragment = '0001_thing.sql'
        $Expected = 'section-banner/needs-triage'
        $Line = 6
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: prose between two banners is still narrative' {
        $Fragment = '0001_thing.sql'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 7
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a CSS banner divider is a row' {
        $Fragment = 'styles.css'
        $Expected = 'block-comment/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a CSS design-thesis comment is a row' {
        $Fragment = 'styles.css'
        $Expected = 'block-comment/needs-triage'
        $Line = 5
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a banner in an unnumbered .sql is delete' {
        $Fragment = 'seed.sql'
        $Expected = 'section-banner/delete'
        $Line = 3
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: an authored comment in src is a row' {
        $Fragment = 'src\mirrored.ts'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a directory merely starting with dist stays reported' {
        $Fragment = 'distribution\authored.ts'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a directory merely starting with playwright-report stays reported' {
        $Fragment = 'playwright-reporting\authored.ts'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a directory merely starting with cucumber-report stays reported' {
        $Fragment = 'cucumber-reporting\authored.ts'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }
    It 'must flag: a features-gen directory without the dot stays reported' {
        $Fragment = 'features-gen-notes\authored.ts'
        $Expected = 'narrative-or-restate/needs-triage'
        $Line = 1
        Get-Row $Fragment $Line | Should -Be @($Expected)
    }

    It 'must not flag: a bare @ts-check directive is not a comment' {
        $Fragment = 'directives.mjs'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a bare #Requires directive is not a comment' {
        $Fragment = 'directives.ps1'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a bare Requires module table is not a comment' {
        $Fragment = 'directives.ps1'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a block-comment opener inside a string literal is no comment' {
        $Fragment = 'directives.ps1'
        $Line = 6
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a pragma disabling only a vendor experimental-API diagnostic is allowed' {
        $Fragment = 'VendorExperimental.cs'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: its matching restore is allowed too' {
        $Fragment = 'VendorExperimental.cs'
        $Line = 5
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a SHA-pinned action with a bare version tag is allow-listed' {
        $Fragment = 'pinned.yml'
        $Line = 2
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a starred body line is not itemized apart from its fence' {
        $Fragment = 'starred-plain.css'
        $Line = 2
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a JSDoc body line is not reported separately from its block' {
        $Fragment = 'multi-line-doc.ts'
        $Line = 2
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a bare AAA marker is silent in a C# unit test' {
        $Fragment = 'Markers.cs'
        $Line = 5
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a TypeScript string naming suppressions is code' {
        $Fragment = 'src\directives.ts'
        $Line = 5
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a C# string naming SuppressMessage is code' {
        $Fragment = 'Attributed.cs'
        $Line = 5
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a Python string naming noqa is code' {
        $Fragment = 'suppressed.py'
        $Line = 4
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a docstring inside quoted fixture source' {
        $Fragment = 'documented.py'
        $Line = 18
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a string assigned in a body' {
        $Fragment = 'documented.py'
        $Line = 24
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a docstring body line opening with a quote' {
        $Fragment = 'documented.py'
        $Line = 36
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a first statement opening with a quote that is no bare string' {
        $Fragment = 'documented.py'
        $Line = 42
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a PowerShell string naming noqa is code' {
        $Fragment = 'attributed.ps1'
        $Line = 4
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a help block body line is not itemized apart from its block' {
        $Fragment = 'Api\helped.ps1'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a suppression inside a here-string body is text' {
        $Fragment = 'herestring.ps1'
        $Line = 2
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a comment inside a here-string body is text' {
        $Fragment = 'herestring.ps1'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a /* inside a string literal is not a block comment' {
        $Fragment = 'globs.js'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a numbered SQL migration header is silent' {
        $Fragment = '0001_thing.sql'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: the whole leading migration block is silent, not just line 1' {
        $Fragment = '0001_thing.sql'
        $Line = 2
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: SQL code without a comment is not reported' {
        $Fragment = '0001_thing.sql'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a CSS declaration without a comment is not a row' {
        $Fragment = 'styles.css'
        $Line = 2
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: minified vendored CSS is excluded entirely' {
        $Fragment = 'tabler.min.css'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a scaffolded C# migration stays excluded' {
        $Fragment = '20240101_Init.cs'
        $Line = 3
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a compiled copy under dist-test is excluded' {
        $Fragment = 'dist-test\mirrored.js'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a generated Playwright report bundle is excluded' {
        $Fragment = 'playwright-report\trace\assets\viewer.js'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a generated Cucumber report bundle is excluded' {
        $Fragment = 'cucumber-report\assets\report.js'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }
    It 'must not flag: a generated playwright-bdd spec is excluded' {
        $Fragment = '.features-gen\chromium\e2e\features\generated.feature.spec.js'
        $Line = 1
        Get-Row $Fragment $Line | Should -BeNullOrEmpty
    }

    It 'accepts every category it reports as a probe category' {
        @($script:rows | ForEach-Object Category | Sort-Object -Unique | Where-Object { $_ -cnotin $commentCatalogCategories }) | Should -BeNullOrEmpty
    }

    It 'gives every SQL row the Sql language' {
        @($script:rows | Where-Object { $_.Path -like '*0001_thing.sql*' } | ForEach-Object Language | Sort-Object -Unique) | Should -Be @('Sql')
    }
}
