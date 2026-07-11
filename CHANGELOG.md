# Changelog

This file records user-visible changes to Agent Standard. The project does not currently publish
versioned releases; changes remain under `Unreleased` until a release policy is adopted.

## Unreleased

### Changed

- Reworked the universal English and Chinese cores into a compact, task-mode-aware standard with
  explicit platform-rule precedence, authorization boundaries, untrusted-content handling,
  evidence requirements, and preservation of user changes.
- Replaced the former four-guide layout with six standalone, bilingual language guides for Java,
  Scala, Python, JavaScript, TypeScript, and Rust.
- Removed `jvm.md`; Java and Scala now have independent guidance and dispatch rules.
- Corrected time-sensitive and over-broad language claims, including Java preview structured
  concurrency, Node release-policy assumptions, Python free-threading and version-gated asyncio
  APIs, Rust `Cargo.lock` policy, and Scala 2.13/3 syntax, build, compatibility, and
  cross-publishing semantics.
- Enforced parallel English/Chinese file sets and heading structures so the bilingual distribution
  remains reviewable rather than drifting into summary translations.

### Added

- Added root `install.ps1` support for default English deployment, explicit English or Chinese
  selection, multiple custom destinations, `-WhatIf`, full preflight, verified per-target staging,
  and managed-content rollback.
- Defined the exact installer boundary: overwrite `AGENTS.md`, perform an entire-tree replacement
  of `languages/`, and leave every other destination child untouched.
- Added path-alias, symbolic-link, nested reparse-point, hard-link, rollback, invalid-target,
  literal-path, and child-process `-WhatIf` tests.
- Added strict UTF-8/LF content contracts and CI coverage for Windows PowerShell 5.1 plus
  PowerShell 7 on Windows and Linux.
