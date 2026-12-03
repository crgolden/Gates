BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CSharpLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\StringTypeRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Get-MemberName { "$(Get-UppercaseToken)$(Get-LowercaseToken)" }
    function Get-LocalName { Get-LowercaseToken }
    function Get-ConversionType { ($script:stringConversionTypes -split '\|') | Get-Random }

    function Get-Fact([bool]$OData, [string[]]$Ignored = @(), [hashtable]$Members = @{}) {
        $ignoredSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
        foreach ($name in $Ignored) { [void]$ignoredSet.Add($name) }
        $memberTable = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
        foreach ($name in $Members.Keys) { $memberTable[$name] = $Members[$name] }
        [pscustomobject]@{ UsesOData = $OData; IgnoredTypes = $ignoredSet; ParsedMembers = $memberTable }
    }

    function Get-LocalTable([hashtable]$Names) {
        $table = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
        foreach ($name in $Names.Keys) { $table[$name] = $Names[$name] }
        return , $table
    }

    function Get-Finding([string]$Line, $Facts, [string]$TypeName = (Get-MemberName), $ParsedLocals = $null, [string]$Area = 'prod') {
        @(Get-StringTypeFinding -NoStr $Line -Area $Area -TypeName $TypeName -Facts $Facts -ParsedLocals $ParsedLocals)
    }

    function Get-SourceFile([string]$Folder, [string]$Text) {
        [pscustomobject]@{ Rel = "$(Get-MemberName)\$Folder\$(Get-MemberName).cs"; Text = $Text }
    }
}

Describe 'Get-StringTypeFinding: a string property named for a URL' {
    BeforeAll {
        $script:urlName = "$(Get-MemberName)Url"
        $script:urlLine = "    public string? $script:urlName { get; set; }"
    }
    It 'must-fire: a string property named *Url outside any EDM' {
        (Get-Finding $script:urlLine (Get-Fact -OData $false)).Category | Should -Be @("string-property-named-$script:urlName")
    }
    It 'must-fire: the finding asks for a Uri' {
        (Get-Finding $script:urlLine (Get-Fact -OData $false)).Disposition | Should -Be @('use-uri')
    }
    It 'must-fire: a string property named *Uri' {
        $uriName = "$(Get-MemberName)Uri"
        (Get-Finding "    public string $uriName { get; init; }" (Get-Fact -OData $false)).Category | Should -Be @("string-property-named-$uriName")
    }
    It 'control: a Url string on an EDM type, where OData declares a URL Edm.String' {
        Get-Finding $script:urlLine (Get-Fact -OData $true) | Should -BeNullOrEmpty
    }
    It 'must-fire: a Url string on a type the EDM builder ignores' {
        $type = Get-MemberName
        (Get-Finding $script:urlLine (Get-Fact -OData $true -Ignored $type) -TypeName $type).Disposition | Should -Be @('use-uri')
    }
}

Describe 'Get-StringTypeFinding: a string property production converts' {
    It 'must-fire: a string property production parses' {
        $name = Get-MemberName
        $type = Get-ConversionType
        $finding = Get-Finding "    public string? $name { get; init; }" (Get-Fact -OData $false -Members @{ $name = $type })
        "$($finding.Category) $($finding.Disposition)" | Should -Be "string-property-parsed-as-$type use-$($type.ToLowerInvariant())"
    }
    It 'control: a string property nothing converts' {
        Get-Finding "    public string? $(Get-MemberName) { get; init; }" (Get-Fact -OData $false -Members @{ (Get-MemberName) = (Get-ConversionType) }) | Should -BeNullOrEmpty
    }
}

Describe 'Get-StringTypeFinding: a Uri property' {
    BeforeAll {
        $script:uriLine = "    public Uri? $(Get-MemberName) { get; set; }"
    }
    It 'must-fire: a Uri auto-property in a repo with OData is reported for triage' {
        (Get-Finding $script:uriLine (Get-Fact -OData $true)).Disposition | Should -Be @('needs-triage')
    }
    It 'control: a Uri auto-property in a repo without OData' {
        Get-Finding $script:uriLine (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
    It 'control: a Uri property on a type the EDM builder ignores' {
        $type = Get-MemberName
        Get-Finding $script:uriLine (Get-Fact -OData $true -Ignored $type) -TypeName $type | Should -BeNullOrEmpty
    }
    It 'control: a Uri return type and parameter' {
        Get-Finding "    public Uri $(Get-MemberName)(Uri $(Get-LocalName))" (Get-Fact -OData $true) | Should -BeNullOrEmpty
    }
    It 'control: a Uri local' {
        Get-Finding "        var $(Get-LocalName) = new Uri($(Get-LocalName), relative);" (Get-Fact -OData $true) | Should -BeNullOrEmpty
    }
}

Describe 'Get-StringTypeFinding: a string parameter the file parses' {
    BeforeAll {
        $script:local = Get-LocalName
        $script:type = Get-ConversionType
        $script:locals = Get-LocalTable @{ $script:local = $script:type }
        $script:parameterLine = "    public Guid $(Get-MemberName)(string $script:local) => Guid.Parse($script:local);"
    }
    It 'must-fire: a string parameter the same file parses' {
        $finding = Get-Finding $script:parameterLine (Get-Fact -OData $false) -ParsedLocals $script:locals
        "$($finding.Category) $($finding.Disposition)" | Should -Be "string-parameter-parsed-as-$script:type use-$($script:type.ToLowerInvariant())"
    }
    It 'control: a string parameter nothing in its file converts' {
        Get-Finding "    public int $(Get-MemberName)(string $(Get-LocalName)) => 0;" (Get-Fact -OData $false) -ParsedLocals $script:locals | Should -BeNullOrEmpty
    }
    It 'control: a string parameter outside production code' {
        Get-Finding $script:parameterLine (Get-Fact -OData $false) -ParsedLocals $script:locals -Area 'test-unit' | Should -BeNullOrEmpty
    }
    It 'control: a string type pattern in a switch arm' {
        $line = "    public static Guid $(Get-MemberName)(object cell) => cell switch { string $script:local => Guid.Parse($script:local), _ => Guid.Empty };"
        Get-Finding $line (Get-Fact -OData $false) -ParsedLocals $script:locals | Should -BeNullOrEmpty
    }
    It 'control: a file with no parsed locals' {
        Get-Finding $script:parameterLine (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ParsedStringLocalTable' {
    BeforeAll {
        $script:name = Get-LocalName
    }
    It 'must-find: a local a conversion reads' {
        $type = Get-ConversionType
        (Get-ParsedStringLocalTable -Text "    public X $(Get-MemberName)(string $script:name) => $type.Parse($script:name);")[$script:name] | Should -Be $type
    }
    It 'must-find: a local new Uri reads' {
        (Get-ParsedStringLocalTable -Text "        var built = new Uri($script:name);")[$script:name] | Should -Be 'Uri'
    }
    It 'control: a name only a lambda binds' {
        $text = "    public int $(Get-MemberName)() => Enum.GetValues<DayOfWeek>().Max($script:name => Convert.ToInt32($script:name, CultureInfo.InvariantCulture));"
        (Get-ParsedStringLocalTable -Text $text).ContainsKey($script:name) | Should -BeFalse
    }
    It 'must-find: a parameter the file parses beside a lambda reusing its name' {
        $text = @("    public Guid $(Get-MemberName)(string $script:name) => Guid.Parse($script:name);", "    public int $(Get-MemberName)(string[] texts) => texts.Count($script:name => Guid.Parse($script:name) != Guid.Empty);") -join "`n"
        (Get-ParsedStringLocalTable -Text $text)[$script:name] | Should -Be 'Guid'
    }
    It 'control: a TryParse reads no local' {
        (Get-ParsedStringLocalTable -Text "    public decimal? $(Get-MemberName)(string? $script:name) => decimal.TryParse($script:name, out var parsed) ? parsed : null;").ContainsKey($script:name) | Should -BeFalse
    }
    It 'control: a conversion on a commented-out line' {
        (Get-ParsedStringLocalTable -Text "    // var parsed = Guid.Parse($script:name);").ContainsKey($script:name) | Should -BeFalse
    }
    It 'control: a member access is no local' {
        (Get-ParsedStringLocalTable -Text "        var parsed = Guid.Parse($script:name.$(Get-MemberName));").ContainsKey($script:name) | Should -BeFalse
    }
}

Describe 'Get-ParsedStringMemberTable' {
    BeforeAll {
        $script:member = Get-MemberName
        $script:owner = Get-LocalName
    }
    It 'must-find: a member a conversion reads' {
        $type = Get-ConversionType
        (Get-ParsedStringMemberTable -Codes @("    public X Read(Y $script:owner) => $type.Parse($script:owner.$script:member);"))[$script:member] | Should -Be $type
    }
    It 'must-find: a member read through ?.' {
        (Get-ParsedStringMemberTable -Codes @("    public DateTimeOffset Read(Y? $script:owner) => DateTimeOffset.Parse(${script:owner}?.$script:member, CultureInfo.InvariantCulture);"))[$script:member] | Should -Be 'DateTimeOffset'
    }
    It 'control: a member only a TryParse reads' {
        (Get-ParsedStringMemberTable -Codes @("    public bool Read(Y $script:owner) => DateTimeOffset.TryParse($script:owner.$script:member, out _);")).ContainsKey($script:member) | Should -BeFalse
    }
    It 'control: a parsed local named like a property is no member' {
        (Get-ParsedStringMemberTable -Codes @("    public Guid Read(string $script:owner) => Guid.Parse($script:owner);")).Count | Should -Be 0
    }
    It 'control: a method call is no member' {
        (Get-ParsedStringMemberTable -Codes @("    public Guid Read(Y $script:owner) => Guid.Parse($script:owner.$script:member());")).ContainsKey($script:member) | Should -BeFalse
    }
}

Describe 'Get-StringTypeRepoFact' {
    BeforeAll {
        $script:member = Get-MemberName
        $script:parse = "    public Guid Read(Y envelope) => Guid.Parse(envelope.$script:member);"
    }
    It 'must-find: a project naming OData' {
        (Get-StringTypeRepoFact -ProjectTexts @("<PackageReference Include=`"Microsoft.AspNetCore.OData`" />") -CSharpFiles @()).UsesOData | Should -BeTrue
    }
    It 'control: projects naming no OData' {
        (Get-StringTypeRepoFact -ProjectTexts @("<PackageReference Include=`"$(Get-MemberName)`" />") -CSharpFiles @()).UsesOData | Should -BeFalse
    }
    It 'must-find: a type the EDM builder ignores' {
        $type = Get-MemberName
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder (Get-MemberName) -Text "        modelBuilder.Ignore<$type>();")).IgnoredTypes.Contains($type) | Should -BeTrue
    }
    It 'must-find: a member production converts' {
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder (Get-MemberName) -Text $script:parse)).ParsedMembers.ContainsKey($script:member) | Should -BeTrue
    }
    It 'control: a member only a test converts' {
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder "$(Get-MemberName).Tests.Unit" -Text $script:parse)).ParsedMembers.ContainsKey($script:member) | Should -BeFalse
    }
    It 'control: a member only a commented-out line converts' {
        (Get-StringTypeRepoFact -ProjectTexts @() -CSharpFiles @(Get-SourceFile -Folder (Get-MemberName) -Text "    //$script:parse")).ParsedMembers.ContainsKey($script:member) | Should -BeFalse
    }
}

Describe 'Get-CSharpCatalogLineFinding' {
    BeforeAll {
        $script:urlLine = "    public string? $(Get-MemberName)Url { get; set; }"
    }
    It 'must-fire: a URL property under rule 2' {
        (Get-CSharpCatalogLineFinding -Raw $script:urlLine -Area 'prod' -Rules @(2) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false)).Rule | Should -Be @(2)
    }
    It 'control: rule 2 reports nothing when it is not asked for' {
        Get-CSharpCatalogLineFinding -Raw $script:urlLine -Area 'prod' -Rules @(1) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
    It 'control: a commented-out URL property' {
        Get-CSharpCatalogLineFinding -Raw "    // $($script:urlLine.Trim())" -Area 'prod' -Rules @(2) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false) | Should -BeNullOrEmpty
    }
    It 'must-fire: the line rules report beside rule 2' {
        $line = "    public string? $(Get-MemberName)Url { get; set; } = string.Empty;"
        @(Get-CSharpCatalogLineFinding -Raw $line -Area 'prod' -Rules @(1, 2) -TypeName (Get-MemberName) -Facts (Get-Fact -OData $false)).Rule | Sort-Object | Should -Be @(1, 2)
    }
}
