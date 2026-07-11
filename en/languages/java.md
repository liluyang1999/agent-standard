# Java — Language Layer (load on demand)

Use this guide only when the task touches Java. It extends the universal `AGENTS.md`; platform,
user, repository, and closer-scoped instructions still take precedence.

## Version & toolchain

- Existing work follows the repository's source/target compatibility and its deployment vendor's
  supported JDK line. Do not raise that floor as incidental cleanup.
- For greenfield production work, baseline on the newest LTS line the deployment platform
  supports — JDK 25 as of 2026-07, with JDK 26 a short-term release. Pin the distribution and
  exact development/CI version instead of relying on whichever `java` happens to be on `PATH`.
- Use the committed Gradle or Maven wrapper. Configure a toolchain and use `--release` (or the
  build-tool equivalent) so compiler APIs and emitted bytecode share one explicit target.
- Preview features are opt-in compatibility decisions. Enable them only when the project accepts
  their compile, test, runtime, and migration requirements.

## Types & data model

- Prefer records for transparent immutable data and sealed types with exhaustive pattern-matching
  `switch` for closed domains; all are final features from JDK 21, so on the current LTS baseline
  only a repository configured to a lower source level needs to restrict them.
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
- Virtual threads are useful for large numbers of blocking I/O tasks when the selected JDK and
  libraries support them. They do not make CPU-bound work faster, and they should not be pooled as
  scarce resources. Pinning behavior is JDK-version-dependent: on JDK 24 and newer, blocking in a
  `synchronized` monitor no longer pins a virtual thread, while native or foreign-function calls
  can still do so. Use diagnostics appropriate to the selected JDK, and minimize long blocking and
  lock contention rather than preserving a stale blanket rule.
- Structured concurrency must follow the status of the selected JDK; as of 2026-07 it is still a
  preview API in both the JDK 25 LTS and JDK 26. Treat it as an explicit project opt-in and apply
  `--enable-preview` consistently to compile, test, and run steps; never present it as a baseline
  Java requirement.
- Propagate `InterruptedException` when the contract permits. Otherwise restore the interrupt flag
  with `Thread.currentThread().interrupt()` before returning or translating the failure.

## Testing & verification

- Reuse the repository's supported JUnit Jupiter generation and assertion stack. Test public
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
