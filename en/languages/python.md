# Python — Language Layer (load on demand)

Use this guide only when the task touches Python. It extends the universal `AGENTS.md`; platform,
user, repository, and closer-scoped instructions still take precedence.

## Version & toolchain

- Existing work follows `requires-python`, classifiers, CI, and the documented deployment support
  matrix. Do not raise the minimum Python version during an unrelated change while that version is
  still part of the repository contract.
- CPython has no LTS channel; each minor line gets about five years of support, so the newest
  stable line is the greenfield baseline — 3.14 as of 2026-07. Pin the exact local/CI version.
  Libraries test both their declared minimum and the latest supported version; applications test
  every version they actually deploy.
- Reuse the repository's environment and project manager (uv, Poetry, PDM, pip-tools, or another
  established choice) and its lock/resolution files. Work in an isolated environment, never the
  system interpreter environment.
- For new packages, centralize build metadata and tool configuration in `pyproject.toml`. Keep an
  existing valid backend or programmatic setup hook when required; do not run legacy
  `python setup.py ...` commands as the build interface.

## Layout, types & data

- Choose layout from the deliverable: a `src/` layout is useful for installable distributions, but
  it is not mandatory for a single-file tool or every application. Tests should import the same
  package shape users execute.
- Keep modules cohesive and avoid import-time I/O, registration, environment reads, and other hidden
  side effects. Break import cycles by correcting ownership rather than adding local imports blindly.
- Annotate public interfaces and important internal boundaries. New code can use a strict checker;
  existing code adopts a scoped baseline. Isolate `Any` and untyped dependencies instead of letting
  them erase checks through the core.
- Type to the real contract: `Sequence`/`Mapping` for read-only capabilities, concrete mutable types
  when mutation is required, `Protocol` for structural behavior, and dataclasses/`TypedDict` for
  records. Use precise unions and narrow them explicitly.
- Prefer immutable value objects when they fit (`@dataclass(frozen=True, slots=True)`), but do not
  force immutability onto entities whose identity and lifecycle are intentionally mutable.

## Boundaries, errors & resources

- Validate and normalize network, environment, file, database, user, and decoded input at the trust
  boundary. Use explicit checks or an established validation library; do not add a dependency solely
  to validate a trivial shape.
- Raise specific exceptions with actionable messages. Preserve causes with `raise ... from err`, and
  keep package exception hierarchies small enough for callers to handle intentionally.
- Use narrow, idiomatic EAFP when it makes the happy path clearer; do not use broad exceptions to hide
  ordinary branching, programmer errors, or hot-path control flow. Never use a bare `except:`.
- Own resources with context managers (`with`/`async with`) or an `ExitStack`. State ownership when a
  function accepts or returns a stream, session, iterator, executor, or other closeable object.
- Use `logging` for diagnostics and observability; `print` remains appropriate for intentional CLI
  output. Never log secrets, tokens, or unbounded sensitive payloads.

## Concurrency

- When the declared minimum is Python 3.11 or newer, use structured lifetimes such as
  `asyncio.TaskGroup`, explicit `asyncio.timeout`, and clear shutdown rules; handle an
  `ExceptionGroup` without silently discarding sibling failures. If older supported versions
  remain, use the repository's compatible lifecycle and timeout pattern or a vetted backport, and
  do not import 3.11-only APIs unguarded. In every version, propagate cancellation and clean up in
  `finally`.
- Do not block the event loop with synchronous I/O or CPU work. Move unavoidable blocking calls to a
  suitable executor and bound both concurrency and queue growth.
- On standard GIL-enabled CPython builds, processes are usually the default for parallel CPU-bound
  Python code; threads remain useful for blocking I/O and native work that releases the GIL.
- A free-threaded CPython build can run Python threads in parallel and is officially supported
  from 3.14, but it remains a separate, non-default deployment choice. Verify extension/dependency
  compatibility, thread safety, memory cost, and benchmarked benefit before relying on it.
- Treat executors, processes, tasks, and background threads as owned resources with explicit startup,
  cancellation, join, and failure-reporting behavior.

## Testing & verification

- Reuse the repository's pytest/unittest stack. Keep tests focused on behavior; use fixtures for
  lifecycle, parametrization for meaningful cases, and property-based tests where generated inputs
  expose invariants more effectively.
- Prefer small fakes at owned boundaries over deep patch chains. Keep real integration tests for
  database drivers, serialization, filesystem behavior, async cancellation, packaging, and native
  extensions when those contracts matter.
- Make time, randomness, locale, environment, and concurrency controllable. Test timeout, cancel,
  cleanup, and partial-failure behavior, not only successful return values.
- Run repository commands for format/lint, type checking, tests, build, and supported-version matrix.
  Keep the same commands in CI and fail on new warnings within the agreed baseline.

## Dependencies, build & publishing

- Applications commit the ecosystem-appropriate lock/resolution state and reconstruct an environment
  from it on the target. Do not copy a virtual environment as a generally portable artifact because
  it commonly embeds interpreter and absolute paths.
- Libraries express intentional compatible ranges for consumers while locking or constraining the
  repository's own CI as appropriate. Test the lower bound when it is promised, plus a current
  resolution that detects dependency drift.
- Build through PEP 517 using the backend the project needs. Inspect both sdist and wheel, install them
  into a clean environment, and include `py.typed` when a typed library promises inline types.
- Native extensions test the supported interpreter/ABI and operating-system matrix and produce the
  necessary wheels; a local source build is not evidence that release artifacts are portable.
- Publish only with explicit authorization. Verify metadata, file lists, licenses, signatures or
  provenance policy, and a clean consumer installation before upload.

## Common pitfalls

- Raising `requires-python`, replacing the project manager, or enabling strict checks across the
  repository during a focused task.
- Mutable default arguments, late-bound loop closures, import-time side effects, and circular imports.
- Confusing `is` with equality, swallowing tracebacks, catching `Exception` too broadly, or logging secrets.
- Blocking the event loop, losing cancellation, leaking tasks/executors, or leaving queues unbounded.
- Assuming either GIL-enabled or free-threaded behavior without checking the deployed interpreter.
- Shipping an untested sdist/wheel or copying a virtual environment between machines.
