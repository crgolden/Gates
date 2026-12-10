# Testing

The library is gated by its own manifest, [`gate.steps.psd1`](gate.steps.psd1), through its own `gate.ps1`, which
runs the library in this clone rather than the one `GATE_LIBRARY` names.

```powershell
pwsh -File .\gate.ps1
```

## Tiers

| Tier | Where | What it proves |
|---|---|---|
| Lints | `scripts/gate/Assert-*.ps1`, plus PSScriptAnalyzer | the library's shape: every function a file calls is loaded, every entry script loads its paths, every test double matches the real function's parameters, every Pester data table honors a probe's filter |
| Unit | `Tests/`, `CodeStyle/Tests/`, `CommentAudit/Tests/` (`*.Tests.ps1`, Pester) | each module's and each rule's logic, in-process, with the adapters (`Gate*IO.ps1`), git, the web and the run-ending functions mocked |
| Integration | `integration/*.Tests.ps1` (Pester) | what a mock cannot: each adapter against its real dependency, the slot across real processes, and one repo's `gate.ps1` wired through `Invoke-RepoGate.ps1` to its record |

The lints run in the fail-fast tier, so a shape defect fails the gate in seconds. Each Pester step measures the
coverage of what its tier owns: the unit step every `*.ps1` outside the test folders but the adapters it mocks, the
integration step the adapters (`Gate*IO.ps1`), the only library code it runs in process, since the slot and wiring
suites run theirs in child processes. Each writes its own Sonar generic report,
`{output}/pester-unit-coverage.xml` and `{output}/pester-integration-coverage.xml`, which the scan names together. After the tests, SonarCloud analyzes the repo (`SonarCloud analysis`, quality gate
waited) with the test folders and `integration/` named as tests and left out of duplication detection
(`sonar.cpd.exclusions`), so they count toward neither coverage nor duplication, and `Fail on open Sonar issues` fails on any open issue the quality gate tolerates, or on a branch
analysis that holds no lines of code. A local gate scans its own `branch-local-<machine>` branch; CI scans the branch
or pull request it runs on.

CI runs the same steps on a Windows runner ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)), each step named
as its manifest step, so the gate fails when the manifest leaves out a `run:` step the workflow names. Its
`Fail on open Sonar issues` step runs this repo's own [`actions/sonar-analysis`](actions/sonar-analysis/action.yml),
the action other repositories' workflows pin. The workflow's two Sonar steps read the repository secret `SONAR_TOKEN`
and the variables `SONAR_ORGANIZATION` and `SONAR_PROJECT_KEY`; a local gate reads `SONAR_TOKEN` from the
environment.

## Unit tests

- One suite per module or rule file, loading only the files it tests.
- A suite fakes an adapter function (`Mock Read-GateFileText`), never the cmdlet beneath it, and writes no file its
  code reads: the module under test reads through the adapter ([CODE-STYLE.md](CODE-STYLE.md) rule 24). A suite that
  dot-sources an adapter `Mock`s every adapter function its code can call, in the root `BeforeAll` as a default that
  throws (`Mock Read-GateFileText { throw '...' }`), so a row that reaches one fails instead of touching the disk; a
  row that needs the call mocks it again with its own data. An adapter's
  own suite is `integration/<Adapter>.Tests.ps1`, run by the `Pester integration tests` step, which a probe never
  runs.
- Both Pester steps run their suites one at a time (`Parallel = $false`) at the pinned Pester version. With coverage
  on, a parallel run makes Pester 6.2.0 collect each worker's coverage with breakpoints instead of its profiler tracer
  (`Run.Parallel` workers set `CodeCoverage.UseBreakpoints`, since the tracer's state is process-global), and
  breakpoint coverage is many times slower. No suite writes process state (an environment variable, the current folder) all the
  same: the library reads a variable through `Get-GateVariable` and hands a child process its variables as data
  (`-Environment`), so a suite mocks the reader and asserts what the adapter is handed ([CODE-STYLE.md](CODE-STYLE.md)
  rule 25, which the code-style catalog enforces for any step that runs in parallel).
- No test skips: a skipped test fails the step.
- A test whose subject is a member of a production list runs one row per member, `-ForEach $script:<list>` over the
  list itself; a test that only needs some member takes the list's first. No test draws a member at random.

## Integration tests

- Only what a fake cannot prove: an adapter against its real dependency, the slot across processes, and one wiring
  row per entry point. A rule an integration row crosses is held by its unit row, never asserted again here.
- Every real path is inside the clone or under the suite's own `$TestDrive`, and every value written there is
  generated. A suite that reaches the state root hands its child `GATE_STATE_ROOT` under `$TestDrive`, through
  `Use-GateVariable`, which restores the variable after.

## Running one test

```powershell
pwsh -File .\gate.ps1 -Only 'Tests/GateSlot.Tests.ps1::control: a named variable that is unset gives no owner'
```

The probe lints the file first, then runs exactly that test, and fails unless exactly one test ran and passed. A
catalog rule runs the same way: `-Only 'CodeStyle/Get-CodeStyleCatalog.ps1::23'`.

## Proving a check

A check is trusted only after it is seen to fail. Plant the defect it catches, run its test or the gate and watch it
fail, then remove the plant and watch it pass. A new rule's test carries a row of each sign: one input it must flag
and one it must leave alone.
