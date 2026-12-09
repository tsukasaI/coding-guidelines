# Solid

Applies only to projects that use Solid.

Specializes `principles.md`, `languages/typescript.md`, and
`frontend/common.md` for Solid.
Baseline: solid-js 2.0+ (DOM APIs from `@solidjs/web`; set
`"jsx": "preserve"` and `"jsxImportSource": "@solidjs/web"` in tsconfig), built with
`@solidjs/vite-plugin` 3.x, TypeScript strict. This guide covers 2.0
only: 1.x APIs are removed, not deprecated (see anti-pattern 6).

The one mental model that prevents most bugs: **components run once**. There
is no re-render. Reactivity lives in signals and the tracking scopes that read
them (JSX expressions, memos, effects) — not in re-executing function bodies.

Lint gap: oxlint has no native Solid plugin, so keep `eslint-plugin-solid`
running through oxlint's JS-plugin layer (alpha;
`templates/oxlintrc.solid.json.example`; rationale in `patterns/tooling.md`
"Framework gaps"). It needs no ESLint and no TS API, so Solid projects are on
the TypeScript 7 baseline with type-aware lint via tsgolint, like React
(`patterns/tooling.md` "TypeScript version vs. TS-API tools").

## Component boundaries

- Components are setup functions: wire signals, memos, and handlers, return
  JSX. Splitting components is for organization only — unlike React it has no
  performance meaning, so split by responsibility, NEVER "to reduce renders".
- Reusable reactive logic goes in custom primitives (`createCheckout()`),
  Solid's equivalent of custom hooks; domain logic stays in plain TS
  (`frontend/common.md`).
- NEVER destructure `props` or spread them into a plain object
  (`const p = { ...props }`): both read the reactive getters once, severing
  reactivity. Access `props.x` inside the tracking scope that needs it.
  JSX spread (`<input {...rest} />`) is fine — the compiler keeps it reactive.
- Defaults and splitting MUST go through `merge` / `omit`, which preserve
  getter reactivity. They replace 1.x `mergeProps` / `splitProps`. Unlike
  `mergeProps`, an explicit `undefined` in `merge` overrides the earlier value
  instead of being skipped.

```tsx
// Bad: destructuring reads once at setup; UI never updates
function Price({ amount, currency }: PriceProps) { ... }

// Good: keep the props object; defaults via merge
function Price(raw: PriceProps) {
  const props = merge({ currency: "USD" }, raw);
  return <span>{format(props.amount, props.currency)}</span>;
}
```

- Use `<For>` instead of `array.map` in JSX: it updates the list
  fine-grained, where `.map` loses that granularity. By default the callback
  receives the item as a value and the index as an accessor;
  `<For keyed={false}>` (item as accessor, stable index) replaces the removed
  `<Index>`. Prefer `<Show>` / `<Switch>` over ternaries for conditional
  rendering; the docs present `<Show>` as similar to the ternary, so this is
  a readability convention (fallbacks, narrowing), not a performance rule.
  NEVER early-return from a component body based on a signal; the condition
  would be read once, untracked.

Ref: From Solid 1.x (https://docs.solidjs.com/migration/from-solid-1);
Components and JSX, "Props" and "Conditional content"
(https://docs.solidjs.com/concepts/components-and-jsx); `merge`
(https://docs.solidjs.com/reference/solid-js/stores/merge); `omit`
(https://docs.solidjs.com/reference/solid-js/stores/omit).

## State management

- `createSignal` for atomic values; `createStore` for nested/keyed state with
  fine-grained updates.
- Writes are batched to the next microtask: a read right after a write still
  sees the old value. `batch` is gone; call `flush()` only where code must
  observe the write synchronously (tests, DOM measurement).
- Store setters are draft-first: `setStore(s => { s.todos[i].done = true; })`.
  The 1.x path form (`setStore("todos", i, "done", true)`) is removed. NEVER
  mutate the store read proxy outside a setter (dev diagnostic
  `STORE_WRITE_OUTSIDE_SETTER`).
- Draft mutation inside a store setter is idiomatic, not a violation of the
  TS guide's immutability rule: the setter draft IS how fine-grained updates
  propagate. Plain domain objects outside signals/stores stay immutable.
- Derive, don't sync (`frontend/common.md`) — and in Solid, "derive" means
  *a function*:

```tsx
const [items, setItems] = createSignal<Item[]>([]);

// Bad: computed once at setup, never updates
const total = items().reduce((s, i) => s + i.price, 0);

// Bad: effect writing a signal to derive state
createEffect(() => items().reduce((s, i) => s + i.price, 0), (sum) => setTotal(sum));

// Good: plain derived function — cheap computation
const total = () => items().reduce((s, i) => s + i.price, 0);

// Good: createMemo — expensive computation or many readers
const total = createMemo(() => items().reduce((s, i) => s + i.price, 0));
```

- Plain derived functions re-run per read; `createMemo` caches and recomputes
  once per dependency change. Default to the plain function; memoize when the
  computation is expensive or read from multiple tracking scopes. The second
  argument of `createMemo` is an options object, not an initial value.
- `createEffect(compute, effect)` is split: `compute` tracks dependencies,
  `effect` performs the side effect and returns its cleanup. Use it for side
  effects on external systems (DOM measurement, imperative libs, logging);
  derive with memos, not effect-set signals. Component setup/teardown that
  was `onMount` is `onSettled` (it can return a cleanup).
- NEVER write a signal or store inside a memo, an effect's `compute`, or a
  component body: dev builds throw `REACTIVE_WRITE_IN_OWNED_SCOPE`. Write from
  event handlers, actions, or an effect's `effect` function.
- Colocate signals in the component or primitive that owns them; lift to a
  shared custom primitive only when actually shared.

Ref: From Solid 1.x (https://docs.solidjs.com/migration/from-solid-1);
Reactivity, "Derived values" (https://docs.solidjs.com/concepts/reactivity);
`createEffect`
(https://docs.solidjs.com/reference/solid-js/reactivity/create-effect); Stores
(https://docs.solidjs.com/concepts/stores); Solid 2.0 dev diagnostics
(https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/08-dev-diagnostics.md);
Solid 2.0 cheatsheet (https://cdn.jsdelivr.net/npm/solid-js@2.0.4/CHEATSHEET.md).

## Data fetching

- Async data is an async `createMemo` (a computation that returns a promise)
  read under `<Loading fallback={...}>`: it ties the request to the signals it
  reads and re-fetches when they change. `createResource` is removed.
- `isPending(() => order())` reports an in-flight update while stale data is
  still shown (initial readiness is `<Loading>`'s job); `refresh(order)`
  refetches.
- NEVER fetch inside `createEffect` (`frontend/common.md`); the async memo is
  the alternative. The memo calls the typed API port.

```tsx
const order = createMemo(() => api.fetchOrder(orderId()));
// <Loading fallback={<Spinner />}> {order().total} </Loading>
```

Ref: Async reactivity (https://docs.solidjs.com/concepts/async-reactivity);
`<Loading>` (https://docs.solidjs.com/reference/solid-js/components-jsx/loading);
Solid 2.0 cheatsheet (https://cdn.jsdelivr.net/npm/solid-js@2.0.4/CHEATSHEET.md).

## Server rendering and server functions

- SSR and server functions come from `@solidjs/vite-plugin` 3 start mode
  (`solid({ start: true, ssr: true, serverFunctions: true })`). Released
  SolidStart 2.x runs on Solid 1 only; start mode is not SolidStart, so a
  SolidStart app migrates into a new start-mode app rather than upgrading.
  The plugin marks `serverFunctions` experimental.
- A server function is a function whose first statement is `"use server"`
  (or every export of a module that starts with it). Pass data as
  arguments; capturing a variable from an enclosing function is a compile
  error.
- Every server function is a public HTTP endpoint. Type its input as
  `unknown`, validate it with a schema inside the body, and authorize from
  `getRequestEvent()?.locals` (set by middleware), NEVER from an argument
  such as `userId`. Checks go inside the `"use server"` body: HTTP dispatch
  skips a wrapper around a function-level declaration (module-level
  `"use server"` registers the wrapper's result instead).
- Keep the default same-origin check on. It is not authorization. Reads
  declared with `GET()` skip it, so declare `GET()` only for safe,
  idempotent reads.
- Keep DB clients and secrets in server-only modules: a value reference
  outside a `"use server"` body keeps the import in the client bundle.
  Server env comes from `virtual:solid-env/server`, never a `VITE_`
  variable.
- Read server data the same way as any async data: an async memo over the
  server function under `<Loading>`. A `Date`, `Map`, `Set` or typed array
  in the arguments throws until the client entry calls
  `enableRichArguments()`; prefer plain JSON arguments.
- Module-level state is shared across requests (next section).

Ref: From SolidStart
(https://docs.solidjs.com/migration/from-solid-start); Server functions
(https://docs.solidjs.com/building-apps/server-functions); Arguments and
security
(https://docs.solidjs.com/building-apps/server-functions/arguments-and-security);
Start mode (https://docs.solidjs.com/reference/vite-plugin-solid/start).

## Context and global state

- Module-level signals/stores are shared by every request under SSR: keep
  them for client-only UI state. State that must be per-request (or per
  subtree) lives in a context provider (the cheatsheet places state in
  providers, not module scope, for SSR). Such state is UI state, not a
  dependency: services and ports are still injected (next bullet), which keeps
  principles.md's global-state ban intact.
- Use context (`createContext`/`useContext`) for injection — services, API
  ports, theme, current user — provided at the composition root; and for
  state scoped to a subtree with multiple instances (each provider is its own
  scope; a module-level signal would be accidentally shared).
- The context object is the provider: `<ThemeCtx value={theme}>`, not
  `<ThemeCtx.Provider>`. `useContext` throws `ContextNotFoundError` when the
  context has no default and no provider is mounted
  (`createContext<T>(defaultValue)` still returns the default), and
  `undefined` is not a valid context value (use `null` for an optional one).
- Server data stays in async memos (`frontend/common.md`).

Ref: Components and JSX, "Context"
(https://docs.solidjs.com/concepts/components-and-jsx); `useContext`
(https://docs.solidjs.com/reference/solid-js/components-context/use-context);
Solid 2.0 cheatsheet (https://cdn.jsdelivr.net/npm/solid-js@2.0.4/CHEATSHEET.md).
Using context as the composition-root conduit is a house rule.

## Error handling

- Expected failures are values: model them in the typed API port's result and
  render failure branches with `<Show>`/`<Switch>` as ordinary UI states.
- Wrap routable regions in `<Errored fallback={err => <p>{err().message}</p>}>`
  (the fallback receives the error as an accessor) so a thrown bug degrades a
  panel, not the app. Boundaries recover automatically; there is no
  `resetErrorBoundaries`. Handler errors are handled in the handler.

Ref: Boundaries (https://docs.solidjs.com/concepts/boundaries); `<Errored>`
(https://docs.solidjs.com/reference/solid-js/components-jsx/errored).
Treating expected failures as values is a house rule.

## Testing

- Domain logic: plain TS unit tests, no Solid involved.
- Custom primitives: test inside `createRoot` so ownership/disposal work, and
  call `flush()` after writes before asserting (writes apply on the next
  microtask).
- Components: render and assert on accessible output; fake at the
  port/network seam per `frontend/common.md`.

Ref: Testing (https://docs.solidjs.com/guides/testing); `createRoot`
(https://docs.solidjs.com/reference/solid-js/advanced/owner-introspection/create-root);
From Solid 1.x (https://docs.solidjs.com/migration/from-solid-1).

## Anti-patterns AI agents produce in Solid

1. **React reflexes**: destructuring props, `useEffect`-style effect+setState
   derivation, early returns on conditions, expecting the body to re-run.
   Components run once; everything dynamic must be read inside a tracking scope.
2. **Derived value computed at setup**: `const total = items().length * 2` in
   the component body — frozen forever. Make it a function or a memo.
3. **`array.map` in JSX** instead of `<For>`: loses fine-grained list
   updates. Ternaries instead of `<Show>` are a readability matter, not a
   performance one.
4. **Fetching in effects**: `createEffect` + loading/error signals instead of
   an async memo under `<Loading>`; races, no `<Loading>` integration.
5. **Signal-call amnesia**: passing `items` where `items()` is needed (or
   calling it once and storing the result), then "reactivity doesn't work".
   A signal is a getter; read it where you need tracking, pass the getter
   where the callee needs to track.
6. **1.x APIs from training data**: `createResource`, `mergeProps` /
   `splitProps`, path-style store setters, `batch`, `Suspense` /
   `ErrorBoundary`, `Index`, `Context.Provider`, `onMount`, `classList` and
   `use:` directives. All are removed in 2.0 (replacements: async memo,
   `merge` / `omit`, draft setters, microtask batching + `flush()`,
   `Loading` / `Errored`, `For keyed={false}`, `<Ctx value>`, `onSettled`,
   `class` with object/array values, `ref` directive factories). Also
   removed or moved: imports from `solid-js/web` (now `@solidjs/web`) and
   `solid-js/store` (now `solid-js`); `produce` (draft setters are the
   default); `unwrap` (`snapshot`); `on`, `createComputed`, `createMutable`;
   `startTransition` / `useTransition`; `SuspenseList` (`Reveal`);
   `createSelector` (`createProjection`); `onError` / `catchError`
   (`Errored`, or the effect `error` option). Not exhaustive: see
   https://docs.solidjs.com/migration/from-solid-1; `solid/removed-api` in `configs/v2` flags the rest.
7. **Writes in owned scopes**: setting a signal or store from a memo, an
   effect's `compute`, or a component body. It throws in dev
   (`REACTIVE_WRITE_IN_OWNED_SCOPE`); move the write to a handler or the
   effect function.
