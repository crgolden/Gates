# Code Comment Policy

Behavior is documented in two places: tests (what the code does) and markdown (why: the doc that owns the
subject, such as the repo's `ARCHITECTURE.md` or `DESIGN.md`, one doc per fact). Code comments are not a third
channel.

## Scope

- Binds every repo the catalog scans, with no exempt repo: a repo held to fewer rules is a standing
  false-positive list, which this file forbids under [The catalog script](#the-catalog-script).
- Languages: the extension map in `Shared/ScanScopeHelper.ps1` (C#, TypeScript/JavaScript, Astro,
  CSS, Python, PowerShell, Shell, SQL, YAML including `.github/workflows/*.yml`).

## Allowed

An allowance exists only as a named pattern in `CommentAudit/CommentCatalog.ps1` pinned in both directions by
`CommentAudit\Tests\CommentCatalog.Tests.ps1` (allowed shape silent, adjacent shape still reported). A shape no regex
can recognize is not an allowance, and there is no "judged per row, every run" channel either: a reported
comment is migrated and deleted ([Disposition](#disposition)), never left standing on a reader's judgment.
Prose here cannot fail, so an allowance that lives only in this file drifts and is re-litigated by every
agent on every run ([CODE-STYLE.md](CODE-STYLE.md#run-the-catalogs)). If this list and the detector
disagree, the detector is right and this file is stale.

1. **Bare AAA marker, in a C# unit test only**: `// Arrange` / `// Act` / `// Assert` (Given/When/Then
   equivalents), one word per line. `// Act & Assert`, a marker followed by text, a marker in any other C#
   tier and a marker in any other language are reported. `$aaaBarePattern`.
2. **Header block of a numbered SQL migration** (`migrations/NNNN_*.sql`): the leading comment lines only.
   The header states its reason in place and never cites another file, because an applied migration is
   never edited. Comment lines below the first statement are reported; a banner there is `needs-triage`,
   not `delete`, for the same reason. The `IsNumberedMigration` arm.
3. **Version annotation on a SHA-pinned GitHub Actions step**: `uses: owner/action@<40-hex> # v4.2.1`,
   nothing after the version. Dependabot rewrites the SHA and the annotation together.
   `$pinnedActionVersionPattern`.
4. **Bare tooling directive that turns a check on**: `// @ts-check`, `#Requires -Version 7`,
   `#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }`. Appended text makes it an ordinary
   comment. `$toolingDirectivePattern`.

**A suppression directive is never allowed**, with or without a reason, in every repo: it
silences a warning instead of fixing what the warning found. `#pragma warning disable`, `eslint-disable`,
`stylelint-disable`, `-- noqa`,
`SuppressMessage` (as a comment or as a C# attribute), `# noqa`, `# type: ignore`, `# pylint: disable`,
`# pyright: ignore`, `PSScriptAnalyzer disable`, `ReSharper disable`, `NOSONAR`, `@ts-nocheck`, `@ts-ignore`,
`@ts-expect-error`, `istanbul ignore`, `c8 ignore` and `Stryker disable` each report as
`suppression-directive` / `fix-the-cause` (`$suppressionPattern`, matched outside string literals). The fix is at
the cause: restructure the code, correct the type, or kill the mutant with a test. A rule the fleet truly does not
follow is turned off once in the repo's analyzer configuration with its reason in that repo's doc, never line by
line.

**A vendor suppression is allowed as a vendor constant is**: when the diagnostic is one the vendor emits to mark its
own experimental API, the cause is beyond the fleet's control and the suppression is the only mechanism there is. A
bare C# `#pragma warning disable` or `restore` whose every id is listed in `CommentAudit/vendor-suppressions.json`
(`OPENAI001`) is no row; a pragma naming any other id beside one, or carrying a reason after it, still reports. When the
vendor stabilizes the API, the compiler reports the pragma as unnecessary, and it is removed then.

Vendored CSS is outside the scan (`*.min.css`, and anything under `lib/`, `dist/`, `node_modules/`); leave
its license header alone.

A repo doc cannot grant a keep, and a recorded row count is not a baseline. When a repo doc waves a group
of rows through: teach the detector (with fixtures) if the rows were never instances of a rule, otherwise
fix the code.

## Disallowed

- **C# `///` XML doc.** Rationale migrates to markdown before deletion. `pwsh -File
  CommentAudit\Remove-XmlDoc.ps1 -Path <repo>` then deletes every `///` line under that folder's `*.cs` files,
  outside `bin`, `obj`, `.git` and `.vs`, by text alone: nothing else changes, so migrate first. Only Shared generates an XML
  documentation file, and its `.editorconfig` silences SA1600, SA1633, CS1591 and SA0001.
- **PowerShell comment-based help** (`.SYNOPSIS`/`.DESCRIPTION`/`.EXAMPLE`), the same artifact as a docstring.
  How to run a script goes to its folder's `README.md`, a parameter contract becomes the
  parameter's own attributes (`[Parameter(Mandatory)]`, `[ValidateSet()]`, `[ValidateScript()]`, its type), where
  a wrong argument fails at call time, and the block is deleted. The catalog reports one `comment-based-help` /
  `migrate-and-delete` row per block.
- **JSDoc and Python docstrings, contract lines included.** A contract (which field is null when, what a
  count counts, what a parameter accepts) is a fact, and a fact goes where something fails when it stops
  being true: a type that encodes it (a discriminated union, a `Literal`, a non-nullable field), or a test
  that asserts it. Then the line is deleted. A contract left as JSDoc gates nothing. A route docstring
  emitted as OpenAPI is published API, not a comment.
- Narrative "why" blocks in `//`/`#` form, however accurate.
- Banner and section-divider comments.
- Comments restating the line below them.
- Comments explaining a parametrized-test row. Use a named test method, a `DisplayName`, or a typed value
  in place of the literal.
- Commented-out code.
- `TODO`/`FIXME`. Do it now or file an issue.
- Claims about the state of infrastructure or CI. The docs that own the infrastructure hold those; a conflict
  is a bug to fix, not a fact to repeat.

## Disposition

Every removed comment that carried information gets exactly one target:

1. **A test.** Check for an existing named test first; a duplicate is new drift.
2. **A doc line**, in the doc that owns its subject (the repo's `ARCHITECTURE.md`, `DESIGN.md` or `TESTING.md`).
   If the fact is already there, delete the comment. A public repo's markdown carries no private hostnames or
   ports, cloud resource or secret-store names, or production setting values; those go to documentation kept
   outside the repo.
3. **A code change.** A named constant, enum, `Literal` type, or a rename that carries the meaning.
4. **Deletion**, when the surrounding name or structure already says it.

In a spec the usual target is the assertion message, a named assertion, or the helper's name.

- **"A contract stays" is not a shape test; asked that way it keeps almost everything.** A null-contract
  JSDoc (`/** null in viewer mode, or from a server predating the field. */`) is trivially easy to
  recognize, so the deciding question is **"is this contract already stated somewhere that fails when it
  stops being true?"** If a named test pins it, the comment is a second copy with no gate and it goes. If
  nothing pins it, the disposition is the test, not the comment. If a test pins only half the claim,
  **widen that test rather than adding a second one**: one fact, one gate. A keep decided on the
  comment's shape, without finding the gate, is not a judged row.
- **The same test cuts against a deletion, and that direction is the one that gets skipped.** A rename
  (`load` to `reloadAfterMutation`) carries the meaning and gates nothing; a property widened from
  `string` to an enum is half done until a test asserts the value still round-trips; a doc line stating
  the new truth beside the old one gates nothing either. All three pass, because there is nothing to
  fail. The rule is symmetric: **name what fails when this stops being true, whichever way the row is
  going.** If the answer is "nothing", the disposition is not finished.
- Migration is a move, not a copy. Writing the doc line is the trigger to delete the comment.
- A claim turned into a test either passes or proves false. When false, fix the sentence or the code;
  never delete the disagreement silently.
- The same comment shape across repos migrates to one line in the owning cross-cutting doc, plus a
  per-repo line only where that repo differs. Diff the deleted comment lines against the owning doc to
  confirm the write half landed, and grep the docs tree to confirm it landed once.
- **CSS** disposes like everything else. A hand-written rule's justification goes to the repo's `DESIGN.md`
  and the behavior it produces is pinned by a computed-style or layout test ([CODE-STYLE.md](CODE-STYLE.md)
  rule 14); the stylesheet comment is then deleted.
- There is no human keep. A comment either matches an allow-list pattern the detector recognizes, or it is
  migrated and deleted. A shape that truly never violates the policy is predictable, so it is taught to the
  detector with fixtures in both directions; it is never waved through in prose.

## Enforcement

No linter classifies a comment by its prose in any fleet language. `Get-CommentCatalog.ps1` is the only
content pass: every repo's gate runs it as the `Comment catalog` step and fails on any row
(`GateCatalog.ps1`); no CI workflow runs it. Linters cover:

- **C#**: nothing flags narrative `//`.
- **TypeScript/JS**: ESLint `no-inline-comments` (trailing comments only) where a repo's ESLint config enables
  it. Comments are not AST nodes, so `no-restricted-syntax` cannot target them.
- **Python**: ruff `ERA` (commented-out code) only; the catalog's `docstring` rows enforce the docstring ban.
- **PowerShell, Shell, SQL, CSS, YAML, Astro**: catalog only.

## The catalog script

`Get-CommentCatalog.ps1`, an entry that reads `vendor-suppressions.json` and runs `Invoke-CommentCatalog` from the
rules library `CommentCatalog.ps1`, whose unit suite `CommentAudit\Tests\CommentCatalog.Tests.ps1` calls it over a
generated workspace and generated vendor ids in the gate's `Pester unit tests` step. A heuristic pass, and a gate step in every repo: a row fails the gate until
the comment is triaged away. Run and read it per [CODE-STYLE.md](CODE-STYLE.md) § "Run the catalogs". A repair lands with its fixtures in
`CommentCatalog.Tests.ps1` in the same commit.

- **Running it.** `pwsh -File CommentAudit\Get-CommentCatalog.ps1` scans every repo under the current folder
  (or the folder `-WorkspaceRoot` names; a missing root throws rather than scanning nothing) and writes the CSV
  to `comment-catalog.csv` under the gate scratch folder unless `-OutputPath` names a file. `-Repo
  <name>` scans one repo of the workspace; `-RepoPath <checkout>` scans one checkout wherever it is, as the repo
  `-Repo` names (its folder name otherwise), which is how every repo's gate reaches it through GateCommon's
  `Invoke-GateCatalogStep`. `-Only <category>` is the catalog's single test, the form a gate probe passes: it prints
  every row of that category, then `1 case(s)`, and exits 1 when any remains.
- **Row model.** A `/* */` or `/** */` block is one row at its opening fence. `*`-prefixed body lines are
  not itemized; bare body lines of a plain block are. A JSDoc block is one `jsdoc-block` row. A Python docstring,
  the string literal that is the first statement of a module or of a `def` or `class` body (a signature spanning
  lines included), is one `docstring` / `migrate-and-delete` row at its first line; a string inside a triple-quoted
  string (fixture source a test quotes) is text, never a docstring, and the docstring of a `def` under a route
  decorator (`@<router>.get(`, `.post(`, `.put(`, `.patch(`, `.delete(`, `.head(`, `.options(`, `.trace(`,
  `.api_route(`) is the route's published OpenAPI description, never a row. `needs-triage`
  means the migration target (test, type, doc or plain deletion) is not yet chosen; it is never a keep, and
  never a license to bulk-delete without moving the fact first.
- **What it reads.** In a git checkout, exactly the files `git ls-files -co --exclude-standard` lists (the set a
  gate's fingerprint covers), so nothing gitignored, such as test output or coverage reports, is ever opened; a
  folder outside every checkout is walked. Both catalogs share this (`Shared/ScanListing.ps1`).
- **Excluded from the scan.** `bin`, `obj`, `node_modules`, `dist`, `dist-test`, `lib`, `coverage`,
  build caches, virtualenvs, `*.min.css`, and `Migrations/` directories for `.cs` files only (EF Core
  scaffolds). `dist` and `dist-test` are exact directory names; the fixture control is a `distribution/`
  directory that stays reported.
- **A zero is a statement about the scanner, not the file.** Known blind spots:
  - A C-style trailing comment is reported only after `;` or `}`. `const a = 1 // x` and `foo() // x`
    are invisible.
  - A `#` or `--` trailing comment with no space after the token (`key: value #x`) is invisible.
  - HTML comments (`<!-- -->`) in `.astro` are not scanned, and `.html` is not in the extension map.
  - `.scss` is not in the extension map.
- A language enters the extension map in the same pass as its policy line here, never before. Rows in a
  language this file does not name are a queue nobody may dispose of.
- There is no standing false-positive list, and none may be created. A row a reader is told to ignore
  forever is a detector defect or a code defect; fix it at the source.
- **Every row is work owed, so the count needs no decomposition.** An allowed shape is silent and an
  out-of-scope repo produces nothing, so a run's row count is the backlog rather than a total to subtract
  keeps from. Name the tree the count was taken over, and scan the folder that holds every repo so none is
  omitted.

## When in doubt

Migrate it out and delete it. An exception is proven by a pattern in the detector with a fixture, not by a
paragraph here.
