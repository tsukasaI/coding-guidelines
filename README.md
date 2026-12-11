# coding-guidelines

Defaults for backend (TypeScript, Go, Rust) and frontend (React, Svelte, Solid)
work. Principles and language idiom always apply; the product choices are
defaults a project may replace by recording its own choice, with its reason.
The primary consumer is an AI coding agent that loads these files as context
from a project's `CLAUDE.md` / `AGENTS.md`; the secondary consumer is a human
studying the architecture decisions.

Rules are normative (MUST / MUST NOT / SHOULD / MAY / NEVER), grounded in
primary sources (official docs, style guides, and team blogs), and kept short
enough to load selectively. The words follow
[RFC 2119](https://www.rfc-editor.org/rfc/rfc2119): MUST is an absolute
requirement, MUST NOT an absolute prohibition, SHOULD a strong default that
may be departed from for a stated reason, and MAY a truly optional choice.
NEVER is this repository's emphatic form of MUST NOT, used where a rule
is a hard ban. Where a rule follows from a specific source, its section
ends with a reference line of URLs; where the rule is this repository's own
judgment, the line reads `Ref: house rule (no external source).` A guide with
an on-demand reference file (`languages/typescript-reference.md`) may keep
its `Ref:` lines there. A MUST that
states a layer-3 choice (see "Layers") is a default that a recorded choice
replaces; it is not an absolute requirement.

## Layers

Every rule belongs to one layer or to one of the two groups below. The test:
does the rule stay correct if the stack is swapped?

1. **Principles**: language-independent (`principles.md`, `comments.md`,
   `frontend/common.md` except the products its Testing section names, and
   the stack-independent sections of `patterns/`). Never overridden.
2. **Language idiom**: what a language's own ecosystem treats as standard
   (for example `thiserror`/`anyhow` in Rust, or the package-manager rules in
   `patterns/tooling.md` for JavaScript). Never overridden.
3. **Choice**: which product to use: the frontend framework, the schema
   library (zod/valibot), the HTTP framework (Fastify), the query and
   migration tools (pgtyped, sqlc, sqlx, kysely, golang-migrate, goose), the
   runtime (e.g. Workers/D1), test libraries (Testing Library, MSW), the
   JavaScript package manager (npm, pnpm, Yarn, Bun). A project that records
   a different choice, with its reason, in its CLAUDE.md or README follows
   that instead. zod is a choice because TypeScript has no standard
   equivalent. The package manager has no default yet, so each project
   records its pick and the reason; the rules around it always apply
   (`patterns/tooling.md`, "Package manager").

Two further groups sit beside the layers:

- **Rules that depend on a layer-3 choice**: the rules in the Svelte, React
  and Solid guides (a library product those guides name, such as a query or
  test library, is still a layer-3 choice), the D1 bind rules, "Svelte stays
  on TS 6.x". They apply only to projects that made that choice, and are not
  overridable.
- **Fixed tools** (oxlint, oxfmt, tsgolint, golangci-lint, gofumpt, clippy,
  rustfmt, cargo-deny, cargo-audit, lefthook, gitleaks; plus, once the
  framework is chosen, eslint-plugin-svelte, svelte-check and
  eslint-plugin-solid) are the same in every repo of that language and stay
  MUST. The only exits are the two that `patterns/tooling.md` defines: the
  recorded lefthook exception ("Pre-commit mechanism") and the Biome fallback
  ("Lint and format by language"). A TS 6.x Svelte repo cannot run tsgolint
  and uses ESLint with typescript-eslint per the Svelte template.

Overriding covers only which product, never whether a rule applies.

## How to consume this repo

**AI agents** — load the minimum set for the task at hand:

| Task | Load |
|---|---|
| Any backend/shared code change | `principles.md`, `comments.md` + the language file for the task's language |
| Go service | `principles.md`, `languages/go.md` |
| Rust service/library | `principles.md`, `languages/rust.md` |
| TypeScript backend/shared code | `principles.md`, `languages/typescript.md` |
| React UI | `principles.md`, `languages/typescript.md`, `frontend/common.md`, `frontend/react.md` |
| Svelte UI | `principles.md`, `languages/typescript.md`, `frontend/common.md`, `frontend/svelte.md` |
| Solid UI | `principles.md`, `languages/typescript.md`, `frontend/common.md`, `frontend/solid.md` |
| Architecture / layout decisions | `principles.md` first, then the language file |
| DB access / schema change | `principles.md`, the language file, `patterns/persistence.md` |
| HTTP endpoint or API client | `principles.md`, the language file, `patterns/http.md` |
| Setting up OpenAPI/SQL codegen | `patterns/codegen.md` + the language file |
| Setting up or auditing lint/format/pre-commit tooling | `patterns/tooling.md` + the language file(s); for Rust also `languages/rust-tooling.md`, for TypeScript also `languages/typescript-reference.md` |
| Choosing a JavaScript package manager, adding or upgrading a dependency, or writing an install step | `patterns/tooling.md` + the manager's row in `patterns/tool-status.md` |

`comments.md` goes with every row that writes code or config; no row replaces
it.

When several rows match, load the union of the matching rows; a more specific
row replaces the general one it extends. Do not load all files at
once; each language file is self-contained on top of `principles.md` and
`comments.md`; Rust's lint and format configuration is in
`languages/rust-tooling.md`, and TypeScript's examples, sources and lint
configuration are in `languages/typescript-reference.md`. See
`templates/CLAUDE.md.example` for how a project should reference this repo.

**Auto-loading in Claude Code.** The owner's dotfiles mirror this whole repo
at `~/.claude/coding-guidelines/`: the Mac links it to a checkout, cloud
sessions copy a clone of `main`. The files listed in `install/autoload.txt`
are additionally linked into `~/.claude/rules/coding-guidelines/` (the path
with `/` replaced by `-`, pointing into the mirror), so they load through
their `paths:` frontmatter, only when a matching file is read: `principles.md`
on application source, not on shell, Nix or Lua config; `comments.md` on code
and toml/yaml config; the language files on their source files;
`frontend/common.md` and `frontend/svelte.md` on UI files;
`patterns/persistence.md` on SQL, migrations and store adapters;
`patterns/tooling.md` on lint, format, hook and secret-scanning config. Each
file's `paths:` frontmatter is the source of truth for which files trigger it,
and `install/autoload.txt` for what auto-loads: a guide with `paths:`
frontmatter MUST be listed there (`scripts/check-install-lists.sh` checks it).
Each listed guide stays at or under 24,000 bytes, checked by the same script;
material beyond that goes to an on-demand file.
Every path a guide mentions (other guides, `templates/...`) resolves from the
single root `~/.claude/coding-guidelines/`, so a project names any guide as
`~/.claude/coding-guidelines/<path>`, with no submodule and no `~/engineer`
path. A project names explicitly only what extensions cannot select:
`~/.claude/coding-guidelines/frontend/react.md` or
`~/.claude/coding-guidelines/frontend/solid.md` (both use `.tsx`),
`~/.claude/coding-guidelines/patterns/http.md` and
`~/.claude/coding-guidelines/patterns/codegen.md`. For files that an
auto-loaded guide's `paths:` do not match, add a project rule
(`.claude/rules/`, with `paths:`) or a CLAUDE.md line naming the guide by its
`~/.claude/coding-guidelines/` path. Examples: persistence adapters with other
file names; a vanilla-TS UI, which `frontend/common.md`'s globs miss.

**Ownership boundary.** This repo owns what code should look like: principles,
language and framework conventions, patterns, and lint/format/CI settings. How
an AI agent behaves (permissions, git workflow, review process, precedence
when existing code violates a rule here) belongs to the agent's own
configuration, and this repo does not restate it.

Deliberate exceptions, kept here because each is inseparable from the code
rule it qualifies:

- The hook-bypass policy in `patterns/tooling.md` (humans only, NEVER
  agents): it defines what "hooks are a zero-warnings gate" means.
- The requester-communication clauses of the reuse ladder in `principles.md`
  ("name what you skipped" and "anything the requester explicitly asked
  for"): they bound what the ladder may cut.
- The override procedure for a layer-3 choice: record the choice and its
  reason in the project's `CLAUDE.md` or README (the "Stack choices and
  reasons" slot in `templates/CLAUDE.md.example`). The fixed tools have only
  the two exits named under "Layers".

**Humans** — read `principles.md` end to end once; treat the guide files as
lookup references. Language files cover project layout, composition/DI, domain
modelling, error handling, and testing; frontend files cover component
boundaries, state management, data fetching, and context/global state. Every
guide ends with the anti-patterns AI agents most often produce in that stack,
except the on-demand reference files (`languages/rust-tooling.md`,
`languages/typescript-reference.md`, `patterns/tool-status.md`).

## Philosophy (summary; rules live in `principles.md`)

1. [Dependencies point inward](principles.md#dependency-direction): the domain imports nothing from the edges.
2. [One composition root](principles.md#composition-root): all wiring in one place, no DI containers.
3. [Consumers own their ports](principles.md#dependency-direction); adapters implement them at the edge.
4. [Parse, don't validate](principles.md#parse-dont-validate): boundaries yield typed values or errors, once.
5. [Invalid states unrepresentable](principles.md#parse-dont-validate) before runtime checks.
6. [Errors are values](principles.md#errors-as-values); panics are for bugs.
7. [Translate errors at boundaries](principles.md#errors-as-values), handle each exactly once.
8. [Test public APIs](principles.md#testing-policy); fake only at architectural seams.
9. [Derive, don't sync](frontend/common.md#derive-dont-sync): UI state is computed, not mirrored.
10. [Simplicity](principles.md#simplicity): pay for abstractions; climb the reuse ladder first.

## Layout

```
principles.md            language-agnostic core (read first)
comments.md              comment policy (why-not only, doc-comment rules)
languages/go.md          Go
languages/rust.md        Rust (2024 edition)
languages/rust-tooling.md  Rust lint/format/supply-chain configuration (read when a guide points at it)
languages/typescript.md  TypeScript (strict, ESM)
languages/typescript-reference.md  TypeScript examples, reasons, sources and lint-config background (read when a guide points at it)
frontend/common.md       rules shared by all frontend guides
frontend/react.md        React 19+ (Compiler assumed)
frontend/svelte.md       Svelte 5 (runes)
frontend/solid.md        Solid 2.0+
patterns/persistence.md  DB access: repositories, transactions, migrations
patterns/http.md         HTTP server & client patterns
patterns/codegen.md      schema-first code generation (OpenAPI, SQL)
patterns/tooling.md      lint/format tool choice, package-manager rules, mandatory pre-commit + gitleaks
patterns/tool-status.md  dated tool-status facts and package-manager setting names (read when a guide points at it)
templates/CLAUDE.md.example  how a project references this repo
install/autoload.txt     guides linked into ~/.claude/rules/coding-guidelines/ (auto-load)
scripts/check-enforced-tags.sh  checks (enforced: ...) tags name real template rules
scripts/check-install-lists.sh  checks install/autoload.txt matches the guides with paths: frontmatter and each listed guide is at most 24,000 bytes
templates/golangci.yaml.example  Go lint config
templates/cargo-lints.toml.example, clippy.toml.example, rustfmt.toml.example, deny.toml.example
                         Rust lint, format and dependency config
templates/oxlintrc.json.example, oxlintrc.react.json.example, oxlintrc.solid.json.example, oxfmtrc.json.example, tsconfig.json.example
                         TypeScript / React / Solid lint, format and compiler config
templates/eslint.svelte.config.example
                         ESLint fallback for Svelte template linting
templates/lefthook.yaml.example pre-commit hooks for a project
templates/gitleaks.toml.example secret-scanning config for a project
lefthook.yaml            this repo's own pre-commit hooks
.gitleaks.toml           this repo's own gitleaks config
```
