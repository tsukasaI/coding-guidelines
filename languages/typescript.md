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
compiler; status in `patterns/tooling.md` "Tool status"), ESM only, strict only. Style: functional-first —
modules of functions and plain data, not class hierarchies.

## Compiler baseline

- `strict: true`, an es2025+ target, and ESM `module` are the TS 6.0
  defaults, MUST NOT be weakened. NEVER set `strict: false` or reintroduce
  CommonJS output. Pick the module pair by who consumes the emitted JS:
  `module: "nodenext"` (implies `moduleResolution: "nodenext"`) for code Node
  runs directly (services and libraries), `module: "esnext"` +
  `moduleResolution: "bundler"` for bundled code and frontends (Vite,
  SvelteKit, Bun, tsx). NEVER use `bundler` for code Node runs directly: it
  accepts extensionless relative imports that fail at runtime.
- Enable beyond `strict`: `noUncheckedIndexedAccess` (indexing returns
  `T | undefined`), `exactOptionalPropertyTypes` (absent ≠ explicitly
  `undefined`), `verbatimModuleSyntax` (forces `import type`; emitted modules
  match source syntax 1:1), `noImplicitOverride` (overriding members need
  `override`).
- Options removed in TS 7 (`baseUrl`, `target: es5`, `moduleResolution: node10`,
  namespaces-as-modules) MUST NOT appear in new configs.
- Projects whose tooling consumes the TS programmatic API (`typescript-eslint`,
  `svelte-check`, Vue/Astro/MDX integrations, Angular template checking,
  webpack loaders, language-service plugins) SHOULD stay on 6.x until a
  stable API ships. Concretely, Svelte projects (ESLint via
  `templates/eslint.svelte.config.example`) MUST stay on 6.x; React, Solid
  (eslint-plugin-solid through oxlint's `jsPlugins`) and backend projects,
  linted by oxlint + tsgolint, use TS 7. See `patterns/tooling.md`
  "TypeScript version vs. TS-API tools".
- NEVER use `any` in first-party code; use `unknown` and narrow. NEVER use
  an `as` that narrows (claims more than the compiler can prove), except
  where narrowing is impossible (a content-free brand constructor, see Domain
  modelling); that cast carries a comment saying why and one suppression.
  Widening (`null as User | null`), `as const` and `satisfies` are fine.
  (enforced, partial:
  `typescript/no-explicit-any`, `typescript/no-unsafe-type-assertion` in
  `templates/oxlintrc.json.example`.) The type-aware rule runs through
  tsgolint in TS 7 repos only; the Svelte ESLint template
  (`templates/eslint.svelte.config.example`) enforces the same rule on TS 6.x
  as `@typescript-eslint/no-unsafe-type-assertion`.

Ref: Announcing TypeScript 6.0
(https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/) and 7.0
(https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/);
TSConfig Reference (https://www.typescriptlang.org/tsconfig); Modules,
Choosing Compiler Options
(https://www.typescriptlang.org/docs/handbook/modules/guides/choosing-compiler-options.html).

## Tooling

- `oxlint` + `oxfmt` are the default lint/format stack — Rust-based, with
  native React and React Hooks rules (no gap for plain TS/React). Format
  and lint both MUST fail the pre-commit hook on any warning, not only
  errors (see `patterns/tooling.md`). One exception: oxfmt write mode,
  under the conditions in `patterns/tooling.md` "Maximal strictness
  stance".
- Type-aware linting runs through `tsgolint`, which works with the TS7
  baseline without the 6.x carve-out. The oxlint-vs-`typescript-eslint`
  rationale, the plugin-layer caveat, and Biome's fallback role are in
  `patterns/tooling.md`; maturity facts are in its "Tool status" table.
- `categories.style` MUST be `error`, not `warn`, per the maximal-strictness
  stance in `patterns/tooling.md`; there is no severity carve-out for style.
- `oxc/no-barrel-file` is a native oxlint rule (the `oxc` plugin, not the
  compat layer) and can enforce the no-barrel-file rule today; it's a
  module-count heuristic, not literal "re-exports everything" detection,
  tune the rule's `threshold` option for a project's actual index-module
  size.
  Import-cycle detection (`import/no-cycle`) still needs the `import`
  plugin, which stays on oxlint's JS-plugin layer (`patterns/tooling.md`
  "Tool status").
- `tsconfig.json` is itself a mechanical gate: `strict`,
  `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`,
  `verbatimModuleSyntax`, `noImplicitOverride`, and `erasableSyntaxOnly` are
  enforced by the compiler, not a linter (`templates/tsconfig.json.example`).
- No oxlint rule enforces "dependencies are function parameters, no DI
  container, no import-time side effects"; that stays code-review-only.

Ref: Oxlint (https://oxc.rs/docs/guide/usage/linter); Oxfmt
(https://oxc.rs/docs/guide/usage/formatter); type-aware linting with tsgolint
(https://oxc.rs/docs/guide/usage/linter/type-aware.html); `oxc/no-barrel-file`
(https://oxc.rs/docs/guide/usage/linter/rules/oxc/no-barrel-file.html);
Oxlint JS Plugins Alpha
(https://oxc.rs/blog/2026-03-11-oxlint-js-plugins-alpha);
typescript-eslint shared configs, strict-type-checked and
stylistic-type-checked (https://typescript-eslint.io/users/configs); Biome
(https://biomejs.dev/).

## Project layout

- Group by domain feature (`src/order/`, `src/billing/`), not by kind
  (`src/types/`, `src/interfaces/`, `src/utils/`). Types live next to the
  functions that use them. (enforced: `ts-layout-ban` job in
  `templates/lefthook.yaml.example`)
- Each feature exposes a deliberate public surface via its top module; deep
  imports into another feature's internals MUST NOT be used. (enforced,
  partial: `eslint/no-restricted-imports` can only match a path pattern, it
  has no concept of "a feature's internals" on its own. Put non-public
  modules under an `internal/` subdirectory per feature
  (`src/order/internal/*`) so the rule in
  `templates/oxlintrc.json.example` has something literal to match; a
  feature that doesn't follow that convention isn't covered.)
- NEVER add barrel files that re-export the world; they create cycles and defeat
  tree-shaking. Export from the feature root only what other features need.
  (enforced: `oxc/no-barrel-file`, native, no compat-layer plugin needed;
  import-cycle detection itself needs `import/no-cycle` behind oxlint's
  JS-plugin layer, see Tooling above)

Ref: `oxc/no-barrel-file`
(https://oxc.rs/docs/guide/usage/linter/rules/oxc/no-barrel-file.html)
supports the barrel-file rule only. Grouping by feature and the public-surface
rule are house rules.

## Composition and dependency injection

- Dependencies are function parameters — usually one `deps` object. Effectful
  modules export factories: `makeCheckout(deps): Checkout`. Pure modules
  export plain functions.
- Per principles.md "Composition root": wiring happens in the entry file
  (on Workers, the exported `fetch` handler).
  TypeScript-specific bans: decorator injection, module-level singletons that
  construct their own dependencies on import, and import-time side effects.
- Ports are TypeScript interfaces (or object types).
- Config is parsed once at the entry file into a typed object; `process.env`
  MUST NOT appear in application source outside it; tool config files
  (`vite.config.ts`, `playwright.config.ts`) and test setup are not
  application source.

```ts
// Bad: module constructs its own deps at import time
export const db = new Pool({ connectionString: process.env.DB_URL });

// Good: factory takes a deps object; main wires it
export interface OrderRepo {
  byId(id: OrderId): Promise<Result<Order | undefined, RepoError>>;
  save(order: Order): Promise<Result<void, RepoError>>;
}

export function makeCheckout(deps: { repo: OrderRepo; clock: () => Date }) {
  return {
    async place(draft: OrderDraft): Promise<Result<Order, CheckoutError>> { ... },
  };
}

// main.ts — composition root
const cfg = parseConfig(process.env);
const repo = makePgOrderRepo(pgPool(cfg.db));
const checkout = makeCheckout({ repo, clock: () => new Date() });
```

Ref: house rule (no external source).

## Domain modelling

- Model closed variants as discriminated unions and switch on the tag; get
  exhaustiveness by assigning the leftover to `never` in the default branch.
  (enforced: `typescript/switch-exhaustiveness-check`, type-aware, catches a
  missing case even before the `never` assignment would)

```ts
type Payment =
  | { kind: "card"; last4: string }
  | { kind: "invoice"; dueDate: Date };

function fee(p: Payment): number {
  switch (p.kind) {
    case "card": return 30;
    case "invoice": return 0;
    default: {
      const exhaustive: never = p; // compile error when a variant is added
      throw new Error(`unreachable: ${exhaustive}`);
    }
  }
}
```

- Brand IDs and domain primitives so structurally-identical strings can't be
  mixed up. (Branding is a community pattern, not a language feature — use one
  helper and reuse it.)

```ts
type Brand<T, B extends string> = T & { readonly __brand: B };
type UserId = Brand<string, "UserId">;

function isUserId(s: string): s is UserId {
  return s.length > 0; // stands in for the brand's real invariant
}

function parseUserId(s: string): Result<UserId, { kind: "empty" }> {
  return isUserId(s) ? { ok: true, value: s } : { ok: false, error: { kind: "empty" } };
}
```

- Keep one constructor per brand. It narrows with a type guard that verifies
  the claim and returns a `Result` (defined under Error handling); a guard
  that returns `true` unconditionally is a worse lie than `as`. NEVER use
  `as` for a brand that has something to check.
- The one exception is a brand with no runtime content to check (a pure
  tag): its single constructor uses `as`, with a why-not comment and one
  `oxlint-disable-next-line typescript/no-unsafe-type-assertion -- <reason>`
  (a Svelte repo uses `eslint-disable-next-line
  @typescript-eslint/no-unsafe-type-assertion -- <reason>`).
- Do not use zod's own `.brand<"UserId">()`: it ties the domain type to zod
  and breaks "use one helper".

- Prefer unions over structs of mutually exclusive optionals; prefer
  `readonly` fields and arrays in domain types; treat all data as immutable —
  produce new values, don't mutate inputs.
- Use `satisfies` to check a value against a type without widening its
  inferred type.
- NEVER use TS `enum` or `namespace` in new code: they are non-erasable syntax
  that survives compilation. Use union-of-literals (with a `const` object for
  values) and plain modules. Ambient declarations (`declare global`,
  `declare module`) are type-only and allowed. (enforced, partial:
  `erasableSyntaxOnly` in `templates/tsconfig.json.example` rejects enums
  and namespaces that contain runtime code; a types-only namespace passes
  the compiler and is left to code review.)

Ref: TypeScript Handbook, narrowing and discriminated unions
(https://www.typescriptlang.org/docs/handbook/2/narrowing.html#discriminated-unions);
the `satisfies` operator
(https://www.typescriptlang.org/docs/handbook/release-notes/typescript-4-9.html#the-satisfies-operator).

## Boundaries and validation

- Every I/O boundary MUST be parsed into a typed value. What counts as the
  parse depends on whether the input is untrusted. `JSON.parse(...) as Foo` is
  a lie, not a parse.
  - Untrusted input (HTTP bodies and query params, env, queue messages,
    third-party API responses, including `openapi-fetch` responses from a
    third party): runtime schema validation, either a schema library (zod 4
    or valibot 1) or the framework's own schema validation. Default choice:
    a project that records a different schema library (with its reason) in
    its CLAUDE.md or README follows that instead; the hand-written-parser
    exception below keeps its own conditions; validating untrusted input
    stays required. A Fastify route
    whose JSON schema validates the request needs no extra schema; an
    `openapi-fetch` response from a third party does, because its generated
    type only states what the wire promised.
  - Exception, only where the module must stay dependency-free (e.g. a pure
    core meant to be portable): a hand-written parser MAY replace the schema
    library. "Dependency-free" is a checkable fact: the package's runtime
    `dependencies` in `package.json` are empty AND that policy is recorded
    in the project's CLAUDE.md or README. A project that merely has not
    installed a schema library does not qualify. Conditions, all of them:
    exactly one parser per boundary; its input is typed `unknown`; it
    returns a `Result` with typed errors and never throws; it uses no `as`
    casts; it drops unknown keys; and table tests cover it, malformed input
    included.
  - Sources the project controls and checks at build time (e.g. pgtyped rows
    typed against the project's own DB schema): the generated type is the wire
    type and the domain constructor/parse function is the parse; no extra
    schema is needed (`patterns/codegen.md`).
- Derive static types from schemas (`z.infer`) so the runtime check and the
  type can't drift apart.
- Parse with `safeParse` (or the valibot equivalent) and translate failures
  into the boundary's error value, keeping expected failures as values. A
  throwing `.parse` is reserved for startup config, where invalid input is a
  deploy bug, not an expected failure.
- Validate at the boundary only; internal functions trust their typed inputs
  (see principles.md "Parse, don't validate").

```ts
// Good: schema is the single source of truth at the edge
const OrderDraft = z.object({
  // Not `.refine(isUserId)`: the schema goes through the brand's one
  // constructor, so its typed error reaches the issue.
  userId: z.string().transform((s, ctx) => {
    const r = parseUserId(s);
    if (!r.ok) {
      ctx.issues.push({ code: "custom", message: `invalid user id: ${r.error.kind}`, input: s });
      return z.NEVER;
    }
    return r.value;
  }),
  // zod 4: `z.array(...).nonempty()` is a runtime check only and infers
  // `Line[]`; the tuple-with-rest form infers `[Line, ...Line[]]`.
  lines: z.tuple([Line], Line),
});
type OrderDraft = z.infer<typeof OrderDraft>;
```

Ref: Parse, don't validate
(https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/); Zod,
defining schemas (https://zod.dev/api) and inferring types
(https://zod.dev/basics); Valibot (https://valibot.dev/); Fastify,
validation and serialization
(https://fastify.dev/docs/latest/Reference/Validation-and-Serialization/).
The untrusted-versus-controlled-source split and the dependency-free parser
exception are house rules.

## Error handling

- Per principles.md "Errors as values": return a discriminated `Result` union
  from domain and application functions, so callers must branch.

```ts
type Result<T, E> = { ok: true; value: T } | { ok: false; error: E };
type CheckoutError =
  | { kind: "out_of_stock"; sku: string }
  | { kind: "payment_declined" };
// The port's error union (see `OrderRepo`): adapters map driver errors into it.
type RepoError = { kind: "conflict" } | { kind: "storage"; cause: unknown };
```

- `throw` is reserved for bugs and unrecoverable states; edge frameworks that
  communicate via exceptions get a translation layer at the adapter.
- `catch (e)` binds `unknown` under strict settings — narrow before use;
  NEVER access `e.message` unchecked, and NEVER swallow: rethrow, translate
  into a `Result`, or handle.
- An `async` call MUST be awaited, returned, or explicitly discarded (`void
  fireAndForget()`); a bare unawaited call silently drops its rejection.
  (enforced: `typescript/no-floating-promises`, type-aware)
- Per principles.md "Errors as values" (translate at boundaries): adapters
  map driver/HTTP errors into the port's error union.

Ref: TSConfig Reference, `useUnknownInCatchVariables` (part of `strict`)
(https://www.typescriptlang.org/tsconfig/#useUnknownInCatchVariables).

## Testing

- Per principles.md "Testing policy": test through each feature's public
  surface; needing `vi.spyOn` on internals means the seam is missing.
- Fakes are hand-written in-memory ports (`OrderRepo`), not auto-mock
  frameworks.
- Schema round-trips make good table tests: valid inputs parse, invalid inputs
  produce the expected issues, checked by their machine-readable fields (zod:
  `code` and `path`), not by message text. A brand's error kinds are tested
  on its own parse function, because a `custom` issue carries the kind only
  in its message; the schema test checks that the issue lands on the right
  path.
- Type-level regressions: use `expect-type`-style assertions (or `satisfies`)
  for load-bearing inferred types.

Ref: expect-type (https://github.com/mmkal/expect-type) supports the
type-level assertion bullet only. The rest is house rule.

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

Ref: TSDoc (https://tsdoc.org/). When a doc comment is warranted is a house
rule (no external source).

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
