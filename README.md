# Gates

[![Gate](https://github.com/crgolden/Gates/actions/workflows/ci.yml/badge.svg)](https://github.com/crgolden/Gates/actions/workflows/ci.yml)

[![Quality gate](https://sonarcloud.io/api/project_badges/quality_gate?project=crgolden_Gates)](https://sonarcloud.io/summary/new_code?id=crgolden_Gates)

A PowerShell library that runs a repository's pre-commit gate: the same steps its CI workflow runs, on your machine,
before you commit. Each repository describes its steps as data in a `gate.steps.psd1` file, and the library runs
them in tiers, carries a passing step forward until its inputs change, and writes one record per run saying whether
the tree is ready to commit.

What it does for a repository:

- runs every CI step locally, and fails when the manifest leaves out a step the workflow names;
- runs the cheap checks first and stops before the slow ones when a cheap one fails;
- reruns only the steps whose input files changed since they last passed;
- runs any single test alone (`-Only`), with no record written;
- runs two code catalogs over every repository: the code-style rules in [CODE-STYLE.md](CODE-STYLE.md) and the
  comment policy in [COMMENTS.md](COMMENTS.md);
- lets one gate run per account at a time, with a queue for the rest.

## Prerequisites

- Windows with [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell) (`pwsh`)
- [Git](https://git-scm.com/)
- Whatever your own steps run (`dotnet`, `node`, `python`, `sonar-scanner`)

The library installs the PowerShell modules it pins in [`gate-dependencies.json`](gate-dependencies.json) (Pester,
PSScriptAnalyzer) for your account the first time a gate needs them.

## Install

1. Clone this repository anywhere.
2. Set the user environment variable `GATE_LIBRARY` to the full path of `GateCommon.ps1` in your clone, with
   `$clone` naming the folder you cloned into:

   ```powershell
   [Environment]::SetEnvironmentVariable('GATE_LIBRARY', (Join-Path $clone 'GateCommon.ps1'), 'User')
   ```

   Open a new shell afterwards; a shell started before the change never sees it. A repository's `gate.ps1` finds
   the library only through this variable, so no repository names a path to your clone.

## Add a gate to a repository

Put two files at the repository's root.

`gate.ps1`, which never changes:

```powershell
param([string]$Only)
Set-StrictMode -Version Latest
$script:missingLibraryVerdict = 'GATE: FAILED (GATE_LIBRARY names no gate library script)'
$script:missingLibraryExitCode = 1
$script:repoGateEntryName = 'Invoke-RepoGate.ps1'

if (-not $env:GATE_LIBRARY -or -not (Test-Path -LiteralPath $env:GATE_LIBRARY -PathType Leaf)) {
    Write-Host $script:missingLibraryVerdict
    exit $script:missingLibraryExitCode
}
& (Join-Path (Split-Path -Parent $env:GATE_LIBRARY) $script:repoGateEntryName) -RepoPath $PSScriptRoot -Only $Only
exit $LASTEXITCODE
```

`gate.steps.psd1`, the steps in workflow order:

```powershell
@{
    Schema   = 1
    Repo     = 'MyApp'
    Workflow = '.github/workflows/ci.yml'
    Probe    = @{ Kind = 'dotnet'; Projects = @('MyApp.Tests.Unit') }
    Steps    = @(
        @{ Name = 'Restore local tools'; Run = @('dotnet', 'tool', 'restore'); Inputs = @('dotnet-tools.json'); Always = $true }
        @{
            Name   = 'Build with dotnet'
            Needs  = @('Restore local tools')
            Inputs = @('*')
            Run    = @('dotnet', 'build', '--no-incremental', '--configuration', 'Release', '-warnaserror')
        }
        @{
            Name   = 'Run unit tests'
            Needs  = @('Build with dotnet')
            Inputs = @('*', '!MyApp.Tests.Integration/*')
            Remove = @('MyApp.Tests.Unit\TestResults\unit-tests.trx')
            Run    = @(
                'dotnet', 'test', '--project', 'MyApp.Tests.Unit', '--no-build', '--configuration', 'Release', '--',
                '--report-xunit-trx', '--report-xunit-trx-filename', 'unit-tests.trx', '--results-directory=MyApp.Tests.Unit/TestResults'
            )
            Check  = @{ Trx = 'MyApp.Tests.Unit\TestResults\unit-tests.trx'; Floor = 1 }
        }
        @{ Name = 'Publish'; Delivery = $true }
    )
}
```

Every step key, step kind, token and probe setting is listed in [ARCHITECTURE.md](ARCHITECTURE.md#a-repos-gate-as-data).
The manifest is checked before anything runs, so a misspelled key or a step the workflow names but the manifest
leaves out fails the gate with the reason.

## Run it

```powershell
pwsh -File .\gate.ps1
```

Each step prints one row: `PASS`, `FAIL`, `CARRIED` (passed before on these exact inputs), `OWED` with the reason,
`NOT REACHED` (a step it needs failed), or `NOT RUN` (a delivery step). The last line is `GATE: PASSED` or
`GATE: FAILED (<n> failing step(s))`, and the exit code matches.

To run one test alone:

```powershell
pwsh -File .\gate.ps1 -Only 'MyApp.Tests.Unit/OrderTests.cs::Total_is_the_sum_of_the_lines'
```

The file before `::` says which runner runs the test. A probe passes only when exactly that one test ran and passed,
and it writes no gate record. `-Only 'CodeStyle/Get-CodeStyleCatalog.ps1::<rule>'` runs one code-style rule over
the repository the same way, and `-Only 'CommentAudit/Get-CommentCatalog.ps1::<category>'` one comment category:
the catalog is named by its path in this library, from any repository.

When `GATE_OWNER_VARIABLE` names a variable holding the caller's session and `GATE_OWNER_PROCESS_VARIABLE` one
holding that session's process id, the session's probes run one at a time in a hidden `pwsh` it starts with its first
probe, so every later probe loads the library warm and finds the modules `gate-dependencies.json` pins already
imported, which the process imports while it waits. The process exits with the session's process, and the first
probe after an edit to the library files it runs from stops it and starts another. Without either, each probe runs in
its own process.

## Check a Sonar analysis in a workflow

[`actions/sonar-analysis`](actions/sonar-analysis/action.yml) is a composite action for a workflow step after a
SonarCloud scan. It fails a branch analysis whose `ncloc` is absent or zero, since a scan that indexed no sources
reports no issues, and fails any analysis with an open or confirmed issue, naming each at its file and line. A pull
request analysis that changes no source carries no `ncloc`, so on a pull request only the issues are judged. Reference
it at `main` or pin it to a commit SHA; this repository's own CI runs it from its checkout on every push and pull
request, so `main` never carries an action its CI has not run:

```yaml
- name: Fail on open Sonar issues
  uses: <owner>/<repository>/actions/sonar-analysis@main
  with:
    project-key: ${{ vars.SONAR_PROJECT_KEY }}
    token: ${{ secrets.SONAR_TOKEN }}
    pull-request: ${{ github.event.pull_request.number }}
    branch: ${{ github.ref_name }}
```

A local gate makes the same check with its `Sonar = 'issues'` step.

## Configuration

| Setting | Where | What it does |
|---|---|---|
| `GATE_LIBRARY` | user environment | the library a repository's `gate.ps1` runs |
| `GATE_STATE_ROOT` | environment (process, else User) | required: where the slot, queue and records live, a folder in the account's temp tree. A `%VAR%` in it is expanded. A gate with none set fails, naming it. Set it as a User variable so a gate started from a terminal or a scheduled task writes to the same place |
| `GATE_OWNER_VARIABLE` | environment | the name of the variable holding the gate's owner, for the queue |
| `GATE_OWNER_PROCESS_VARIABLE` | environment | the name of the variable holding the owner's process id |
| `GATE_QUEUE_COMMAND` | environment | a JSON array holding a program and its arguments, any `%VAR%` in them expanded: a service that keeps the queue and may reorder it ([ARCHITECTURE.md](ARCHITECTURE.md), "The slot and the queue"). Unset, the queue is this account's own file |
| `GATE_ENVIRONMENT_DIRECTORY` | environment | the folder holding `<machine name>.environment.json` (the name `Environment.MachineName` gives), variables a gate sets per machine. A relative path is read against the folder the gate was started in; a folder that is absent fails the gate |
| `GATE_FLEET_MANIFEST` | environment | the fleet manifest the code-style catalog's rule 29 reads: which repositories are public, the fleet's repository names, machines and private URLs ([SCHEMA.md](SCHEMA.md)); unset, rule 29 prints one line naming it and judges nothing. A relative path is read against the folder the gate was started in |
| `GATE_STEP_CONCURRENCY` | environment | overrides the Pester throttle, which defaults to physical cores less two, at most one per 2 GB of memory |
| [`gate-settings.json`](gate-settings.json) | this repository | queue expiry, throttle defaults, the paths left out of the tree id; its shape is [`gate-settings.schema.json`](gate-settings.schema.json), which the gate checks |

Every file the library writes outside a checkout, and its format, is in [SCHEMA.md](SCHEMA.md). All of it is
working state in the temp tree: deleting it costs at most a full gate run.

## Test the library

The library gates itself. See [TESTING.md](TESTING.md).

## How it works

[ARCHITECTURE.md](ARCHITECTURE.md) covers the loader, the manifest, tiers, fingerprints and carry, probes, and the
slot and queue.
