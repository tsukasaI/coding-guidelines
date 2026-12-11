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
(for Rust, `languages/rust-tooling.md`; for TypeScript, also
`languages/typescript-reference.md`) and the Tools row.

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
- Pin the gitleaks version through its install method: lefthook runs whatever
  binary is on `PATH` and cannot pin it (see the "gitleaks version pinning"
  row in `patterns/tool-status.md`).
- Footnote, not a reason to switch today: gitleaks has a drop-in successor,
  Betterleaks (see `patterns/tool-status.md`). Revisit periodically; drop-in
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
Solid plugin" row in `patterns/tool-status.md`; pin oxlint). Biome has its
own type-aware inference and framework lint domains (see
`patterns/tool-status.md`), so it is the fallback if oxlint's
plugin layer proves unstable for a project — not a co-equal default.
Maturity, coverage numbers, and dates are in `patterns/tool-status.md`;
re-check them on version bumps, same as the config-schema caveat in the
oxlint template.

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
names for each manager are in `patterns/tool-status.md`; read its row for the
manager in use before writing the config.

- **Pin.** `package.json` MUST name the manager in `packageManager` at an
  exact version (`<name>@<x.y.z>`, no range). Otherwise each machine and CI
  may run a different version, with different lockfile output and different
  security defaults. Not every environment acts on the field (see
  `patterns/tool-status.md`), so a developer machine, CI or build setup that
  ignores it installs that same version explicitly.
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
  in `patterns/tool-status.md`. Set it explicitly even where the manager's
  default is on, so it does not depend on the version. A compromised release
  is often found and pulled soon after it is published. An urgent security
  fix MAY be exempted by exact version, or by package name where the manager
  supports only names (npm). The exemption MUST be removed once the wait has
  passed: a name-only one lets every later release of that package skip the
  wait.

Ref: house rule (no external source); the product facts and their sources
are in `patterns/tool-status.md`.

## TypeScript version vs. TS-API tools

The TS 6.x pin below applies only to projects that use Svelte or another tool
that consumes the TypeScript programmatic API; every other TypeScript project
uses TS 7.

Tools that consume the TypeScript programmatic API (`typescript-eslint`,
`svelte-check`, Svelte/Vue/Astro/MDX integrations, Angular template checking,
webpack loaders, language-service plugins) need TS 6.x until 7.1 ships a
stable API. Svelte projects depend on that API through ESLint
(`templates/eslint.svelte.config.example`) and therefore MUST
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
  linter/formatter/compiler-flag equivalent, the rule keeps its prose (the WHY
  and Bad/Good examples may sit in the language's reference file) and gets a
  trailing `(enforced: tool/rule-name)` pointer to the config that makes it
  mechanical. This lets an AI agent reading a language file also know which
  violations a hook will actually catch versus which still rely on code
  review.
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
| Package manager: pin, lockfile, install-script allowlist, release-age wait ("Package manager (JavaScript/TypeScript)") | none | None (no template) | All of it, at the config named in `patterns/tool-status.md` |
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
  `languages/rust-tooling.md`) are too slow or tool-heavy for pre-commit, not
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
    would never fail there. oxfmt is beta (see `patterns/tool-status.md`),
    so it is not assumed semantics-free: its output is deterministic for a
    pinned version, and the pin is what makes the auto-fix reviewable. See
    the commented piped example in `templates/lefthook.yaml.example`.
  - `cargo-deny` `bans.multiple-versions = "warn"`
    (`templates/deny.toml.example`): duplicate transitive versions are often
    unfixable by the project itself, so they warn instead of blocking.
- Concrete flag lists ("what maximal strictness means") live in each
  language file's own `## Tooling` section (for Rust, `languages/rust-tooling.md`;
  for TypeScript, also `languages/typescript-reference.md`)
  — not duplicated here. Read that file too when this one was auto-loaded on
  its own.

## Framework gaps (Svelte / Solid)

Applies only to projects that use Svelte or Solid.

- **Lint**: oxlint has no template-syntax linting for `.svelte` files yet
  (only `<script>` blocks are covered), and Solid has no built-in oxlint
  plugin (status: `patterns/tool-status.md`). Solid's gap is covered by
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
