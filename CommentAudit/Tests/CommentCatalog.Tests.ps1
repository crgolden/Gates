#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateRunspaceIO.ps1')
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Find-GateCommandPath { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommand { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Invoke-GateScriptToLog { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGitWithError { throw [InvalidOperationException]::new() }
    Mock Show-GateConsoleLine { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CommentCatalog.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanListing.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Split-Fixture([string]$Text) { $Text -split '\r?\n' }
    function Get-Word { Get-LowercaseToken }
    function Get-Repo { Get-UppercaseToken }
    function Get-Leaf([string]$Extension) { "$(Get-LowercaseToken)$Extension" }
    function Get-Verdict([string]$Category, [string]$Disposition) { "$Category/$Disposition" }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Add-Fixture([string]$Relative, [string]$Text) {
        $script:fixtures[$Relative] = $Text
        $Relative
    }
    function Get-Row([string]$Relative, [string]$Needle) {
        $match, $null = @(Split-Fixture $script:fixtures[$Relative] | Select-String -SimpleMatch -Pattern $Needle)
        $number = $match.LineNumber
        @($script:rows | Where-Object { $_.Path -eq $Relative -and [int]$_.Line -eq $number } | ForEach-Object { Get-Verdict $_.Category $_.Disposition })
    }

    $script:narrative = Get-Verdict $script:narrativeCategory $script:needsTriageDisposition
    $script:block = Get-Verdict $script:blockCommentCategory $script:needsTriageDisposition
    $script:jsdoc = Get-Verdict $script:jsdocBlockCategory $script:needsTriageDisposition
    $script:trailing = Get-Verdict $script:trailingCommentCategory $script:needsTriageDisposition
    $script:suppression = Get-Verdict $script:suppressionCategory $script:fixTheCauseDisposition
    $script:docstring = Get-Verdict $script:docstringCategory $script:migrateAndDeleteDisposition
    $script:fenceOpen = '/*'
    $script:docOpen = '/**'
    $script:bare = Get-First $script:aaaMarkers
    $script:fixtures = [ordered]@{}

    $script:docWord = Get-Word
    $script:docNarrative = Get-Word
    $script:oneLineDoc = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
/** {0} */
export const {1} = {3};
// {2}
'@ -f $script:docWord, (Get-Word), $script:docNarrative, (Get-GeneratedNumber))

    $script:plainWord = Get-Word
    $script:oneLinePlain = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
/* {0} */
export const {1} = {2};
'@ -f $script:plainWord, (Get-Word), (Get-GeneratedNumber))

    $script:plainBody = Get-Word
    $script:multiLinePlain = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
/*
{0}
*/
export const {1} = {2};
'@ -f $script:plainBody, (Get-Word), (Get-GeneratedNumber))

    $script:docBody = Get-Word
    $script:multiLineDoc = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
/**
 * {0}
 */
export const {1} = {2};
'@ -f $script:docBody, (Get-Word), (Get-GeneratedNumber))

    $script:starredBody = Get-Word
    $script:starredPlain = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:cssExtension)) (@'
/*
 * {0}
 */
.{1} {{ color: red; }}
'@ -f $script:starredBody, (Get-Word))

    $script:globInString = Get-Word
    $script:globNarrative = Get-Word
    $script:globBlock = Get-Word
    $script:globs = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:javaScriptExtension)) (@'
export default [
  {{ {0}: ['**/*'] }},
  {{ {1}: ['**/*'] }},
];
// {2}
/* {3} */
'@ -f (Get-Word), $script:globInString, $script:globNarrative, $script:globBlock)

    $script:vendorDisable = Get-UppercaseToken
    $script:vendorRestore = Get-UppercaseToken
    $script:ownId = Get-UppercaseToken
    $script:vendorExperimental = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
public class {0}
{{
#pragma warning disable {1}
    public void {2}() {{ }}
#pragma warning restore {3}
#pragma warning disable {1}, {4}
    public void {5}() {{ }}
#pragma warning restore {1}, {4}
}}
'@ -f (Get-UppercaseToken), $script:vendorDisable, (Get-UppercaseToken), $script:vendorRestore, $script:ownId, (Get-UppercaseToken))

    $script:combined = "$(Get-First $script:aaaMarkers) + $(Get-First $script:aaaMarkers)"
    $script:pragmaReason = Get-Word
    $script:trailingWord = Get-Word
    $script:xmlDocWord = Get-Word
    $script:markers = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath "$(Get-UppercaseToken)$script:unitTestProjectMark" -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
public class {0}
{{
    public void {1}()
    {{
        // {2}
        var {3} = {13};
        // {4}
        var {5} = {3};
#pragma warning disable {6} // {7}
        var {8} = {5};
#pragma warning restore {6}
        var {9} = {8}; // {10}
    }}

    /// <summary>{11}</summary>
    public int {12} {{ get; set; }}
}}
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), $script:bare, (Get-Word), $script:combined, (Get-Word), (Get-UppercaseToken), $script:pragmaReason, (Get-Word), (Get-Word), $script:trailingWord, $script:xmlDocWord, (Get-UppercaseToken), (Get-GeneratedNumber))

    $script:strykerReason = Get-Word
    $script:strykerDisable = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
public class {0}
{{
    public bool {1}(int {2})
    {{
        // Stryker disable once {3} : {4}
        return {2} > {5};
    }}
}}
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-Word), (Get-UppercaseToken), $script:strykerReason, (Get-GeneratedNumber))

    $script:outsideUnitPhases = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath $script:e2eFolder -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
public class {0}
{{
    public void {1}()
    {{
        // {2}
        var {3} = {4};
    }}
}}
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), $script:bare, (Get-Word), (Get-GeneratedNumber))

    $script:specPhases = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$(Get-First $script:specMarks)$script:typeScriptExtension") (@'
{0}('-', () => {{
  // {1}
  const {2} = {3};
}});
'@ -f (Get-Word), $script:bare, (Get-Word), (Get-GeneratedNumber))

    $script:pythonPhases = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-First $script:pythonTestFolders) -AdditionalChildPath "$script:pythonTestPrefix$(Get-Word)$script:pythonModuleExtension") (@'
def {0}{1}():
    # {2}
    {3} = {4}
'@ -f $script:pythonTestPrefix, (Get-Word), $script:bare, (Get-Word), (Get-GeneratedNumber))

    $script:pesterPhases = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath "$(Get-UppercaseToken)$script:unitTestProjectMark" -AdditionalChildPath "$(Get-UppercaseToken)$script:pesterSuiteMark$script:powerShellScriptExtension") (@'
It '-' {{
    # {0}
    ${1} = {2}
}}
'@ -f $script:bare, (Get-Word), (Get-GeneratedNumber))

    $script:bannerRun = '──'
    $script:banner = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
public class {0}
{{
    // ─────────────────────────
    public int {1} {{ get; set; }}
}}
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))

    $script:narratedWord = Get-Word
    $script:narratedSuppressed = Get-Word
    $script:narrated = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:powerShellScriptExtension)) (@'
# {0}
${1} = {4}
Write-Output ${1} # {2} {3}
'@ -f $script:narratedWord, (Get-Word), $script:noqaDirective, $script:narratedSuppressed, (Get-GeneratedNumber))

    $script:noCheck = Get-Word
    $script:ignored = Get-Word
    $script:eslintLine = Get-Word
    $script:istanbulBlock = Get-Word
    $script:tsNamed = Get-Word
    $script:directivesTs = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
// @ts-nocheck {0}
// @ts-ignore {1}
const {2}: number = '-' as never; // eslint-disable-line {3}
/* istanbul ignore next {4} */
const {5} = '# {6} {7}';
'@ -f $script:noCheck, $script:ignored, (Get-Word), $script:eslintLine, $script:istanbulBlock, $script:tsNamed, $script:noqaDirective, (Get-Word))

    $script:attributeArguments = '("-", "-")'
    $script:sonarWord = Get-Word
    $script:csNamed = Get-UppercaseToken
    $script:attributedCs = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
[{0}{1}]
public class {2}
{{
    public int {3}() => {7}; // NOSONAR {4}
    public string {5}() => "{0} {6}";
}}
'@ -f $script:messageSuppressionAttribute, $script:attributeArguments, (Get-UppercaseToken), (Get-UppercaseToken), $script:sonarWord, $script:csNamed, (Get-Word), (Get-GeneratedNumber))

    $script:noqaImport = Get-Word
    $script:typeIgnored = Get-Word
    $script:pylintDisabled = Get-Word
    $script:pyNamed = Get-Word
    $script:suppressedPy = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:pythonModuleExtension)) (@'
import {0}  # {1}: F401
{2} = {0}.sep  # type: ignore[attr-defined]
{3} = {6}  # pylint: disable=invalid-name
{4} = "# {1} {5}"
'@ -f $script:noqaImport, $script:noqaDirective, $script:typeIgnored, $script:pylintDisabled, $script:pyNamed, (Get-Word), (Get-GeneratedNumber))

    $script:moduleDoc = Get-Word
    $script:functionDoc = Get-Word
    $script:classDoc = Get-Word
    $script:rawDoc = Get-Word
    $script:quotedSource = Get-Word
    $script:assigned = Get-Word
    $script:oneQuoteDoc = Get-Word
    $script:spanningDoc = Get-Word
    $script:quotedBody = Get-Word
    $script:joined = Get-Word
    $script:documented = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:pythonModuleExtension)) (@'
"""{0}"""
import os


def {1}(a,
        b):
    """{2}"""
    return a


class {3}:
    '''{4}'''

    async def {5}(self) -> None:
        r"""{6}"""
        {7} = '''
def {8}():
    """{9}"""
'''
        return {7}


def {10}():
    {11} = "{12}"
    return {11}


def {13}():
    # {14}
    "{15}"


def {16}():
    """{17}

    "{18}"
    """
    return os.sep


def {19}({20}):
    ", ".join({21})
'@ -f $script:moduleDoc, (Get-Word), $script:functionDoc, (Get-UppercaseToken), $script:classDoc, (Get-Word), $script:rawDoc, (Get-Word), (Get-Word),
        $script:quotedSource, (Get-Word), (Get-Word), $script:assigned, (Get-Word), (Get-Word), $script:oneQuoteDoc, (Get-Word), $script:spanningDoc,
        $script:quotedBody, (Get-Word), (Get-Word), $script:joined)

    $script:routeDoc = Get-Word
    $script:wrappedRouteDoc = Get-Word
    $script:stackedRouteDoc = Get-Word
    $script:decoratedDoc = Get-Word
    $script:afterRouteDoc = Get-Word
    $script:routed = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:pythonModuleExtension)) (@'
@{0}.get("/{1}")
async def {2}():
    """{3}"""
    return {4}


@{0}.post(
    "/{5}",
    status_code={6},
)
def {7}():
    """{8}"""


@{9}
@{0}.delete("/{10}")
def {11}():
    """{12}"""


@{9}
def {13}():
    """{14}"""


def {15}():
    """{16}"""
'@ -f (Get-Word), (Get-Word), (Get-Word), $script:routeDoc, (Get-Word), (Get-Word), (Get-GeneratedNumber), (Get-Word), $script:wrappedRouteDoc,
        (Get-Word), (Get-Word), (Get-Word), $script:stackedRouteDoc, (Get-Word), $script:decoratedDoc, (Get-Word), $script:afterRouteDoc)

    $script:helpBody = Get-Word
    $script:psBlockWord = Get-Word
    $script:helped = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:powerShellScriptExtension)) (@'
<#
.SYNOPSIS
    {0}
#>
param([string]${1})
<# {2} #>
Write-Output ${1}
'@ -f $script:helpBody, (Get-Word), $script:psBlockWord)

    $script:hereSuppressed = Get-Word
    $script:hereComment = Get-Word
    $script:afterHere = Get-Word
    $script:hereString = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:powerShellScriptExtension)) (@"
`${0} = @'
# {1} {2}
# {3}
'@
# {4}
"@ -f (Get-Word), $script:noqaDirective, $script:hereSuppressed, $script:hereComment, $script:afterHere)
    $script:chainedComment = Get-Word
    $script:chainedHereString = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:powerShellScriptExtension)) (@"
`${0} = @((@'
{1}
'@), '', (@'
# {2}
'@))
"@ -f (Get-Word), (Get-Word), $script:chainedComment)

    $script:psAttributeArguments = "('-', '-')"
    $script:analyzerDisabled = Get-UppercaseToken
    $script:psNamed = Get-Word
    $script:attributedPs = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:powerShellScriptExtension)) (@'
[Diagnostics.CodeAnalysis.{0}Attribute{1}]
param()
# PSScriptAnalyzer disable {2}
${3} = '# {4} {5}'
'@ -f $script:messageSuppressionAttribute, $script:psAttributeArguments, $script:analyzerDisabled, $script:psNamed, $script:noqaDirective, (Get-Word))

    $script:headerFirst = Get-Word
    $script:headerSecond = Get-Word
    $script:migrationColumn = Get-Word
    $script:belowStatement = Get-Word
    $script:sqlTrailing = Get-Word
    $script:betweenBanners = Get-Word
    $script:sqlBannerRun = '-- ==='
    $script:migration = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath $script:numberedMigrationFolder, "$((-join ([string[]]::new($script:migrationNumberDigits) | ForEach-Object { Get-GeneratedNumber })).Remove($script:migrationNumberDigits))_$(Get-Word)$script:sqlExtension") (@'
-- {0}
-- {1}
ALTER TABLE {2} ADD COLUMN {3} text;
-- {4}
ALTER TABLE {2} ADD COLUMN {5} text; -- {6}
-- ============================================================
-- {7}
-- ============================================================
'@ -f $script:headerFirst, $script:headerSecond, (Get-Word), $script:migrationColumn, $script:belowStatement, (Get-Word), $script:sqlTrailing, $script:betweenBanners)

    $script:seedWord = Get-Word
    $script:seedBannerRun = '-- ---'
    $script:seed = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:sqlExtension)) (@'
-- {0}
INSERT INTO {1} DEFAULT VALUES;
-- ------------------------------
'@ -f $script:seedWord, (Get-Word))

    $script:scaffoldedWord = Get-Word
    $script:scaffolded = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-First $csharpOnlyExcludeDirNames) -AdditionalChildPath (Get-Leaf $script:csharpSourceExtension)) (@'
public class {0}
{{
    // {1}
}}
'@ -f (Get-UppercaseToken), $script:scaffoldedWord)

    $script:styleComment = Get-Word
    $script:styleSelector = Get-Word
    $script:stylelintRule = Get-Word
    $script:styles = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:cssExtension)) (@'
/* {0} */
.{1} {{
  color: red;
}}
.{2} {{
  /* stylelint-disable-next-line {3} -- {4} */
  z-index: {5};
}}
'@ -f $script:styleComment, $script:styleSelector, (Get-Word), $script:stylelintRule, (Get-Word), (Get-GeneratedNumber))

    $script:minifiedWord = Get-Word
    $script:minified = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$script:minifiedStyleSuffix") (@'
/*! {0} */
.{1}{{color:red}}
'@ -f $script:minifiedWord, (Get-Word))

    $script:shaPinned = Get-HexToken -Length $script:actionShaDigits
    $script:proseSha = Get-HexToken -Length $script:actionShaDigits
    $script:tagAction = Get-Word
    $script:runWord = Get-Word
    $script:version = "$(Get-GeneratedNumber).$(Get-GeneratedNumber).$(Get-GeneratedNumber)"
    $script:tag = Get-GeneratedNumber
    $script:pinned = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:yamlExtension)) (@'
steps:
  - uses: {0}/{1}@{2} # v{3}
  - uses: {0}/{4}@{5} # v{3} - {6}
  - uses: {0}/{7}@v{8} # v{8}
    run: {9} # {10}
'@ -f (Get-Word), (Get-Word), $script:shaPinned, $script:version, (Get-Word), $script:proseSha, (Get-Word), $script:tagAction, $script:tag, $script:runWord, (Get-Word))

    $script:tsCheckBare = '// @'
    $script:tsCheckProse = Get-Word
    $script:directivesMjs = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:javaScriptModuleExtension)) (@'
// @ts-check
// @ts-check {0}
export default {{}};
'@ -f $script:tsCheckProse)

    $script:requiredVersion = Get-GeneratedNumber
    $script:requiresProse = Get-Word
    $script:tableVersion = "$(Get-GeneratedNumber).$(Get-GeneratedNumber)"
    $script:tableProse = Get-Word
    $script:openerName = Get-Word
    $script:psBlockBeside = Get-Word
    $script:directivesPs = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-Word) -AdditionalChildPath (Get-Leaf $script:powerShellScriptExtension)) (@'
#Requires -Version {0}
#Requires -Version {0} {1}
#Requires -Modules @{{ ModuleName = '{2}'; ModuleVersion = '{3}' }}
#Requires -Modules @{{ ModuleName = '{2}' }} {4}
Write-Output '-'
${5} = @('<#', '-', '#>')
<# {6} #>
'@ -f $script:requiredVersion, $script:requiresProse, (Get-Word), $script:tableVersion, $script:tableProse, $script:openerName, $script:psBlockBeside)

    $script:excludedWord = Get-Word
    $script:excluded = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath (Get-First $excludeDirNames) -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
// {0}
export const {1} = {2};
'@ -f $script:excludedWord, (Get-Word), (Get-GeneratedNumber))

    $script:containingWord = Get-Word
    $script:containing = Add-Fixture (Join-Path -Path (Get-Repo) -ChildPath "$(Get-Word)$(Get-First $excludeDirNames)" -AdditionalChildPath (Get-Leaf $script:typeScriptExtension)) (@'
// {0}
export const {1} = {2};
'@ -f $script:containingWord, (Get-Word), (Get-GeneratedNumber))

    $script:root = Join-Path $TestDrive (Get-Word)
    $script:files = @{}
    foreach ($relative in $script:fixtures.Keys) {
        $script:files[(Join-Path $script:root $relative)] = $script:fixtures[$relative] + [Environment]::NewLine
    }

    Mock Get-GateItemPath { $Path }
    Mock Test-GateDirectory { $true }
    Mock Test-GatePath { throw [InvalidOperationException]::new() }
    Mock Get-GateChildDirectory { throw [InvalidOperationException]::new() }
    Mock Get-GateFileItem { throw [InvalidOperationException]::new() }
    Mock Find-GateFileItem { throw [InvalidOperationException]::new() }
    Mock Get-ScanItem {
        @($script:files.Keys | Where-Object { $_.StartsWith("$ScanRoot\", [StringComparison]::OrdinalIgnoreCase) } | Sort-Object | ForEach-Object { ConvertTo-ScanFile -Path $_ })
    }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { }
    Mock Write-GateCsv { $script:written = @($Rows) }
    $null = Invoke-CommentCatalog -WorkspaceRoot $script:root -VendorSuppressionIds @($script:vendorDisable, $script:vendorRestore) -OutputPath (Join-Path $script:root (Get-Word))
    $script:rows = @($script:written)
}

Describe 'Get-CommentCatalog' {
    It 'must flag: a @ts-check line carrying prose is an ordinary comment' {
        Get-Row $script:directivesMjs $script:tsCheckProse | Should -Be @($script:narrative)
    }
    It 'must flag: a #Requires line carrying prose is an ordinary comment' {
        Get-Row $script:directivesPs $script:requiresProse | Should -Be @($script:narrative)
    }
    It 'must flag: a Requires module table carrying prose is an ordinary comment' {
        Get-Row $script:directivesPs $script:tableProse | Should -Be @($script:narrative)
    }
    It 'must flag: a one-line block comment after a string holding its opener is still reported' {
        Get-Row $script:directivesPs $script:psBlockBeside | Should -Be @($script:block)
    }
    It 'must flag: a version tag carrying prose is still a trailing comment' {
        Get-Row $script:pinned $script:proseSha | Should -Be @($script:trailing)
    }
    It 'must flag: a tag pin is not a SHA pin and stays reported' {
        Get-Row $script:pinned $script:tagAction | Should -Be @($script:trailing)
    }
    It 'must flag: an ordinary trailing comment in a workflow stays reported' {
        Get-Row $script:pinned $script:runWord | Should -Be @($script:trailing)
    }
    It 'must flag: a one-line doc block does not swallow the rest of the file' {
        Get-Row $script:oneLineDoc $script:docNarrative | Should -Be @($script:narrative)
    }
    It 'must flag: a one-line plain block is reported' {
        Get-Row $script:oneLinePlain $script:plainWord | Should -Be @($script:block)
    }
    It 'must flag: a multi-line plain block reports its body' {
        Get-Row $script:multiLinePlain $script:plainBody | Should -Be @($script:block)
    }
    It 'must flag: a multi-line plain block reports its opening fence' {
        Get-Row $script:multiLinePlain $script:fenceOpen | Should -Be @($script:block)
    }
    It 'must flag: a starred plain block is visible via its fence row' {
        Get-Row $script:starredPlain $script:fenceOpen | Should -Be @($script:block)
    }
    It 'must flag: a multi-line JSDoc block is reported' {
        Get-Row $script:multiLineDoc $script:docOpen | Should -Be @($script:jsdoc)
    }
    It 'must flag: a one-line JSDoc block is reported' {
        Get-Row $script:oneLineDoc $script:docWord | Should -Be @($script:jsdoc)
    }
    It 'must flag: a bare AAA marker is reported in a C# test outside the unit tier, since markers are unit-only' {
        Get-Row $script:outsideUnitPhases "// $script:bare" | Should -Be @(Get-Verdict $script:aaaOutsideUnitTestsCategory $script:deleteDisposition)
    }
    It 'must flag: a bare AAA marker is reported in a TypeScript spec' {
        Get-Row $script:specPhases "// $script:bare" | Should -Be @(Get-Verdict $script:aaaOutsideCSharpCategory $script:deleteDisposition)
    }
    It 'must flag: a bare AAA marker is reported in a Python test' {
        Get-Row $script:pythonPhases "# $script:bare" | Should -Be @(Get-Verdict $script:aaaOutsideCSharpCategory $script:deleteDisposition)
    }
    It 'must flag: a bare AAA marker is reported in a PowerShell file under a unit-test project' {
        Get-Row $script:pesterPhases "# $script:bare" | Should -Be @(Get-Verdict $script:aaaOutsideCSharpCategory $script:deleteDisposition)
    }
    It 'must flag: a combined AAA marker stays flagged' {
        Get-Row $script:markers $script:combined | Should -Be @($script:narrative)
    }
    It 'must flag: a Stryker disable is a suppression to fix' {
        Get-Row $script:strykerDisable $script:strykerReason | Should -Be @($script:suppression)
    }
    It 'must flag: a pragma disable with a reason is a suppression to fix' {
        Get-Row $script:markers $script:pragmaReason | Should -Be @($script:suppression)
    }
    It 'must flag: a pragma mixing a vendor experimental id with one of ours is a suppression to fix' {
        Get-Row $script:vendorExperimental "$script:vendorDisable, $script:ownId" | Should -Be @($script:suppression)
    }
    It 'must flag: a stylelint disable in a CSS block is a suppression to fix' {
        Get-Row $script:styles $script:stylelintRule | Should -Be @($script:suppression)
    }
    It 'must flag: a trailing suppression in a PowerShell script is reported' {
        Get-Row $script:narrated $script:narratedSuppressed | Should -Be @($script:suppression)
    }
    It 'must flag: a narrative comment in a PowerShell script is reported' {
        Get-Row $script:narrated $script:narratedWord | Should -Be @($script:narrative)
    }
    It 'must flag: @ts-nocheck is a suppression, not a tooling directive' {
        Get-Row $script:directivesTs $script:noCheck | Should -Be @($script:suppression)
    }
    It 'must flag: @ts-ignore is a suppression' {
        Get-Row $script:directivesTs $script:ignored | Should -Be @($script:suppression)
    }
    It 'must flag: a trailing eslint-disable-line is a suppression' {
        Get-Row $script:directivesTs $script:eslintLine | Should -Be @($script:suppression)
    }
    It 'must flag: an istanbul ignore block is a suppression' {
        Get-Row $script:directivesTs $script:istanbulBlock | Should -Be @($script:suppression)
    }
    It 'must flag: a C# SuppressMessage attribute is a suppression' {
        Get-Row $script:attributedCs $script:attributeArguments | Should -Be @($script:suppression)
    }
    It 'must flag: a trailing NOSONAR is a suppression' {
        Get-Row $script:attributedCs $script:sonarWord | Should -Be @($script:suppression)
    }
    It 'must flag: a Python noqa is a suppression' {
        Get-Row $script:suppressedPy $script:noqaImport | Should -Be @($script:suppression)
    }
    It 'must flag: a Python type: ignore is a suppression' {
        Get-Row $script:suppressedPy $script:typeIgnored | Should -Be @($script:suppression)
    }
    It 'must flag: a pylint disable is a suppression' {
        Get-Row $script:suppressedPy $script:pylintDisabled | Should -Be @($script:suppression)
    }
    It 'must flag: a module docstring' {
        Get-Row $script:documented $script:moduleDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a function docstring after a signature spanning two lines' {
        Get-Row $script:documented $script:functionDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a class docstring in single quotes' {
        Get-Row $script:documented $script:classDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a raw docstring of an async method' {
        Get-Row $script:documented $script:rawDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a one-quote docstring after a comment' {
        Get-Row $script:documented $script:oneQuoteDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a docstring spanning lines, at its first line' {
        Get-Row $script:documented $script:spanningDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a docstring under a decorator that publishes no route' {
        Get-Row $script:routed $script:decoratedDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a docstring of a plain function after a route handler' {
        Get-Row $script:routed $script:afterRouteDoc | Should -Be @($script:docstring)
    }
    It 'must flag: a PowerShell SuppressMessageAttribute is a suppression' {
        Get-Row $script:attributedPs $script:psAttributeArguments | Should -Be @($script:suppression)
    }
    It 'must flag: a PSScriptAnalyzer disable comment is a suppression' {
        Get-Row $script:attributedPs $script:analyzerDisabled | Should -Be @($script:suppression)
    }
    It 'must flag: a comment after a here-string closes is reported' {
        Get-Row $script:hereString $script:afterHere | Should -Be @($script:narrative)
    }
    It 'must flag: a comment-based help block is one row to migrate and delete' {
        Get-Row $script:helped '<#' | Should -Be @(Get-Verdict $script:commentBasedHelpCategory $script:migrateAndDeleteDisposition)
    }
    It 'must flag: a one-line block comment is reported and does not swallow the lines after it' {
        Get-Row $script:helped $script:psBlockWord | Should -Be @($script:block)
    }
    It 'must flag: a trailing comment is reported' {
        Get-Row $script:markers $script:trailingWord | Should -Be @($script:trailing)
    }
    It 'must flag: XML doc is migrate-or-delete' {
        Get-Row $script:markers $script:xmlDocWord | Should -Be @(Get-Verdict $script:xmlDocCategory $script:deleteOrMigrateDisposition)
    }
    It 'must flag: a section banner is delete' {
        Get-Row $script:banner $script:bannerRun | Should -Be @(Get-Verdict $script:sectionBannerCategory $script:deleteDisposition)
    }
    It 'must flag: a glob does not silence the rest of the file' {
        Get-Row $script:globs $script:globNarrative | Should -Be @($script:narrative)
    }
    It 'must flag: a real block comment after a line holding an opener in a string is still reported' {
        Get-Row $script:globs $script:globBlock | Should -Be @($script:block)
    }
    It 'must flag: a comment below a migration''s first statement still needs triage' {
        Get-Row $script:migration $script:belowStatement | Should -Be @($script:narrative)
    }
    It 'must flag: a trailing SQL comment is reported' {
        Get-Row $script:migration $script:sqlTrailing | Should -Be @($script:trailing)
    }
    It 'must flag: an unnumbered .sql file gets no header exemption' {
        Get-Row $script:seed $script:seedWord | Should -Be @($script:narrative)
    }
    It 'must flag: a SQL banner in a migration is a banner, not narrative, and is not told to delete' {
        Get-Row $script:migration $script:sqlBannerRun | Should -Be @(Get-Verdict $script:sectionBannerCategory $script:needsTriageDisposition)
    }
    It 'must flag: prose between two banners is still narrative' {
        Get-Row $script:migration $script:betweenBanners | Should -Be @($script:narrative)
    }
    It 'must flag: a one-line CSS comment is a row' {
        Get-Row $script:styles $script:styleComment | Should -Be @($script:block)
    }
    It 'must flag: a banner in an unnumbered .sql is delete' {
        Get-Row $script:seed $script:seedBannerRun | Should -Be @(Get-Verdict $script:sectionBannerCategory $script:deleteDisposition)
    }
    It 'must flag: a directory whose name merely contains an excluded name stays reported' {
        Get-Row $script:containing $script:containingWord | Should -Be @($script:narrative)
    }

    It 'must not flag: a bare @ts-check directive is not a comment' {
        Get-Row $script:directivesMjs $script:tsCheckBare | Should -BeNullOrEmpty
    }
    It 'must not flag: a bare #Requires directive is not a comment' {
        Get-Row $script:directivesPs $script:requiredVersion | Should -BeNullOrEmpty
    }
    It 'must not flag: a bare Requires module table is not a comment' {
        Get-Row $script:directivesPs $script:tableVersion | Should -BeNullOrEmpty
    }
    It 'must not flag: a block-comment opener inside a string literal is no comment' {
        Get-Row $script:directivesPs $script:openerName | Should -BeNullOrEmpty
    }
    It 'must not flag: a pragma disabling only a vendor experimental-API diagnostic is allowed' {
        Get-Row $script:vendorExperimental $script:vendorDisable | Should -BeNullOrEmpty
    }
    It 'must not flag: a restore of only a vendor experimental-API diagnostic is allowed too' {
        Get-Row $script:vendorExperimental $script:vendorRestore | Should -BeNullOrEmpty
    }
    It 'must not flag: a SHA-pinned action with a bare version tag is allow-listed' {
        Get-Row $script:pinned $script:shaPinned | Should -BeNullOrEmpty
    }
    It 'must not flag: a starred body line is not itemized apart from its fence' {
        Get-Row $script:starredPlain $script:starredBody | Should -BeNullOrEmpty
    }
    It 'must not flag: a JSDoc body line is not reported separately from its block' {
        Get-Row $script:multiLineDoc $script:docBody | Should -BeNullOrEmpty
    }
    It 'must not flag: a bare AAA marker is silent in a C# unit test' {
        Get-Row $script:markers "// $script:bare" | Should -BeNullOrEmpty
    }
    It 'must not flag: a TypeScript string naming suppressions is code' {
        Get-Row $script:directivesTs $script:tsNamed | Should -BeNullOrEmpty
    }
    It 'must not flag: a C# string naming SuppressMessage is code' {
        Get-Row $script:attributedCs $script:csNamed | Should -BeNullOrEmpty
    }
    It 'must not flag: a Python string naming noqa is code' {
        Get-Row $script:suppressedPy $script:pyNamed | Should -BeNullOrEmpty
    }
    It 'must not flag: a docstring inside quoted fixture source' {
        Get-Row $script:documented $script:quotedSource | Should -BeNullOrEmpty
    }
    It 'must not flag: a string assigned in a body' {
        Get-Row $script:documented $script:assigned | Should -BeNullOrEmpty
    }
    It 'must not flag: a docstring body line opening with a quote' {
        Get-Row $script:documented $script:quotedBody | Should -BeNullOrEmpty
    }
    It 'must not flag: a first statement opening with a quote that is no bare string' {
        Get-Row $script:documented $script:joined | Should -BeNullOrEmpty
    }
    It 'must not flag: a route handler docstring, which is published API' {
        Get-Row $script:routed $script:routeDoc | Should -BeNullOrEmpty
    }
    It 'must not flag: a route handler docstring under a decorator spanning lines' {
        Get-Row $script:routed $script:wrappedRouteDoc | Should -BeNullOrEmpty
    }
    It 'must not flag: a route handler docstring under stacked decorators' {
        Get-Row $script:routed $script:stackedRouteDoc | Should -BeNullOrEmpty
    }
    It 'must not flag: a PowerShell string naming noqa is code' {
        Get-Row $script:attributedPs $script:psNamed | Should -BeNullOrEmpty
    }
    It 'must not flag: a help block body line is not itemized apart from its block' {
        Get-Row $script:helped $script:helpBody | Should -BeNullOrEmpty
    }
    It 'must not flag: a suppression inside a here-string body is text' {
        Get-Row $script:hereString $script:hereSuppressed | Should -BeNullOrEmpty
    }
    It 'must not flag: a comment inside a here-string body is text' {
        Get-Row $script:hereString $script:hereComment | Should -BeNullOrEmpty
    }
    It 'must not flag: a comment inside a here-string opened on the line that closes another is text' {
        Get-Row $script:chainedHereString $script:chainedComment | Should -BeNullOrEmpty
    }
    It 'must not flag: a /* inside a string literal is not a block comment' {
        Get-Row $script:globs $script:globInString | Should -BeNullOrEmpty
    }
    It 'must not flag: a numbered SQL migration header is silent' {
        Get-Row $script:migration $script:headerFirst | Should -BeNullOrEmpty
    }
    It 'must not flag: the whole leading migration block is silent, not just its first line' {
        Get-Row $script:migration $script:headerSecond | Should -BeNullOrEmpty
    }
    It 'must not flag: SQL code without a comment is not reported' {
        Get-Row $script:migration $script:migrationColumn | Should -BeNullOrEmpty
    }
    It 'must not flag: a CSS declaration without a comment is not a row' {
        Get-Row $script:styles $script:styleSelector | Should -BeNullOrEmpty
    }
    It 'must not flag: minified vendored CSS is excluded entirely' {
        Get-Row $script:minified $script:minifiedWord | Should -BeNullOrEmpty
    }
    It 'must not flag: a scaffolded C# migration stays excluded' {
        Get-Row $script:scaffolded $script:scaffoldedWord | Should -BeNullOrEmpty
    }
    It 'must not flag: a file under an excluded directory is excluded' {
        Get-Row $script:excluded $script:excludedWord | Should -BeNullOrEmpty
    }

    It 'accepts every category it reports as a probe category' {
        @($script:rows | ForEach-Object Category | Sort-Object -Unique | Where-Object { $_ -cnotin $script:commentCatalogCategories }) | Should -BeNullOrEmpty
    }

    It 'gives every SQL row the Sql language' {
        @($script:rows | Where-Object { $_.Path -eq $script:migration } | ForEach-Object Language | Sort-Object -Unique) | Should -Be @($script:sqlLanguage)
    }
}

Describe 'ConvertTo-ScanCrashRow' {
    It 'must-name: the file, the message and the throw site from the innermost frame' {
        $rel = Get-Leaf (Get-First @((Get-ScanExtensionMap).Keys))
        $message = Get-Word
        $throwFile = Join-Path $TestDrive (Get-Word)
        $throwLine = Get-GeneratedNumber
        $trace = @"
at $(Get-Repo), $($throwFile): line $($throwLine)
at $(Get-Repo), $(Join-Path $TestDrive (Get-Word)): line $(Get-GeneratedNumber)
"@
        $row = ConvertTo-ScanCrashRow -Repo (Get-Repo) -Rel $rel -Lang (Get-Word) -Message $message -Trace $trace
        ($row.Path, $row.Category, $row.Disposition, $row.Snippet) |
            Should -Be @($rel, $script:scanCrashedCategory, $script:fixTheScanDisposition, ($script:scanCrashSiteFormat -f $message, $throwFile, $throwLine))
    }
    It 'control: a trace with no frame keeps the message alone' {
        $message = Get-Word
        (ConvertTo-ScanCrashRow -Repo (Get-Repo) -Rel (Get-Word) -Lang (Get-Word) -Message $message -Trace (Get-Word)).Snippet | Should -Be $message
    }
}

Describe 'Invoke-CommentCatalog when one file''s scan throws' {
    BeforeAll {
        $script:crashRoot = Join-Path $TestDrive (Get-Word)
        $extension = Get-First @((Get-ScanExtensionMap).Keys)
        $script:crashing = ConvertTo-ScanFile -Path (Join-Path (Join-Path $script:crashRoot (Get-Repo)) (Get-Leaf $extension))
        $script:scanned = ConvertTo-ScanFile -Path (Join-Path (Join-Path $script:crashRoot (Get-Repo)) (Get-Leaf $extension))
        $script:keptCategory = Get-Word
        Mock Test-GateDirectory { $true }
        Mock Get-GateItemPath { $Path }
        Mock Get-CommentScanRoot { $script:crashRoot }
        Mock Get-CommentScanFile { @($script:crashing, $script:scanned) }
        Mock Search-CommentFile { throw (Get-Word) } -ParameterFilter { $File.FullName -eq $script:crashing.FullName }
        Mock Search-CommentFile { [pscustomobject]@{ Repo = $Repo; Path = $Rel; Line = Get-GeneratedNumber; Language = $Lang; Category = $script:keptCategory; Disposition = Get-Word; Snippet = Get-Word } } -ParameterFilter { $File.FullName -eq $script:scanned.FullName }
        Mock New-GateDirectory { }
        Mock Write-GateCsv { $script:crashWritten = @($Rows) }
        $null = Invoke-CommentCatalog -WorkspaceRoot $script:crashRoot -VendorSuppressionIds @() -OutputPath (Join-Path $script:crashRoot (Get-Word))
    }
    It 'must-continue: the file after the crash is still scanned and its row written' {
        @($script:crashWritten | Where-Object Category -ceq $script:keptCategory).Path | Should -Be ([IO.Path]::GetRelativePath($script:crashRoot, $script:scanned.FullName))
    }
    It 'must-report: the crashing file is a scan-crashed row' {
        @($script:crashWritten | Where-Object Category -ceq $script:scanCrashedCategory).Path | Should -Be ([IO.Path]::GetRelativePath($script:crashRoot, $script:crashing.FullName))
    }
}
