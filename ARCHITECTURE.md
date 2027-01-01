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
  | `GateOwner.ps1` | the run's owner: the value of the variable `GATE_OWNER_VARIABLE` names (`Get-GateOwner`), its process, the id in the variable `GATE_OWNER_PROCESS_VARIABLE` names (`Get-GateOwnerProcessId`), and whether a recorded process still runs (`Test-GateProcessLive`, by its id and start time) |
  | `GateSlot.ps1` | the state root, the slot, the queue, the probe lock |
  | `GateScratch.ps1` | scratch paths under the state root (the tree id's index copy, a lint's plant, a repo's output folder under the slot directory, `Get-GateOutputDirectory`), and a teardown that fails when the tree removal leaves anything |
  | `GateFileIO.ps1` | the filesystem adapter's reads: each function one call that decides nothing ([CODE-STYLE.md](CODE-STYLE.md) rule 24), a file's text, lines, data or hash, a test for a path, and the listings of a folder or a tree |
  | `GateFileWriteIO.ps1` | the filesystem adapter's changes: a file written, copied, moved or removed, a folder created or emptied, a lock file opened, locked or waited on, and the tree removal (`Remove-GateTree`, which unlinks read-only and open files) |
  | `GateGitIO.ps1` | the git adapter: the repo's file list (`Get-GateRepoFile`) and one git command's output and exit code, with its error stream dropped (`Invoke-GateGit`) or kept (`Invoke-GateGitWithError`) |
  | `GateProcessIO.ps1` | the process adapter: a program started hidden to outlive its caller, its process handed back (`Start-GateHiddenProcess`), a process read, its exit as a task (`Wait-GateProcessExit`) or the process stopped (`Stop-GateProcess`), the machine's processors and this process's age read, an application's path on `PATH` (`Find-GateCommandPath`), one command's output and exit code with its error stream dropped (`Invoke-GateCommand`) or kept (`Invoke-GateCommandWithError`), one command's output streamed to the caller (`Invoke-GateNative`), the action the engine runs after each command lookup read (`Get-GateCommandLookupAction`) or set (`Set-GateCommandLookupAction`), and a script run in its own `pwsh` with every stream sent to a log and each line published on the information stream as it arrives, so a catalog's per-rule timing shows while it runs (`Invoke-GateScriptToLog`) |
  | `GateVariableIO.ps1` | the environment adapter: one variable read (`Get-GateVariable`, `Get-GateScopedVariable`) or written (`Set-GateVariable`), the variables named inside a value expanded (`Expand-GateVariableText`), the whole environment read (`Get-GateVariableTable`), and the names of the variables that hold a path |
  | `GateFolderIO.ps1` | the folder adapter: the current folder read (`Get-GateFolder`), set (`Set-GateFolder`), entered (`Enter-GateFolder`) or left (`Exit-GateFolder`), and the temp folder named (`Get-GateTempFolder`) |
  | `GateRunspaceIO.ps1` | the runspace adapter: a script run in a fresh runspace of this process with each record it writes sent to a writer as one JSON text a line and its exit code returned (`Invoke-GateRunspaceRelay`), a module listed, imported or installed, Pester and the analyzer invoked, a runspace readied with modules imported ahead of a probe (`Add-GateWarmRunspace`), a command the loader scripts it is handed define run on a thread of its own (`Start-GateScriptJob`) and its output waited for, a failure thrown (`Receive-GateJob`) |
  | `GateCommand.ps1` | a body run under the variables a caller hands it, each restored once the body ends, a throw included (`Use-GateVariable`), or in a folder it leaves again (`Use-GateFolder`); a command run in a folder under handed variables with its lines returned (`Invoke-GateCommandInFolder`) or its output streamed (`Invoke-GateStreamedCommand`); one git command's output as a single trimmed value, none when it fails or prints nothing (`Get-GateGitValue`) |
  | `GateWebIO.ps1` | the web adapter: one HTTP response's body (`Read-GateWebText`) |
  | `GateExit.ps1`, `GateTrx.ps1`, `GateSarif.ps1`, `GateJsonSchema.ps1`, `GateSonar.ps1`, `GateNode.ps1`, `GateOrigin.ps1`, `GateDependencyOrder.ps1` | the verdict-bearing checks |
  | `GateIsolation.ps1` | the unit run's command-lookup hook: which lookups it refuses, the hook installed around a body and restored after it, and the refusals turned into a failed verdict |
  | `GateSteps.ps1` | step registration and input patterns |
  | `GateCarry.ps1` | fingerprints, carry, drift |
  | `GateEnvironment.ps1` | a machine's environment file; a named folder that is absent fails the gate |
  | `GateRecord.ps1` | run state and the gate record |
  | `GateLanding.ps1` | a landing that supersedes a run |
  | `GateSettings.ps1`, `GateDependencies.ps1` | `gate-settings.json` and the pinned modules |
  | `GateRun.ps1` | rows, step blocks, tiers, completion |
  | `GateCatalog.ps1` | the two catalog steps |

- **The manifest's two modules load after it.** `GateManifest.ps1` reads and checks the manifest and runs every
  probe; `GateManifestRun.ps1` holds what only a full gate runs: the tokens, each step's body, its environment and
  its check, the Pester, Stryker and analyzer commands, and the tiers. `Invoke-RepoGate.ps1` loads both after
  `GateCommon.ps1`; a probe loads only `GateManifest.ps1`, since every line it loads is compiled before it runs.
- **A session's probes run in its probe host.** With an owner (`Get-GateOwner`) and its process
  (`Get-GateOwnerProcessId`), `Invoke-RepoGate.ps1` hands an
  `-Only` run to `Invoke-ProbeClient.ps1`, which loads only the client (`GateProbeClient.ps1`) and its adapters and
  sends the run over a named pipe only this account can open (`GatePipeIO.ps1`) to the session's host,
  `Invoke-ProbeHost.ps1` (`Connect-ProbeHost`). The host records itself, its process id, start time and pipe, in one
  file per owner and library root under the state root (`Write-ProbeHostRecord`), once its first pipe is
  open. The client attaches when that record names a running process on its own pipe, and otherwise starts a host
  hidden in the temp folder, first stopping a recorded host on another pipe, the one an edit to the host's code left
  behind (`Get-ProbeHostRunning`). Neither wait has a deadline: the client's connect waits until the host answers or
  that host's process exits (`Connect-GatePipe -Until`), and a host that exits before answering fails the probe,
  saying so. The host serves one probe at a time, opening the pipe's next
  instance before it serves one so a second probe of the session waits its turn. Each probe runs in a fresh
  runspace of the host's process under the client's environment and folder (`Invoke-ProbeHostRequest`,
  `Invoke-GateRunspaceRelay`), which runs `Invoke-RepoProbe.ps1` and relays each line as JSON text, then the exit
  code (`Receive-ProbeHostResult`). PowerShell keeps each script's compiled form for the life of its process, so a
  probe after the host's first loads the library warm, while an edited file compiles and runs its new text in the
  fresh runspace. What a runspace cannot reset is held by the pipe's name (`Get-ProbeHostPipeName`,
  `GateProbeKey.ps1`, which client and host both load): the owner, the library root and the contents of the files
  `probeHostKeyFiles` names in `gate-settings.json`, the files the host's own process runs, the settings, and the pins
  whose assemblies one process cannot load at two versions, so an edit to any of them reaches a new host. The name is
  data a client in another language computes the same way (`SCHEMA.md`, "Published data"), and
  the `Gate loads` step fails while the list leaves out a script the host's entry loads or names a file the library
  does not hold. The host waits between probes
  in the account's temp folder, so it holds no checkout. It waits on its pipe's connection until a client comes or
  its owner's process exits (`Wait-GatePipeClient -Until`), and exits with that process; with no owner process, or
  one already gone, it opens no pipe at all (`Invoke-ProbeHostLoop`). Before its first wait and after each probe the host readies one runspace per thread a
  probe starts (`Update-ProbeHostWarmRunspace`), each importing every pin in `gate-dependencies.json`; a probe's
  runner and lint threads take one each (`Receive-GateRunspace`, in `Start-GateScriptJob`), so the pinned modules'
  import runs while the host waits, never inside a probe. A host that stops mid-probe fails that probe, and the next
  starts a new host. With no owner or no owner process (CI, a fixture) the probe runs in its own process, and its
  threads open fresh runspaces.
- **A probe loads only the modules its path calls.** With no owner `Invoke-RepoGate.ps1` hands an `-Only` run to
  `Invoke-RepoProbe.ps1`, as the probe host does in its runspace; that entry dot-sources its own short list instead of
  `GateCommon.ps1`, and the `Entry loaders` step fails it when a function its path calls is defined in a script it
  does not load, whether that script is a root module or sits in a subfolder such as `Shared`. Both entries share the run's opening checks (`Initialize-ManifestRun`), which also make each path variable (`$script:gatePathVariables`) a full path against the caller's folder before the run enters the repo (`Resolve-GatePathVariable`). The probe's run is
  `Invoke-ManifestProbeEntry`, which fails the probe when it throws or returns anything but one exit code, and
  `Invoke-RepoGate.ps1` fails a probe entry that ends with no exit code at all. A Pester probe's runner thread loads
  `$script:probePesterModules`, a list no entry script holds, so the `Entry loaders` step cannot guard it; a call into
  a module it leaves out stops the thread under its `Stop` error preference and fails the probe, and
  `integration/GateRunspaceIO.Tests.ps1` runs that thread end to end.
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
  could not install. A pin is present when its version's manifest sits under a `PSModulePath` root
  (`Test-GateDependencyPresent`): the check opens one path per root and lists no installed modules.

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
  (emptied first), under the gate slot like every step. A `Dashboard` run needs `STRYKER_DASHBOARD_API_KEY`, versions the report by the Sonar branch, and uploads it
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
- **A FAIL keeps the PASS before it.** Each verdict records the input and library hashes it was judged on, and a
  failing step's verdict keeps its last PASS (`lastPass`, `Save-StepVerdict`), so the run after a red one measures
  what changed against that PASS (`Get-PassBaseline`), never against the failed run alone.
- **Steps that share one result** (Sonar begin, build, end and the open-issue check) carry together or not at all.
- **Every test of an owed step runs.** The step is the only unit that carries, so a test's verdict and its coverage
  always come from the run that reports them.
- **A pass carries only in the checkout that earned it.** A linked worktree also starts from its main worktree's
  verdicts for every step its own record lacks (`Get-MainWorktreeVerdictTable`, `Import-GateVerdictState`), except
  in a run whose `GATE_RUN_KIND` is set. No other checkout's or machine's record is read.
- **Readiness is the tree id, never the fingerprints.** The record holds `tree`, the id of the tree git would commit
  from the checkout, untracked files included and `treeExcludedPathspecs` (`gate-settings.json`) left out:
  `Get-GateTreeId` runs `git add -A` and `git write-tree` against a copy of the checkout's index, so the checkout's
  own index is never touched. A run whose `GATE_RUN_KIND` is set also writes its objects under its scratch folder and
  only reads the repository's (`Get-GateTreeEnvironment`), since the triage account may not write there; any other run
  writes them to the repository, where a reader can diff two recorded trees. A reader compares that id with the tree as it is now; a record with no `tree` is
  stale.
- **A rerun catalog scans only the changed files unless its rule code changed.** `Get-CatalogScanScope` scans the
  whole repo when the code-style catalog's entry script, a `CodeStyleRules` file, `Shared/ScanScopeHelper.ps1` or
  `Shared/ScanListing.ps1` changed (`$gateCatalogRuleCode`), and otherwise only the files changed since its PASS. The comment catalog
  declares no rule code, so any library change scans it whole.
- **The code-style catalog keeps each file's rows between runs** (`CodeStyleRules/RowCache.ps1`), keyed on the
  catalog code, the rules, the file's area, path and text, and, for a C# file only, a digest of the repo's C#
  inputs, since a C# row reads the repo's string-type facts and no other row
  reads another file. An entry rule that judges each file on its own lines alone takes the same cache
  (`Invoke-CachedEntryRule`), keyed on the file's size and write time, so an unchanged file is never judged again.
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

- **It skips everything that judges the tree rather than the test.** It never touches origin and never checks the
  manifest or the workflow: a probe decides nothing about landing, and the full gate catches up with origin
  (`Assert-OriginCatchUp`) and fails on a manifest problem or a workflow gap before it judges anything
  (`Initialize-ManifestRun` makes no entry check with `-Probe`). The probe entry loads only the modules its steps
  call, so neither the origin nor the git adapter loads.
- **It prints the wall time of each phase**: its pwsh start, or in a probe host the client's pwsh start, its load,
  its attach to the host (or the host's start and the attach) and the host's take-up of the request, each its own
  line (`Get-ProbeBefore`, `Get-ProbeHostBefore`), the gate library's load, the manifest's read, the
  pinned modules' presence and the run's time zone, variables and folder (`Get-ProbeEntryLine`); the test's
  lookup, the lint thread's start, the session's probe lock, the probed code's build (a root's `Before`, or a .NET probe's project build), the runner (a process, or in a Pester probe a thread) from its start to its exit and the lint's wait past it
  (`Invoke-ProbePhase`); then the whole probe. A Pester runner splits its own start, its library modules, its Pester
  import and its suite call (`Get-GatePesterLoadLine`, `Get-GatePesterSuiteLine`), and inside that call the probe's
  parse and configuration apart from Pester's own work around its run (`Get-GatePesterProbeSplitLine`). So a slow probe names the phase
  that made it slow.
- **A catalog's single test is one rule.** `-Only 'CodeStyle/Get-CodeStyleCatalog.ps1::20'` runs rule 20 alone
  over the repo, and `-Only 'CommentAudit/Get-CommentCatalog.ps1::<category>'` one comment category
  (`Invoke-ManifestCatalogProbe`). The catalog is named by its path relative to the library, so the same form works
  in every repo (`Get-ManifestCatalogProbeScript`).
- **Otherwise the file names its runner** through `Probe`. `Kind` names the repo's main runner (`dotnet`, `node`,
  `pytest`, `pester`); `Projects` lists the .NET test projects a probe may name; `Roots` maps a folder prefix to the
  runner of the tests under it (`vitest`, `playwright`, `pytest`, `node`, `pester`). `Folder` is the folder a
  `Roots` runner starts in, and `PlaywrightArguments` are the arguments a Playwright probe adds. A vitest or
  Playwright probe runs the repo's installed runner through `npx --no --` (`$script:npxInstalledRunner`), so a
  missing install fails the probe instead of npx fetching a runner the lock file does not pin. A .NET probe builds
  its test project with `dotnet build --no-restore -target:Build -getProperty:TargetPath` as its own phase, which
  prints only the built app's path (MSBuild sends errors and warnings to stderr in that mode), then runs that app as
  `dotnet <app> -filter <query> -result-trx <file>`, so it fetches no package, evaluates the project once, and its
  runner line times the test app alone; a build that names no app fails the probe. Started directly, an xUnit v3
  app runs its own console runner, never Microsoft Testing Platform (its generated entry point takes MTP only for
  `--server` or `--internal-msbuild-node` unless the project sets `UseMicrosoftTestingPlatformRunner`), so the
  probe passes the console runner's flags: `-filter` takes the same query language as MTP's `--filter-query`, and
  `-result-trx` writes the TRX with the same writer as `--report-xunit-trx`, creating the file's folder. The app runs
  from the repo root, the folder `dotnet test` gives it when the project sets no `RunWorkingDirectory`, and the
  probe applies no launch profile, so a test project that sets either, or reads a variable only `dotnet test`
  sets, needs the probe taught it first. A project whose restore is missing or
  stale fails the probe's build until `dotnet restore` (or a plain `dotnet build`) restores it. Four tables keyed
  by project or root reach the probe of a test under it: `Environment`, `Wrap` (an argument list the command is
  appended to, such as a script that holds a service open around it), `Before` (a command that must pass first) and
  `Compiled` (the folder that replaces a root whose tests run compiled, `.ts` becoming `.js`).
- **A probe lints the file it probes while its test runs** (`Start-ManifestProbeLint` runs `Get-ProbeLintFailure` on a
  thread of its own, started before the probe lock and waited on once the runner exits), so the lint adds only what
  outlasts the lock and the runner, and a finding
  fails the probe whatever its test did. The thread loads only the modules the lint calls (`$script:probeLintModules`),
  never the whole library, and a lint that did not run (no thread, or a thread that threw) fails the probe too
  (`Get-ProbeLintResult`): ruff for a Python file,
  PSScriptAnalyzer at the pinned version with the repo's settings for a PowerShell one. Only that file. When a
  manifest step runs `python -m mypy` (`Get-ManifestTypeCheckRun`), a Python probe also runs that step's own command
  from the repo folder with the probed file appended, so the repo's mypy configuration applies and mypy checks that
  file and what it imports, never the config's whole `files` list: a probe never runs the full gate's type-check
  step. It shares the step's incremental cache, so a module unchanged since the last check is not checked again.
  The probe fails on an error mypy names in
  the probed file, beside any ruff finding, and on any exit but 0 or 1, since then mypy did not check the file; an
  error only in another file is the full gate's to report. PSScriptAnalyzer resolves every
  command a file calls (`PSAvoidUsingCmdletAliases`) and keeps each lookup by command name for the process's life,
  which on a large test file of names it has not seen takes seconds; in a probe host a lint pays only for the names
  no earlier lint in that host resolved.
- **A probe's unit is one test definition, every row of it.** It passes when at least one test ran and none failed or
  skipped, read from the runner's own report: TRX for .NET, JSON for vitest and Playwright, JUnit for pytest, TAP for
  `node --test`, and Pester's result object. A theory, a parametrized test or a data-driven `It` is one definition.
- **A Pester probe** parses its suite file for the `It` whose title, as written, equals the probe's text
  (`Get-PesterDefinitionLine`, `Get-PesterItTitle`) and runs it by its file and the start line of its body
  (`Filter.Line`), so every `-ForEach` row of that `It` runs and no other test does. It runs on a thread of the
  probe's own process (`Invoke-ManifestPesterThread`, `Invoke-GatePesterProbe`), so no second pwsh starts. The
  thread starts only after the pins phase, since its import requires the pinned Pester that phase installs. That
  thread's runspace loads only the runner's modules (`$script:probePesterModules`), so the suite sees none of the
  probe's own functions, as in the step's child. The isolation
  hook is the runspace's own command-lookup action, so a file a step marked `Isolated` runs is probed on the thread
  under it too. A thread that throws, or returns anything but one exit code, fails the probe.
- **One owner's probes run in turn** under the probe lock (`Enter-SessionProbeLock`), which every probe takes after
  its test's lookup and its lint's start and before its runner, whatever its runner (a lock it cannot take waits out
  that lint before failing), since a .NET probe writes its report to one fixed path per repo. A probe with no owner, or a test inside a probe, takes no lock. A take
  that waits tries the plain lock first and blocks (`Wait-GateFileLock`) only while another process holds it.

## The slot and the queue

- **One gate runs per account at a time.** The holder locks byte 0 of `gate-slot.lock` for its life (`Lock-GateFile`),
  every step included however long it runs, so no gate starts beside one still going and a crash frees the slot, and opens the file sharing read, write and delete, so a reader that opens it to test the lock
  never blocks a take. A gate takes the slot without waiting; a take that waits tries the plain lock first, and only
  while another process holds it blocks (`Wait-GateFileLock`) until the operating system signals the holder's
  release, never polls. A holder that opened the file with no sharing reads as
  held, and cannot be waited on. The lock is `LockFileEx` on Windows and an `fcntl` record lock on Linux
  (`F_SETLK` to try, `F_SETLKW` to wait), both on the byte range [0, 1); `GateFileLock.Take` returns whether it took
  the lock, so a held lock is a result, never an error code to decode. On macOS, where `FileStream.Lock` is unsupported
  and a variadic `fcntl` call is unsafe on arm64, the lock is an exclusive `flock` on a descriptor opened with libc
  `open`, since a .NET `FileStream` open takes a shared `flock` of its own.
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
- **A queue service may keep the order.** `GATE_QUEUE_COMMAND` names a program the library runs with one action:
  `list`, `join --session <id> --repository <repo>`, `leave --session <id>`,
  `expire --session <id> --head-since <moment>`, `start --repository <repo> [--session <id>]` or `hand-over`. No action
  carries an order, so a join never undoes a move made in the service. The program exits 0 and prints
  `{"queue": {"active": <run or null>, "waiting": [{"sessionId", "repository", "joinedAt", "headSince"}]}}`, and
  `Save-GateQueueAnswer` rewrites `gate-queue.json` in that order, each entry keeping the process this machine recorded
  for it. Every other reader of the queue keeps reading that file.
- **The file decides when the service does not answer.** Each action is made in the file first, so a program that is
  missing, exits nonzero or prints no queue leaves the library working from the last order it was given, and one line
  says so (`Send-GateQueueAction`).
- **This machine corrects the service on what only it can see** (`Update-GateQueue`, before each decision): it sends a
  leave for an owner whose process ended, and a hand-over for a run the service lists while the slot is free, as after
  a gate that crashed.
- **A handover wakes nobody.** `Write-GateQueueNext` records it in `gate-handover.json`, undelivered. A reader of
  that record wakes the head, and the head's gate marks it delivered when it takes the slot
  (`Complete-GateHandover`).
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
  `GateFileWriteIO.Tests.ps1`, `GateGitIO.Tests.ps1`, `GateProcessIO.Tests.ps1`, `GateVariableIO.Tests.ps1`,
  `GateFolderIO.Tests.ps1`, `GateRunspaceIO.Tests.ps1`, `GateWebIO.Tests.ps1`), each against the real dependency its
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
