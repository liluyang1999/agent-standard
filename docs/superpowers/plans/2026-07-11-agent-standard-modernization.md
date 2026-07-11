# Agent Standard Modernization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the current broad and partly outdated instruction set with a compact bilingual core, six explicit language guides, and a tested `install.ps1` that replaces only `AGENTS.md` and the complete `languages/` tree at each destination.

**Architecture:** `en/` and `zh/` remain parallel distribution roots. Each root contains one always-loaded `AGENTS.md` and six on-demand language guides; repository-local PowerShell tests enforce structure and installer behavior without third-party modules. The installer validates every source and destination before writing, then performs a per-destination managed-content transaction using only system temporary storage for staging and rollback.

**Tech Stack:** Markdown, Windows PowerShell 5.1-compatible PowerShell, PowerShell 7, Git, GitHub Actions YAML; no package manager or third-party runtime dependency.

## Global Constraints

- The approved design is `docs/superpowers/specs/2026-07-11-agent-standard-modernization-design.md`.
- The only language selectors are positional `en` and `zh`; omitting the selector means `en`.
- With no destination arguments, deploy to `$HOME/.claude`, `$HOME/.codex`, and `$HOME/.copilot`; custom destinations replace that list completely.
- At each destination, the only managed paths are `<target>/AGENTS.md` and the complete `<target>/languages/` directory.
- Replace `languages/` as one managed unit. Do not enumerate, write, delete, rename, or back up any other destination child.
- Keep each published `AGENTS.md` at or below 200 lines and 16 KiB.
- Keep `en/` and `zh/` file sets and section structure equivalent; neither locale adds behavior absent from the other.
- Preserve UTF-8 text and LF endings. Keep `install.ps1` source text ASCII-compatible for Windows PowerShell 5.1.
- Reuse repository tools and supported versions; do not hard-code transient “current version” numbers into the published guidance.
- Do not create a license or modify `CLAUDE.md`, Copilot configuration, or user files outside the two managed paths.

---

## File Responsibility Map

| Path | Responsibility |
|---|---|
| `en/AGENTS.md`, `zh/AGENTS.md` | Compact universal precedence, authorization, workflow, verification, and cross-cutting engineering rules |
| `*/languages/java.md` | Java-specific version, nullness, concurrency, testing, build, and packaging guidance |
| `*/languages/scala.md` | Scala-specific version, effects, interoperability, concurrency, testing, and publishing guidance |
| `*/languages/javascript.md` | First-class JavaScript guidance across Node, browsers, workers, Deno, and Bun |
| `*/languages/typescript.md` | TypeScript strictness, runtime validation, module resolution, async, declarations, and package contracts |
| `*/languages/python.md` | Python version policy, typing, free-threading, async, testing, and packaging guidance |
| `*/languages/rust.md` | Rust edition/MSRV, safety, errors, async, Cargo, verification, and publishing guidance |
| `install.ps1` | Public installation interface, validation, managed replacement, verification, rollback, and reporting |
| `tests/test-helpers.ps1` | Dependency-free assertion and test-runner helpers shared by both test scripts |
| `tests/test-content.ps1` | Bilingual file-set, structure, encoding, size, route, link, and semantic regression checks |
| `tests/test-install.ps1` | Installer interface, isolation, replacement, path safety, rollback, and `WhatIf` behavior checks |
| `README.md` | Complete English documentation followed by complete Chinese documentation |
| `CHANGELOG.md` | User-visible restructuring and installer behavior changes |
| `.editorconfig`, `.gitattributes` | UTF-8/LF repository text policy |
| `.github/workflows/verify.yml` | Windows PowerShell 5.1 and PowerShell 7 verification |

---

### Task 1: Add the test harness and Java guides

**Files:**
- Create: `tests/test-helpers.ps1`
- Create: `tests/test-content.ps1`
- Create: `en/languages/java.md`
- Create: `zh/languages/java.md`

**Interfaces:**
- Produces: `Invoke-TestCase`, `Assert-True`, `Assert-Equal`, `Assert-Match`, `Assert-NotMatch`, `Assert-PathExists`, `Assert-Throws`, and `Complete-TestRun` for later test tasks.
- Produces: one Java guide at the same relative path in each locale.

- [ ] **Step 1: Create the dependency-free test helpers**

Create `tests/test-helpers.ps1` with strict mode, a script-scoped failure counter, and these exact signatures:

```powershell
Set-StrictMode -Version 2.0
$script:TestCount = 0
$script:FailureCount = 0

function Invoke-TestCase {
    param([string]$Name, [scriptblock]$Body)
    $script:TestCount++
    try {
        & $Body
        Write-Host "PASS: $Name"
    }
    catch {
        $script:FailureCount++
        Write-Host "FAIL: $Name`n$($_.Exception.Message)" -ForegroundColor Red
    }
}

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Message)
    if ($Expected -ne $Actual) { throw "$Message Expected=[$Expected] Actual=[$Actual]" }
}

function Assert-Match {
    param([string]$Value, [string]$Pattern, [string]$Message)
    if ($Value -notmatch $Pattern) { throw $Message }
}

function Assert-NotMatch {
    param([string]$Value, [string]$Pattern, [string]$Message)
    if ($Value -match $Pattern) { throw $Message }
}

function Assert-PathExists {
    param([string]$LiteralPath, [string]$Message)
    if (-not (Test-Path -LiteralPath $LiteralPath)) { throw $Message }
}

function Assert-Throws {
    param([scriptblock]$Body, [string]$Pattern, [string]$Message)
    try { & $Body } catch {
        if ($_.Exception.Message -notmatch $Pattern) { throw "$Message Actual=[$($_.Exception.Message)]" }
        return
    }
    throw $Message
}

function Complete-TestRun {
    if ($script:FailureCount -gt 0) {
        Write-Host "$script:FailureCount of $script:TestCount tests failed." -ForegroundColor Red
        exit 1
    }
    Write-Host "All $script:TestCount tests passed."
}
```

- [ ] **Step 2: Write the failing Java content contract**

Create `tests/test-content.ps1`, dot-source the helper, set `$RepoRoot` to the parent of `tests/`, and add a test that requires both Java files and checks these case-insensitive concepts in both locales: supported LTS JDK, pinned toolchain, `--release`, records/sealed types, `Optional` limited to return semantics, defensive copies, nullness checker, virtual threads, structured concurrency marked preview, wrapper-based verification, interrupt preservation, and unsafe Java serialization avoidance.

```powershell
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$RepoRoot = Split-Path -Parent $PSScriptRoot

Invoke-TestCase 'Java guides are explicit and safe' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/java.md"
        Assert-PathExists $path "Missing $path"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        foreach ($pattern in @('LTS', '--release', 'record', 'sealed', 'Optional', 'virtual thread', 'preview', 'wrapper', 'InterruptedException|中断', 'serializ')) {
            Assert-Match $text $pattern "Java guide $path is missing [$pattern]"
        }
        Assert-NotMatch $text 'Optional.*,?\s*never\s+null|Optional.*绝不.*null' 'Optional guidance is too absolute'
    }
}

Complete-TestRun
```

- [ ] **Step 3: Run the contract and confirm the expected failure**

Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-content.ps1
```

Expected: exit code `1`, with `FAIL: Java guides are explicit and safe` and `Missing .../languages/java.md`.

- [ ] **Step 4: Write both Java guides**

Use the same section order in both files:

```markdown
# Java — Language Layer (load on demand)
## Version & toolchain
## Types & data model
## Boundaries, errors & resources
## Concurrency
## Testing & verification
## Dependencies, build & publishing
## Common pitfalls
```

The English and Chinese prose must state every contract asserted in Step 2, distinguish stable virtual threads from preview structured concurrency, require repository wrappers, and condition every migration or publishing action on repository compatibility and explicit authorization. Do not name a transient current JDK number or hard-code a JUnit major version.

- [ ] **Step 5: Run the content tests and confirm green**

Run the Step 3 command.

Expected: exit code `0` and `All 1 tests passed.`

- [ ] **Step 6: Commit the Java slice**

```powershell
git add -- tests/test-helpers.ps1 tests/test-content.ps1 en/languages/java.md zh/languages/java.md
git commit -m "docs: add explicit Java guidance"
```

---

### Task 2: Separate Scala guidance and retire `jvm.md`

**Files:**
- Modify: `tests/test-content.ps1`
- Create: `en/languages/scala.md`
- Create: `zh/languages/scala.md`
- Delete: `en/languages/jvm.md`
- Delete: `zh/languages/jvm.md`

**Interfaces:**
- Produces: standalone Scala guidance; no published `jvm.md` remains.

- [ ] **Step 1: Add a failing Scala contract before `Complete-TestRun`**

```powershell
Invoke-TestCase 'Scala guides are separate from Java guidance' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/scala.md"
        Assert-PathExists $path "Missing $path"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        foreach ($pattern in @('Scala 3', 'LTS', 'sbt|Mill|Scala CLI|Gradle', 'Option', 'Either', 'Future', 'cats-effect|ZIO', 'Resource|Scope|Using', 'binary|二进制', 'cross-publish|跨版本')) {
            Assert-Match $text $pattern "Scala guide $path is missing [$pattern]"
        }
        Assert-NotMatch $text 'all Scala.*BOM|所有 Scala.*BOM|Scala.*virtual threads' 'Java-only guidance leaked into Scala'
        Assert-True (-not (Test-Path -LiteralPath (Join-Path $RepoRoot "$locale/languages/jvm.md"))) 'jvm.md must be removed'
    }
}
```

- [ ] **Step 2: Run the test and confirm failure**

Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-content.ps1`.

Expected: exit code `1` because `scala.md` is missing and `jvm.md` still exists.

- [ ] **Step 3: Write both Scala guides and remove both JVM bundles**

Use this section order:

```markdown
# Scala — Language Layer (load on demand)
## Version & toolchain
## Types, data & effects
## Boundaries, errors & resources
## Concurrency
## Testing & verification
## Dependencies, build & publishing
## Common pitfalls
```

Cover Scala 3 version policy, application versus library LTS choices, repository build-tool reuse, ADTs and exhaustive matches, expected failures versus defects, Java null interoperability, `Future` blocking isolation, effect-runtime cancellation/resource semantics, optional explicit nulls and strict warnings with migration cost, scalafmt/scalafix, API and binary compatibility, and conditional cross-publishing. Remove both `jvm.md` files with the patch rather than a shell deletion.

- [ ] **Step 4: Run all content tests**

Expected: exit code `0` and `All 2 tests passed.`

- [ ] **Step 5: Commit the Scala slice**

```powershell
git add -- tests/test-content.ps1 en/languages/scala.md zh/languages/scala.md en/languages/jvm.md zh/languages/jvm.md
git commit -m "docs: separate Scala from Java guidance"
```

---

### Task 3: Make JavaScript a first-class language

**Files:**
- Modify: `tests/test-content.ps1`
- Create: `en/languages/javascript.md`
- Create: `zh/languages/javascript.md`

**Interfaces:**
- Produces: explicit JavaScript guidance routed independently by the later universal core.

- [ ] **Step 1: Add the failing JavaScript contract**

```powershell
Invoke-TestCase 'JavaScript is first-class across runtime targets' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/javascript.md"
        Assert-PathExists $path "Missing $path"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        foreach ($pattern in @('Node', 'browser|浏览器', 'Worker', 'Deno', 'Bun', 'CommonJS', 'ESM', '@ts-check', 'JSDoc', 'AbortSignal|AbortController', 'bounded|限界|上限', 'accessib|可访问')) {
            Assert-Match $text $pattern "JavaScript guide $path is missing [$pattern]"
        }
        Assert-NotMatch $text 'legacy subset|遗留子集|must migrate|必须迁移' 'JavaScript must not be dismissed as legacy'
    }
}
```

- [ ] **Step 2: Run and confirm missing-file failure**

Expected: exit code `1` and a missing `javascript.md` message.

- [ ] **Step 3: Write both JavaScript guides**

Use these sections:

```markdown
# JavaScript — Language Layer (load on demand)
## Runtime & toolchain
## Language & data model
## Modules & package boundaries
## Errors, async & resources
## Testing & verification
## Dependencies, build & publishing
## Common pitfalls
```

State that JavaScript is valid when selected by repository or target constraints; distinguish application runtime, build runtime, browser matrix, workers, Deno, and Bun; preserve existing CJS/ESM contracts; use JSDoc/checkJs as optional safety; validate external input without mandating a library; bound async concurrency and propagate cancellation; and include browser security, real-browser tests, accessibility, and package-export verification where applicable.

- [ ] **Step 4: Run all content tests**

Expected: exit code `0` and `All 3 tests passed.`

- [ ] **Step 5: Commit the JavaScript slice**

```powershell
git add -- tests/test-content.ps1 en/languages/javascript.md zh/languages/javascript.md
git commit -m "docs: cover JavaScript as a first-class language"
```

---

### Task 4: Modernize TypeScript guidance

**Files:**
- Modify: `tests/test-content.ps1`
- Modify: `en/languages/typescript.md`
- Modify: `zh/languages/typescript.md`

**Interfaces:**
- Produces: TypeScript-specific guidance that does not redefine JavaScript as legacy.

- [ ] **Step 1: Add a regression contract that fails on the current prose**

```powershell
Invoke-TestCase 'TypeScript guidance is strict but compatibility-aware' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/typescript.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        foreach ($pattern in @('strict', 'unknown', 'runtime|运行时', 'moduleResolution', 'CommonJS', 'ESM', 'declaration|声明', 'AbortSignal|AbortController', 'bounded|限界|上限')) {
            Assert-Match $text $pattern "TypeScript guide $path is missing [$pattern]"
        }
        Assert-NotMatch $text 'baseline for all frontend|前端.*基准|plain JavaScript.*legacy|纯 JavaScript.*遗留|ESM everywhere|处处用.*ESM|Node LTS \(22\+\)' 'TypeScript guidance contains an absolute or stale rule'
    }
}
```

- [ ] **Step 2: Run and confirm semantic-regression failure**

Expected: exit code `1`; the old guide matches at least one forbidden absolute rule.

- [ ] **Step 3: Rewrite both TypeScript guides**

Use these sections:

```markdown
# TypeScript — Language Layer (load on demand)
## Runtime, compiler & toolchain
## Types & runtime boundaries
## Modules & public contracts
## Errors, async & resources
## Testing & verification
## Dependencies, build & publishing
## Common pitfalls
```

Require strict mode for greenfield work and a scoped migration baseline for existing work; isolate `any`, assertions, and non-null assertions; derive static types from boundary validation when useful without mandating Zod; match `module` and `moduleResolution` to the actual target; preserve existing module compatibility; bound concurrency and propagate signals; verify declarations and export maps; and publish provenance only when the registry and CI support it.

- [ ] **Step 4: Run all content tests**

Expected: exit code `0` and `All 4 tests passed.`

- [ ] **Step 5: Commit the TypeScript slice**

```powershell
git add -- tests/test-content.ps1 en/languages/typescript.md zh/languages/typescript.md
git commit -m "docs: make TypeScript guidance compatibility-aware"
```

---

### Task 5: Correct Python version, typing, and concurrency guidance

**Files:**
- Modify: `tests/test-content.ps1`
- Modify: `en/languages/python.md`
- Modify: `zh/languages/python.md`

**Interfaces:**
- Produces: supported-version policy and explicit default-GIL/free-threaded distinction.

- [ ] **Step 1: Add a Python regression contract**

```powershell
Invoke-TestCase 'Python guidance is version-aware and free-threading-aware' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/python.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        foreach ($pattern in @('requires-python', 'supported|受支持', 'minimum|最低', 'latest|最新', 'pyproject.toml', 'Any', 'TaskGroup', 'timeout|超时', 'cancel|取消', 'ExceptionGroup', 'free-thread|自由线程|无 GIL', 'py.typed', 'wheel')) {
            Assert-Match $text $pattern "Python guide $path is missing [$pattern]"
        }
        Assert-NotMatch $text '3\.12\+|never use print|绝不用 print|threads buy little under the GIL|线程除阻塞 IO 外收益甚微|uv-built virtual environment|uv 构建的虚拟环境交付' 'Python guide contains a stale or absolute rule'
    }
}
```

- [ ] **Step 2: Run and confirm failure on the current hard-coded rules**

Expected: exit code `1` because the old guides contain `3.12+` and absolute GIL/venv language.

- [ ] **Step 3: Rewrite both Python guides**

Use these sections:

```markdown
# Python — Language Layer (load on demand)
## Version & toolchain
## Layout, types & data
## Boundaries, errors & resources
## Concurrency
## Testing & verification
## Dependencies, build & publishing
## Common pitfalls
```

Respect existing `requires-python`; for new work choose a supported stable version and pin CI; for libraries test the declared floor and latest supported version; reuse the existing manager; prefer `pyproject.toml` without banning valid backends; make typing strict for new surfaces and incremental for old code; cover context managers, exception causes, TaskGroup, timeout, cancellation, ExceptionGroup, default-GIL processes, free-threaded compatibility benchmarking, reproducible environment reconstruction, `py.typed`, sdist/wheel inspection, and target-platform wheel testing.

- [ ] **Step 4: Run all content tests**

Expected: exit code `0` and `All 5 tests passed.`

- [ ] **Step 5: Commit the Python slice**

```powershell
git add -- tests/test-content.ps1 en/languages/python.md zh/languages/python.md
git commit -m "docs: modernize Python engineering guidance"
```

---

### Task 6: Correct Rust toolchain, safety, and lockfile guidance

**Files:**
- Modify: `tests/test-content.ps1`
- Modify: `en/languages/rust.md`
- Modify: `zh/languages/rust.md`

**Interfaces:**
- Produces: explicit MSRV/edition policy, safety invariants, and deterministic repository resolution guidance.

- [ ] **Step 1: Add a Rust regression contract**

```powershell
Invoke-TestCase 'Rust guidance is explicit about MSRV safety and resolution' {
    foreach ($locale in @('en', 'zh')) {
        $path = Join-Path $RepoRoot "$locale/languages/rust.md"
        $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        foreach ($pattern in @('edition', 'rust-version|MSRV', 'rust-toolchain', 'SAFETY', 'TryFrom', 'Cargo.lock', 'consumer|下游|消费者', 'cancel|取消', 'bounded|限界|上限', 'Miri', 'fuzz', 'workspace', 'all-targets')) {
            Assert-Match $text $pattern "Rust guide $path is missing [$pattern]"
        }
        Assert-NotMatch $text 'tokio is the default|默认.*tokio|libraries leave it flexible|库则保持其灵活|it wraps in release|release 下回绕' 'Rust guide contains an absolute or obsolete rule'
    }
}
```

- [ ] **Step 2: Run and confirm failure on current text**

Expected: exit code `1` because the current guide lacks `// SAFETY:` and contains lockfile/runtime absolutes.

- [ ] **Step 3: Rewrite both Rust guides**

Use these sections:

```markdown
# Rust — Language Layer (load on demand)
## Edition, MSRV & toolchain
## Ownership, types & unsafe code
## Errors & boundaries
## Concurrency & async
## Testing & verification
## Dependencies, build & publishing
## Common pitfalls
```

Respect edition and `rust-version`; pin development with `rust-toolchain.toml` when the repository does; test MSRV and stable; document each unsafe block with `// SAFETY:`; prefer `From` and `TryFrom`; keep runtime-neutral libraries executor-neutral; cover bounded concurrency, cancellation safety, and shutdown; explain that committed `Cargo.lock` fixes this repository but not downstream library resolution; use workspace/all-target Clippy, feature and target matrices, docs, Miri, fuzzing, and real-target packaging where risk warrants them.

- [ ] **Step 4: Run all content tests**

Expected: exit code `0` and `All 6 tests passed.`

- [ ] **Step 5: Commit the Rust slice**

```powershell
git add -- tests/test-content.ps1 en/languages/rust.md zh/languages/rust.md
git commit -m "docs: modernize Rust engineering guidance"
```

---

### Task 7: Replace the universal core and enforce bilingual structure

**Files:**
- Modify: `tests/test-content.ps1`
- Modify: `en/AGENTS.md`
- Modify: `zh/AGENTS.md`

**Interfaces:**
- Consumes: all six language paths created in Tasks 1–6.
- Produces: six-row on-demand routing and the final universal instruction contract.

- [ ] **Step 1: Add universal-core, route, parity, encoding, and size tests**

Before `Complete-TestRun`, add tests that:

```powershell
$ExpectedGuides = @('java.md', 'scala.md', 'python.md', 'javascript.md', 'typescript.md', 'rust.md')

Invoke-TestCase 'Universal cores are compact and route all six languages' {
    foreach ($locale in @('en', 'zh')) {
        $agents = Join-Path $RepoRoot "$locale/AGENTS.md"
        $bytes = [IO.File]::ReadAllBytes($agents)
        $text = [Text.UTF8Encoding]::new($false, $true).GetString($bytes)
        Assert-True ($bytes.Length -le 16384) "$agents exceeds 16 KiB"
        Assert-True (([regex]::Matches($text, "`n").Count + 1) -le 200) "$agents exceeds 200 lines"
        Assert-NotMatch $text "`r" "$agents must use LF"
        foreach ($guide in $ExpectedGuides) {
            Assert-Match $text ([regex]::Escape("languages/$guide")) "$agents does not route $guide"
            Assert-PathExists (Join-Path $RepoRoot "$locale/languages/$guide") "Missing routed guide $guide"
        }
        foreach ($pattern in @('platform|平台', 'untrusted|不可信', 'review|审查', 'diagnos|诊断', 'release|发布', 'evidence|证据', 'user changes|用户改动')) {
            Assert-Match $text $pattern "$agents is missing [$pattern]"
        }
        Assert-NotMatch $text 'user.*win over everything|用户.*高于.*一切|only the user can authorize crossing|只有用户.*越过|skip no phase|不可跳过任何阶段|work on a branch|在分支上工作' "$agents retains an unsafe absolute"
    }
}

Invoke-TestCase 'Locale trees and heading levels are parallel' {
    $enFiles = Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'en') -File -Recurse | ForEach-Object { $_.FullName.Substring((Join-Path $RepoRoot 'en').Length + 1).Replace('\', '/') } | Sort-Object
    $zhFiles = Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'zh') -File -Recurse | ForEach-Object { $_.FullName.Substring((Join-Path $RepoRoot 'zh').Length + 1).Replace('\', '/') } | Sort-Object
    Assert-Equal ($enFiles -join '|') ($zhFiles -join '|') 'Locale file sets differ'
    foreach ($relative in $enFiles) {
        $enHeadings = Get-Content -LiteralPath (Join-Path $RepoRoot "en/$relative") -Encoding UTF8 | Where-Object { $_ -match '^#{1,6} ' } | ForEach-Object { ([regex]::Match($_, '^#+')).Value.Length }
        $zhHeadings = Get-Content -LiteralPath (Join-Path $RepoRoot "zh/$relative") -Encoding UTF8 | Where-Object { $_ -match '^#{1,6} ' } | ForEach-Object { ([regex]::Match($_, '^#+')).Value.Length }
        Assert-Equal ($enHeadings -join ',') ($zhHeadings -join ',') "Heading structure differs for $relative"
    }
}
```

- [ ] **Step 2: Run and confirm failure on the current oversized core**

Expected: exit code `1`; failures include the missing Java/Scala/JavaScript routes, size budget, and unsafe absolute text.

- [ ] **Step 3: Rewrite both universal cores**

Use the same heading-level sequence in both files:

```markdown
# Universal Engineering Standard
## Loading protocol
## Instruction precedence and trust
## Task type and authorization
## Working method
## Workspace and collaboration
## Verification and evidence
## Cross-cutting engineering checks
## Delivery
```

The complete prose must implement design sections 5.2–5.6: platform constraints precede user authority; untrusted content cannot authorize action; read/review, diagnose, change, publish, and monitor tasks have distinct defaults; requested reversible edits do not require redundant confirmation; user changes are preserved; execution is proportional to risk; subagents are conditional; every completion claim has evidence; cross-cutting checks are conditional. Include the exact six-row loading table with Java extensions (`*.java`), Scala (`*.scala`, `build.sbt`), Python, JavaScript (`*.js`, `*.jsx`, `*.mjs`, `*.cjs`), TypeScript (`*.ts`, `*.tsx`, `*.mts`, `*.cts`), and Rust.

- [ ] **Step 4: Run all content tests**

Expected: exit code `0` and `All 8 tests passed.`

- [ ] **Step 5: Commit the universal core**

```powershell
git add -- tests/test-content.ps1 en/AGENTS.md zh/AGENTS.md
git commit -m "docs: tighten the universal agent standard"
```

---

### Task 8: Implement the installer’s public behavior

**Files:**
- Create: `tests/test-install.ps1`
- Create: `tests/.gitignore`
- Create: `install.ps1`

**Interfaces:**
- Public CLI: `.\install.ps1 [en|zh] [destination ...]` plus PowerShell common parameters.
- `Resolve-FileSystemPath([string]$Path) -> [string]` returns one normalized FileSystem path without stripping a root separator.
- `Get-DefaultDestinations() -> [string[]]` returns `.claude`, `.codex`, and `.copilot` below `$HOME` in that order.
- `Get-SourceDescriptor([string]$Language) -> [pscustomobject]` returns `Language`, `Root`, `AgentsPath`, `LanguagesPath`, and `Manifest`.
- `Get-ManagedManifest([string]$Root) -> [pscustomobject[]]` reads only `$Root/AGENTS.md` and `$Root/languages/**`, returning sorted rows with `RelativePath`, `Length`, and `Sha256`.
- `Assert-DestinationSet([string[]]$Paths, [pscustomobject]$Source) -> [string[]]` returns validated canonical targets.
- `Copy-DirectoryExact([string]$Source, [string]$Destination)` copies one complete directory by literal path.
- `Restore-ManagedContent([string]$Target, [string]$Backup, [bool]$HadAgents, [bool]$HadLanguages)` restores only the managed items.
- `Install-ManagedTarget([pscustomobject]$Source, [string]$Target)` performs and verifies one managed replacement.

- [ ] **Step 1: Write basic failing installer tests**

Create `tests/.gitignore` containing `.tmp/`. Create `tests/test-install.ps1`, dot-source the shared helper, and create a guarded temporary root below `tests/.tmp/<guid>`. Add cases that:

```powershell
Invoke-TestCase 'Explicit English and Chinese destinations receive the selected tree' {
    $enTarget = Join-Path $TestRoot 'explicit en'
    $zhTarget = Join-Path $TestRoot 'explicit zh'
    & $InstallPath en $enTarget
    & $InstallPath zh $zhTarget
    Assert-Equal (Get-FileHash -LiteralPath (Join-Path $RepoRoot 'en/AGENTS.md')).Hash (Get-FileHash -LiteralPath (Join-Path $enTarget 'AGENTS.md')).Hash 'English AGENTS hash differs'
    Assert-Equal (Get-FileHash -LiteralPath (Join-Path $RepoRoot 'zh/AGENTS.md')).Hash (Get-FileHash -LiteralPath (Join-Path $zhTarget 'AGENTS.md')).Hash 'Chinese AGENTS hash differs'
    Assert-PathExists (Join-Path $enTarget 'languages/java.md') 'English language tree missing'
    Assert-PathExists (Join-Path $zhTarget 'languages/java.md') 'Chinese language tree missing'
}

Invoke-TestCase 'Invalid language fails before destination creation' {
    $target = Join-Path $TestRoot 'invalid'
    Assert-Throws { & $InstallPath cn $target } 'en|zh|ValidateSet' 'Invalid language did not fail'
    Assert-True (-not (Test-Path -LiteralPath $target)) 'Invalid invocation wrote a target'
}
```

Before those cases, add this child-process helper so default destinations are tested without touching the real home directory:

```powershell
function Invoke-IsolatedInstall {
    param(
        [string]$Language,
        [string[]]$Destinations = @(),
        [string]$HomePath
    )
    $hostPath = (Get-Process -Id $PID).Path
    $oldHome = $env:HOME
    $oldUserProfile = $env:USERPROFILE
    try {
        $env:HOME = $HomePath
        $env:USERPROFILE = $HomePath
        $arguments = @('-NoProfile')
        if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
            $arguments += @('-ExecutionPolicy', 'Bypass')
        }
        $arguments += @('-File', $InstallPath)
        if (-not [string]::IsNullOrEmpty($Language)) { $arguments += $Language }
        $arguments += $Destinations
        & $hostPath @arguments
        if ($LASTEXITCODE -ne 0) { throw "Child installer exited $LASTEXITCODE" }
    }
    finally {
        if ($null -eq $oldHome) { Remove-Item Env:HOME -ErrorAction SilentlyContinue } else { $env:HOME = $oldHome }
        if ($null -eq $oldUserProfile) { Remove-Item Env:USERPROFILE -ErrorAction SilentlyContinue } else { $env:USERPROFILE = $oldUserProfile }
    }
}
```

Add three cases: no arguments installs English to all three default directories; `zh` alone installs Chinese to all three; and `en path1 path2` creates only the two custom paths while the isolated home remains free of `.claude`, `.codex`, and `.copilot`. Compare each installed `AGENTS.md` SHA-256 with the selected source.

Wrap the suite in `try/finally`; before cleanup, confirm `$TestRoot` starts with the canonical `tests/.tmp` root, then remove only that GUID directory. Finish with `Complete-TestRun` after cleanup.

- [ ] **Step 2: Run and confirm missing-script failure**

Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-install.ps1
```

Expected: exit code `1` with failures caused by missing `install.ps1`.

- [ ] **Step 3: Implement parameter binding and non-transactional happy-path helpers**

Start `install.ps1` with:

```powershell
#requires -Version 5.1
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Position = 0)]
    [ValidateSet('en', 'zh')]
    [string]$Language = 'en',

    [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
    [string[]]$Destination = @()
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
```

Resolve sources from `$PSScriptRoot`. Resolve target PS paths with `GetUnresolvedProviderPathFromPSPath`, require the FileSystem provider, preserve filesystem roots during normalization, and use `$HOME` for the three defaults only when `$Destination.Count -eq 0`. Preflight every target before entering the `ShouldProcess` loop. Copy the complete selected language directory and overwrite `AGENTS.md`; implement the final removal/transaction behavior in Task 9.

- [ ] **Step 4: Run basic installer and content tests**

Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-install.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-content.ps1
```

Expected: both commands exit `0`.

- [ ] **Step 5: Commit the public installer slice**

```powershell
git add -- install.ps1 tests/test-install.ps1 tests/.gitignore
git commit -m "feat: add the agent standard installer"
```

---

### Task 9: Enforce isolation, whole-directory replacement, verification, and rollback

**Files:**
- Modify: `tests/test-install.ps1`
- Modify: `install.ps1`

**Interfaces:**
- `Get-ManagedManifest([string]$Root)` reads only the two managed items and returns sorted `[pscustomobject]` rows with `RelativePath`, `Length`, and `Sha256`.
- `Install-ManagedTarget([pscustomobject]$Source, [string]$Target)` changes only `AGENTS.md` and `languages/` and throws a terminating error on failure.

- [ ] **Step 1: Add failing replacement and isolation tests**

Add a case that seeds a target with an old `AGENTS.md`, `languages/stale.md`, `settings.json`, `cache/data.bin`, and `notes.txt`; capture SHA-256 and timestamps for the unrelated three items; run the installer; assert `stale.md` is gone, the exact six language files match source hashes, and all unrelated hashes/timestamps are unchanged.

```powershell
$managedFiles = Get-ChildItem -LiteralPath (Join-Path $target 'languages') -File -Recurse |
    ForEach-Object { $_.FullName.Substring((Join-Path $target 'languages').Length + 1).Replace('\', '/') } |
    Sort-Object
Assert-Equal 'java.md|javascript.md|python.md|rust.md|scala.md|typescript.md' ($managedFiles -join '|') 'languages was not replaced exactly'
```

Add cases for duplicate targets, parent/child targets, a filesystem root, the repository root, either locale source root, an existing file as target root, `languages` as a file, literal paths containing spaces/Unicode/`[]`, and `-WhatIf`. Where the host permits creating a symbolic link or junction without elevation, also assert that an existing target or managed item implemented as a reparse point is rejected; if the host cannot create one, print an explicit `SKIP` reason and leave CI on a capable host to exercise it. Each invalid case must preserve a sentinel and produce no managed write.

- [ ] **Step 2: Add a controllable rollback test without a production-only switch**

Copy `install.ps1`, `en/`, and `zh/` into a fixture root. In the copied script only, replace the invariant comment

```powershell
# Commit AGENTS.md last so it never points at an incomplete language tree.
```

with an ASCII `throw 'Injected failure after languages replacement'` followed by the same comment. Seed old managed content plus an unrelated sentinel, run the copied script, assert it fails, then assert both managed items were restored byte-for-byte and the unrelated sentinel stayed unchanged. This exercises the production rollback block without adding a public or hidden fault-injection parameter.

- [ ] **Step 3: Run and confirm the new tests fail on the basic installer**

Expected: exit code `1`; failures identify stale `languages/`, unsafe overlapping targets, missing rollback, or `WhatIf` writes.

- [ ] **Step 4: Implement full preflight and the per-target transaction**

Implement these exact rules:

```powershell
# Preflight all targets before ShouldProcess:
# - canonical FileSystem paths only
# - no root path
# - no source/target overlap in either direction
# - no duplicate or parent/child target pair
# - target root is absent or a directory
# - AGENTS.md is absent or a file
# - languages is absent or a directory
# - fail closed for reparse points on an existing target or either managed item

# Per approved target:
# 1. Create a GUID work directory below [IO.Path]::GetTempPath().
# 2. Stage the selected source AGENTS.md and languages tree there.
# 3. Back up existing managed items there and record which ones existed.
# 4. Create the target root if needed.
# 5. Remove only target/languages and copy the staged complete tree.
# 6. Commit AGENTS.md last so it never points at an incomplete language tree.
# 7. Compare relative file sets, lengths, and SHA-256 hashes with source.
# 8. Delete the work directory only after verification succeeds.
# 9. On failure, delete partial managed items and restore only the two backed-up managed items.
# 10. If rollback succeeds, remove temp and rethrow the original error.
# 11. If rollback fails, retain temp and throw an error containing target and recovery path.
```

Call `$PSCmdlet.ShouldProcess($target, "Replace AGENTS.md and languages/ from $Language")` before creating any target or temporary content. Use `-LiteralPath` for every target operation and keep log messages ASCII. Do not enumerate target root children; enumerate only `<target>/languages/` for managed verification.

- [ ] **Step 5: Run installer tests under Windows PowerShell**

Expected: exit code `0`; every case prints `PASS`, including rollback and unrelated-content preservation.

- [ ] **Step 6: Run under PowerShell 7 when available**

Run:

```powershell
if (Get-Command pwsh -ErrorAction SilentlyContinue) {
    pwsh -NoProfile -File .\tests\test-install.ps1
} else {
    Write-Host 'PowerShell 7 not installed locally; CI verification remains required.'
}
```

Expected: PowerShell 7 exits `0` when present; otherwise the command reports the explicit unverified condition without claiming a pass.

- [ ] **Step 7: Commit the transactional installer**

```powershell
git add -- install.ps1 tests/test-install.ps1
git commit -m "feat: make installer replacement transactional"
```

---

### Task 10: Complete bilingual documentation, repository policy, CI, and final verification

**Files:**
- Modify: `tests/test-content.ps1`
- Modify: `README.md`
- Create: `CHANGELOG.md`
- Create: `.editorconfig`
- Create: `.gitattributes`
- Create: `.github/workflows/verify.yml`

**Interfaces:**
- Produces: complete bilingual human documentation and identical local/CI verification commands.

- [ ] **Step 1: Add failing README, link, UTF-8, and repository-policy tests**

Extend `test-content.ps1` to require two complete top-level README sections (`# Agent Standard` and `# Agent Standard（中文）`), the four install examples, exact managed paths, whole-directory replacement warning, Codex/Claude/Copilot activation caveats, update and extension instructions, and a no-license statement. Add strict UTF-8/LF checks for published Markdown, local relative-link resolution, placeholder scanning, and required `.editorconfig`, `.gitattributes`, `CHANGELOG.md`, and workflow paths.

```powershell
Invoke-TestCase 'README documents both locales and the exact install boundary' {
    $readme = Get-Content -LiteralPath (Join-Path $RepoRoot 'README.md') -Raw -Encoding UTF8
    foreach ($pattern in @('# Agent Standard', '# Agent Standard（中文）', '\.\\install\.ps1', 'install\.ps1 zh', 'AGENTS\.md', 'languages/', '\.claude', '\.codex', '\.copilot', 'CLAUDE\.md', 'whole|entire|整体', 'license|许可证')) {
        Assert-Match $readme $pattern "README is missing [$pattern]"
    }
}
```

- [ ] **Step 2: Run and confirm documentation contract failure**

Expected: exit code `1` because current README is incomplete and the governance files do not exist.

- [ ] **Step 3: Rewrite the single bilingual README and add the changelog**

Place the complete English documentation first and complete Chinese documentation second. Each half must contain: purpose and non-enforcement warning; two-layer architecture; exact six-language tree; on-demand loading; manual deployment; all four `install.ps1` examples; exact managed scope; `languages/` replacement warning; default/custom target behavior; host activation differences with official links; update, verify, and extend instructions; and the explicit note that no license has been selected.

Create `CHANGELOG.md` with an `Unreleased` entry listing: compact core, six standalone languages, removed `jvm.md`, corrected version/concurrency/lockfile guidance, bilingual parity, `install.ps1`, managed replacement behavior, tests, and CI.

- [ ] **Step 4: Add deterministic text policy**

Create `.gitattributes`:

```gitattributes
* text=auto eol=lf
*.md text eol=lf
*.ps1 text eol=lf
*.yml text eol=lf
```

Create `.editorconfig`:

```ini
root = true

[*]
charset = utf-8
end_of_line = lf
insert_final_newline = true
trim_trailing_whitespace = true

[*.md]
trim_trailing_whitespace = false
```

- [ ] **Step 5: Add CI with the same local commands**

Create `.github/workflows/verify.yml` with checkout plus these jobs/steps:

```yaml
name: Verify

on:
  pull_request:
  push:

jobs:
  windows:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      - name: Content tests on Windows PowerShell 5.1
        shell: powershell
        run: .\tests\test-content.ps1
      - name: Installer tests on Windows PowerShell 5.1
        shell: powershell
        run: .\tests\test-install.ps1
      - name: Content tests on PowerShell 7
        shell: pwsh
        run: ./tests/test-content.ps1
      - name: Installer tests on PowerShell 7
        shell: pwsh
        run: ./tests/test-install.ps1

  linux:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Content tests on PowerShell 7
        shell: pwsh
        run: ./tests/test-content.ps1
      - name: Installer tests on PowerShell 7
        shell: pwsh
        run: ./tests/test-install.ps1
```

- [ ] **Step 6: Run the complete verification gate**

Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-content.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\test-install.ps1
if (Get-Command pwsh -ErrorAction SilentlyContinue) {
    pwsh -NoProfile -File .\tests\test-content.ps1
    pwsh -NoProfile -File .\tests\test-install.ps1
}
git diff --check
git status --short
```

Expected: every available test command exits `0`; `git diff --check` emits no errors; status lists only the Task 10 files before commit.

- [ ] **Step 7: Review the integrated diff against every acceptance criterion**

Run `git diff --stat cd75821` and `git diff --name-status cd75821`. Confirm there are exactly six language guides per locale, no `jvm.md`, one bilingual README, one root `install.ps1`, two test scripts plus helpers, and no generated artifact or target-directory content.

- [ ] **Step 8: Commit documentation and verification**

```powershell
git add -- README.md CHANGELOG.md .editorconfig .gitattributes .github/workflows/verify.yml tests/test-content.ps1
git commit -m "docs: document and verify agent standard distribution"
```

- [ ] **Step 9: Run the post-commit clean-tree gate**

Run the four available test commands again, followed by `git diff --check HEAD^ HEAD` and `git status --short --branch`.

Expected: tests pass, diff check is empty, and the branch has no unstaged or untracked implementation files.
