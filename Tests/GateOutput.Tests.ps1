#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    function Get-RandomWord {
        [guid]::NewGuid().ToString('N').Substring(0, 8)
    }
}

Describe 'Publish-GateRow' {
    It 'publishes the row as a GateRow tagged GateRow on the Information stream' {
        $name, $detail = (Get-RandomWord), (Get-RandomWord)
        $records = @(Publish-GateRow -Name $name -Verdict 'PASS' -Detail $detail 6>&1)
        $records.Count | Should -Be 1
        $records[0] | Should -BeOfType System.Management.Automation.InformationRecord
        $records[0].Tags | Should -Contain 'GateRow'
        $records[0].MessageData.Name | Should -BeExactly $name
        $records[0].MessageData.Verdict | Should -BeExactly 'PASS'
        $records[0].MessageData.Detail | Should -BeExactly $detail
    }
    It 'control: nothing reaches the success stream, so no caller can read the row as a returned value' {
        $returned = Publish-GateRow -Name (Get-RandomWord) -Verdict 'FAIL' -Detail (Get-RandomWord) 6>$null
        $returned | Should -BeNullOrEmpty
    }
    It 'renders as the gate table line, with the step seconds when it has them' {
        $name, $detail = (Get-RandomWord), (Get-RandomWord)
        $records = @(Publish-GateRow -Name $name -Verdict 'PASS' -Detail $detail -Seconds 1.5 6>&1)
        "$($records[0].MessageData)" | Should -BeExactly ("{0,-60} {1,-8} {2} (1.5s)" -f $name, 'PASS', $detail)
    }
    It 'control: a row with no seconds renders with no timing' {
        $name, $detail = (Get-RandomWord), (Get-RandomWord)
        $records = @(Publish-GateRow -Name $name -Verdict 'NOT REACHED' -Detail $detail 6>&1)
        "$($records[0].MessageData)" | Should -BeExactly ("{0,-60} {1,-8} {2}" -f $name, 'NOT REACHED', $detail)
    }
}

Describe 'Publish-GateLine' {
    It 'publishes the line tagged GateLine on the Information stream' {
        $text = "GATE: FAILED ($(Get-RandomWord))"
        $records = @(Publish-GateLine -Text $text 6>&1)
        $records.Count | Should -Be 1
        $records[0].Tags | Should -Contain 'GateLine'
        "$($records[0].MessageData)" | Should -BeExactly $text
    }
    It 'control: an empty line still publishes, so a blank separator line keeps its place' {
        $records = @(Publish-GateLine -Text '' 6>&1)
        $records.Count | Should -Be 1
        "$($records[0].MessageData)" | Should -BeExactly ''
    }
    It 'control: nothing reaches the success stream' {
        $returned = Publish-GateLine -Text (Get-RandomWord) 6>$null
        $returned | Should -BeNullOrEmpty
    }
}

Describe 'The caller decides what is shown' {
    It 'must-defer: under an Ignore preference of the caller neither a row nor a line is published, so no gate output forces itself onto the console' {
        $InformationPreference = 'Ignore'
        $records = @(& { Publish-GateRow -Name (Get-RandomWord) -Verdict 'PASS' -Detail (Get-RandomWord); Publish-GateLine -Text (Get-RandomWord) } 6>&1)
        $records.Count | Should -Be 0
    }
    It 'control: under a Continue preference of the caller both are published' {
        $InformationPreference = 'Continue'
        $records = @(& { Publish-GateRow -Name (Get-RandomWord) -Verdict 'PASS' -Detail (Get-RandomWord); Publish-GateLine -Text (Get-RandomWord) } 6>&1)
        $records.Count | Should -Be 2
    }
}
