Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PowerShellTestDataRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] -split "`n" }
    $script:repo = Get-UppercaseToken
    $script:zero = $script:structuralZero
    $script:one = $script:structuralOne
    $script:minusOne = $script:structuralMinusOne

    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }

    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }

    function Get-CSharpRow([string]$Line, [string]$Area = $script:scanUnitArea) {
        $rel = Join-Path -Path $script:repo -ChildPath "$script:repo$script:unitTestProjectMark" -AdditionalChildPath "$(Get-UppercaseToken)$script:csharpSourceExtension"
        $null = Initialize-TestDataFileState -FullName (Join-Path $TestDrive (Get-LowercaseToken)) -Extension $script:csharpSourceExtension -Rel $rel -Area $Area -Text $Line -Lines @($Line) -SweepsTestData $true
        @(Search-TestLiteralLine -repo $script:repo -relPath $rel -lineNum $script:firstLineNumber -area $Area -Raw $Line | Where-Object Rule -EQ $script:testDataRule)
    }

    function Get-TsRow([string]$Line) {
        $rel = Join-Path -Path $script:repo -ChildPath (Get-LowercaseToken) -AdditionalChildPath "$(Get-LowercaseToken)$(Get-First $script:specMarks)$script:typeScriptExtension"
        $null = Initialize-TestDataFileState -FullName (Join-Path $TestDrive (Get-LowercaseToken)) -Extension $script:typeScriptExtension -Rel $rel -Area $script:scanUnitArea -Text $Line -Lines @($Line) -SweepsTestData $true
        @(Search-TsTestLiteralLine -repo $script:repo -relPath $rel -lineNum $script:firstLineNumber -area $script:scanUnitArea -Raw $Line | Where-Object Rule -EQ $script:testDataRule)
    }

    function Get-PyRow([string]$Line) {
        $module = Get-LowercaseToken
        $lines = @((@'
def {0}{1}():
'@ -f $script:pythonTestPrefix, (Get-LowercaseToken)), $Line)
        $rel = Join-Path -Path $script:repo -ChildPath (Get-Last $script:pythonTestFolders) -AdditionalChildPath "$script:pythonTestPrefix$module$script:pythonModuleExtension"
        @(Invoke-TestDataFileScan -Repo $script:repo -Rel $rel -Area $script:scanUnitArea -Extension $script:pythonModuleExtension -Lines $lines -RawMap $null -Contexts $null)
    }

    function Get-PsRow([string]$Line, [switch]$Production) {
        @(Get-PowerShellTestDataFinding -Lines @($Line) -RelPath (Get-UppercaseToken) -Production:$Production)
    }
}

Describe 'Rule 11 passes a structural 0, 1 or -1 in C#' {
    It 'must-pass: an emptiness test' {
        Get-CSharpRow ((@'
        if (items.Length > {0}) {{ }}
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a count test against any other number' {
        (Get-CSharpRow ((@'
        if (items.Length > {0}) {{ }}
'@ -f (Get-GeneratedNumber)))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-pass: the first element' {
        Get-CSharpRow ((@'
        var first = items[{0}];
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-pass: the last element from the end' {
        Get-CSharpRow ((@'
        var last = items[^{0}];
'@ -f $script:one)) | Should -BeNullOrEmpty
    }
    It 'must-pass: one past an existing value' {
        Get-CSharpRow ((@'
        var missingId = existingId + {0};
'@ -f $script:one)) | Should -BeNullOrEmpty
    }
    It 'must-fire: any other offset' {
        (Get-CSharpRow ((@'
        var missingId = existingId + {0};
'@ -f (Get-GeneratedNumber)))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-pass: a constant named for its role' {
        Get-CSharpRow ((@'
        const int SingleCharacterLength = {0};
'@ -f $script:one)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a constant named for its value' {
        (Get-CSharpRow ((@'
        const int One = {0};
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a timing constant, whatever its value' {
        (Get-CSharpRow ((@'
        const int StaleSeconds = {0};
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-pass: an unsaved row id' {
        Get-CSharpRow ((@'
        var row = new Row {{ Id = {0} }};
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-fire: any other row id' {
        (Get-CSharpRow ((@'
        var row = new Row {{ Id = {0} }};
'@ -f (Get-GeneratedNumber)))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-pass: a loop start' {
        Get-CSharpRow ((@'
        for (var index = {0}; index < count; index++) {{ }}
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a zero an assertion expects' {
        (Get-CSharpRow ((@'
        Assert.Equal({0}, count);
'@ -f $script:zero))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a one a mock returns' {
        (Get-CSharpRow ((@'
        repository.Setup(r => r.SaveAsync()).ReturnsAsync({0});
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a one a delay waits' {
        (Get-CSharpRow ((@'
        await Task.Delay({0});
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a minus one an assertion expects' {
        (Get-CSharpRow ((@'
        Assert.Equal({0}, position);
'@ -f $script:minusOne))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a generator length is relabeled, never dropped' {
        $rows = Get-CSharpRow ((@'
        var token = Generated.LowercaseToken({0});
'@ -f (Get-GeneratedNumber)))
        @($rows | Where-Object Category -EQ $script:generatorArgumentCategory).Disposition | Should -Be @($script:roleNamedGeneratorDisposition)
    }
    It 'must-pass: a production one outside any timing' {
        Get-CSharpRow ((@'
        return {0};
'@ -f $script:one)) -Area $script:scanProductionArea | Should -BeNullOrEmpty
    }
    It 'must-fire: a production one a timing reads' {
        (Get-CSharpRow ((@'
        return TimeSpan.FromSeconds({0});
'@ -f $script:one)) -Area $script:scanProductionArea).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: any other production number' {
        (Get-CSharpRow ((@'
        return {0};
'@ -f (Get-GeneratedNumber))) -Area $script:scanProductionArea).Category | Should -Be @($script:magicNumberCategory)
    }
}

Describe 'Rule 11 passes a structural 0, 1 or -1 in TypeScript' {
    It 'must-pass: an emptiness test' {
        Get-TsRow ((@'
    if (items.length > {0}) {{
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-pass: an empty-collection assertion' {
        Get-TsRow ((@'
    expect(rows).toHaveLength({0});
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-pass: the last index' {
        Get-TsRow ((@'
    const lastIndex = items.length - {0};
'@ -f $script:one)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a one an assertion expects' {
        (Get-TsRow ((@'
    expect(total).toBe({0});
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
}

Describe 'Rule 11 passes a structural 0, 1 or -1 in Python' {
    It 'must-pass: an emptiness test' {
        Get-PyRow ((@'
    assert len(items) > {0}
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a one an assertion expects' {
        (Get-PyRow ((@'
    assert total == {0}
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a judged number after a structural one on the same line' {
        (Get-PyRow ((@'
    assert items[{0}] == {1}
'@ -f $script:zero, (Get-GeneratedNumber)))).Category | Should -Be @($script:magicNumberCategory)
    }
}

Describe 'Rule 11 passes a structural 0, 1 or -1 in PowerShell' {
    It 'must-pass: a failing exit code' {
        Get-PsRow ((@'
exit {0}
'@ -f $script:one)) | Should -BeNullOrEmpty
    }
    It 'must-fire: any other exit code' {
        (Get-PsRow ((@'
exit {0}
'@ -f (Get-GeneratedNumber)))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-pass: a sign test' {
        Get-PsRow ((@'
if ($count -gt {0}) {{ }}
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-pass: a sign test on a variable named for a retry' {
        Get-PsRow ((@'
if ($retryCount -gt {0}) {{ }}
'@ -f $script:zero)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a one a timeout parameter takes' {
        (Get-PsRow ((@'
Invoke-Thing -TimeoutSeconds {0}
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a one a sleep waits' {
        (Get-PsRow ((@'
Start-Sleep -Seconds {0}
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-fire: a one a comparison expects' {
        (Get-PsRow ((@'
$_ -eq {0}
'@ -f $script:one))).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'must-pass: a production zero outside any timing' {
        Get-PsRow ((@'
function Get-Nothing {{ return {0} }}
'@ -f $script:zero)) -Production | Should -BeNullOrEmpty
    }
}
