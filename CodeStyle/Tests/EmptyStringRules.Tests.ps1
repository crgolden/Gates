Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Split-Source([string]$Source) { , ($Source -split "`n") }
    function Get-Python([string]$Source) { @(Get-PythonEmptyStringFinding -Lines (Split-Source $Source)) }
    function Get-PowerShell([string]$Source) { @(Get-PowerShellEmptyStringFinding -Lines (Split-Source $Source)) }
    function Get-Local { Get-LowercaseToken }
    function Get-Upper { Get-UppercaseToken }
    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }
}

Describe 'Get-PythonEmptyStringFinding: an empty string produced' {
    It 'must-fire: a Python assignment' {
        (Get-Python (@'
{0} = ""
'@ -f (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a return' {
        (Get-Python (@'
    return ''
'@)).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: a default parameter' {
        (Get-Python (@'
def {0}({1}=""):
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a lookup default' {
        (Get-Python (@'
{0} = {1}.get("{2}", "")
'@ -f (Get-Local), (Get-Local), (Get-Local))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: a coalesce with or' {
        (Get-Python (@'
{0} = {1} or ""
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: a lambda body' {
        (Get-Python (@'
{0} = lambda: ""
'@ -f (Get-Local))).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: str() with no argument' {
        (Get-Python ($source = (@'
{0} = str()
'@ -f (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: print with an empty end' {
        (Get-Python (@'
print({0}, end="")
'@ -f (Get-Local))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an empty string inside an f-string field holding a quoted colon' {
        (Get-Python ($source = (@'
{0} = f"{{{1}.{4}('{2}{3}', '')}}"
'@ -f (Get-Local), (Get-Local), $script:pythonColonToken, (Get-Local), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
}

Describe 'Get-PythonEmptyStringFinding: the allowed positions and lookalikes' {
    It 'control: an empty join separator' {
        Get-Python (@'
{0} = "".join({1})
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: replace removing text' {
        Get-Python (@'
{0} = {1}.replace("{2}", "")
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: re.sub removing text' {
        Get-Python (@'
{0} = re.sub(r"{1}", "", {2})
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an equality comparison' {
        Get-Python (@'
if {0} == "":
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: print with an empty separator' {
        Get-Python (@'
print({0}, {1}, sep="")
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a comment' {
        Get-Python (@'
# {0} = ""
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a triple-quoted string' {
        Get-Python (@'
{0} = """
{1} = ""
"""
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty bytes literal' {
        Get-Python (@'
{0} = b""
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-PowerShellEmptyStringFinding: an empty string produced' {
    It 'must-fire: a PowerShell assignment' {
        (Get-PowerShell (@'
${0} = ''
'@ -f (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: [string]::Empty assigned' {
        (Get-PowerShell ($source = (@'
${0} = [string]::Empty
'@ -f (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: a parameter default' {
        (Get-PowerShell (@'
function {0}([string]${1} = '') {{ }}
'@ -f (Get-Upper), (Get-Upper))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a ?? coalesce' {
        (Get-PowerShell (@'
${0} = ${1} ?? ''
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: a command argument' {
        (Get-PowerShell (@'
{0}-{1} -{2} ''
'@ -f (Get-Upper), (Get-Upper), (Get-Upper))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: String.Concat with an empty part' {
        (Get-PowerShell ($source = (@'
${0} = [string]::Concat('', ${1})
'@ -f (Get-Local), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
}

Describe 'Get-PowerShellEmptyStringFinding: the allowed positions and lookalikes' {
    It 'control: -join with an empty separator' {
        Get-PowerShell (@'
${0} = ${1} -join ''
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: -replace removing text' {
        Get-PowerShell (@'
${0} = ${1} -replace '{2}', ''
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: -eq against an empty string' {
        Get-PowerShell (@'
if (${0} -eq '') {{ }}
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: String.Join with an empty separator' {
        Get-PowerShell (@'
${0} = [string]::Join('', ${1})
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled inside a here-string' {
        Get-PowerShell (@"
`${0} = @'
`${1} = ''
'@
"@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-EmptyStringFileFinding: the arm each extension reaches' {
    It 'must-fire: Astro reads a frontmatter line through the script arm' {
        $literal = @'
const {0} = '';
'@ -f (Get-Local)
        $through = @('---', $literal)
        (Get-EmptyStringFileFinding -Lines ($through + '---') -Extension $script:astroExtension).Line | Should -Be $through.Count
    }
    It 'must-fire: Astro reads a template expression through the script arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = @('---', '---', (@'
<p>{{{0} ?? ''}}</p>
'@ -f (Get-Local)))) -Extension $script:astroExtension).Line | Should -Be $lines.Count
    }
    It 'must-fire: Astro reads a style block through the CSS arm' {
        $style = @'
  .{0}::before {{ content: ""; }}
'@ -f (Get-Local)
        $lines = Split-Source (@'
<style>
{0}
</style>
'@ -f $style)
        (Get-EmptyStringFileFinding -Lines $lines -Extension $script:astroExtension).Category | Should -Be $script:emptyStringValueCategory
    }
    It 'control: Astro markup outside code reads nothing' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
<a href="" title='{0}'>{1}</a>
'@ -f (Get-Local), (Get-Local))) -Extension $script:astroExtension | Should -BeNullOrEmpty
    }
    It 'must-fire: a C# file reaches the C# arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
var {0} = "";
'@ -f (Get-Local))) -Extension $script:csharpSourceExtension).Line | Should -Be $lines.Count
    }
    It 'must-fire: a CommonJS file reaches the script arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
const {0} = "";
'@ -f (Get-Local))) -Extension (Get-Last $script:javaScriptExtensions)).Line | Should -Be $lines.Count
    }
    It 'must-fire: a module PowerShell file reaches the PowerShell arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
${0} = ''
'@ -f (Get-Local))) -Extension $script:powerShellModuleExtension).Line | Should -Be $lines.Count
    }
    It 'must-fire: a shell script reaches the shell arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
{0}=""
'@ -f (Get-Local))) -Extension $script:shellExtension).Line | Should -Be $lines.Count
    }
    It 'must-fire: a SQL file reaches the SQL arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
UPDATE {0} SET {1} = '';
'@ -f (Get-Local), (Get-Local))) -Extension $script:sqlExtension).Line | Should -Be $lines.Count
    }
    It 'must-fire: a .yaml file reaches the YAML arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
{0}: ""
'@ -f (Get-Local))) -Extension $script:yamlLongExtension).Line | Should -Be $lines.Count
    }
    It 'must-fire: a stylesheet reaches the CSS arm' {
        (Get-EmptyStringFileFinding -Lines ($lines = Split-Source (@'
.{0} {{ content: ""; }}
'@ -f (Get-Local))) -Extension $script:cssExtension).Line | Should -Be $lines.Count
    }
}
