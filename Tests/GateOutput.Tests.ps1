#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
}

Describe 'Publish-GateRow' {
    It 'publishes the row as a GateRow tagged GateRow on the Information stream' {
        $name, $detail = (Get-LowercaseToken), (Get-LowercaseToken)
        $records = @(Publish-GateRow -Name $name -Verdict $script:gatePassVerdict -Detail $detail 6>&1)
        $records.Count | Should -Be 1
        $records[0] | Should -BeOfType System.Management.Automation.InformationRecord
        $records[0].Tags | Should -Contain $script:gateRowTag
        $records[0].MessageData.Name | Should -BeExactly $name
        $records[0].MessageData.Verdict | Should -BeExactly $script:gatePassVerdict
        $records[0].MessageData.Detail | Should -BeExactly $detail
    }
    It 'control: nothing reaches the success stream, so no caller can read the row as a returned value' {
        $returned = Publish-GateRow -Name (Get-LowercaseToken) -Verdict (Get-UppercaseToken) -Detail (Get-LowercaseToken) 6>$null
        $returned | Should -BeNullOrEmpty
    }
    It 'renders as the gate table line, with the step seconds when it has them' {
        $name, $verdict, $detail, $seconds = (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $records = @(Publish-GateRow -Name $name -Verdict $verdict -Detail $detail -Seconds $seconds 6>&1)
        "$($records[0].MessageData)" | Should -BeExactly ([GateRow]::RowFormat -f $name, $verdict, $detail, ([GateRow]::TimingFormat -f $seconds))
    }
    It 'control: a row with no seconds renders with no timing' {
        $name, $verdict, $detail = (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)
        $records = @(Publish-GateRow -Name $name -Verdict $verdict -Detail $detail 6>&1)
        "$($records[0].MessageData)" | Should -BeExactly ([GateRow]::RowFormat -f $name, $verdict, $detail, '')
    }
}

Describe 'Publish-GateLine' {
    It 'publishes the line tagged GateLine on the Information stream' {
        $text = Get-LowercaseToken
        $records = @(Publish-GateLine -Text $text 6>&1)
        $records.Count | Should -Be 1
        $records[0].Tags | Should -Contain $script:gateLineTag
        "$($records[0].MessageData)" | Should -BeExactly $text
    }
    It 'control: an empty line still publishes, so a blank separator line keeps its place' {
        $records = @(Publish-GateLine -Text '' 6>&1)
        $records.Count | Should -Be 1
        "$($records[0].MessageData)" | Should -BeExactly ''
    }
    It 'control: nothing reaches the success stream' {
        $returned = Publish-GateLine -Text (Get-LowercaseToken) 6>$null
        $returned | Should -BeNullOrEmpty
    }
}

Describe 'The caller decides what is shown' {
    It 'must-defer: under an Ignore preference of the caller neither a row nor a line is published, so no gate output forces itself onto the console' {
        $InformationPreference = [Management.Automation.ActionPreference]::Ignore
        $records = @(& { Publish-GateRow -Name (Get-LowercaseToken) -Verdict $script:gatePassVerdict -Detail (Get-LowercaseToken); Publish-GateLine -Text (Get-LowercaseToken) } 6>&1)
        $records.Count | Should -Be 0
    }
    It 'control: under a Continue preference of the caller both are published' {
        $InformationPreference = [Management.Automation.ActionPreference]::Continue
        $records = @(& { Publish-GateRow -Name (Get-LowercaseToken) -Verdict $script:gatePassVerdict -Detail (Get-LowercaseToken); Publish-GateLine -Text (Get-LowercaseToken) } 6>&1)
        $records.Tags | Should -Be @($script:gateRowTag, $script:gateLineTag)
    }
}
