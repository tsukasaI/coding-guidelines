# React

Applies only to projects that use React.

Specializes `principles.md`, `languages/typescript.md`, and
`frontend/common.md` for React. Baseline: React 19+, React Compiler enabled,
TypeScript strict, function components only.

## Rules of React (non-negotiable)

- Components and hooks MUST be pure during render: same props/state → same
  JSX; no side effects, no mutation of props, state, or values returned by
  hooks.
- Only React calls components: NEVER invoke a component as a plain function,
  NEVER pass hooks around as values.
- Hooks are called at the top level only — not in loops, conditions, or
  nested functions.

Lint: React projects use `templates/oxlintrc.react.json.example` (adds the
`react` oxlint plugin on top of the TypeScript base; `react-perf` is left
off because the compiler makes its memoization demands moot).

Ref: Rules of React (https://react.dev/reference/rules).

## Component boundaries

- Components follow the single-responsibility test used everywhere else: one
  reason to change. Split when a component renders unrelated concerns or when
  state used by one branch forces re-render of another.
- Separate view from logic: extract non-trivial state machines and event logic
  into custom hooks (`useCheckout()`), keep components mostly markup. Domain
  logic stays in plain TS per `frontend/common.md`.
- Props are the component's public API: keep them minimal and typed; NEVER
  pass a grab-bag object "for flexibility". Prefer `children`/composition
  over boolean-prop configuration explosions.
- With a framework that provides Server Components: default to server
  components; add `"use client"` only at genuinely interactive leaves. Keep
  the client boundary as low in the tree as possible — data access stays on
  the server side of it.

Ref: Server Components (https://react.dev/reference/rsc/server-components);
Thinking in React (https://react.dev/learn/thinking-in-react).

## State management

- Derive, don't sync (`frontend/common.md`): in React, compute the value
  during render; NEVER derive it with `useEffect` + `setState`.

```tsx
// Bad: synced copy, one render behind, two sources of truth
const [fullName, setFullName] = useState("");
useEffect(() => { setFullName(`${first} ${last}`); }, [first, last]);

// Good: derived during render
const fullName = `${first} ${last}`;
```

- Structure state by the official principles: group values that change
  together; avoid contradictions (impossible combinations → discriminated
  union state); avoid redundant state (computable → derive); avoid
  duplication (store IDs, not copies of objects); avoid deep nesting.
- Colocate: state lives in the lowest component that needs it. Lift to the
  closest common parent only when two components must share it — each piece
  of state has exactly one owner.
- To reset a subtree's state when identity changes, change its `key` — do not
  write effects that reset fields one by one.

```tsx
// Bad: effect resets fields one by one, one render late
useEffect(() => { setDraft(""); setError(null); }, [userId]);

// Good: a new key remounts the subtree with fresh state
<ProfileForm key={userId} userId={userId} />
```
- Event logic belongs in event handlers, not effects. If code runs "because
  the user did X", it is a handler; effects are only for synchronizing with
  external systems (subscriptions, imperative widgets, analytics).
- Verify the React Compiler is actually enabled (babel/vite plugin or the
  framework's flag) before applying this rule. With the compiler: do NOT
  add `useMemo`/`useCallback`/`memo` to new code by default. Use them when a
  value must stay referentially stable (an Effect dependency, or a consumer
  outside the compiler that compares identity) or when profiling shows a
  hot path the compiler missed. Without it: memoize what you have measured.
  NEVER strip existing memoization without measuring.

Ref: You Might Not Need an Effect
(https://react.dev/learn/you-might-not-need-an-effect); Choosing the State
Structure (https://react.dev/learn/choosing-the-state-structure); React
Compiler introduction (https://react.dev/learn/react-compiler/introduction);
React Compiler v1.0 (https://react.dev/blog/2025/10/07/react-compiler-1).

## Data fetching

- NEVER fetch in `useEffect` with loading/error `useState` triples
  (`frontend/common.md`); the official docs themselves list its downsides
  (races, refetch on every remount, no caching) and point to better options.
- Order of preference: (1) the framework's server-side loading (Server
  Components / route loaders); (2) an established async-state library
  (TanStack Query or SWR) for client-side caching, deduplication, and
  revalidation; (3) only in a tiny dependency-free app (no framework loader,
  and a handful of read-only fetches with no mutations to invalidate), one
  custom hook that centralizes cancellation and caching, NEVER
  per-component effects. Needing a second hook of this kind means it is time
  for (2).
- Mutations invalidate or update the relevant queries at the mutation site;
  do not sprinkle refetch calls through unrelated components.

Ref: You Might Not Need an Effect, "Fetching data"
(https://react.dev/learn/you-might-not-need-an-effect); Synchronizing with
Effects (https://react.dev/learn/synchronizing-with-effects).

## Context and global state

- Reach for context only for genuinely tree-wide, slowly-changing values:
  theme, locale, current user, an injected service/client. Context is React's
  composition-root conduit — inject port implementations via a provider at
  the root.
- Context is not a state manager: every consumer re-renders on change, so
  fast-changing values (form input, cursor, list filters) MUST NOT live in
  one. Before adding a store or context, try lifting state or passing
  `children`; most "prop drilling" pain is a composition problem.
- Server data stays in the query library's cache, NEVER in a global store
  (`frontend/common.md`).
- A dedicated client-state store (e.g. Zustand) is a last resort for real
  cross-cutting client state (multi-panel editor state); it holds client
  state only, NEVER copies of server data. Such a store is UI state, not a
  dependency: services and ports are still injected through context, which
  keeps principles.md's global-state ban intact.

Ref: Passing Data Deeply with Context, "Before you use context"
(https://react.dev/learn/passing-data-deeply-with-context).

## Error handling

- Expected failures (query errored, form invalid) are values in props/state —
  render them as normal UI branches.
- Error boundaries catch render-time bugs: place one per routable region so a
  crash degrades a panel, not the page. Event-handler and async errors are
  NOT caught by boundaries — handle them where they occur and set state.

Ref: Component, catching rendering errors with an error boundary (error
boundaries do not catch event-handler or async errors)
(https://react.dev/reference/react/Component#catching-rendering-errors-with-an-error-boundary).

## Testing

- Test components through their public API: render, interact, assert on the
  accessible output (Testing Library queries by role/name) and NEVER on
  internal state, hook order, or implementation details.
- Domain logic extracted to plain TS is unit-tested without React; custom
  hooks with real logic get `renderHook` tests; components get behavior tests.
- Fake at the port/network seam per `frontend/common.md`; snapshot tests only
  for genuinely static markup.

Ref: Testing Library guiding principles
(https://testing-library.com/docs/guiding-principles); React Testing Library
`renderHook` (https://testing-library.com/docs/react-testing-library/api/#renderhook).
The snapshot-test limit is a house rule.

## Anti-patterns AI agents produce in React

1. **Effect-as-glue**: `useEffect` to derive state, propagate props to state,
   or chain updates (effect sets A, second effect reacts to A…). Derive during
   render, handle events in handlers, reset with `key`.
2. **Fetch-in-effect triples** (`data`/`loading`/`error` useState + fetch in
   `useEffect`) in every component. Use the framework loader or a query
   library through the API port.
3. **Manual memoization reflex**: wrapping every value in `useMemo`, every
   function in `useCallback`, every component in `memo`. The compiler does
   this; memoization added without a stability need (Effect dependency,
   identity-comparing consumer) or a profiled hot path is noise that can
   block better output.
4. **Monolithic page components**: 400-line components mixing data fetching,
   domain rules, and markup with a dozen `useState`s. Extract hooks and plain
   TS modules; split by responsibility.
5. **Context as app-wide store**: shoving all state into one provider (or
   adding Redux by default), re-rendering the whole tree per keystroke.
   Colocate state; use context for injection and slow tree-wide values only.
