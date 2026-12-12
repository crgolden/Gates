Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Split-Source([string]$Source) { , ($Source -split "`n") }
    function Get-Local { Get-LowercaseToken }
    function Get-Upper { Get-UppercaseToken }
    function Get-LineNumber([string[]]$Lines, [string]$Line) {
        $through = foreach ($each in $Lines) {
            $each
            if ($each -ceq $Line) { break }
        }
        @($through).Count
    }
}

Describe 'Get-ShellEmptyStringFinding' {
    It 'must-fire: a variable assigned an empty string' {
        (Get-ShellEmptyStringFinding -Lines (Split-Source (@'
{0}=""
'@ -f (Get-Local)))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: an empty string handed to a command' {
        (Get-ShellEmptyStringFinding -Lines (Split-Source (@'
echo ""
'@))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an option given an empty value' {
        (Get-ShellEmptyStringFinding -Lines (Split-Source (@'
{0} --{1}='' {2}
'@ -f (Get-Local), (Get-Local), (Get-Local)))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an empty string inside a command substitution' {
        (Get-ShellEmptyStringFinding -Lines (Split-Source ($source = (@'
{0}=$(printf '')
'@ -f (Get-Local))))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: a line after an arithmetic shift is still read' {
        $literal = @'
{0}=''
'@ -f (Get-Local)
        $shift = @'
{0}=$(( {1}<<{2} ))
'@ -f (Get-Local), (Get-Local), (Get-GeneratedNumber)
        $lines = @($shift, $literal)
        (Get-ShellEmptyStringFinding -Lines $lines).Line | Should -Be $lines.Count
    }
    It 'control: an equality test against an empty string' {
        Get-ShellEmptyStringFinding -Lines (Split-Source (@'
if [ "${0}" = "" ]; then {1}; fi
'@ -f (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: an empty case pattern' {
        Get-ShellEmptyStringFinding -Lines (Split-Source (@'
    "") {0} ;;
'@ -f (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: IFS set to the empty separator' {
        Get-ShellEmptyStringFinding -Lines (Split-Source (@'
IFS='' read -r {0}
'@ -f (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: read with the empty delimiter' {
        Get-ShellEmptyStringFinding -Lines (Split-Source (@'
read -r -d '' {0}
'@ -f (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: a here-document body' {
        $body = @'
{0} = ''
'@ -f (Get-Local)
        $tag = Get-Upper
        $open = @'
cat <<{0}
'@ -f $tag
        Get-ShellEmptyStringFinding -Lines @($open, $body, $tag) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a shell comment' {
        Get-ShellEmptyStringFinding -Lines (Split-Source (@'
# {0}=""
'@ -f (Get-Local))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-SqlEmptyStringFinding' {
    It 'must-fire: an UPDATE setting a column to an empty string' {
        (Get-SqlEmptyStringFinding -Lines (Split-Source (@'
UPDATE {0} SET {1} = '' WHERE {2} IS NULL;
'@ -f (Get-Local), (Get-Local), (Get-Local)))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: an empty column default' {
        (Get-SqlEmptyStringFinding -Lines (Split-Source (@'
    {0} text NOT NULL DEFAULT '',
'@ -f (Get-Local)))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: COALESCE to an empty string' {
        (Get-SqlEmptyStringFinding -Lines (Split-Source (@'
SELECT COALESCE({0}, '') FROM {1};
'@ -f (Get-Local), (Get-Local)))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: an empty string inserted as a value' {
        (Get-SqlEmptyStringFinding -Lines (Split-Source (@'
INSERT INTO {0} ({1}) VALUES ('');
'@ -f (Get-Local), (Get-Local)))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an empty string inside a dollar-quoted body' {
        $literal = @'
    UPDATE {0} SET {1} = '';
'@ -f (Get-Local), (Get-Local)
        $lines = Split-Source (@'
DO $$
BEGIN
{0}
END $$;
'@ -f $literal)
        (Get-SqlEmptyStringFinding -Lines $lines).Line | Should -Be (Get-LineNumber $lines $literal)
    }
    It 'control: a WHERE comparison against an empty string' {
        Get-SqlEmptyStringFinding -Lines (Split-Source (@'
UPDATE {0} SET {1} = NULL WHERE {1} = '';
'@ -f (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: an empty string in an IN list' {
        Get-SqlEmptyStringFinding -Lines (Split-Source (@'
SELECT {3} FROM {0} WHERE {1} IN ('', '{2}');
'@ -f (Get-Local), (Get-Local), (Get-Local), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'control: regexp_replace removing text' {
        Get-SqlEmptyStringFinding -Lines (Split-Source (@'
SELECT regexp_replace({0}, '{1}', '', '{2}') FROM {3};
'@ -f (Get-Local), (Get-Local), (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: a doubled quote escaping inside a string' {
        Get-SqlEmptyStringFinding -Lines (Split-Source (@'
EXEC (N'{0} {1} <> ''{2}''');
'@ -f (Get-Local), (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a line comment' {
        Get-SqlEmptyStringFinding -Lines (Split-Source (@'
-- {0} held '' where NULL belongs
'@ -f (Get-Local))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-YamlEmptyStringFinding' {
    It 'must-fire: a key mapped to an empty double-quoted scalar' {
        (Get-YamlEmptyStringFinding -Lines (Split-Source (@'
{0}: ""
'@ -f (Get-Local)))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a key mapped to an empty single-quoted scalar' {
        (Get-YamlEmptyStringFinding -Lines (Split-Source ($source = (@'
  {0}: ''
'@ -f (Get-Local))))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: an empty list item' {
        (Get-YamlEmptyStringFinding -Lines (Split-Source (@'
  - ""
'@))).Category | Should -Be $script:emptyStringValueCategory
    }
    It 'must-fire: an empty scalar in a flow sequence' {
        (Get-YamlEmptyStringFinding -Lines (Split-Source ($source = (@'
{0}: [{1}, ""]
'@ -f (Get-Local), (Get-Local))))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: a key after a block scalar ends' {
        $literal = @'
{0}: ''
'@ -f (Get-Local)
        $block = @'
  {0} = ''
'@ -f (Get-Local)
        $lines = @("$(Get-Local): |", $block, $literal)
        (Get-YamlEmptyStringFinding -Lines $lines).Line | Should -Be $lines.Count
    }
    It 'control: a single quote escaped inside a single-quoted scalar' {
        Get-YamlEmptyStringFinding -Lines (Split-Source (@'
{0}: '{1}''{2}'
'@ -f (Get-Local), (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: an apostrophe inside a plain scalar' {
        Get-YamlEmptyStringFinding -Lines (Split-Source (@'
{0}: {1}'{2} '' {3}
'@ -f (Get-Local), (Get-Local), (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a YAML comment' {
        Get-YamlEmptyStringFinding -Lines (Split-Source (@'
{0}: {1} # {2}: ""
'@ -f (Get-Local), (Get-Local), (Get-Local))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-CssEmptyStringFinding' {
    It 'must-fire: an empty content value' {
        (Get-CssEmptyStringFinding -Lines (Split-Source (@'
.{0}::before {{ content: ""; }}
'@ -f (Get-Local)))).Category | Should -Be $script:emptyStringValueCategory
    }
    It 'must-fire: the line of a literal after a comment spanning lines' {
        $literal = @'
.{0} {{ content: ''; }}
'@ -f (Get-Local)
        $lines = @('/*', (Get-Local), '*/', $literal)
        (Get-CssEmptyStringFinding -Lines $lines).Line | Should -Be $lines.Count
    }
    It 'control: an attribute selector matching an empty value' {
        Get-CssEmptyStringFinding -Lines (Split-Source (@'
a[{0}=""] {{ display: none; }}
'@ -f (Get-Local))) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a CSS comment' {
        Get-CssEmptyStringFinding -Lines (Split-Source (@'
/* content: ""; */
'@)) | Should -BeNullOrEmpty
    }
}
