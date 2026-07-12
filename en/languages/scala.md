# Scala — Language Layer (load on demand)

Use this guide only when the task touches Scala. It extends the universal `AGENTS.md`; platform,
user, repository, and closer-scoped instructions still take precedence.

## Toolchain & platform

- Existing work follows the repository's declared Scala line, JDK floor, and binary-compatibility
  policy. Do not turn a focused change into a language or JDK migration without authorization.
- For greenfield work, choose a Scala line that is currently supported under the ecosystem's
  official support policy and fits the deliverable: publishing libraries prefer the line whose
  longer compatibility window matches their release policy, while applications may deliberately
  adopt a newer supported line. Plan any move between lines as separate, deliberate work.
- Reuse the committed sbt, Mill, Scala CLI, or Gradle entry point, its version declarations, and
  the build tool's standard source/test layout. Pin a supported JDK/toolchain in development and
  CI so local and automated builds resolve alike.
- Establish a warning baseline and make new warnings fail the applicable gate. Stricter compiler
  options — stronger null-safety or initialization checking, for example — have adoption costs;
  introduce them deliberately and incrementally.

## Types, data & effects

- Prefer `val`, immutable collections, case classes, and sealed algebraic data types for closed
  domains. Make pattern matches exhaustive and avoid partial functions unless partiality is the
  explicit contract.
- Model ordinary absence and expected domain failure with `Option` and `Either` (or the established
  typed error channel). Reserve exceptions for defects, infrastructure failures, and Java interop
  boundaries where exception semantics are part of the dependency contract.
- Keep contextual abstractions — implicit or contextual parameters and conversions, extension
  methods, opaque or value-class wrappers, and custom operators — discoverable and narrowly scoped.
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
- A JVM platform concurrency capability is not automatically a Scala concurrency baseline. Adopt
  one only through an integration whose libraries, runtime model, and deployment platform have
  been verified together.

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
