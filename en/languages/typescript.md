# TypeScript — Language Layer (load on demand)

Use this guide only when the task touches TypeScript. It extends the universal `AGENTS.md` and
assumes normal JavaScript runtime semantics; platform, user, repository, and closer-scoped
instructions still take precedence.

## Runtime, compiler & toolchain

- Identify the real runtime and build runtime before selecting libraries or compiler settings:
  Node, browser, Worker, Deno, Bun, and bundler-driven applications have different API contracts.
- Existing work follows its declared TypeScript version, target, engine/browser matrix, package
  manager, lockfile, and scripts. Do not migrate these as unrelated modernization.
- TypeScript has no LTS channel; baseline new work on the current stable compiler — the 7.0
  native-compiler line as of 2026-07, with 6.x maintained as the migration bridge. Treat a 6-to-7
  move as a deliberate, tested toolchain change: build integrations and programmatic-API consumers
  may still require 6.x until the native API stabilizes.
- Pin the compiler and runtime used by CI. Keep one intentional `tsconfig` inheritance graph rather
  than duplicating flags across tools, packages, tests, and production builds.
- Use a currently supported production runtime line appropriate to the deployment policy — for
  server targets the newest Node Active LTS, Node 24 as of 2026-07; do not encode a transient Node
  major inequality as a permanent engineering rule.

## Types & runtime boundaries

- Greenfield code starts with `strict`. Existing repositories adopt stricter checks against a
  scoped baseline so a local task does not require unrelated codebase-wide suppression or repair.
- Prefer `unknown` plus evidence-based narrowing over `any`. Isolate unavoidable `any` at a named
  boundary; keep non-null assertions and `as` casts local and explain the invariant that proves them.
- Enable checks such as `noUncheckedIndexedAccess` and `exactOptionalPropertyTypes` when the project
  accepts their API and migration effects; do not toggle them incidentally in a focused change.
- Validate network, environment, file, storage, user, and decoded input at runtime. A TypeScript
  type disappears after compilation; reuse a schema library only when it earns its dependency cost.
- Model state with discriminated unions, `satisfies`, literal types, and exhaustive `never` checks.
  Distinguish absence, optional properties, explicit `undefined`, and `null` at public interfaces.

## Modules & public contracts

- Set `module` and `moduleResolution` for the actual runtime or bundler. Keep TypeScript, test tools,
  editor resolution, and emitted/runtime resolution aligned.
- Preserve the repository's CommonJS or ESM contract. Migration, dual publishing, or extension
  changes require consumer tests; adding `exports` can close previously reachable subpaths.
- Define package entry points intentionally. Verify JavaScript runtime files, source maps, `types`,
  declaration maps, and generated `.d.ts` declarations resolve through the same public paths.
- Use project references only when they provide a real build or ownership boundary. Avoid barrel
  files that create cycles, hide large dependency surfaces, or change tree-shaking behavior.

## Errors, async & resources

- Throw `Error` instances or meaningful subclasses and preserve `cause`. For expected domain
  outcomes, a typed result/discriminated union can be clearer than exceptions.
- Await or deliberately observe every promise. Configure a no-floating-promises rule when the
  codebase can enforce it without hiding intentional background work behind `void` everywhere.
- Run independent operations concurrently only when ordering permits it. Apply bounded concurrency
  to collections; `Promise.all` fails fast but does not cancel work already started.
- Propagate an `AbortSignal` through every API that claims cancellation. Combine cancellation with
  real timeouts and release timers, listeners, streams, sockets, workers, and handles in `finally`.
- Define shutdown and partial-failure semantics for servers, queues, workers, and background tasks.
  Required task failures must reach the application's failure policy.

## Testing & verification

- Test runtime behavior, not only compiler acceptance. Use controlled unit tests plus real
  integration tests for serialization, module resolution, package exports, and platform APIs.
- Add compile-time/type tests for public generic or declaration behavior when a runtime assertion
  cannot express the contract. Keep them pinned to the supported compiler range.
- Frontend work verifies critical flows in a real supported browser, including accessibility and
  keyboard behavior; Node/Worker targets get smoke tests against their actual built output.
- Test exhaustive state handling, boundary rejection, cancellation, timeout, bounded concurrency,
  shutdown, and unhandled-failure behavior. Use injected clocks/randomness where determinism matters.
- Run repository scripts for formatting/linting, `tsc --noEmit` or the established type-check target,
  tests, and production build. A bundler succeeding does not prove declarations or types are valid.

## Dependencies, build & publishing

- Use the existing package manager and frozen/immutable lockfile install in CI. Keep runtime and
  development dependencies correctly classified; public libraries express peer/consumer ranges
  deliberately rather than copying application pins.
- Match transforms and polyfills to the runtime/browser matrix. Do not downlevel or polyfill APIs
  without testing semantic and bundle-size effects.
- Generate declarations with `tsc` or a declaration-aware tool; many fast transpilers and bundlers
  erase types without producing a valid declaration surface.
- Before an explicitly authorized publish, inspect the packed files, `exports`, declaration paths,
  runtime formats, metadata, source maps, provenance support, and a clean consumer install.

## Common pitfalls

- Turning on strict flags globally during an unrelated edit, then masking failures with `any`.
- Trusting a TypeScript type as runtime validation, or allowing one untyped dependency to leak `any`.
- Mismatched `moduleResolution`, compiler, test runner, bundler, and Node/browser behavior.
- Breaking CommonJS or ESM consumers with an untested `exports` map or extension change.
- Floating promises, unbounded concurrency, missing AbortSignal propagation, and leaked handles.
- Incorrect optional-property semantics, unsafe assertions, ambient time zones, and floating-point money.
