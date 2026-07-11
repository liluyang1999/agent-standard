# Scala — Language Layer (load on demand)

Use this guide only when the task touches Scala. It extends the universal `AGENTS.md`; platform,
user, repository, and closer-scoped instructions still take precedence.

## Version & toolchain

- Existing work follows the repository's Scala, JDK, and binary-compatibility policy. Do not turn a
  focused change into a Scala 2.13-to-Scala 3 migration or raise the JDK floor without authorization.
- For greenfield work, baseline on the newest available LTS line — 3.3 as of 2026-07, with the
  3.9 LTS successor in release candidates and requiring JDK 17+. Applications may adopt the newer
  Scala Next line for its features; publishing libraries should prefer the LTS line whose longer
  compatibility window fits the release policy, and plan the LTS transition as deliberate work.
- Reuse the committed sbt, Mill, Scala CLI, or Gradle entry point and its version declarations.
  Pin a supported JDK/toolchain in development and CI so local and automated builds resolve alike.
- Establish a warning baseline and make new warnings fail the applicable gate. On Scala 3, options
  such as explicit nulls and `-Wsafe-init` have adoption costs; introduce them deliberately and
  incrementally.

## Types, data & effects

- Prefer `val`, immutable collections, case classes, and sealed algebraic data types. In Scala 3,
  an enum can express a closed sum type; in Scala 2.13, use an equivalent sealed hierarchy. Make
  pattern matches exhaustive and avoid partial functions unless partiality is the explicit contract.
- Model ordinary absence and expected domain failure with `Option` and `Either` (or the established
  typed error channel). Reserve exceptions for defects, infrastructure failures, and Java interop
  boundaries where exception semantics are part of the dependency contract.
- In Scala 3, keep `given`/`using`, extensions, opaque types, and operators discoverable. In Scala
  2.13, apply the same rule to established implicit, value-class, and extension-method patterns.
  Type-class machinery should remove repetition or encode a law, not hide control flow in a search
  graph.
- In functional code, an effect such as `F[A]` may be the core's honest description of work. Keep
  interpretation and unsafe execution at application boundaries; do not adopt cats-effect or ZIO
  merely to wrap otherwise simple synchronous code.

## Boundaries, errors & resources

- Validate and normalize network, configuration, persistence, and decoded input at its trust
  boundary. Treat Java platform types as nullable unless an enforced contract proves otherwise.
- Preserve error context when translating Java exceptions or third-party failures. Do not catch
  `Throwable`; fatal JVM errors, interruption, and cancellation need their established semantics.
- Use `scala.util.Using` for closeable synchronous resources, cats-effect `Resource` for an effect
  lifecycle, or ZIO `Scope` for scoped acquisition. State ownership when returning a lazy stream or
  resource whose evaluation outlives the creating method.
- Use explicit time zones, monotonic durations for elapsed time, and an injectable clock or test
  scheduler for behavior that depends on time.

## Concurrency

- An execution context is a resource and policy. Do not block the global `Future` execution context;
  isolate unavoidable blocking calls on a bounded, lifecycle-managed executor and propagate failure.
- With cats-effect or ZIO, follow the runtime's fiber, cancellation, bracket, supervision, and
  structured-lifecycle model. Do not hide blocking work inside `map` or hold a lock across an async
  boundary.
- Bound parallel traversals and queues. Define timeout, cancellation, shutdown, and partial-result
  behavior before introducing concurrency; make tests exercise those contracts.
- Java virtual threads are not a universal Scala concurrency baseline. Adopt them only through an
  integration whose libraries, runtime model, and deployment JDK have been verified together.

## Testing & verification

- Reuse the repository's munit or ScalaTest stack. Test laws and transformations with ScalaCheck
  where generated examples find cases more effectively than a fixed table.
- Use the effect library's deterministic test runtime or scheduler for fibers and time. Keep a small
  number of real integration tests for Java interoperability, serialization, databases, and runtime
  cancellation behavior.
- Run the committed build entry point locally and in CI: for example `sbt test`, `mill __.test`, or
  the repository's Scala CLI/Gradle command. Include scalafmt, configured scalafix rules, compiler
  warnings, tests, documentation, and the real packaging path.

## Dependencies, build & publishing

- Use the existing dependency/version mechanism for the selected build tool. A Maven BOM can be
  useful through interop, but it is not a universal Scala dependency or locking model.
- Keep cross-built dependencies on compatible Scala binary lines. Record the repository-appropriate
  resolved state so development and CI are repeatable, while published version ranges remain an
  intentional consumer contract.
- Applications may ship a classpath, native package, container, or assembled JAR according to their
  deployment model; a fat JAR is not a library format or a universal application requirement.
- Before an explicitly authorized library release, run binary/API compatibility checks such as MiMa
  or the established version-policy tool, generate scaladoc and sources, inspect metadata, and run a
  consumer test. Cross-publish only for Scala lines the project actually promises to support.

## Common pitfalls

- Starting a Scala or JDK migration during a focused feature or fix.
- Non-exhaustive matches, accidental `null`, hidden partial functions, and unbounded implicit search.
- Blocking a `Future` or effect runtime, leaking fibers/resources, or losing cancellation.
- Treating every failure as an exception or, conversely, turning unrecoverable defects into ordinary
  `Either` values that callers silently ignore.
- Publishing without binary compatibility checks, or assuming every Scala application needs a fat JAR.
