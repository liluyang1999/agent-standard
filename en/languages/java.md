# Java — Language Layer (load on demand)

Use this guide only when the task touches Java. It extends the universal `AGENTS.md`; platform,
user, repository, and closer-scoped instructions still take precedence.

## Toolchain & platform

- Existing work follows the repository's source/target compatibility and its deployment vendor's
  supported JDK line. Do not raise that floor as incidental cleanup.
- For greenfield work, baseline on a JDK line that is currently supported by the deployment
  platform and its vendor's official support policy. Pin the distribution and the exact
  development/CI version instead of relying on whichever `java` happens to be on `PATH`.
- Use the committed Gradle or Maven wrapper, and keep the build tool's standard source/test layout
  with an intentional package hierarchy per module. Configure a toolchain and use `--release` (or
  the build-tool equivalent) so compiler APIs and emitted bytecode share one explicit target.
- Preview and incubating features are opt-in compatibility decisions. Enable them only when the
  project accepts their compile, test, runtime, and migration requirements, apply the opt-in
  consistently across compile, test, and run, and never present a non-final API as a baseline
  requirement.

## Types & data model

- Model transparent immutable data as records and closed domains as sealed hierarchies handled by
  exhaustive pattern matching, within the source level the repository has configured; where that
  level restricts a construct, use the closest disciplined equivalent rather than weakening the
  model.
- Use `Optional` primarily for public return values that are legitimately absent. Do not put it
  mechanically into fields, parameters, persistence entities, or serialization models; normalize
  nullable interoperability values at a boundary.
- Make mutability explicit. Return immutable snapshots with `List.copyOf`, `Set.copyOf`, or a real
  defensive copy rather than an unmodifiable view over a mutable backing collection.
- Apply nullness annotations consistently and run a checker that understands them; annotations
  alone do not enforce a contract. Keep `equals`, `hashCode`, and ordering semantics aligned.

## Boundaries, errors & resources

- Validate and normalize network, file, environment, database, and deserialization input at its
  trust boundary. Do not use native Java serialization for untrusted data.
- Throw exceptions that preserve domain meaning and the original cause. Use checked exceptions
  only when callers can reasonably recover; use unchecked exceptions for violated contracts or
  unrecoverable failures, not to hide expected outcomes.
- Close every owned resource with try-with-resources. Document ownership when a method accepts or
  returns a stream, channel, executor, or other closeable value.
- Use `java.time` types with an explicit zone or offset for temporal logic. Avoid ambient default
  time zones and inject a `Clock` when behavior depends on time.

## Concurrency

- Choose concurrency from measured workload characteristics. Shared mutable state needs a clear
  synchronization and lifecycle policy; prefer ownership transfer, immutable messages, or
  concurrency-safe components over ad hoc locking.
- Virtual threads suit large numbers of blocking I/O-bound tasks when the platform and libraries
  in use support them. They do not make CPU-bound work faster and should not be pooled as scarce
  resources; minimize long blocking and lock contention, and verify pinning and blocking behavior
  with the diagnostics of the toolchain actually in use rather than carrying remembered rules
  between releases.
- Propagate `InterruptedException` when the contract permits. Otherwise restore the interrupt flag
  with `Thread.currentThread().interrupt()` before returning or translating the failure.

## Testing & verification

- Reuse the repository's established JUnit (or equivalent) test and assertion stack. Test public
  behavior, value semantics, boundary validation, cancellation, and concurrency invariants;
  mock only owned boundaries where a real component would be unsuitable.
- Keep unit tests deterministic. Use controlled integration tests for databases, networks, clocks,
  serialization compatibility, and real concurrency behavior when those contracts matter.
- Run the committed wrapper commands locally and in CI, such as `./gradlew test check` or
  `./mvnw verify`. Include formatting, compiler warnings, nullness/static analysis, tests, and the
  production packaging path that applies to the repository.

## Dependencies, build & publishing

- Keep Gradle or Maven conventions already in use. Centralize versions with the ecosystem's
  supported catalog, platform, or BOM mechanism; do not assume every build tool has the same
  lockfile model.
- Commit wrappers and the repository-appropriate dependency verification or resolved state. Check
  licenses, provenance, known vulnerabilities, and transitive weight before adding a dependency.
- Produce reproducible artifacts per publishable module. Test the actual runtime image, container,
  modular image, native image, or JAR on the JDK and operating-system matrix it supports.
- Publish only with explicit authorization. Before publishing a library, verify its public API and
  compatibility policy, generated documentation, sources, metadata, signatures, and consumer
  smoke test.

## Common pitfalls

- Raising the JDK floor or enabling preview features during an unrelated change.
- Treating every nullable value as `Optional`, or exposing a mutable collection through a view.
- Swallowing causes or interrupts; leaking resources, executors, or thread-local state.
- Assuming virtual threads improve CPU throughput or make blocking inside locks harmless.
- Breaking `equals`/`hashCode`, relying on default zones, or accepting unsafe serialization input.
- Using streams where a loop is clearer, or introducing hidden autoboxing on a measured hot path.
