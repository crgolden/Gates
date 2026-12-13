# Architecture

How the gate library carries out a repository's gate, for whoever changes it. [README.md](README.md) covers how to
use it; [SCHEMA.md](SCHEMA.md) covers the files it writes outside a checkout.

## The loader and its modules

- **`GateCommon.ps1` only loads.** It parses every `Gate*.ps1` first, so a library that does not parse fails the
  gate with `GATE: FAILED` naming the file and line, then dot-sources one module per concern:

  | Module | Concern |
  |---|---|
  | `GatePaths.ps1` | the library's own data files and the two catalog scripts |
  | `GateOutput.ps1` | the gate table row (`GateRow`) and the failure that ends a run (`Exit-GateFailure`) |
  | `GateConsoleIO.ps1` | the console adapter: a gate row or line published on the information stream (`Publish-GateRow`, `Publish-GateLine`) and a line for the person running a catalog (`Show-GateConsoleLine`); code writes the console only through it (CODE-STYLE.md rule 13) |
  | `GateSlot.ps1` | the state root, the slot, the queue, the probe lock |
  | `GateScratch.ps1` | scratch paths under the state root (the tree id's index copy, a lint's plant), and a teardown that fails when the tree removal leaves anything |
  | `GateFileIO.ps1` | the filesystem adapter: each function one call that decides nothing ([CODE-STYLE.md](CODE-STYLE.md) rule 24), the tree removal (`Remove-GateTree`, which unlinks read-only and open files) included |
  | `GateGitIO.ps1` | the git adapter: the repo's file list (`Get-GateRepoFile`) and one git command's output and exit code, with its error stream dropped (`Invoke-GateGit`) or kept (`Invoke-GateGitWithError`) |
  | `GateProcessIO.ps1` | the process adapter: one environment variable read (`Get-GateVariable`, `Get-GateScopedVariable`) or written (`Set-GateVariable`), the current folder entered (`Enter-GateFolder`) or left (`Exit-GateFolder`), an application's path on `PATH` (`Find-GateCommandPath`), one command's output and exit code with its error stream dropped (`Invoke-GateCommand`) or kept (`Invoke-GateCommandWithError`), one command's output streamed to the caller (`Invoke-GateNative`), the action the engine runs after each command lookup read (`Get-GateCommandLookupAction`) or set (`Set-GateCommandLookupAction`), and a script run in its own `pwsh` with every stream sent to a log and each line published on the information stream as it arrives, so a catalog's per-rule timing shows while it runs (`Invoke-GateScriptToLog`) |
  | `GateCommand.ps1` | a body run under the variables a caller hands it, each restored once the body ends, a throw included (`Use-GateVariable`), or in a folder it leaves again (`Use-GateFolder`); a command run in a folder under handed variables with its lines returned (`Invoke-GateCommandInFolder`) or its output streamed (`Invoke-GateStreamedCommand`) |
  | `GateWebIO.ps1` | the web adapter: one HTTP response's body (`Read-GateWebText`) |
  | `GateExit.ps1`, `GateTrx.ps1`, `GateSarif.ps1`, `GateJsonSchema.ps1`, `GateSonar.ps1`, `GateNode.ps1`, `GateOrigin.ps1` | the verdict-bearing checks |
  | `GateIsolation.ps1` | the unit run's command-lookup hook: which lookups it refuses, the hook installed around a body and restored after it, and the refusals turned into a failed verdict |
  | `GateSteps.ps1` | step registration and input patterns |
  | `GateCarry.ps1` | fingerprints, carry, drift |
  | `GateEnvironment.ps1` | a machine's environment file |
  | `GateRecord.ps1` | run state and the gate record |
  | `GateLanding.ps1` | a landing that supersedes a run |
  | `GateSettings.ps1`, `GateDependencies.ps1` | `gate-settings.json` and the pinned modules |
  | `GateRun.ps1` | rows, step blocks, tiers, completion |
  | `GateCatalog.ps1` | the two catalog steps |

- **A module never dot-sources another,** so a consumer's load list is its whole dependency. The `Gate loads` step
  (`scripts/gate/Assert-GateLoads.ps1`) parses every consumer and fails when a function its loaded files call is
  defined only in a file it does not load. The `Entry loaders` step fails an entry script whose closure reads
  `GatePaths.ps1` without loading it.
- **A library never names a shipped data file; an entry script hands it the path.** The paths live in
  `GatePaths.ps1`, which only entry points load.
- **A function that ends a run** (`Complete-Gate`, `Stop-GateRun`, `Stop-SupersededGate`) ends through `Exit-GateRun`,
  so `Invoke-Gate` turns it into the exit code, and a Pester row runs it and reads the code it returns. Outside
  `Invoke-Gate`, `Exit-GateRun` fails the run.
- **The library's own modules are pinned** in `gate-dependencies.json`. A gate whose manifest runs PowerShell
  installs any missing pin for the account before a step runs (`Install-GateDependency`) and fails naming each one it
  could not install.

## A repo's gate as data

A repo keeps `gate.steps.psd1` at its root and a `gate.ps1` that never changes: it reads `GATE_LIBRARY`, runs
`Invoke-RepoGate.ps1` beside the loader with `-RepoPath $PSScriptRoot -Only $Only`, and exits with
`$LASTEXITCODE`. Everything else is this library's, so a change here needs no commit in any repo that uses it. The
contract is the manifest's schema: `Schema` names the version, the reader keeps reading every version it has
shipped, and a new ability is an optional key.

| Key | Holds |
|---|---|
| `Schema` | `1` |
| `Repo` | the repo's name, as its gate record and output folder use it |
| `Workflow` | the CI workflow file the steps follow, relative to the repo; optional |
| `Sonar` | `ProjectKey`, for the steps that carry a `Sonar` role; optional `Branch`, the branch `{sonarBranch}` names in place of the machine's own (`branch-local-<machine>`), for a repo with no CI whose default branch only its gate analyzes |
| `Probe` | how one test runs alone (below) |
| `Environment` | variables set for the run when the caller's environment leaves them unset |
| `Settings` | a JSON file of the repo; each top-level property becomes the token `{setting:<name>}` |
| `Steps` | the steps, in workflow order |

A step is a hashtable with a `Name` (the workflow step's own name) and exactly one kind:

- `Run`: a command as an argument list, run from the repo (or `WorkingDirectory`), judged by its exit code, or by
  `Check = @{ Trx = '<path>'; Floor = <n> }` or `Check = @{ Sarif = '<path>' }`. `Remove` lists paths deleted first,
  so a stale report never stands in for this run's. `Environment` sets variables for this command alone and puts
  each back when it ends.
- `Tool`: a command that must be on `PATH`.
- `NodeInstall = @('<tool>', ...)`: `node_modules` exists, each tool's `.bin` shim exists, and the installed tree is
  the lockfile's (`Get-NodeInstallDrift`, which accepts an absent optional package and never compares a linked
  workspace package).
- `PlaywrightInstall = @{ DryRun = <command>; Install = <command> }`: runs `Install` only when `DryRun` shows a
  browser this Playwright version lacks.
- `PublishCommand = @{ App = '<name>'; Messages = '<path>' }`: the workflow's result-publishing line reaches its CLI.
- `Mutation = @{ Folder; Config; Output; Dashboard }`: `dotnet stryker` in `Folder` on `Config`, writing to `Output`
  (emptied first), outside the gate slot (`Invoke-SlotFreeStep`), one mutation run per account at a time. A
  `Dashboard` run needs `STRYKER_DASHBOARD_API_KEY`, versions the report by the Sonar branch, and uploads it
  (`upload-stryker-report.mjs`).
- `Pester = @{ Paths; Coverage; Report; Parallel; Isolated }`: every `*.Tests.ps1` under `Paths` in one `Invoke-Pester` run at
  the pinned version (`Invoke-PesterStep.ps1`), its files in parallel with a throttle of `Get-StepConcurrency`, or one
  at a time when `Parallel = $false` (Pester's own `Run.Parallel`). A step with `Coverage` should say
  `Parallel = $false`: Pester's parallel workers collect coverage with breakpoints, never the profiler tracer. `Coverage` and `Report` go together: the run
  writes its Cobertura file beside `Report` (`<Report>.cobertura.xml`), and the step converts it to `Report` in
  Sonar's generic coverage format (`GateCoverage.ps1`), since Sonar reads no Cobertura for PowerShell. Each Pester
  step names its own `Report`, and two naming one is a manifest problem; the scan lists every report in
  `sonar.coverageReportPaths`, and Sonar merges the coverage of a file several reports name, a line covered when any
  of them covers it. `Isolated = $true` marks a unit step: its run, and a probe of a file its `Paths` hold, goes
  under the command-lookup hook (`GateIsolation.ps1`, CODE-STYLE.md rule 24) and fails naming each call the hook
  refused, even when every test passed, since a refusal the code under test catches still counts. The hook lives in
  the run's own runspace and reaches no parallel worker, so an `Isolated` step says `Parallel = $false`.
- `JsonSchema = @('<pattern>', ...)`: every file the patterns match (a `!` pattern leaves files out) parses as JSON
  and is valid against the schema file its own `$schema` names, relative to the file (`Test-Json -SchemaFile`, which
  reads draft 2020-12). A file naming no schema or a schema URL fails, and so does each pattern that matches no
  checked file, so a renamed or missing file never drops out of the check unseen.
- `ScriptAnalyzer = $true`: the library's `Invoke-GateScriptAnalyzer.ps1` over the repo with its root
  `PSScriptAnalyzerSettings.psd1`, at the version the library's `gate-dependencies.json` pins, judged by its exit. Every
  PowerShell repo analyzes the same way and keeps no pin of its own.
- `Sonar = 'issues'`: the open-issue check, with no command. It also fails an analysis whose `ncloc` is absent or
  zero: a scan that indexed no sources has no issues to report, so zero issues alone proves nothing.
- `Delivery = $true`: a workflow step that checks nothing; its row reads `NOT RUN`.

`NodeInstall`, `PlaywrightInstall` and `PublishCommand` honor `WorkingDirectory` as a `Run` step does.

Every step names `Inputs`, the patterns its fingerprint reads. `Needs` names the steps whose failure leaves this one
`NOT REACHED`; `Always` runs it whenever the gate runs; `Volatile` never carries it; `Tier = 'Fast'` puts it in the
fail-fast tier. A `Sonar` role (`begin`, `build`, `scan`, `end`, `issues`) puts the step in the repo's one analysis:
those steps run on every full-tier run and never carry. `begin` and `scan` set `JAVA_HOME` to the scanner's own JRE,
and `scan` and `end` are judged by `Assert-SonarScanExit`, so a red quality gate lists its open issues before it
fails.

A `Run` argument or a path takes the tokens `{repo}`, `{output}` (`Get-GateOutputDirectory`), `{inspectCache}`,
`{sonarBranch}`, `{sonarProject}`, `{workflow}` and one `{setting:<name>}` per property of the `Settings` file.
Logic a manifest cannot express is a script in the repo, under `scripts/gate/`, that a step runs and that reports by
its exit code.

Before anything runs, `Get-GateManifestProblem` refuses an unreadable manifest (an unknown key, a step with no kind
or with two, a `Needs` naming no step, a step with no `Inputs`, a fast step that needs a full one, a Sonar step in
the fast tier), and `Get-ManifestWorkflowGap` refuses one that leaves out a named `run:` step of its workflow. So the
gate follows CI by its step names, and a dropped step fails the run instead of leaving no trace.

## Tiers and step blocks

- **Every gate runs origin currency and dependency order first, then two tiers.** `Current with origin` and
  `Dependency order` end the gate when they fail, since every later step would judge a stale base. The fail-fast tier
  is every step marked `Fast`, every `Tool` check and every node install, then the two catalogs, which close it
  (`Invoke-GateCatalogStep`, each scanning only the files changed since its last pass). Its manifest steps never carry
  (`Enter-AlwaysStep`), and each step runs to its end. When any of it fails, a catalog included, every step not yet
  reported is `NOT REACHED` naming the tier, and the gate ends `FAILED` (`Complete-FastTier`). A `NOT REACHED` row
  saves no verdict, so a slow step's earlier PASS still carries next time. Otherwise the full tier runs every other
  step to its end.
- **A failing step never ends its tier.** Each manifest step runs inside `Invoke-GateStep -Name <step> -Needs
  <steps>`: a `Stop-GateRun` inside the block ends that step alone, and a step whose need failed or was not reached is
  `NOT REACHED` naming it, its body never run. A catalog with rows records its `FAIL`, lists every row, and the run
  goes on.
- **Three things end a gate early,** since nothing after them would be judged on the right tree: the two origin
  steps, and a step input matching no file the gate fingerprints (`Get-StepFingerprint`), since every later carry
  decision would rest on the wrong files.
- **A step announces itself as it starts.** `Enter-GateStepInFlight` prints `<step>: started <moment>` and the record
  names it as `currentStep` with `currentStepStartedAt`, so a long step's silence until its row reads as the step
  running, never as a hang; the step's own output goes to its log under `{output}`.
- **Steps run one at a time,** in manifest order. A step that parallelizes its own tests does so with its runner's
  own option (Pester's `Run.Parallel`, pytest-xdist's `-n`). Because a probe runs a step's test alone, no step may
  depend on another step's side effects.
- **A completed run is checked for drift.** `Complete-Gate` compares the tree it finished on with the one it started
  on (`Get-GateDrift`). An edit made during the run revokes the verdicts whose inputs it moved, and the run records
  `DRIFTED`, never `PASSED`.

## Fingerprints and carry

- **A verdict carries by fingerprint, never by judgment, and each step has its own.** A step's fingerprint hashes the
  files its `Inputs` match among those `git ls-files -co --exclude-standard` returns, plus the library modules that
  decided its verdict. A module's checker records itself against the step in flight (`Use-GateModule`), the verdict
  stores that list, and the fingerprint takes exactly those modules, so an edit to `GateTrx.ps1` reruns only the
  steps that read a TRX. No list of modules is kept: the start-of-gate snapshot hashes every `Gate*.ps1` by name.
- **Every step's fingerprint takes every adapter** (`Gate*IO.ps1`, `$script:gateAdapterPattern`), whether or not the
  step records calling it: an adapter does the I/O behind every checker, so an adapter edit reruns every step, and a
  checker that forgets to record its adapter can never leave a step carried on stale I/O.
- **A step reads only its own part of the repo's `gate.ps1`** (`Get-GateStepBlockHash`): the text outside every
  step call plus that step's own call, so rewiring one step reruns that step alone. A name the parser cannot
  resolve, or one two calls share, keeps the whole file.
- **A step is owed** when its inputs changed since its last pass, it last failed, or it never passed, and it is
  judged as it is reached (`Test-StepCarried`, which prints `OWED` with the reason). The run record's `carry` map
  records every decision with its reason: the time of the PASS it carried, or why it was owed, listing each input
  file and module that differs. A step that ran while a PASS on its inputs existed is a carry defect, read from that
  map.
- **Steps that share one result** (Sonar begin, build, end and the open-issue check) carry together or not at all.
- **Every test of an owed step runs.** The step is the only unit that carries, so a test's verdict and its coverage
  always come from the run that reports them.
- **A pass carries only in the checkout that earned it.** A linked worktree also starts from its main worktree's
  verdicts for every step its own record lacks (`Get-MainWorktreeVerdictTable`, `Import-GateVerdictState`), except
  in a run whose `GATE_RUN_KIND` is set. No other checkout's or machine's record is read.
- **Readiness is the tree id, never the fingerprints.** The record holds `tree`, the id of the tree git would commit
  from the checkout, untracked files included and `treeExcludedPathspecs` (`gate-settings.json`) left out:
  `Get-GateTreeId` runs `git add -A` and `git write-tree` against a copy of the checkout's index, so the checkout's
  own index is never touched. A reader compares that id with the tree as it is now; a record with no `tree` is
  stale.
- **A rerun catalog scans only the changed files unless its rule code changed.** `Get-CatalogScanScope` scans the
  whole repo when the code-style catalog's entry script, a `CodeStyleRules` file, `Shared/ScanScopeHelper.ps1` or
  `Shared/ScanListing.ps1` changed (`$gateCatalogRuleCode`), and otherwise only the files changed since its PASS. The comment catalog
  declares no rule code, so any library change scans it whole.
- **The code-style catalog keeps each file's rows between runs** (`CodeStyleRules/RowCache.ps1`), keyed on the
  catalog code, the rules, the file's area, path and text, and, for a C# file only, a digest of the repo's C#
  inputs (`.cs`, `.csproj`, `.editorconfig`), since a C# row reads the repo's string-type facts and no other row
  reads another file.
- **Both catalogs read only what git lists.** In a checkout, `Get-ScanItem` (`Shared/ScanListing.ps1`) yields the
  files `git ls-files -co --exclude-standard` names, the set the fingerprints cover, so gitignored output is never
  opened; only a folder outside every checkout is walked. A request collection Bruno generates is generated output
  too: every listed file under a folder whose listing holds its `opencollection.yml` marker leaves the scan
  (`ConvertTo-RepoListing`), since the next export rewrites it whole.
- **Both catalogs read one extension list:** `Get-ScanExtensionMap` in `Shared/ScanScopeHelper.ps1`, so a row count
  from either catalog means the same set of files. A catalog with no rule for a language reports it as
  unimplemented rather than reading zero as compliance.

## Probes

`gate.ps1 -Only '<file>::<test>'` runs exactly one test and writes no record and no verdict
(`Invoke-ManifestProbe`).

- **It catches up with origin first** (`Assert-OriginCatchUp`), so a probe never judges a stale base.
- **A catalog's single test is one rule.** `-Only 'CodeStyle/Get-CodeStyleCatalog.ps1::20'` runs rule 20 alone
  over the repo, and `-Only 'CommentAudit/Get-CommentCatalog.ps1::<category>'` one comment category
  (`Invoke-ManifestCatalogProbe`). The catalog is named by its path relative to the library, so the same form works
  in every repo (`Get-ManifestCatalogProbeScript`).
- **Otherwise the file names its runner** through `Probe`. `Kind` names the repo's main runner (`dotnet`, `node`,
  `pytest`, `pester`); `Projects` lists the .NET test projects a probe may name; `Roots` maps a folder prefix to the
  runner of the tests under it (`vitest`, `playwright`, `pytest`, `node`, `pester`). `Folder` is the folder a
  `Roots` runner starts in, and `PlaywrightArguments` are the arguments a Playwright probe adds. Four tables keyed
  by project or root reach the probe of a test under it: `Environment`, `Wrap` (an argument list the command is
  appended to, such as a script that holds a service open around it), `Before` (a command that must pass first) and
  `Compiled` (the folder that replaces a root whose tests run compiled, `.ts` becoming `.js`).
- **A probe lints the file it probes before its test** (`Get-ProbeLintFailure`): ruff for a Python file,
  PSScriptAnalyzer at the pinned version with the repo's settings for a PowerShell one. Only that file. When a
  manifest step runs `python -m mypy` (`Test-ManifestTypeChecked`), a Python probe also runs mypy on that file from
  the repo folder, so the repo's own mypy configuration applies, and a type error fails the probe beside any ruff
  finding.
- **A probe's unit is one test definition, every row of it.** It passes when at least one test ran and none failed or
  skipped, read from the runner's own report: TRX for .NET, JSON for vitest and Playwright, JUnit for pytest, TAP for
  `node --test`, and Pester's result object. A theory, a parametrized test or a data-driven `It` is one definition.
- **A Pester probe** parses its suite file for the `It` whose title, as written, equals the probe's text
  (`Get-PesterDefinitionLine`, `Get-PesterItTitle`) and runs it by its file and the start line of its body
  (`Filter.Line`), so every `-ForEach` row of that `It` runs and no other test does.
- **One owner's probes run in turn** under the probe lock (`Enter-SessionProbeLock`). A probe with no owner, or a
  test inside a probe, takes no lock.

## The slot and the queue

- **One gate runs per account at a time.** The holder locks byte 0 of `gate-slot.lock` for its life (`Lock-GateFile`),
  so a crash frees it, and opens the file sharing read, write and delete, so a reader that opens it to test the lock
  never blocks a take. A gate takes the slot without waiting; a wait (`Wait-GateFileLock`) blocks until the
  operating system signals the holder's release, never polls. A holder that opened the file with no sharing reads as
  held, and cannot be waited on.
- **A gate's owner** is the value of the variable `GATE_OWNER_VARIABLE` names (`Get-GateOwner`), and the owner's
  process the value of the one `GATE_OWNER_PROCESS_VARIABLE` names (`Get-GateOwnerProcessId`). The caller that
  launches gates sets both, so the library knows no program that runs it.
- **A queue entry records the owner's process id and start time** (`Join-GateQueue.ps1`, which refuses an entry
  naming no running process). It counts only while that process runs with that start time (`Test-GateQueueEntryLive`,
  the same test the slot holder gets), so an owner that ended drops out and a reused pid never holds the line.
- **A gate takes a free slot only when the queue is empty or its owner is the head** (`Get-GateQueueRefusal`, inside
  `Resolve-GateSlotForGate`, so every launch obeys it). A gate with no owner is never queued. `Resolve-GateQueueHead`
  drops a head first for longer than `queueHeadExpirySeconds`, whatever keeps it from its turn; it may join again at
  the back.
- **A handover wakes nobody.** `Write-GateQueueNext` records it in `gate-handover.json`, undelivered. A reader of
  that record wakes the head, and the head's gate marks it delivered when it takes the slot
  (`Complete-GateHandover`).
- **A slot-free step's take-back** (`Invoke-SlotFreeStep`) calls `Enter-GateSlot` directly, so the queue never
  refuses it: it waits for whichever gate took the slot meanwhile.
- **A gate record is replaced whole** (`Write-GateStagedFile`): written to a staging file, which then replaces the
  record (`Move-GateFileOver`) or takes its name. A record is read sharing delete (`Read-GateSharedText`), so the
  replace never waits on a reader, and a write that fails stops the gate at once.

## Testing the library

The library gates itself with its own [`gate.steps.psd1`](gate.steps.psd1); [TESTING.md](TESTING.md) covers how to
run it.

- **Unit tests** are Pester suites under `Tests/`, `CodeStyle/Tests/` and `CommentAudit/Tests/`, one per module or
  rule file. Each loads only the files it tests, with the adapters, git, the web, `Stop-GateRun` and `Write-Row`
  mocked.
- **Adapter suites** are Pester suites under `integration/`, one per adapter (`GateFileIO.Tests.ps1`,
  `GateGitIO.Tests.ps1`, `GateProcessIO.Tests.ps1`, `GateWebIO.Tests.ps1`), each against the real dependency its
  adapter wraps (the web one against a local `HttpListener`), in the `Pester integration tests` step.
- **Two more integration suites** hold only what no fake can: `GateSlot.Tests.ps1` takes and contends for the slot
  across real `pwsh` processes, since a refused gate ends its process, and `InvokeRepoGate.Tests.ps1` runs one
  fixture repo's `gate.ps1` through `Invoke-RepoGate.ps1` under a `$TestDrive` state root and reads the record it
  writes. Every decision either crosses is a unit row.
- **The lints** under `scripts/gate/` are fast steps of the manifest: `Assert-GateShape.ps1`,
  `Assert-GateLoads.ps1` (`GateCommon.ps1` and every `integration/Gate*.Tests.ps1` load what they call),
  `Assert-EntryLoaders.ps1` and `Assert-GateDoubles.ps1` (every stub a suite defines against the real function's
  parameters).
- **A check is trusted only after it fails on a planted defect.** A change to a module is proven by its suite with
  the defect planted, then clean.
