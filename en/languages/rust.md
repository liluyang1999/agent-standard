# Rust — Language Layer (load on demand)

Use this guide only when the task touches Rust. It extends the universal `AGENTS.md`; platform,
user, repository, and closer-scoped instructions still take precedence.

## Edition, MSRV & toolchain

- Existing work follows `Cargo.toml` `edition` and `rust-version`, the documented MSRV, and the
  workspace's target/feature policy. Do not migrate an edition or raise MSRV during an unrelated task.
- Rust has no LTS channel; the durable baseline is the edition plus a pinned toolchain. Greenfield
  work baselines on the 2024 edition with a current stable toolchain (1.97 as of 2026-07),
  consistent with the MSRV policy. Dependencies may use other editions because editions
  interoperate; an edition is not itself a deployment-target contract, so validate target behavior
  separately. Pin the development/CI toolchain with the repository's `rust-toolchain.toml` policy
  rather than relying on a moving ambient `stable` when deterministic lint and build output matters.
- Libraries test their declared MSRV and a current supported stable toolchain. Applications test the
  exact toolchain and targets they deploy; consumer compatibility is a separate contract from local CI.
- Keep workspace resolver, profiles, target configuration, and feature policy centralized. Run an
  edition migration through `cargo fix --edition`, review the diff, and test it as an intentional change.

## Ownership, types & unsafe code

- Borrow when ownership is not needed; accept `&str`/`&[T]` and return owned data only when the
  contract transfers it. Do not add `.clone()` merely to silence the borrow checker without checking cost.
- Use newtypes for domain meaning, enums for state, and exhaustive matches. Implement `From` for
  infallible conversions and `TryFrom` for fallible ones; the corresponding `Into`/`TryInto` follows.
- Safe Rust is the default. Keep every necessary `unsafe` block minimal and place a `// SAFETY:`
  comment at the operation that states the caller obligations and invariants the block maintains.
- Encapsulate unsafe implementation behind a safe API whose preconditions are enforceable. FFI code
  defines ownership, lifetime, layout, aliasing, unwind, thread, and error contracts explicitly.
- Use integer operations that name required semantics (`checked_*`, `saturating_*`, or `wrapping_*`)
  rather than depending on profile-specific overflow behavior.

## Errors & boundaries

- Fallible APIs return `Result<T, E>` and propagate with `?` while adding useful operation context.
  Libraries expose stable, structured errors; applications may use a context-oriented error type.
- `panic!` represents a violated invariant or unrecoverable bug, not expected input or control flow.
  Avoid `unwrap()`/`expect()` on production paths unless a nearby proof establishes the invariant.
- Validate untrusted bytes, lengths, indices, paths, encodings, and decoded values before allocation or
  unsafe access. Put explicit limits on recursive, compressed, framed, or attacker-controlled input.
- Do not leak secrets through `Debug`, errors, tracing fields, panic payloads, or serialized diagnostics.
  Preserve source errors without exposing data that the boundary contract classifies as sensitive.
- Acquire resources under RAII ownership and keep drop behavior predictable. Make partial writes,
  retryability, idempotency, and cleanup semantics explicit at external boundaries.

## Concurrency & async

- Use ownership and `Send`/`Sync` as design feedback. Prefer channels or partitioned ownership; when
  sharing state, choose the narrowest lock and never assume a lock makes a compound protocol atomic.
- Follow the repository's async runtime. Runtime-neutral libraries stay executor-neutral unless binding
  is part of their public contract; Tokio is one application choice, not a universal library default.
- Do not hold a synchronous lock across `.await` or block an executor with filesystem/network I/O or
  heavy CPU work. Use the runtime's blocking facility or a bounded worker pool and propagate failure.
- Define bounded concurrency, queue capacity, backpressure, timeout, cancel safety, task ownership, and
  shutdown before spawning work. Dropping a future may cancel it at any await point, so protect
  protocols that cannot tolerate partial progress.
- Join or supervise required tasks. A detached task needs an explicit error channel and lifecycle;
  otherwise failures and resource leaks become invisible.

## Testing & verification

- Keep focused unit tests beside modules, public integration tests in `tests/`, and examples as
  doctests. Add property tests for algebraic/round-trip invariants and benchmarks only for measured paths.
- Run `cargo fmt --check`, then a pinned-toolchain Clippy command such as
  `cargo clippy --workspace --all-targets -- -D warnings`, followed by workspace tests and `cargo doc`.
  Use `--all-features` only when features are designed to compose; otherwise test the supported matrix.
- Test MSRV, stable, relevant features, and deployment targets. Compile-only matrix success is not
  enough for target-specific filesystem, networking, FFI, or packaging behavior.
- Use Miri for applicable unsafe/aliasing checks, sanitizers where supported, and fuzz targets for
  parsers, decoders, protocol state machines, and unsafe boundaries. Record tool limitations.
- Test async cancellation, bounded queues, shutdown, lock ordering, and race-sensitive invariants with
  deterministic coordination rather than arbitrary sleeps.

## Dependencies, build & publishing

- Commit `Cargo.lock` when it is useful to reproduce this repository's CI and builds. For a published
  library, that lock does not constrain a consumer's dependency resolution; `Cargo.toml` ranges and
  MSRV/API policy remain the consumer contract.
- Keep dependencies and default features lean. Audit licenses, advisories, provenance, native build
  scripts, target support, and feature unification with tools such as `cargo audit` or `cargo deny`.
- Document public APIs and check semver/API changes with the repository's established tooling. Test the
  minimally supported dependency/feature combinations the project actually promises.
- Build and test artifacts on their real targets. A `musl` binary, static link, container, WASM module,
  or cross-compiled executable is portable only across the environments its dependencies support.
- Publish only with explicit authorization. Inspect `cargo package`, included files, metadata,
  documentation, feature defaults, MSRV, provenance/signing policy, and a clean consumer build first.

## Common pitfalls

- Raising MSRV, changing edition, or floating the toolchain during a focused task.
- Reflexive cloning, premature trait objects, or `Rc<RefCell<_>>` used to avoid an ownership redesign.
- Unsafe code without a local `// SAFETY:` proof, or an FFI wrapper that cannot enforce its contract.
- Production `unwrap`, hidden panics, unchecked arithmetic, and unbounded attacker-controlled allocation.
- Blocking the executor, holding a lock across `.await`, losing cancel safety, or detaching required tasks.
- Assuming `Cargo.lock` controls downstream consumers or that one static target is universally portable.
