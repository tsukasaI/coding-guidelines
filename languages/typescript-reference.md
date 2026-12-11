# TypeScript reference

Worked examples, reasons, tool background and sources for
`languages/typescript.md`. The rules for writing code are in that guide; only
lint-configuration rules live here, under Tooling. Read this file before
changing `tsconfig.json`, `.oxlintrc.json`, `.oxfmtrc.json` or an ESLint
config, and when setting up or auditing a TypeScript project. The headings
match the guide's.

## Compiler baseline

- Why never `bundler` for code Node runs directly: it accepts extensionless
  relative imports, which fail at runtime under Node.
- What the four extra flags do: `noUncheckedIndexedAccess` makes indexing
  return `T | undefined`; `exactOptionalPropertyTypes` makes an absent
  property differ from one explicitly set to `undefined`;
  `verbatimModuleSyntax` forces `import type` and makes emitted modules match
  the source syntax 1:1; `noImplicitOverride` requires `override` on
  overriding members.
- Solid projects lint with eslint-plugin-solid, loaded through oxlint's
  `jsPlugins`, so they run on TS 7.

Ref: Announcing TypeScript 6.0
(https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/) and 7.0
(https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/);
TSConfig Reference (https://www.typescriptlang.org/tsconfig); Modules,
Choosing Compiler Options
(https://www.typescriptlang.org/docs/handbook/modules/guides/choosing-compiler-options.html).

## Tooling

- `oxlint` + `oxfmt` are Rust-based, with native React and React Hooks rules
  (no gap for plain TS/React). Format and lint both fail the pre-commit hook
  on any warning, not only errors (`patterns/tooling.md`). The one exception
  is oxfmt write mode, under the conditions in `patterns/tooling.md`
  "Maximal strictness stance".
- Type-aware linting runs through `tsgolint`, which works with the TS7
  baseline without the 6.x carve-out. The oxlint-vs-`typescript-eslint`
  rationale, the plugin-layer caveat, and Biome's fallback role are in
  `patterns/tooling.md`; maturity facts are in `patterns/tool-status.md`.
- `categories.style` MUST be `error`, not `warn`, per the maximal-strictness
  stance in `patterns/tooling.md`; there is no severity carve-out for style.
- `oxc/no-barrel-file` is a native oxlint rule (the `oxc` plugin, not the
  compat layer) and can enforce the no-barrel-file rule today; it's a
  module-count heuristic, not literal "re-exports everything" detection,
  tune the rule's `threshold` option for a project's actual index-module
  size.
  Import-cycle detection (`import/no-cycle`) still needs the `import`
  plugin, which stays on oxlint's JS-plugin layer
  (`patterns/tool-status.md`).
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

- Why the `internal/` convention: `eslint/no-restricted-imports` can only
  match a path pattern; it has no concept of "a feature's internals" on its
  own. A literal `internal/` subdirectory per feature gives the rule in
  `templates/oxlintrc.json.example` something to match.
- Why no barrel files: they create cycles and defeat tree-shaking.
  `oxc/no-barrel-file` is native, so no compat-layer plugin is needed;
  import-cycle detection itself needs `import/no-cycle` behind oxlint's
  JS-plugin layer (see Tooling above).

Ref: `oxc/no-barrel-file`
(https://oxc.rs/docs/guide/usage/linter/rules/oxc/no-barrel-file.html)
supports the barrel-file rule only. Grouping by feature and the public-surface
rule are house rules.

## Composition and dependency injection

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

// main.ts - composition root
const cfg = parseConfig(process.env);
const repo = makePgOrderRepo(pgPool(cfg.db));
const checkout = makeCheckout({ repo, clock: () => new Date() });
```

Ref: house rule (no external source).

## Domain modelling

A discriminated union with an exhaustive switch:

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

A brand with its one constructor:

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

- Branding is a community pattern, not a language feature.
- Why not zod's own `.brand<"UserId">()`: it ties the domain type to zod and
  breaks "use one helper".

Ref: TypeScript Handbook, narrowing and discriminated unions
(https://www.typescriptlang.org/docs/handbook/2/narrowing.html#discriminated-unions);
the `satisfies` operator
(https://www.typescriptlang.org/docs/handbook/release-notes/typescript-4-9.html#the-satisfies-operator).

## Boundaries and validation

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

```ts
type Result<T, E> = { ok: true; value: T } | { ok: false; error: E };
type CheckoutError =
  | { kind: "out_of_stock"; sku: string }
  | { kind: "payment_declined" };
// The port's error union (see `OrderRepo`): adapters map driver errors into it.
type RepoError = { kind: "conflict" } | { kind: "storage"; cause: unknown };
```

Ref: TSConfig Reference, `useUnknownInCatchVariables` (part of `strict`)
(https://www.typescriptlang.org/tsconfig/#useUnknownInCatchVariables).

## Testing

Ref: expect-type (https://github.com/mmkal/expect-type) supports the
type-level assertion bullet only. The rest is house rule.

## Documentation

Ref: TSDoc (https://tsdoc.org/). When a doc comment is warranted is a house
rule (no external source).
