# Gate state

What the gate library writes outside a checkout, and where. Any reader (a hook, a dashboard, an audit) reads these
files as data, through this document, never through the library's code.

## The state root

One folder per account, `Get-GateStateRoot` (`GateSlot.ps1`):

the folder `GATE_STATE_ROOT` names in the process environment, else the User environment, with any `%VAR%` in it
expanded. With neither set the library refuses to run: it never chooses a folder of its own.

Never name `%TEMP%` in it: a Remote Desktop logon's `%TEMP%` can be a numbered subfolder (`Temp\2`) while a scheduled
task's is `Temp`, and the slot must be one per account. The root sits in the temp tree on purpose: every file in it is
working state, a swept file costs at most a full gate run, and no reader may treat a missing file as anything but a
fresh start. A path is long-path normalized once, where the root is read.

## Files

| Path under the root | Writer | Content |
|---|---|---|
| `gate-slot.lock` | the gate holding the slot | empty; its holder opens it sharing read, write and delete and takes an exclusive lock on the byte range [0, 1) for the gate's life, so it is held exactly while the holder lives and a crash frees it. On Windows that lock is `LockFileEx`, and a reader tests it by reading byte 0, which is refused while it is held (a lock violation). On Linux it is an `fcntl` write record lock (`F_WRLCK`, `SEEK_SET`, start 0, length 1), which is advisory: a reader tests it with `F_GETLK` on the same range, never by reading. On Linux `flock` is not the lock: .NET takes a shared `flock` on every file it opens. On macOS the lock is an exclusive `flock` on the whole file, and a reader tests it with `flock(LOCK_SH \| LOCK_NB)` on a descriptor of its own |
| `gate-slot.json` | the slot's holder | `owner`, `token`, `pid`, `processStartedAt` and `acquiredAt` (ISO 8601 UTC); a claim beside the lock, never the lock itself, naming its holder only while that pid runs with that start time |
| `mutation-slot.lock`, `mutation-slot.json` | a mutation step | the same pair, for the one mutation run an account runs at a time |
| `probe-<session>.lock`, `probe-<session>.json` | a probe | the same pair, so one owner's probes run in turn |
| `<probe host key>.host.json` | a session's probe host | its `pid`, `processStartedAt` and `pipe`, one file per owner and library root |
| `gate-queue.json` | `Join-GateQueue.ps1` | the ordered queue of owners waiting for the slot: per entry `sessionId` (the owner), `repo`, `joinedAt`, `pid` and `processStartedAt` (the owner's process, live only while both match; an entry another writer left without a `pid` is judged by its `sessionId` alone, and the head's expiry still passes it over), and `headSince` once it is first |
| `gate-handover.json` | `Write-GateQueueNext`, on every slot release and when the queue's head leaves a free slot | the last handover: `from` (the releasing owner), `to` (the owner handed the free slot), `since`, and `delivered`, false until the head's gate takes the slot or a reader records that it woke the head |
| `records\<checkout key>\<Repo>.<MACHINE>.last.json` | the gate; on the main checkout also `Write-GateLanding.ps1` | the gate record: verdict, every step's row, `tree`; or the landing record below |
| `records\<checkout key>\<Repo>.<MACHINE>.json` | the gate | the per-step carry: fingerprints, manifest, tool versions |
| `<Repo>\` | the gate's steps and probes | the `{output}` token's folder: logs and reports a step writes, and a probe's report (`probe-report.*`, `probe-results\`, `probe-catalog.csv`) |
| `script-analyzer\<digest>.json` | `Invoke-GateScriptAnalyzer.ps1` | its report cache, keyed by the first 16 hex digits of the SHA-256 of the checkout's lowercased full path |
| `s\<name>\` | `Get-GateScratchPath` (`GateScratch.ps1`): the tree id's index copy, the comment catalog's output, a lint's plant | a scratch file or folder, removed by its writer when it is done |

On Linux an `fcntl` lock belongs to the process, not the handle: two takes in one process never conflict, and closing
any descriptor of the lock file in the holder's process frees it, so a holder never opens its own lock file twice.

A lock is the only liveness signal. A `.json` beside it says who took it, and is read only while its lock is held. A
gate takes the slot without waiting and is refused while it is held; a slot-free step's mutation slot, the gate slot's
return after it, and a probe lock wait for the holder's release, which the operating system signals when the holder
closes the file or ends.

The two `records\` files are written whole to a staging file beside them, which then replaces the record. A reader
opens a record sharing read, write and delete (on Windows, `FILE_SHARE_DELETE` with the others), so the replace
never waits on it; a reader that opens one without delete sharing makes the replace fail, and the gate with it.

## The gate record

`records\<checkout key>\<Repo>.<MACHINE>.last.json`, saved by the gate process when it starts, after each step, and
when it ends:

| Field | Content |
|---|---|
| `repo`, `repoPath`, `machine`, `session` | the manifest's `Repo`, the checkout, the machine's name (`Environment.MachineName`), and the owner (`GATE_OWNER_VARIABLE`) or null |
| `pid` | the process running the gate, so the caller that started it tells its own run from an earlier one |
| `processStartedAt` | that process's start time, ISO 8601 UTC in .NET's round-trip (`o`) form, taken once when the run starts, or null when it could not be read; a `RUNNING` record whose pid now runs with another start time is a run killed in flight, its pid reused |
| `verdict` | `RUNNING` while the run is in flight, and still after a run killed in flight; at its end `PASSED`, `FAILED`, `DRIFTED` (the checkout changed under the run, so no verdict holds for it) or `SUPERSEDED` (a landing holds the tree) |
| `startedAt`, `completedAt` | ISO 8601 UTC; `completedAt` is null while `RUNNING` |
| `currentStep`, `currentStepStartedAt` | the step in flight while `RUNNING`, else null |
| `steps` | one row per step the run decided, in order: `name`, `verdict` (`PASS`, `FAIL`, `CARRIED`, `NOT RUN` or `NOT REACHED`), `detail`, and `seconds` or null |
| `tree` | the checkout's tree id when the run started, taken as `gate-settings.json` below says |
| `volatile` | the names of the steps whose result goes stale with time |

## The landing record

`pwsh -File "<Gates>\Write-GateLanding.ps1" -RepoPath <main checkout>`, run once a change is on origin and the main
checkout is pulled, replaces that checkout's gate record with a landing record, written through a temporary file and a
rename. It refuses, exit 1 with a `NOT RECORDED:` line, unless the checkout is at origin's HEAD, holds a
`gate.steps.psd1` naming its `Repo`, and the machine has a name; it prints `LANDED:` and never a `GATE:` line.

| Field | Content |
|---|---|
| `verdict` | `LANDED` |
| `repo`, `repoPath`, `machine`, `session` | the manifest's `Repo`, the main checkout, the machine's name (`Environment.MachineName`), and the owner (`GATE_OWNER_VARIABLE`) or null |
| `head` | the landed commit, origin's HEAD |
| `landedAt`, `startedAt`, `completedAt` | the moment it was written, ISO 8601 UTC, all three equal |
| `landedAtMs` | the same moment in Unix milliseconds, a whole number |
| `gatedGreen` | the proof, or null: the first checkout (`git worktree list`, main first) whose record `PASSED` with a `tree` equal to that checkout's tree id now, its HEAD the landed commit and its status clean but for the gate's own leftovers; its `completedAt`, `session`, `repoPath` and `volatile` (the record's volatile steps, so a reader can judge their age) |
| `uncommitted` | the main checkout's uncommitted paths, the gate's leftovers left out; null when `git status` could not be read |
| `replaced` | the record it replaced (`verdict`, `startedAt`, `completedAt`, `session`, `pid`), or null |
| `steps` | an empty list |

A gate running on a tree the landing holds reads the record before each step and stops as `GATE: SUPERSEDED`
(`Get-GateSupersedingLanding`). The landing is written while the gated worktree still exists, since its proof is that
worktree's record.

## Published data

| Path in the Gates checkout | Content |
|---|---|
| `gate-settings.json` | `treeExcludedPathspecs`, the git magic pathspecs (`:(glob)...`) a record's `tree` leaves out. A reader takes a checkout's tree id as the gate does: copy the index `git rev-parse --git-path index` names, then with `GIT_INDEX_FILE` set to the copy run `git add -A -- .` with each pathspec as `:(exclude,...)`, then `git rm --cached -r -q -f --ignore-unmatch --` with each pathspec as written, so an excluded file git already tracks leaves the tree too, and `git write-tree`. The record is current exactly while that id equals its `tree` |
| `gate-settings.json`, the probe host | how a client attaches to a session's probe host. The pipe's name is `probeHostPipePrefix` followed by the first `probeHostKeyLength` characters of the lowercase hex SHA-256 of the UTF-8 text joining with `\n` the owner (the value of the variable `GATE_OWNER_VARIABLE` names), the library root (the folder holding the file `GATE_LIBRARY` names, as a full path) and, for each file `probeHostKeyFiles` names in that folder, the uppercase hex SHA-256 of its bytes. A running host is recorded in the account's temp folder, in the file named by `probeHostPipePrefix`, then the first `probeHostKeyLength` characters of the lowercase hex SHA-256 of the owner and the library root joined with `\n`, then `.host.json`: one JSON object, `pid`, `processStartedAt` (the process's start time in UTC, round-trip format) and `pipe`. A client attaches when the record names a process with that id and start time on its own pipe, waiting until the host answers or that process exits; otherwise it stops a recorded process on another pipe, starts `pwsh -NoProfile -File "<library root>\Invoke-ProbeHost.ps1" -PipeName <name>`, hidden, in the account's temp folder, and waits until it answers or exits. The host exits with the process whose id the variable `GATE_OWNER_PROCESS_VARIABLE` names, and opens no pipe without one. The library reads neither `probeHostAttachMilliseconds` nor `probeHostStartSeconds`. The pipe carries bytes in UTF-8 lines and only this account may open it; a client sends nothing to a pipe whose owner is not its own account. The client writes one JSON object, `RepoPath` (the checkout), `Only` (the `-Only` value), `Directory` (its working folder), `Environment` (every variable of its process) and `Phases` (each `{Name, Seconds}` it timed before the request), then reads lines: a JSON string is a line of the probe's output, and a JSON integer is its exit code and the last line |
| `CommentAudit/comment-patterns.json` | the comment catalog's scope: `extensions`, a map from file extension (lowercase, with its dot) to the language it is scanned as, and `patterns`, four .NET regular expressions matched case-insensitively against one line: `suppression` (a suppression directive), `aaaBare`, `pinnedActionVersion` and `toolingDirective` (the three allowed comment shapes). A reader finds the checkout as the folder holding the file `GATE_LIBRARY` names. The `Comment patterns` step (`scripts/gate/Assert-CommentPatterns.ps1`) fails when it differs from what the catalogs scan by |

## Data the library reads

| File | Named by | What the library reads |
|---|---|---|
| the fleet manifest | `-FleetManifest`, else `GATE_FLEET_MANIFEST` (process, else User) | the code-style catalog's rule 29: `repos`, one row per repository with `name`, `visibility` (`PUBLIC` or `PRIVATE`, as `gh repo view` prints it) and `agentGuide` (a path whose first segment is the folder of agent guides); `machines`, each with its `name`; `privateUrls`, the URL prefixes no public repository may hold, matched in any case; a repository name inside a URL is judged by these prefixes alone, so a link to a private repository fires only when its remote's prefix is listed. Every other key is ignored. A missing file, a missing field, or a scanned repository with no row fails the catalog |

## The checkout key

`Get-GateCheckoutKey`: the checkout's full, long-path-normalized path, trailing separators removed, lowercased, with
every character but `a`-`z` and `0`-`9` replaced by `-`. The main checkout and each worktree have their own key.
