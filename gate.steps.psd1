@{
    Schema = 1
    Repo     = 'Gates'
    Workflow = '.github/workflows/ci.yml'
    Sonar    = @{ ProjectKey = 'crgolden_Gates' }
    Probe    = @{ Kind = 'pester'; Roots = @{ 'Tests/' = 'pester'; 'CodeStyle/Tests/' = 'pester'; 'CommentAudit/Tests/' = 'pester' } }
    Steps    = @(
        @{ Name = 'Install pinned PowerShell modules'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Install-GateModules.ps1'); Inputs = @('gate-dependencies.json', 'scripts/gate/Install-GateModules.ps1') }
        @{ Name = 'Gate settings'; Tier = 'Fast'; JsonSchema = @('gate-settings.json'); Inputs = @('gate-settings.json', 'gate-settings.schema.json') }
        @{ Name = 'PSScriptAnalyzer'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'Invoke-GateScriptAnalyzer.ps1', '-Path', '{repo}', '-Settings', 'PSScriptAnalyzerSettings.psd1'); Inputs = @('*.ps1', '*.psd1') }
        @{ Name = 'Gate shape'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Assert-GateShape.ps1', '-Repo', '{repo}'); Inputs = @('*.ps1', '*.json') }
        @{ Name = 'Gate loads'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Assert-GateLoads.ps1', '-Repo', '{repo}'); Inputs = @('*.ps1') }
        @{ Name = 'Entry loaders'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Assert-EntryLoaders.ps1', '-Repo', '{repo}'); Inputs = @('*.ps1') }
        @{ Name = 'Gate doubles'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Assert-GateDoubles.ps1', '-Repo', '{repo}'); Inputs = @('*.ps1') }
        @{ Name = 'Comment patterns'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Assert-CommentPatterns.ps1', '-Repo', '{repo}'); Inputs = @('CommentAudit/*', 'Shared/ScanScopeHelper.ps1', 'GateFileIO.ps1', 'scripts/gate/Assert-CommentPatterns.ps1') }
        @{ Name = 'Pester data tables'; Tier = 'Fast'; Run = @('pwsh', '-NoProfile', '-File', 'scripts/gate/Assert-PesterTables.ps1', '-Repo', '{repo}'); Inputs = @('*.ps1') }
        @{
            Name   = 'Pester unit tests'
            Pester = @{
                Paths    = @('*', '!integration/*')
                Parallel = $false
                Coverage = @('*.ps1', '!Tests/*', '!CodeStyle/Tests/*', '!CommentAudit/Tests/*', '!integration/*', '!Gate*IO.ps1')
                Report   = '{output}/pester-unit-coverage.xml'
            }
            Inputs = @('*.ps1', '*.psd1', '*.json')
        }
        @{
            Name   = 'Pester integration tests'
            Pester = @{
                Paths    = @('integration/*')
                Parallel = $false
                Coverage = @('Gate*IO.ps1')
                Report   = '{output}/pester-integration-coverage.xml'
            }
            Inputs = @('*.ps1', '*.psd1', '*.json')
        }
        @{
            Name   = 'SonarCloud analysis'
            Sonar  = 'scan'
            Inputs = @('*')
            Run    = @(
                'sonar-scanner', '-Dsonar.projectKey={sonarProject}', '-Dsonar.organization=crgolden', '-Dsonar.host.url=https://sonarcloud.io',
                '-Dsonar.sources=.', '-Dsonar.tests=.', '-Dsonar.test.inclusions=**/Tests/**,**/*.Tests.ps1,integration/**',
                '-Dsonar.exclusions=.scannerwork/**,coverage-reports/**', '-Dsonar.cpd.exclusions=**/Tests/**,**/*.Tests.ps1,integration/**',
                '-Dsonar.coverageReportPaths={output}/pester-unit-coverage.xml,{output}/pester-integration-coverage.xml', '-Dsonar.qualitygate.wait=true', '-Dsonar.scanner.skipJreProvisioning=true',
                '-Dsonar.scm.use.blame.algorithm=GIT_NATIVE_BLAME', '-Dsonar.branch.name={sonarBranch}'
            )
        }
        @{ Name = 'Fail on open Sonar issues'; Sonar = 'issues'; Needs = @('SonarCloud analysis'); Inputs = @('*') }
    )
}
