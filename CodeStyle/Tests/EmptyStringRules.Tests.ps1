BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Split-Source([string]$Source) { , ($Source -split "`n") }
    function Get-Python([string]$Source) { @(Get-PythonEmptyStringFinding -Lines (Split-Source $Source)) }
    function Get-PowerShell([string]$Source) { @(Get-PowerShellEmptyStringFinding -Lines (Split-Source $Source)) }
    function Get-Local { Get-LowercaseToken }
    function Get-Upper { Get-UppercaseToken }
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
        Get-Python (@'
{0} = str()
'@ -f (Get-Local)) | Should -HaveCount 1
    }
    It 'must-fire: print with an empty end' {
        (Get-Python (@'
print({0}, end="")
'@ -f (Get-Local))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an empty string inside an f-string field holding a quoted colon' {
        Get-Python (@'
{0} = f"{{{1}.{4}('{2}{3}', '')}}"
'@ -f (Get-Local), (Get-Local), $script:pythonColonToken, (Get-Local), (Get-Local)) | Should -HaveCount 1
    }
}

Describe 'Get-PythonEmptyStringFinding: the allowed positions and lookalikes' {
    It 'control: an empty join separator' {
        Get-Python (@'
{0} = "".join({1})
'@ -f (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: replace removing text' {
        Get-Python (@'
{0} = {1}.replace("{2}", "")
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: re.sub removing text' {
        Get-Python (@'
{0} = re.sub(r"{1}", "", {2})
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: an equality comparison' {
        Get-Python (@'
if {0} == "":
'@ -f (Get-Local)) | Should -HaveCount 0
    }
    It 'control: print with an empty separator' {
        Get-Python (@'
print({0}, {1}, sep="")
'@ -f (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: an empty string spelled in a comment' {
        Get-Python (@'
# {0} = ""
'@ -f (Get-Local)) | Should -HaveCount 0
    }
    It 'control: an empty string spelled in a triple-quoted string' {
        Get-Python (@'
{0} = """
{1} = ""
"""
'@ -f (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: an empty bytes literal' {
        Get-Python (@'
{0} = b""
'@ -f (Get-Local)) | Should -HaveCount 0
    }
}

Describe 'Get-PowerShellEmptyStringFinding: an empty string produced' {
    It 'must-fire: a PowerShell assignment' {
        (Get-PowerShell (@'
${0} = ''
'@ -f (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: [string]::Empty assigned' {
        Get-PowerShell (@'
${0} = [string]::Empty
'@ -f (Get-Local)) | Should -HaveCount 1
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
        Get-PowerShell (@'
${0} = [string]::Concat('', ${1})
'@ -f (Get-Local), (Get-Local)) | Should -HaveCount 1
    }
}

Describe 'Get-PowerShellEmptyStringFinding: the allowed positions and lookalikes' {
    It 'control: -join with an empty separator' {
        Get-PowerShell (@'
${0} = ${1} -join ''
'@ -f (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: -replace removing text' {
        Get-PowerShell (@'
${0} = ${1} -replace '{2}', ''
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: -eq against an empty string' {
        Get-PowerShell (@'
if (${0} -eq '') {{ }}
'@ -f (Get-Local)) | Should -HaveCount 0
    }
    It 'control: String.Join with an empty separator' {
        Get-PowerShell (@'
${0} = [string]::Join('', ${1})
'@ -f (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
    It 'control: an empty string spelled inside a here-string' {
        Get-PowerShell (@"
`${0} = @'
`${1} = ''
'@
"@ -f (Get-Local), (Get-Local)) | Should -HaveCount 0
    }
}

Describe 'Get-EmptyStringFileFinding: the arm each extension reaches' {
    It 'must-fire: Astro reads a frontmatter line through the script arm' {
        $literal = @'
const {0} = '';
'@ -f (Get-Local)
        $lines = @('---', $literal, '---')
        (Get-EmptyStringFileFinding -Lines $lines -Extension $script:astroExtension).Line | Should -Be ($lines.IndexOf($literal) + 1)
    }
    It 'must-fire: Astro reads a template expression through the script arm' {
        Get-EmptyStringFileFinding -Lines @('---', '---', (@'
<p>{{{0} ?? ''}}</p>
'@ -f (Get-Local))) -Extension $script:astroExtension | Should -HaveCount 1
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
'@ -f (Get-Local), (Get-Local))) -Extension $script:astroExtension | Should -HaveCount 0
    }
    It 'must-fire: a C# file reaches the C# arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
var {0} = "";
'@ -f (Get-Local))) -Extension $script:csharpSourceExtension | Should -HaveCount 1
    }
    It 'must-fire: a CommonJS file reaches the script arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
const {0} = "";
'@ -f (Get-Local))) -Extension ($script:javaScriptExtensions | Select-Object -Last 1) | Should -HaveCount 1
    }
    It 'must-fire: a module PowerShell file reaches the PowerShell arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
${0} = ''
'@ -f (Get-Local))) -Extension $script:powerShellModuleExtension | Should -HaveCount 1
    }
    It 'must-fire: a shell script reaches the shell arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
{0}=""
'@ -f (Get-Local))) -Extension $script:shellExtension | Should -HaveCount 1
    }
    It 'must-fire: a SQL file reaches the SQL arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
UPDATE {0} SET {1} = '';
'@ -f (Get-Local), (Get-Local))) -Extension $script:sqlExtension | Should -HaveCount 1
    }
    It 'must-fire: a .yaml file reaches the YAML arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
{0}: ""
'@ -f (Get-Local))) -Extension $script:yamlLongExtension | Should -HaveCount 1
    }
    It 'must-fire: a stylesheet reaches the CSS arm' {
        Get-EmptyStringFileFinding -Lines (Split-Source (@'
.{0} {{ content: ""; }}
'@ -f (Get-Local))) -Extension $script:cssExtension | Should -HaveCount 1
    }
}
