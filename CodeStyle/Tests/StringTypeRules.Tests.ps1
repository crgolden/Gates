Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\StringTypeRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Get-MemberName { "$(Get-UppercaseToken)$(Get-LowercaseToken)" }
    function Get-LocalName { Get-LowercaseToken }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-ConversionType { Get-First $script:stringConversionTypeNames }
    function Get-UrlName { "$(Get-MemberName)$(Get-First $script:urlSuffixes)" }
    function Get-Modifier { Get-First $script:accessModifiers }

    function Get-Fact([bool]$OData, [string[]]$Ignored = @(), [hashtable]$Members = @{}) {
        $ignoredSet = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach ($name in $Ignored) { [void]$ignoredSet.Add($name) }
        $memberTable = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
        foreach ($name in $Members.Keys) { $memberTable[$name] = $Members[$name] }
        [pscustomobject]@{ UsesOData = $OData; IgnoredTypes = $ignoredSet; ParsedMembers = $memberTable }
    }

    function Get-LocalTable([hashtable]$Names) {
        $table = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
        foreach ($name in $Names.Keys) { $table[$name] = $Names[$name] }
        return , $table
    }

    function Get-Finding([string]$Line, $Facts, [string]$TypeName = (Get-MemberName), $ParsedLocals = $null, [string]$Area = $script:scanProductionArea) {
        @(Get-StringTypeFinding -NoStr $Line -Area $Area -TypeName $TypeName -Facts $Facts -ParsedLocals $ParsedLocals)
    }

    function Get-SourceFile([string]$Folder, [string]$Text) {
        [pscustomobject]@{ Rel = (Join-Path (Join-Path (Get-MemberName) $Folder) "$(Get-MemberName)$($script:csharpSourceExtension)"); Text = $Text }
    }

    function Get-StringProperty([string]$Name) {
        @"
    $(Get-Modifier) $($script:stringKeyword)? $Name { $($script:getAccessor); init; }
"@
    }
}

Describe 'Get-StringTypeFinding: a string property named for a URL' {
    BeforeAll {
        $script:urlName = Get-UrlName
        $script:urlLine = Get-StringProperty -Name $script:urlName
    }
    It 'must-fire: a string property named for a URL outside any EDM' {
        (Get-Finding $script:urlLine (Get-Fact -OData $false)).Category | Should -Be @($script:namedCategoryFormat -f $script:urlName)
    }
    It 'must-fire: the finding asks for a Uri' {
        (Get-Finding $script:urlLine (Get-Fact -OData $false)).Disposition | Should -Be @($script:useUriDisposition)
    }
    It 'control: a Url string on an EDM type, where OData declares a URL Edm.String' {
        Get-Finding $script:urlLine (Get-Fact -OData $true) | Should -BeNullOrEmpty
    }
    It 'must-fire: a Url string on a type the EDM builder ignores' {
        $type = Get-MemberName
        (Get-Finding $script:urlLine (Get-Fact -OData $true -Ignored $type) -TypeName $type).Disposition | Should -Be @($script:useUriDisposition)
    }
}

Describe 'Get-StringTypeFinding: a string property production converts' {
    It 'must-fire: a string property production parses' {
        $name = Get-MemberName
        $type = Get-ConversionType
        $finding = Get-Finding (Get-StringProperty -Name $name) (Get-Fact -OData $false -Members @{ $name = $type })
        $finding.Category | Should -Be @($script:parsedAsCategoryFormat -f $script:propertyKind, $type)
        $finding.Disposition | Should -Be @($script:useDispositionFormat -f $type.ToLowerInvariant())
    }
    It 'control: a string property nothing converts' {
        Get-Finding (Get-StringProperty -Name (Get-MemberName)) (Get-Fact -OData $false -Members @{ (Get-MemberName) = (Get-ConversionType) }) | Should -BeNullOrEmpty
    }
}

Describe 'Get-StringTypeFinding: a Uri property' {
    BeforeAll {
        $script:uriLine = @"
    $(Get-Modifier) $($script:uriType)? $(Get-MemberName) { $($script:getAccessor); set; }
"@
    }
    It 'must-fire: a Uri auto-property in a repo with OData is reported for triage' {
        (Get-Finding $script:uriLine (Get-Fact -OData $true)).Disposition | Should -Be @($script:needsTriageDisposition)
    }
    It 'control: a Uri auto-property in a repo without OData' {
        Get-Finding $script:uriLine (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
    It 'control: a Uri property on a type the EDM builder ignores' {
        $type = Get-MemberName
        Get-Finding $script:uriLine (Get-Fact -OData $true -Ignored $type) -TypeName $type | Should -BeNullOrEmpty
    }
    It 'control: a Uri return type and parameter' {
        Get-Finding @"
    $(Get-Modifier) $($script:uriType) $(Get-MemberName)($($script:uriType) $(Get-LocalName))
"@ (Get-Fact -OData $true) | Should -BeNullOrEmpty
    }
    It 'control: a Uri local' {
        Get-Finding @"
        var $(Get-LocalName) = $($script:newKeyword) $($script:uriType)($(Get-LocalName), $(Get-LocalName));
"@ (Get-Fact -OData $true) | Should -BeNullOrEmpty
    }
}

Describe 'Get-StringTypeFinding: a string parameter the file parses' {
    BeforeAll {
        $script:local = Get-LocalName
        $script:type = Get-ConversionType
        $script:locals = Get-LocalTable @{ $script:local = $script:type }
        $script:parameterLine = @"
    $(Get-Modifier) $($script:type) $(Get-MemberName)($($script:stringKeyword) $($script:local)) => $($script:type).$($script:parseMember)($($script:local));
"@
    }
    It 'must-fire: a string parameter the same file parses' {
        $finding = Get-Finding $script:parameterLine (Get-Fact -OData $false) -ParsedLocals $script:locals
        $finding.Category | Should -Be @($script:parsedAsCategoryFormat -f $script:parameterKind, $script:type)
        $finding.Disposition | Should -Be @($script:useDispositionFormat -f $script:type.ToLowerInvariant())
    }
    It 'control: a string parameter nothing in its file converts' {
        Get-Finding @"
    $(Get-Modifier) int $(Get-MemberName)($($script:stringKeyword) $(Get-LocalName)) => $(Get-GeneratedNumber);
"@ (Get-Fact -OData $false) -ParsedLocals $script:locals | Should -BeNullOrEmpty
    }
    It 'control: a string parameter outside production code' {
        Get-Finding $script:parameterLine (Get-Fact -OData $false) -ParsedLocals $script:locals -Area $script:scanUnitArea | Should -BeNullOrEmpty
    }
    It 'control: a string type pattern in a switch arm' {
        $cell = Get-LocalName
        Get-Finding @"
    $(Get-Modifier) static $($script:type) $(Get-MemberName)(object $cell) => $cell switch { $($script:stringKeyword) $($script:local) => $($script:type).$($script:parseMember)($($script:local)), _ => default };
"@ (Get-Fact -OData $false) -ParsedLocals $script:locals | Should -BeNullOrEmpty
    }
    It 'control: a file with no parsed locals' {
        Get-Finding $script:parameterLine (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ParsedStringLocalTable' {
    BeforeAll {
        $script:name = Get-LocalName
        $script:type = Get-ConversionType
    }
    It 'must-find: a local a conversion reads' {
        (Get-ParsedStringLocalTable -Text @"
    $(Get-Modifier) $(Get-MemberName) $(Get-MemberName)($($script:stringKeyword) $($script:name)) => $($script:type).$($script:parseMember)($($script:name));
"@)[$script:name] | Should -Be $script:type
    }
    It 'must-find: a local new Uri reads' {
        (Get-ParsedStringLocalTable -Text @"
        var $(Get-LocalName) = $($script:newKeyword) $($script:uriType)($($script:name));
"@)[$script:name] | Should -Be $script:uriType
    }
    It 'control: a name only a lambda binds' {
        $text = @"
    $(Get-Modifier) int $(Get-MemberName)() => $($script:enumType).GetValues<$(Get-MemberName)>().Max($($script:name) => $($script:convertType).$($script:convertPrefix)$(Get-First $script:stringConvertTypeNames)($($script:name), $(Get-MemberName).$(Get-MemberName)));
"@
        (Get-ParsedStringLocalTable -Text $text).ContainsKey($script:name) | Should -BeFalse
    }
    It 'must-find: a parameter the file parses beside a lambda reusing its name' {
        $texts = Get-LocalName
        $text = @"
    $(Get-Modifier) $($script:type) $(Get-MemberName)($($script:stringKeyword) $($script:name)) => $($script:type).$($script:parseMember)($($script:name));
    $(Get-Modifier) int $(Get-MemberName)($($script:stringKeyword)[] $texts) => $texts.Count($($script:name) => $($script:type).$($script:parseMember)($($script:name)) != default);
"@
        (Get-ParsedStringLocalTable -Text $text)[$script:name] | Should -Be $script:type
    }
    It 'control: a TryParse reads no local' {
        $parsed = Get-LocalName
        (Get-ParsedStringLocalTable -Text @"
    $(Get-Modifier) $($script:type)? $(Get-MemberName)($($script:stringKeyword)? $($script:name)) => $($script:type).Try$($script:parseMember)($($script:name), out var $parsed) ? $parsed : null;
"@).ContainsKey($script:name) | Should -BeFalse
    }
    It 'control: a conversion on a commented-out line' {
        (Get-ParsedStringLocalTable -Text @"
    $($script:slashCommentMark) var $(Get-LocalName) = $($script:type).$($script:parseMember)($($script:name));
"@).ContainsKey($script:name) | Should -BeFalse
    }
    It 'control: a member access is no local' {
        (Get-ParsedStringLocalTable -Text @"
        var $(Get-LocalName) = $($script:type).$($script:parseMember)($($script:name).$(Get-MemberName));
"@).ContainsKey($script:name) | Should -BeFalse
    }
}

Describe 'Get-ParsedStringMemberTable' {
    BeforeAll {
        $script:member = Get-MemberName
        $script:owner = Get-LocalName
        $script:type = Get-ConversionType
    }
    It 'must-find: a member a conversion reads' {
        (Get-ParsedStringMemberTable -Codes @"
    $(Get-Modifier) $(Get-MemberName) $(Get-MemberName)($(Get-MemberName) $($script:owner)) => $($script:type).$($script:parseMember)($($script:owner).$($script:member));
"@)[$script:member] | Should -Be $script:type
    }
    It 'must-find: a member read through ?.' {
        (Get-ParsedStringMemberTable -Codes @"
    $(Get-Modifier) $($script:type) $(Get-MemberName)($(Get-MemberName)? $($script:owner)) => $($script:type).$($script:parseMember)($($script:owner)?.$($script:member), $(Get-MemberName).$(Get-MemberName));
"@)[$script:member] | Should -Be $script:type
    }
    It 'control: a member only a TryParse reads' {
        (Get-ParsedStringMemberTable -Codes @"
    $(Get-Modifier) bool $(Get-MemberName)($(Get-MemberName) $($script:owner)) => $($script:type).Try$($script:parseMember)($($script:owner).$($script:member), out _);
"@).ContainsKey($script:member) | Should -BeFalse
    }
    It 'control: a parsed local named like a property is no member' {
        (Get-ParsedStringMemberTable -Codes @"
    $(Get-Modifier) $($script:type) $(Get-MemberName)($($script:stringKeyword) $($script:owner)) => $($script:type).$($script:parseMember)($($script:owner));
"@).Keys | Should -BeNullOrEmpty
    }
    It 'control: a method call is no member' {
        (Get-ParsedStringMemberTable -Codes @"
    $(Get-Modifier) $($script:type) $(Get-MemberName)($(Get-MemberName) $($script:owner)) => $($script:type).$($script:parseMember)($($script:owner).$($script:member)());
"@).ContainsKey($script:member) | Should -BeFalse
    }
}

Describe 'Get-StringTypeRepoFact' {
    BeforeAll {
        $script:member = Get-MemberName
        $script:type = Get-ConversionType
        $envelope = Get-LocalName
        $script:parse = @"
    $(Get-Modifier) $($script:type) $(Get-MemberName)($(Get-MemberName) $envelope) => $($script:type).$($script:parseMember)($envelope.$($script:member));
"@
    }
    It 'must-find: a project naming OData' {
        (Get-StringTypeRepoFact -CSharpFiles @() -ProjectTexts @"
<PackageReference Include="$(Get-MemberName).$($script:odataMark)" />
"@).UsesOData | Should -BeTrue
    }
    It 'control: projects naming no OData' {
        (Get-StringTypeRepoFact -CSharpFiles @() -ProjectTexts @"
<PackageReference Include="$(Get-MemberName)" />
"@).UsesOData | Should -BeFalse
    }
    It 'must-find: a type the EDM builder ignores' {
        $type = Get-MemberName
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder (Get-MemberName) -Text @"
        $(Get-LocalName).$($script:ignoreCall)<$type>();
"@)).IgnoredTypes.Contains($type) | Should -BeTrue
    }
    It 'must-find: a member production converts' {
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder (Get-MemberName) -Text $script:parse)).ParsedMembers.ContainsKey($script:member) | Should -BeTrue
    }
    It 'control: a member only a test converts' {
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder "$(Get-MemberName)$($script:unitTestProjectMark)" -Text $script:parse)).ParsedMembers.ContainsKey($script:member) | Should -BeFalse
    }
    It 'control: a member only a commented-out line converts' {
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder (Get-MemberName) -Text "    $($script:slashCommentMark)$($script:parse.Trim())")).ParsedMembers.ContainsKey($script:member) | Should -BeFalse
    }
}

Describe 'Get-CSharpCatalogLineFinding' {
    BeforeAll {
        $script:urlLine = Get-StringProperty -Name (Get-UrlName)
    }
    It 'must-fire: a URL property under rule 2' {
        (Get-CSharpCatalogLineFinding -Raw $script:urlLine -Area $script:scanProductionArea -Rules @($script:stringTypeRule) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false)).Rule | Should -Be @($script:stringTypeRule)
    }
    It 'control: rule 2 reports nothing when it is not asked for' {
        Get-CSharpCatalogLineFinding -Raw $script:urlLine -Area $script:scanProductionArea -Rules @($script:emptyStringRule) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
    It 'control: a commented-out URL property' {
        Get-CSharpCatalogLineFinding -Raw "    $($script:slashCommentMark) $($script:urlLine.Trim())" -Area $script:scanProductionArea -Rules @($script:stringTypeRule) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
    It 'must-fire: the line rules report beside rule 2' {
        $line = @"
    $(Get-Modifier) $($script:stringKeyword)? $(Get-UrlName) { $($script:getAccessor); set; } = $(Get-MemberName)!.$(Get-MemberName);
"@
        $rules = @($script:nullForgivingRule, $script:stringTypeRule)
        @(Get-CSharpCatalogLineFinding -Raw $line -Area $script:scanProductionArea -Rules $rules -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false)).Rule | Sort-Object | Should -Be @($rules | Sort-Object)
    }
}
