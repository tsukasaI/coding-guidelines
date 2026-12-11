---
paths:
  - "**/*.ts"
  - "**/*.tsx"
  - "**/*.mts"
  - "**/*.cts"
  - "**/*.svelte"
  - "**/tsconfig*.json"
---

# TypeScript

Specializes `principles.md` for TypeScript. Baseline: TypeScript 7 (native
compiler; status in `patterns/tool-status.md`), ESM only, strict only. Style:
functional-first: modules of functions and plain data, not class hierarchies.

Read `languages/typescript-reference.md` before changing `tsconfig.json`,
`.oxlintrc.json`, `.oxfmtrc.json` or an ESLint config, and when setting up or
auditing a project. It also has the worked examples, the reasons and the
sources.

## Compiler baseline

- `strict: true`, an es2025+ target, and ESM `module` are the TS 6.0
  defaults, MUST NOT be weakened. NEVER set `strict: false` or reintroduce
  CommonJS output. Pick the module pair by who consumes the emitted JS:
  `module: "nodenext"` (implies `moduleResolution: "nodenext"`) for code Node
  runs directly (services and libraries), `module: "esnext"` +
  `moduleResolution: "bundler"` for bundled code and frontends (Vite,
  SvelteKit, Bun, tsx). NEVER use `bundler` for code Node runs directly.
- Under `nodenext`, relative imports MUST carry the emitted extension:
  `./order.js`, not `./order` or `./order.ts`.
- Enable beyond `strict`: `noUncheckedIndexedAccess`,
  `exactOptionalPropertyTypes`, `verbatimModuleSyntax`, `noImplicitOverride`.
- Options removed in TS 7 (`baseUrl`, `target: es5`, `moduleResolution: node10`,
  namespaces-as-modules) MUST NOT appear in new configs.
- Projects whose tooling consumes the TS programmatic API SHOULD stay on 6.x
  until a stable API ships (the tools: `patterns/tooling.md` "TypeScript
  version vs. TS-API tools"). Svelte projects (ESLint via
  `templates/eslint.svelte.config.example`) MUST stay on 6.x; React, Solid and
  backend projects, linted by oxlint + tsgolint, use TS 7.
- NEVER use `any` in first-party code; use `unknown` and narrow. NEVER use
  an `as` that narrows (claims more than the compiler can prove), except
  where narrowing is impossible (a content-free brand constructor, see Domain
  modelling); that cast carries a comment saying why and one suppression.
  Widening (`null as User | null`), `as const` and `satisfies` are fine.
  (enforced, partial: `typescript/no-explicit-any`,
  `typescript/no-unsafe-type-assertion` in `templates/oxlintrc.json.example`.)
  The type-aware rule runs through tsgolint in TS 7 repos only; the Svelte
  ESLint template (`templates/eslint.svelte.config.example`) enforces the same
  rule on TS 6.x as `@typescript-eslint/no-unsafe-type-assertion`.

## Tooling

- `oxlint` + `oxfmt` are the default lint/format stack; both MUST fail the
  pre-commit hook on any warning, not only errors (`patterns/tooling.md`,
  which also holds the oxfmt write-mode exception).
- `tsconfig.json` is itself a mechanical gate: `strict`,
  `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`,
  `verbatimModuleSyntax`, `noImplicitOverride`, and `erasableSyntaxOnly` are
  enforced by the compiler, not a linter (`templates/tsconfig.json.example`).

## Project layout

- Group by domain feature (`src/order/`, `src/billing/`), not by kind
  (`src/types/`, `src/interfaces/`, `src/utils/`). Types live next to the
  functions that use them. (enforced: `ts-layout-ban` job in
  `templates/lefthook.yaml.example`)
- A helper that several features share gets its own top-level module named
  for the concept (`src/result.ts`, `src/brand.ts`). NEVER collect such
  helpers in `src/types/` or `src/utils/`.
- Each feature exposes a deliberate public surface via its top module; deep
  imports into another feature's internals MUST NOT be used. Put non-public
  modules under `<feature>/internal/` (`src/order/internal/*`).
  (enforced, partial: `eslint/no-restricted-imports` in
  `templates/oxlintrc.json.example`.) It matches a path only, so a feature
  that doesn't follow the `internal/` convention isn't covered.
- NEVER add barrel files that re-export the world. Export from the feature
  root only what other features need. (enforced: `oxc/no-barrel-file`.)
  It does not detect import cycles
  (`languages/typescript-reference.md` "Tooling").

## Composition and dependency injection

- Dependencies are function parameters, usually one `deps` object. Effectful
  modules export factories: `makeCheckout(deps): Checkout`. Pure modules
  export plain functions.
- Per principles.md "Composition root": wiring happens in the entry file
  (on Workers, the exported `fetch` handler).
  TypeScript-specific bans: decorator injection, module-level singletons that
  construct their own dependencies on import, and import-time side effects.
- Ports are TypeScript interfaces (or object types). A port method that can
  fail returns `Promise<Result<T, E>>`, where `E` is the port's error union;
  one that cannot (clock, randomness) returns the plain value.
- Config is parsed once at the entry file into a typed object; `process.env`
  MUST NOT appear in application source outside it; tool config files
  (`vite.config.ts`, `playwright.config.ts`) and test setup are not
  application source.
- Before writing or changing a factory or a port, see the example in
  `languages/typescript-reference.md` "Composition and dependency injection".

## Domain modelling

- Model closed variants as discriminated unions and switch on the tag, named
  `kind` (`Result` uses `ok`; a wire type keeps the wire's field); get
  exhaustiveness by assigning the leftover to a `never` const in the
  `default` branch and throwing an error that names it.
  (enforced: `typescript/switch-exhaustiveness-check`, type-aware.) It
  catches a missing case even before the `never` assignment would.
- Brand IDs and domain primitives so structurally-identical strings can't be
  mixed up: `T & { readonly __brand: B }`. Use one helper and reuse it.
- Keep one constructor per brand. It narrows with a type guard that verifies
  the claim and returns a `Result` (defined under Error handling); a guard
  that returns `true` unconditionally is a worse lie than `as`. NEVER use
  `as` for a brand that has something to check.
- The one exception is a brand with no runtime content to check (a pure
  tag): its single constructor uses `as`, with a why-not comment and one
  `oxlint-disable-next-line typescript/no-unsafe-type-assertion -- <reason>`
  (a Svelte repo uses `eslint-disable-next-line
  @typescript-eslint/no-unsafe-type-assertion -- <reason>`).
- Do not use zod's own `.brand<"UserId">()`.
- Prefer unions over structs of mutually exclusive optionals; prefer
  `readonly` fields and arrays in domain types; treat all data as immutable:
  produce new values, don't mutate inputs.
- Use `satisfies` to check a value against a type without widening its
  inferred type.
- NEVER use TS `enum` or `namespace` in new code: they are non-erasable syntax
  that survives compilation. Use union-of-literals (with a `const` object for
  values) and plain modules. Ambient declarations (`declare global`,
  `declare module`) are type-only and allowed.
  (enforced, partial: `erasableSyntaxOnly` in
  `templates/tsconfig.json.example`.) It rejects enums and namespaces that
  contain runtime code; a types-only namespace passes the compiler, is still
  banned, and is left to code review.
- Before writing or changing a union or a brand, see the example in
  `languages/typescript-reference.md` "Domain modelling".

## Boundaries and validation

- Every I/O boundary MUST be parsed into a typed value. What counts as the
  parse depends on whether the input is untrusted. `JSON.parse(...) as Foo` is
  not a parse.
  - Untrusted input (HTTP bodies and query params, env, queue messages,
    third-party API responses, including `openapi-fetch` responses from a
    third party): runtime schema validation, either a schema library (zod 4
    or valibot 1) or the framework's own schema validation. Default choice:
    a project that records a different schema library (with its reason) in
    its CLAUDE.md or README follows that instead; the hand-written-parser
    exception below keeps its own conditions; validating untrusted input
    stays required. A Fastify route whose JSON schema validates the request
    needs no extra schema; an `openapi-fetch` response from a third party
    does, because its generated type only states what the wire promised.
  - Exception, only where the package must stay dependency-free (e.g. a pure
    core meant to be portable): a hand-written parser MAY replace the schema
    library. "Dependency-free" is a checkable fact, all of: non-test source
    imports no third-party package; `dependencies`, `peerDependencies` and
    `optionalDependencies` in `package.json` are empty or absent; nothing
    from `devDependencies` is bundled into the output; and the policy is
    recorded in the project's CLAUDE.md or README. A project that merely has
    not installed a schema library does not qualify. Conditions, all of them:
    exactly one parser per boundary; its input is typed `unknown`; it
    returns a `Result` with typed errors and never throws; it uses no `as`
    casts; it drops unknown keys; and table tests cover it, malformed input
    included.
  - Sources the project controls and checks at build time (e.g. pgtyped rows
    typed against the project's own DB schema): the generated type is the wire
    type and the domain constructor/parse function is the parse; no extra
    schema is needed (`patterns/codegen.md`).
- Derive static types from schemas (`z.infer`) so the runtime check and the
  type can't drift apart. The schema and its inferred type share one name.
- Parse with `safeParse` (or the valibot equivalent) and translate failures
  into the boundary's error value, keeping expected failures as values. A
  throwing `.parse` is reserved for startup config, where invalid input is a
  deploy bug, not an expected failure.
- A schema for a branded field calls the brand's one constructor. In zod 4
  that is `.transform`, not `.refine(guard)`; on failure it does
  `ctx.issues.push({ code: "custom", message, input })` and then
  `return z.NEVER`. A non-empty array of a zod schema `Line` is
  `z.tuple([Line], Line)`, not `.nonempty()`.
- Validate at the boundary only; internal functions trust their typed inputs
  (see principles.md "Parse, don't validate").
- Before writing or changing a schema, see the example in
  `languages/typescript-reference.md` "Boundaries and validation".

## Error handling

- Per principles.md "Errors as values": return a discriminated `Result` union
  from domain and application functions, so callers must branch:
  `{ ok: true; value: T } | { ok: false; error: E }`, with errors as `kind`
  unions.
- `throw` is reserved for bugs and unrecoverable states; edge frameworks that
  communicate via exceptions get a translation layer at the adapter.
- `catch (e)` binds `unknown` under strict settings; narrow before use;
  NEVER access `e.message` unchecked, and NEVER swallow: rethrow, translate
  into a `Result`, or handle.
- An `async` call MUST be awaited, returned, or explicitly discarded (`void
  fireAndForget()`); a bare unawaited call silently drops its rejection.
  (enforced: `typescript/no-floating-promises`, type-aware)
- Per principles.md "Errors as values" (translate at boundaries): adapters
  map driver/HTTP errors into the port's error union.
- Before writing or changing a `Result` or an error union, see the example in
  `languages/typescript-reference.md` "Error handling".

## Testing

- Per principles.md "Testing policy": test through each feature's public
  surface; needing `vi.spyOn` on internals means the seam is missing. A
  feature's own tests follow the same rule and NEVER import its `internal/`
  modules. Lint does not catch that in a test inside the feature's
  directory; it is left to code review.
- Fakes are hand-written in-memory ports (e.g. an in-memory `OrderRepo`), not
  auto-mock frameworks.
- Schema round-trips make good table tests: valid inputs parse, invalid inputs
  produce the expected issues, checked by their machine-readable fields (zod:
  `code` and `path`), not by message text. A brand's error kinds are tested
  on its own parse function, because a `custom` issue carries the kind only
  in its message; the schema test checks that the issue lands on the right
  path.
- Type-level regressions: use `expect-type`-style assertions (or `satisfies`)
  for load-bearing inferred types.

## Documentation

- Put a TSDoc comment on an exported item only when the signature (name and
  types) doesn't already tell the caller what they need: preconditions, units,
  ownership, invariants, and `@throws` for what it throws. NEVER require one
  on every export. NEVER document non-exported items, fields, or modules just
  because TSDoc exists; a property of an exported type is a public item and
  takes the same test. A comment that is not caller documentation (a why-not
  per `comments.md`) uses `//`, never `/** */`.
- NEVER write JSDoc type annotations (`@param {string} id`, `@returns
  {Order}`) in TypeScript files: types live in the signature.
- NEVER write docs that restate the item name ("Returns the id." on `id()`).
- General comment policy (Why not, deletion test, doc-comment failures):
  `comments.md`.

## Anti-patterns AI agents produce in TypeScript

1. **`as` to make errors go away**: casting `JSON.parse`, `unknown`, or a
   half-built object to the target type. Parse with a schema or narrow with a
   verifying type guard; every `as` is a hole in the type system. The only
   narrowing `as` left is a content-free brand constructor (Domain modelling).
2. **Class-and-decorator DI habits**: `@Injectable()` services, containers,
   or exported singleton instances. Wire plain factories in the composition
   root instead.
3. **Optional-field sprawl**: one interface with ten `?` fields covering
   several actual states. Split into a discriminated union; make impossible
   combinations unrepresentable.
4. **Hand-rolled boundary checks** (`if (typeof body.email === "string")`)
   drifting from the type they claim to guarantee. One schema per boundary,
   type inferred from it. Besides a schema library, the accepted forms are
   listed under "Boundaries and validation": a framework's schema (e.g.
   Fastify JSON schema), build-time-checked generated types for controlled
   sources, and the dependency-free single-parser exception.
5. **TS `enum`, `namespace`, and CommonJS patterns** (`require`, `module.exports`,
   default-export objects as pseudo-modules) in new code. ESM named exports,
   literal unions, plain objects.
