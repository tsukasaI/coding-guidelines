---
paths:
  - "**/*.ts"
  - "**/*.mts"
  - "**/*.cts"
  - "**/*.tsx"
  - "**/*.js"
  - "**/*.jsx"
  - "**/*.mjs"
  - "**/*.cjs"
  - "**/*.go"
  - "**/*.rs"
  - "**/*.py"
  - "**/*.rb"
  - "**/*.lua"
  - "**/*.nix"
  - "**/*.sh"
  - "**/*.bash"
  - "**/*.zsh"
  - "**/*.sql"
  - "**/*.vue"
  - "**/*.svelte"
  - "**/*.toml"
  - "**/*.yaml"
  - "**/*.yml"
---

# Comments

Language-agnostic comment policy. Language files restate the doc-comment rule
with their native syntax, lints and language-specific contracts
(`languages/rust.md`, `languages/typescript.md` Documentation,
`languages/go.md` Tooling); where they are more specific, they win.

Each kind of information has one home:

| Where | What it carries |
|---|---|
| Code | **How**: names, types, and structure make the mechanics readable |
| Test code | **What**: the behavior the code promises, as executable examples |
| Commit log | **Why**: motivation, chosen approach, discarded alternatives (Contextual Commits body) |
| Code comment | **Why not**: the obvious alternative a future editor will reach for, and why it is wrong here |

- The default is no comment at all. A comment MUST earn its place by answering
  "why not the obvious thing?"
- NEVER write a comment that belongs in another home.
- Two things are outside this rule: doc comments (below), which carry the
  caller contract, and comments a language file or tool requires
  (`// SAFETY:`, suppression reasons, directives such as `//go:build`). Where
  a language file requires a comment, it wins.

## Why not: the only comment worth keeping

Write it right above the line a future editor would "simplify" or "fix" back
into a bug:

- The naive approach is exploitable or incorrect, and the reason is not
  visible from the code ("not `startsWith`: `/etc/passwd2` would match
  `/etc/passwd`").
- A measured or tuned value: why not a rounder or more intuitive number, and
  what invalidates the measurement ("not 100ms: p99 handshake is 140ms;
  re-measure if the TLS lib changes").
- An unusual type or API shape: why not the conventional one, when callers do
  not make it obvious ("not `Option` fields: the states are mutually
  exclusive").
- A deliberately ignored error or skipped check: why not handling it is safe.

If the comment would read as "why" with no rejected alternative, it belongs in
the commit body.

## Deletion test

- For every comment you write or keep, imagine it deleted: would a future
  editor or caller then make a worse change? If not, delete it.
- A comment that only helps a reader understand faster, but changes no
  decision, fails the test.

## Config files (toml, yaml)

The same test applies, with no exception for "documenting" a config.

- Delete: what a key does when its name says it, the default value, a link to
  the tool's docs, commented-out settings, section banners.
- Keep: why a value is not the obvious one, and why an entry that looks
  removable must stay.
- Exception: an opt-in block that a copied template ships commented out,
  together with its enabling condition, stays.

## Doc comments

Use the language's native form (`///` in Rust, TSDoc in TS, JSDoc in JS,
godoc in Go, docstrings in Python) so it is tooled.

- A doc comment MUST go only on a public item, and only when the signature
  (name and types) does not already tell the caller what they need, such as
  preconditions, panics/throws, error conditions, units, ownership,
  invariants, side effects, concurrency safety.
- NEVER put a doc comment on a non-public item (a private function, a private
  field, a private module) just because the language has a doc-comment
  syntax. A field of a public type is a public item and takes the same test.
- NEVER paraphrase the name. `len()` documented as "Number of entries
  currently stored.", a constructor as "Creates an X", or `TokenBucket` as "A
  token-bucket rate limiter." add nothing the signature lacks.
- The same test applies to constructors and types: only what the signature
  hides (e.g. panics, units, an invariant such as "starts full").
- NEVER write a doc whose content is only the name re-worded for a sentinel
  error or constant (`ErrNotFound is returned when the item is not found.`).
  Write one only when *when* it is returned is not obvious from the name. Go
  docs still open with the identifier (the form check requires it); the ban
  is on a sentence that adds nothing after it.
- When a lint requires a section (Rust `# Panics`, `# Safety`), it still
  applies. Write that section and nothing that restates the name.
- No lint checks whether a doc comment is warranted; review catches it.

## Never

- Restate what the next line shows.
- Section banners, step narration (`// 1. parse input`,
  `// Full: reuse the tail slot`), or `// end of X` markers. That is How:
  rename or extract a well-named function instead.
- The story of how a bug was found, what an earlier version looked like, or who
  caught it in review (including a review pass by name). That is Why: it goes
  in the commit body or a PR/issue comment.
- Re-explain an issue inline; a bare pointer (`issue #52`) is enough.
- Say the same fact in more than one place; write it once at the
  most-likely-to-be-read site.

Ref: house rule, after t_wada's How/What/Why/Why-not split
(https://x.com/t_wada/status/904916106153828352). The deletion test and the
doc-comment rules are house rules.
