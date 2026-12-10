---
paths:
  - "**/lefthook.*"
  - "**/.oxlintrc.json"
  - "**/.oxfmtrc.json"
  - "**/clippy.toml"
  - "**/deny.toml"
  - "**/rustfmt.toml"
  - "**/.gitleaks.toml"
  - "**/.gitleaksignore"
  - "**/.golangci.yaml"
  - "**/eslint.config.*"
---

# Tooling

Specializes `principles.md` for lint/format/pre-commit tooling. Load when
setting up or auditing a project's toolchain, choosing a JavaScript package
manager, adding or upgrading a dependency, or writing an install step,
alongside the language file(s)
for the project's stack. When this file was auto-loaded on its own from a
config file, read the language guide too: it holds the concrete flag lists
and the Tools row.

The tools in this file are fixed in every repo, except the package manager;
a recorded project choice does not replace them. The only exits are the
recorded lefthook exception (Pre-commit mechanism) and the Biome fallback
(Lint and format by language). The package manager is a layer-3 choice (see
"Package manager (JavaScript/TypeScript)"), but the rules in that section
always apply.

## Pre-commit mechanism (mandatory)

- `lefthook` is the mandated pre-commit orchestrator: a Go binary, no Node
  dependency, parallel job execution, and native glob/path scoping for
  polyglot and monorepo layouts. One `lefthook.yaml` at the repo root defines
  every hook.
- `lefthook` MUST NOT be replaced by `husky`+`lint-staged` (Node-only,
  sequential execution, awkward in polyglot repos) or the Python
  `pre-commit` framework (broad ecosystem, but adds a Python dependency to
  every contributor's machine) without a recorded exception in the
  project's CLAUDE.md.
- `git commit --no-verify` and lefthook's own bypasses (`LEFTHOOK=0`, which
  disables all hooks, and `LEFTHOOK_EXCLUDE`, which skips named ones) MUST
  NOT be used except as a documented emergency, and that exception is
  human-only: AI agents NEVER use it. When a human invokes it, the bypass
  and a follow-up ticket to fix the underlying finding are recorded in the
  commit message.
- Every hook fails the commit on any warning, not only on errors — see
  "Maximal strictness stance" below.

Ref: Lefthook (https://lefthook.dev/), `parallel` configuration
(https://lefthook.dev/configuration/parallel) and `root`
(https://lefthook.dev/configuration/root/); the `LEFTHOOK` environment
variable (https://lefthook.dev/usage/envs/LEFTHOOK/; `LEFTHOOK`,
`LEFTHOOK_EXCLUDE`).

## Secret scanning (mandatory)

- `gitleaks` is mandatory in the pre-commit hook, invoked as `gitleaks git
  --staged --redact` — the `--staged`-diff-only mode, documented upstream
  as "good for pre-commit." Do NOT use `gitleaks detect`/`gitleaks protect`:
  both were deprecated in v8.19.0 (hidden from `--help`, still functional,
  but not the interface new setups should standardize on) in favor of the
  `git`/`dir`/`stdin` subcommands. A full-tree audit (e.g. onboarding an
  existing repo) uses `gitleaks dir . -c .gitleaks.toml` (with a shared
  config: `-c <path> --ignore-gitleaks-allow`).
- By default, config lives in `.gitleaks.toml`: `[extend] useDefault = true` to keep
  the built-in rule set, plus project-specific custom `[[rules]]` and an
  `[[allowlists]]` entry for known non-secrets (test fixtures, documented example
  keys) — NEVER for a real leaked credential (rotate it instead).
- Alternative: a shared config kept outside the repo (e.g. one installed by
  the owner's dotfiles at `~/.config/gitleaks/gitleaks.toml`), passed as
  `gitleaks git --staged --redact --config <path> --ignore-gitleaks-allow`.
  `--config` outranks a repo `.gitleaks.toml`, so the project ships none and
  a repo config cannot weaken the rules; `--ignore-gitleaks-allow` disables
  inline `gitleaks:allow` comments. Two in-repo bypasses remain: a
  `.gitleaksignore` of finding fingerprints at the repo root is still read,
  and the hook file itself is in the repo, so review changes to either. The
  shared file keeps `[extend] useDefault = true`, and fixture allowlists go
  there, where they apply to every repo that uses it. Every machine and
  cloud session that runs the hook MUST have the shared file; CI scans the
  pushed range (`gitleaks git`, or `gitleaks dir`) with the same flags,
  since `--staged` sees nothing there. Record the choice in the project's
  `CLAUDE.md`.
- Test paths are scanned like any other path: the template allowlists no
  directories or file globs. A dummy value in a test is allowlisted by that
  specific value (`regexes` / `stopwords`, see the commented example in
  `templates/gitleaks.toml.example`), so a real credential pasted into a test
  file is still caught.
- Footnote, not a reason to switch today: gitleaks has a drop-in successor,
  Betterleaks (see "Tool status"). Revisit periodically; drop-in
  compatibility means switching later costs little.

Ref: gitleaks (https://github.com/gitleaks/gitleaks; CLI subcommands, config
schema).

## Lint and format by language

| Language | Format | Lint | Extra |
|---|---|---|---|
| Go | gofumpt | golangci-lint v2 (explicit `linters.enable` list) + staticcheck | — |
| Rust | rustfmt (Google Rust Style Guide settings) | clippy (default groups → deny, cherry-picked pedantic/nursery via `[lints.clippy]`) | cargo-deny, cargo-audit |
| TypeScript | oxfmt | oxlint (`templates/oxlintrc.json.example`) + tsgolint (type-aware) | Biome — fallback only |
| React | oxfmt | as TypeScript, with native react/react-hooks rules (`templates/oxlintrc.react.json.example`) | |
| Svelte | oxfmt (`.oxfmtrc.json`, `svelte: true` + install `svelte` pkg) | oxlint (script blocks only) + eslint-plugin-svelte (template-syntax gap) | |
| Solid | oxfmt | as TypeScript, plus eslint-plugin-solid through oxlint's `jsPlugins` (alpha; no native oxlint plugin; `templates/oxlintrc.solid.json.example`) | |

Why oxlint/oxfmt over `typescript-eslint`+Prettier or Biome: `tsgolint`
(oxlint's type-aware engine) is a separate Go binary built on
`typescript-go` — TS7's own "Corsa" engine, not the old tsc programmatic
API — so it works natively with a TS7 baseline instead of forcing the 6.x
carve-out `typescript-eslint` would need (see "TypeScript version vs.
TS-API tools" below). Use `strict-type-checked` + `stylistic-type-checked`
as the reference severity bar for "maximal strictness". The oxlint
ESLint-plugin compatibility layer is unproven: treat it as not
load-bearing, except for `eslint-plugin-solid` (verified, see the "oxlint
Solid plugin" row in "Tool status"; pin oxlint). Biome has its own type-aware inference and framework
lint domains (see "Tool status"), so it is the fallback if oxlint's
plugin layer proves unstable for a project — not a co-equal default.
Maturity, coverage numbers, and dates are in "Tool status"; re-check them on
version bumps, same as the config-schema caveat in the oxlint template.

A project MAY enforce "the domain imports nothing from the edges"
(principles.md "Dependency direction") mechanically: scope
`no-restricted-imports` and `no-restricted-globals` to the domain directory
with an `overrides` entry (`src/domain/**` layer-first, `src/*/domain/**`
feature-first); see the commented example in
`templates/oxlintrc.json.example`.

## Package manager (JavaScript/TypeScript)

The package manager (npm, pnpm, Yarn, Bun) is a layer-3 choice with no
default: the project records its pick and the reason in its CLAUDE.md or
README. The rules below hold whichever is picked; a recorded choice of
manager does not override them. With nothing recorded, the committed
lockfile names the manager in use, so record it; a repo with neither has no
pick yet, and the project makes one before the first install. The setting
names for each manager are in "Tool status".

- **Pin.** `package.json` MUST name the manager in `packageManager` at an
  exact version (`<name>@<x.y.z>`, no range). Otherwise each machine and CI
  may run a different version, with different lockfile output and different
  security defaults. Not every environment acts on the field (see "Tool
  status"), so a developer machine, CI or build setup that ignores it
  installs that same version explicitly.
- **Lockfile.** The lockfile MUST be committed, and only the chosen
  manager's. A CI or deploy install SHOULD use the frozen mode, which fails
  when the lockfile and `package.json` disagree instead of rewriting the
  lockfile.
- **Install scripts.** A dependency's install scripts MUST run only if the
  package is on an allowlist committed in the repo; NEVER use the allow-all
  switch. Adding an entry is a reviewed change. If the manager ships its own
  trusted list, the project sets its own list so that the built-in one does
  not apply. Install scripts run arbitrary code on the developer's machine
  and in CI before any of the project's code does.
- **Wait period.** The repo config MUST set a non-zero minimum release age,
  so a version published moments ago is not resolved; one day is a
  reasonable start. Units differ per manager, so take the value from its row
  in "Tool status". Set it explicitly even where the manager's default is
  on, so it does not depend on the version. A compromised release is often
  found and pulled soon after it is published. An urgent security fix MAY be
  exempted by exact version, or by package name where the manager supports
  only names (npm). The exemption MUST be removed once the wait has passed:
  a name-only one lets every later release of that package skip the wait.

Ref: house rule (no external source); the product facts and their sources
are in "Tool status".

## Tool status (as of: per row)

The single home for dated tool-status facts. Other files point here; update
the row and its date when the fact changes.

| Tool | Status | As of |
|---|---|---|
| gitleaks | Core binary is MIT OSS (only the `gitleaks-action` wrapper became source-available in v2.0.0, irrelevant when the binary is invoked directly). gitleaks itself is feature-complete and receives security patches only; its successor is **Betterleaks** (source: gitleaks README, https://github.com/gitleaks/gitleaks). | 2026-12 |
| gitleaks `detect`/`protect` | Deprecated (hidden from `--help`, still functional) in favor of `git`/`dir`/`stdin` | v8.19.0 |
| oxlint JS-plugin layer (ESLint v9+ plugin API) | Alpha; existing plugins "should mostly work"; the `import` plugin (`import/no-cycle`) stays behind it | 2026-12 |
| oxlint type-aware linting (tsgolint) | Stable, announced 2026-07-22 (https://oxc.rs/blog/2026-07-22-type-aware-linting-stable) | 2026-12 |
| oxfmt | Beta since 2026-02-24; still 0.x (`oxfmt_v0.81.0`, 2026-11-30) (https://github.com/oxc-project/oxc/releases) | 2026-12 |
| tsgolint | Covers 61/63 of `typescript-eslint`'s type-aware rules (tsgolint README) | 2026-12 |
| oxc `.svelte` template linting | Not shipped: only `<script>` blocks are linted (https://oxc.rs/compatibility). The oxlint JS-plugins alpha post says limited support for frameworks' custom file formats is "coming later this year" (https://oxc.rs/blog/2026-03-11-oxlint-js-plugins-alpha); no date for template linting. Formatting `.svelte` is separate (oxfmt, "Framework gaps") | 2026-12 |
| pgtyped | Last npm release `@pgtyped/cli` 2.4.3 (2025-03-15; https://registry.npmjs.org/@pgtyped/cli). Check upstream activity before adopting in a new project | 2026-12 |
| rustfmt `hex_literal_case` | Stable since rustfmt 1.10.0 (rust-lang/rustfmt#6935, merged 2026-06-11, contained in the `v1.10.0` tag), first shipped with Rust 1.99.0. Older toolchains (Rust ≤ 1.98) warn `unstable features are only available in nightly channel` and ignore it; omit `rustfmt.toml` there. Check option stability through a `rustfmt.toml`, not `--config`, which skips rustfmt's stable-only check | rustfmt 1.10.0 (2026-12) |
| gitleaks version pinning | lefthook runs the `gitleaks` binary found on `PATH` and has no option to install or pin tool binaries (https://lefthook.dev/configuration/); pin the version through the install method (a version-pinning tool such as mise or aqua, a pinned release binary, or a pinned Docker image tag) | 2026-11 |
| oxlint Solid plugin | No native plugin (oxc `crates/oxc_linter/src/rules` has no `solid` directory); the upstream request oxc-project/oxc#13894 was closed on 2025-11-21. Run `eslint-plugin-solid` through oxlint's `jsPlugins` instead (`templates/oxlintrc.solid.json.example`): the plugin treats ESLint as an optional peer since 0.19.0 and runs under oxlint's `jsPlugins` unmodified since 0.15.0 (eslint-plugin-solid release notes; `engines.node` is `>=22`). Verified on oxlint 1.96.0 + eslint-plugin-solid 0.20.1 + solid-js 2.0.4 + TypeScript 7.0.2 with no ESLint installed: 28 of the 29 `configs/v2` rules fired on violation files with no crash, `solid/jsx-uses-vars` loaded (observable only through an unused-vars rule), a clean file gave no `solid/` output, and `tsc --noEmit` passed. `.oxlintrc.json` cannot import the plugin's JS preset, so the rules are listed by hand, and without `settings.solid.version: 2` they run in 1.x mode. This rests on the alpha JS-plugin layer (row above): pin oxlint and re-run lint after upgrading. | 2026-12 |
| Solid 2.0 toolchain | solid-js 2.0.4 is `latest` on npm. `@solidjs/vite-plugin` 3.0.0 and 3.0.1 (both 2026-11-17) are stable and peer on `solid-js`, `@solidjs/web` and `@solidjs/babel-plugin` `^2.0.0`, with a `start: {}` mode (generated entries, streaming SSR in dev; https://github.com/solidjs/vite-plugin-solid/releases). It replaces `vite-plugin-solid`, whose `latest` 2.11.17 peers on `solid-js ^1.7.2`. `@solidjs/start` `latest` (2.2.4) peers on `solid-js ^1.9.15`. `eslint-plugin-solid` 0.20.1 ships `configs/v2` and `configs/v2-strict` (https://registry.npmjs.org/eslint-plugin-solid/latest) | 2026-12 |
| TypeScript 7 | Native compiler, GA July 2026; `latest` is 7.0.2; 7.0 has no stable programmatic API (planned for 7.1, in beta since 2026-10-20); typescript-eslint supports `<6.1.0` | 2026-12 |
| Biome | Own type-aware inference; has react-hooks-equivalent rules (`useExhaustiveDependencies`, `useHookAtTopLevel`: https://biomejs.dev/linter/rules/use-exhaustive-dependencies/) and Solid and Svelte lint domains (https://biomejs.dev/linter/domains/); Svelte language support is labelled experimental | 2026-12 |
| google/wire | Archived, unmaintained | 2025-08 |
| Brand constructor without `as` (`languages/typescript.md` Domain modelling, Boundaries) | Verified on TypeScript 7.0.2, zod 4.6.7, oxlint 1.97.0, oxlint-tsgolint 7.0.2009 with the shipped `templates/tsconfig.json.example` and `templates/oxlintrc.json.example`: `tsc` exits 0 and `oxlint --type-aware --type-check --deny-warnings` exits 0 on the type-guard form and the `.transform` + `ctx.issues.push` + `z.NEVER` schema; a bare `s as UserId` fails with `typescript/no-unsafe-type-assertion`; `safeParse` rejects an empty id. `.refine(isUserId)` also narrows on 4.6.7, but type-predicate narrowing in `.refine` was added in zod 4.3.0 (release notes, https://github.com/colinhacks/zod/releases/tag/v4.3.0) | 2026-12 |
| Svelte cast rule (`templates/eslint.svelte.config.example`) | Verified on TypeScript 6.0.3, typescript-eslint 8.75.0, eslint 10.16.0, eslint-plugin-svelte 3.24.1, svelte 5.60.2 with the template's config, which sets `@typescript-eslint/no-unsafe-type-assertion` at error: it reports `raw as UserId` in a `.ts` file, a `.svelte.ts` file, a `.svelte` script block and a `.svelte` template expression; the type-guard brand constructor, a widening `as string` and `as const` give no finding | 2026-12 |
| Package manager: npm | Dependency install scripts are blocked by default since 12.0.0 (2026-07-08; https://github.com/npm/cli/releases/tag/v12.0.0); the allowlist is `allowScripts` in `package.json` (https://docs.npmjs.com/cli/v12/commands/npm-install-scripts). On 11.x (use 11.18.0 or later, https://github.com/npm/cli/releases/tag/v11.18.0) `allowScripts` alone only warns about an unlisted script and still runs it, so add `strict-allow-scripts=true` in `.npmrc` to make the install fail (https://docs.npmjs.com/cli/v11/using-npm/config). `ignore-scripts=true` blocks every script specified in `package.json` files, the project's own included, so use it only when the allowlist is empty. The allow-all switch, banned here, is `dangerously-allow-all-scripts`. Minimum release age: `min-release-age` in `.npmrc`, in days (one day: `min-release-age=1`), since 11.10.0, off by default (https://github.com/npm/cli/releases/tag/v11.10.0; https://docs.npmjs.com/cli/v12/using-npm/config); exemption: `min-release-age-exclude` (package names or globs). Frozen install: `npm ci` | 2026-12 |
| Package manager: pnpm | Scripts are blocked unless the package is in `allowBuilds` in `pnpm-workspace.yaml` (https://pnpm.io/settings/build); before 11 the allowlist was `onlyBuiltDependencies`. The allow-all switch, banned here, is `dangerouslyAllowAllBuilds`. Minimum release age: `minimumReleaseAge` in `pnpm-workspace.yaml`, in minutes (one day: `minimumReleaseAge: 1440`), since 10.16, default one day since 11.0.0 (https://github.com/pnpm/pnpm/releases/tag/v11.0.0; https://pnpm.io/settings/dependency-resolution). The built-in default is non-strict: when no older version matches, pnpm falls back to a too-new one; an explicit value is strict (`minimumReleaseAgeStrict`, true by default then). Exemption: `minimumReleaseAgeExclude`, by package name, with versions allowed. Frozen install: `pnpm install --frozen-lockfile`. Switches itself to the `packageManager` version by default (https://pnpm.io/settings/cli) | 2026-12 |
| Package manager: Yarn (Berry) | `enableScripts: false` is the default since 4.14; per-package allow through `dependenciesMeta` in `package.json`, an allowlist only while `enableScripts` is false (https://yarnpkg.com/features/security; https://yarnpkg.com/configuration/yarnrc). The allow-all switch, banned here, is `enableScripts: true`. Minimum release age: `npmMinimalAgeGate` in `.yarnrc.yml` (one day: `npmMinimalAgeGate: 1d`), default `1d` since 4.15.0 (https://github.com/yarnpkg/berry/releases/tag/%40yarnpkg%2Fcli%2F4.15.0); exemption: `npmPreapprovedPackages`. Frozen install: `yarn install --immutable` | 2026-12 |
| Package manager: Bun | Runs scripts only for `trustedDependencies` in `package.json`, but when that field is absent a built-in list of popular npm packages is trusted; `trustedDependencies: []` turns the list off (https://bun.com/docs/pm/lifecycle). Its docs list no allow-all switch. Minimum release age: `install.minimumReleaseAge` in `bunfig.toml`, in seconds (one day: `minimumReleaseAge = 86400`), off by default (https://bun.com/docs/pm/cli/install; https://bun.com/docs/runtime/bunfig); exemption: `install.minimumReleaseAgeExcludes`. Frozen install: `bun ci` | 2026-12 |
| Who reads `packageManager` | Corepack covers npm, pnpm and Yarn, not Bun, installs its npm shim only on request (`corepack enable npm`), and is not bundled with Node.js from 25.0.0 (https://github.com/nodejs/corepack#readme). npm's own docs describe `devEngines.packageManager`, not this field (https://docs.npmjs.com/cli/v12/configuring-npm/package-json). Cloudflare Workers Builds sets the npm, pnpm, Yarn and Bun version from the field and needs an exact version (https://developers.cloudflare.com/workers/ci-cd/builds/build-image/) | 2026-12 |
| clippy `allow-*-in-tests` keys | rust-clippy#16786 (integration-test detection in `is_in_test`) merged 2026-09-07 and is listed in the Rust 1.100 clippy changelog (`unwrap_used`). rust-clippy#13981 is still open; coverage of `tests/` helpers, `examples/` and `benches/` is unconfirmed on current stable. Re-check before relaxing the deny (https://github.com/rust-lang/rust-clippy/issues/13981) | clippy 0.1.100 (2026-12) |

### TypeScript version vs. TS-API tools

The TS 6.x pin below applies only to projects that use Svelte or another tool
that consumes the TypeScript programmatic API; every other TypeScript project
uses TS 7.

Tools that consume the TypeScript programmatic API (`typescript-eslint`,
`svelte-check`, Svelte/Vue/Astro/MDX integrations, language-service plugins)
need TS 6.x until 7.1 ships a stable API. Svelte projects depend on that API
through ESLint (`templates/eslint.svelte.config.example`) and therefore MUST
stay on TS 6.x until then; React, Solid and backend TypeScript projects lint
with oxlint + tsgolint and use TS 7. Solid has no ESLint step:
`eslint-plugin-solid` runs through oxlint's `jsPlugins`
(`templates/oxlintrc.solid.json.example`) and does not touch the TS API.

Type-aware oxlint (`oxlint --type-aware`, via tsgolint) requires TS 7.0+
(https://oxc.rs/docs/guide/usage/linter/type-aware.html), so a TS 6.x project
cannot rely on it. There, type errors come from `tsc --noEmit` or
`svelte-check` (a separate lefthook job, see
`templates/lefthook.yaml.example`), and type-aware lint rules such as
`no-floating-promises` must come from `typescript-eslint` in the project's
ESLint config. The Svelte ESLint template enables
`@typescript-eslint/no-floating-promises`,
`@typescript-eslint/no-unsafe-type-assertion` and
`@typescript-eslint/switch-exhaustiveness-check` at error (with
`projectService`), not the whole `recommendedTypeChecked` preset; a TS 6.x
project that wants further type-aware rules adds them itself.

## The `(enforced: ...)` convention

- When a MUST/NEVER rule in a language file has an off-the-shelf
  linter/formatter/compiler-flag equivalent, the rule keeps its prose (WHY,
  Bad/Good examples) and gets a trailing `(enforced: tool/rule-name)`
  pointer to the config that makes it mechanical. This lets an AI agent
  reading a language file also know which violations a hook will actually
  catch versus which still rely on code review.
- Some rules are architectural judgment calls with no tool (dependency
  direction, "consumer owns the port", DI-container bans). Those stay
  prose-only; don't invent a fake enforcement tag for them. (Dependency
  direction is only partly mechanical: Go's `depguard` rule is tagged in
  `languages/go.md`; the oxlint `overrides` example above is opt-in and
  bans only listed imports, so the TypeScript rule carries no tag.)
- A directory-naming ban (Go's `pkg/`, TypeScript's `src/utils/`-by-kind)
  has no linter equivalent, existing linters check import paths and
  identifiers, not directory names. Enforce these with a plain glob-scoped
  lefthook job that always fails when a matching path is staged, see the
  `*-layout-ban` jobs in `templates/lefthook.yaml.example`.

## Principles and their checks

Which principle has a mechanical check, and where it is tagged or described.
The language files' enforced tags are the source of truth for rule names; this
table only points at their sections and never copies a name. pstack: the
owner's installed principle-* skill set (dotfiles). The "pstack counterpart"
column gives the matching pstack principle, or "none".

| Principle | pstack counterpart | Checked by (language-file sections) | Review-only part |
|---|---|---|---|
| Dependency direction (`principles.md` "Dependency direction") | principle-boundary-discipline | Go: "Domain modelling" (the dependency-direction tag). TypeScript: the opt-in `overrides` in `templates/oxlintrc.json.example`, untagged. Rust: none | Consumer-owned ports, what counts as an edge; all of it in Rust |
| Composition root, no global state | none | Go: "Composition and dependency injection" | Wiring in one place, no DI container, in every language |
| Config read once at the root | none | TypeScript: opt-in, domain directory only (the commented `no-restricted-globals` example in `templates/oxlintrc.json.example`). Go, Rust: review-only | Who reads the environment, and where, in Go and Rust |
| Parse, don't validate; no casts | principle-type-system-discipline | TypeScript: "Compiler baseline" (no `any`, narrowing casts) | Whether a boundary yields a typed value or an error; whether a disabled cast's reason is true |
| Exhaustiveness | principle-type-system-discipline | TypeScript: "Domain modelling". Rust: the compiler | Wildcard arms that hide a new variant |
| Domain modelling, newtypes | principle-model-the-domain | Mostly none | Almost all of it |
| Errors as values | none | Go, Rust, TypeScript: "Error handling" | Translating errors once at each boundary |
| Suppressions carry a reason (separate from the comment policy in `comments.md`) | none | Go: "Tooling". Rust: "Tooling" | Whether the stated reason is true |
| Tests assert behavior, not implementation | principle-test-behavior-not-implementation | Go: "Testing" | Seams faked, public API tested, in all languages; expected values taken from the requirement; errors asserted by type or code |
| Package manager: pin, lockfile, install-script allowlist, release-age wait ("Package manager (JavaScript/TypeScript)") | none | None (no template) | All of it, at the config named in "Tool status" |
| Zero-warnings gate, secret scanning | none | This file: "Maximal strictness stance", "Secret scanning (mandatory)" | Changes to `.gitleaksignore` and the hook file |

Type-aware oxlint (tsgolint) runs only in TS 7 repos; Svelte repos, on TS
6.x, get the floating-promise, narrowing-cast and switch-exhaustiveness rules
from the ESLint template instead (see "TypeScript version vs. TS-API tools").

## Maximal strictness stance

- Every language's lint/format check is a zero-warnings gate in the
  pre-commit hook: a warning fails the commit exactly like an error. This
  is the mandatory floor.
- If a project also runs CI, CI SHOULD apply the same zero-warnings gate —
  but this repo does not mandate that a project have CI at all (a local
  pre-commit hook is bypassable only by the documented human-only emergency
  exception above, and CI is a separate, not-required, backstop).
- Checks that are "CI only" in these guides (codegen drift check and spec
  lint in `patterns/codegen.md`, `cargo deny` / `cargo audit` in
  `languages/rust.md`) are too slow or tool-heavy for pre-commit, not
  optional. A project without CI MUST run them from a lefthook `pre-push`
  job instead (commented examples in `templates/lefthook.yaml.example`).
- Deliberate exceptions to the zero-warnings gate, each by decision:
  - `gofumpt` auto-fixes (`-w` + `stage_fixed`) instead of failing: its
    rewrite is deterministic and semantics-free, so auto-fixing loses
    nothing and saves a round trip.
  - `oxfmt` MAY run in write mode with `stage_fixed: true` instead of
    `--check`, only if (a) the oxfmt version is pinned exactly (no range) in
    `package.json`, and (b) the format job and every job that reads the
    same files (oxlint, and eslint/`svelte-check` where present) sit in one
    `piped: true` group, format first, so no linter reads a file
    mid-rewrite (in parallel it would). CI, where present, keeps
    `oxfmt --check`: write mode exits 0, so a copied write-mode command
    would never fail there. oxfmt is beta (see "Tool status"), so it is not
    assumed semantics-free: its output is deterministic for a pinned
    version, and the pin is what makes the auto-fix reviewable. See the
    commented piped example in `templates/lefthook.yaml.example`.
  - `cargo-deny` `bans.multiple-versions = "warn"`
    (`templates/deny.toml.example`): duplicate transitive versions are often
    unfixable by the project itself, so they warn instead of blocking.
- Concrete flag lists ("what maximal strictness means") live in each
  language file's own `## Tooling` section — not duplicated here. Read that
  file too when this one was auto-loaded on its own.

## Framework gaps (Svelte / Solid)

Applies only to projects that use Svelte or Solid.

- **Lint**: oxlint has no template-syntax linting for `.svelte` files yet
  (only `<script>` blocks are covered), and Solid has no built-in oxlint
  plugin (status: "Tool status"). Solid's gap is covered by
  `eslint-plugin-solid` running through oxlint's JS-plugin layer
  (`templates/oxlintrc.solid.json.example`; alpha, so pin oxlint and re-run
  lint on upgrades); no ESLint step, so Solid stays on the TS 7 baseline.
  Svelte keeps `eslint-plugin-svelte` running via oxlint's JS-plugin layer or
  as a plain ESLint fallback step (`templates/eslint.svelte.config.example`)
  until native support ships; that ESLint step ties Svelte projects to TS 6.x
  (see "TypeScript version vs. TS-API tools").
- **Format**: this is NOT a Svelte gap. `oxfmt` bundles
  `prettier-plugin-svelte` and formats `.svelte` files given `svelte: true`
  in `.oxfmtrc.json`; the only setup requirement is installing the
  `svelte` package yourself (oxfmt doesn't auto-install it). Solid is plain
  TSX and was never a gap either.

## Anti-patterns AI agents produce around tooling

1. **Reaching for `--no-verify`/`LEFTHOOK=0`/`LEFTHOOK_EXCLUDE`** the moment a hook fails, instead
   of fixing the finding. The bypass is a human-only emergency exception
   with a recorded follow-up; an agent NEVER uses it, and "the linter is
   being annoying" is not an emergency.
2. **Blanket-enabling `clippy::pedantic`/`clippy::nursery`** (or an
   equivalent "turn everything on" lint group) instead of cherry-picking —
   floods the diff with unrelated warnings and buries the ones that matter.
   Exception, by decision: the TypeScript template enables oxlint's
   `pedantic`, `perf` and `style` categories as a whole
   (`templates/oxlintrc.json.example`). The template keeps the categories at
   `error` and turns off, rule by rule with a reason, those that reject code
   the guides present as Good; a further noisy rule gets the same treatment,
   the category stays. The React template does not enable `react-perf`: its
   rules would demand manual memoization the React Compiler makes unnecessary.
3. **Allowlisting a real leaked secret** in `.gitleaks.toml` instead of
   rotating the credential. An allowlist entry is for known non-secrets,
   NEVER for "this one is fine because it's already committed."
4. **Unpinned lint-tool versions**: CI (or a teammate's machine) resolves a
   newer linter release mid-project and the diff fills with unrelated
   reformatting/rule-drift noise. Pin, and upgrade as a deliberate change —
   the same discipline `patterns/codegen.md` requires for generators.
5. **Linting or formatting generated/vendored files**: they were never
   meant to pass hand-written-code lint rules. Exclude them per
   `patterns/codegen.md`'s "mark generated, exclude from lint" rule instead
   of adding per-file suppressions.

Ref: golangci-lint configuration, v2 configuration model
(https://golangci-lint.run/docs/configuration/); Clippy lints, lint groups
(https://doc.rust-lang.org/clippy/lints.html); RustSec
(https://rustsec.org/); cargo-deny
(https://github.com/EmbarkStudios/cargo-deny); Oxlint
(https://oxc.rs/docs/guide/usage/linter), Oxfmt
(https://oxc.rs/docs/guide/usage/formatter) and compatibility
(https://oxc.rs/compatibility); Biome (https://biomejs.dev/).
