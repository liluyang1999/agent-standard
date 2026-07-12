# JavaScript — Language Layer (load on demand)

Use this guide only when the task touches JavaScript. JavaScript is a first-class implementation
choice when the repository or target selects it. This guide extends the universal `AGENTS.md`;
platform, user, repository, and closer-scoped instructions still take precedence.

## Runtime & toolchain

- Identify each execution target before changing syntax, APIs, modules, or dependencies: a Node
  service/CLI, browser application, Web Worker or service worker, edge Worker, Deno, Bun, embedded
  runtime, and the build-tool runtime can all have different contracts.
- Existing work follows its declared engines and support matrix. New production work baselines on
  runtime lines that are currently supported under each runtime's official support policy and pins
  the actual versions used in development and CI; a bare inequality range such as `>=` is not a
  support policy because it can admit end-of-life releases.
- Reuse the repository's package manager, lockfile, scripts, linter, formatter, and test runner.
  Do not switch npm, pnpm, Yarn, Bun, ESLint, or Biome as incidental cleanup.
- Plain JavaScript does not require a TypeScript migration. When useful, add focused type feedback
  with JSDoc, `// @ts-check`, or `checkJs` without expanding the task into a language conversion.

## Language & data model

- Use `const` by default and `let` for intentional reassignment. Prefer explicit data flow,
  strict equality, early returns, and small modules with a deliberate public surface.
- Distinguish missing, `undefined`, and `null` semantics at interfaces. Use `?.` and `??` where they
  preserve those semantics; do not replace intentional falsy values with truthiness shortcuts.
- Validate external JSON, environment, request, message, storage, and DOM input at the trust
  boundary. A static hint or JSDoc annotation does not validate runtime data.
- Account for IEEE-754 behavior, `NaN`, integer safety, and `BigInt` interoperability. Represent
  money with an agreed integer-minor-unit or decimal model rather than binary floating point.
- Avoid prototype-sensitive dictionary patterns with untrusted keys; use `Map`, a null-prototype
  object, allowlists, or an established safe parser as the contract requires.

## Modules & package boundaries

- Preserve an existing CommonJS or ESM contract. New packages may prefer ESM when every target and
  consumer supports it, but migration or dual publishing requires explicit compatibility tests.
- Treat `package.json` `exports` as a public API boundary. Adding it can hide previously reachable
  subpaths; enumerate supported entry points and verify `import`, `require`, browser, and tool paths
  that the package promises.
- Keep browser-only, server-only, and build-only modules separated. Do not leak secrets or Node
  built-ins into a browser bundle, or depend on DOM globals in server and Worker code.
- Make serialization and message formats explicit and versionable. Protect prototype, path, HTML,
  URL, SQL, and shell boundaries with context-appropriate validation and encoding.

## Errors, async & resources

- Throw `Error` instances (or meaningful subclasses), preserve `cause`, and add operation context.
  Use an explicit result shape for expected domain outcomes when exceptions would obscure control flow.
- `async`/`await` is the default for sequential flow, but a clear promise composition is valid.
  Await or deliberately observe every promise; define how background work reports failure.
- Start independent work concurrently only when ordering permits it. Apply a bounded concurrency
  limit to data-dependent or untrusted collections; `Promise.all` is fail-fast but does not cancel
  sibling work automatically.
- Propagate an `AbortSignal` through every layer that claims cancellation, combine it with a real
  timeout, and release timers, listeners, streams, sockets, workers, and handles in `finally`.
- Respect stream backpressure and define shutdown behavior. An unhandled rejection or failure in a
  required background task should reach the process/application failure policy.

## Testing & verification

- Reuse the repository's runner and test public behavior. Keep unit tests isolated, but use real
  integration tests for package exports, serialization, filesystem behavior, and runtime-specific APIs.
- Frontend work includes tests in a real supported browser for critical rendering and interaction,
  not only a DOM emulator. Verify accessibility semantics, keyboard behavior, supported browsers,
  and Worker boundaries where applicable.
- Inject or control clocks and randomness when determinism matters. Test cancellation, timeout,
  bounded concurrency, shutdown, and unhandled-failure behavior rather than only the happy path.
- Run repository scripts for formatting/linting, tests, and the exact production build. Smoke-test
  built output in each promised runtime instead of assuming a successful bundle is executable.

## Dependencies, build & publishing

- Keep the committed lockfile and use the manager's frozen/immutable install mode in CI. For a
  published library, dependency ranges remain a deliberate consumer contract even when repository
  development is locked.
- Evaluate maintenance, license, provenance, install scripts, transitive size, browser impact, and
  known vulnerabilities before adding a package. Prefer platform APIs when they meet the contract.
- Match transforms and bundling to the actual runtime/browser matrix. Preserve necessary source maps
  without publishing source, credentials, or internal paths that the release policy excludes.
- Publish only with explicit authorization. Inspect the packed file list, exports, runtime files,
  metadata, provenance support, and a clean consumer install before releasing.

## Common pitfalls

- Treating every JavaScript repository as a TypeScript migration opportunity.
- Treating a bare engines range as a supported-runtime policy, or mixing build and deployment runtimes.
- Breaking CommonJS/ESM consumers by adding `exports` or changing file extensions without tests.
- Unvalidated `JSON.parse`, prototype pollution, unsafe HTML/URL construction, and leaked secrets.
- Floating promises, unbounded `Promise.all`, missing AbortSignal propagation, and leaked handles.
- Time-zone arithmetic with ambient defaults, binary floating-point money, and coercive equality.
