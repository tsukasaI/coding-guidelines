---
# Loaded only when code files are in context.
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

Language-agnostic comment policy. Language files add only the native doc
syntax (`languages/rust.md` and `languages/typescript.md` "Documentation",
`languages/go.md` tooling section).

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
  editor then make a worse change? If not, delete it.
- A comment that only helps a reader understand faster, but changes no
  decision, fails the test.

## Config files (toml, yaml)

The same test applies, with no exception for "documenting" a config.

- Delete: what a key does when its name says it, the default value, a link to
  the tool's docs, commented-out settings, section banners.
- Keep: why a value is not the obvious one, and why an entry that looks
  removable must stay.

## Doc comments

Native forms (`///` in Rust, TSDoc in TS/JS, godoc in Go, docstrings in
Python) are the only doc-comment syntax; use them when one is warranted so it
is tooled.

- A doc comment MUST go only on a public item, and only when the signature
  (name and types) does not already tell the caller what they need:
  preconditions, panics/throws, units, ownership, invariants.
- NEVER put a doc comment on a non-public item (private function, field,
  module) just because the language has a doc-comment syntax.
- NEVER paraphrase the name. `len()` documented as "Number of entries
  currently stored.", a constructor as "Creates a X", or `TokenBucket` as "A
  token-bucket rate limiter." fail the test.
- A constructor or type doc is warranted only for what the signature hides:
  panics, units, invariants ("starts full").
- NEVER document a sentinel error or constant by repeating its name
  (`ErrEmpty is returned for an empty input string.`). Write one only when
  *when* it is returned is not obvious from the name.
- NEVER narrate steps inside a function (`// Full: reuse the tail slot`). That
  is How: rename or extract a well-named function instead.
- When a lint requires a section (Rust `# Panics`, `# Safety`), it still
  applies. Write that section and nothing that restates the name.
- No lint enforces this policy; review catches it.

## Never

- Restate what the next line shows, or paraphrase a function's name in its doc
  comment.
- Section banners, step narration (`// 1. parse input`), or `// end of X`
  markers. Extract a well-named function instead.
- The story of how a bug was found, what an earlier version looked like, or who
  caught it in review (including a review pass by name). That is Why: it goes
  in the commit body or a PR/issue comment.
- Re-explain an issue inline; a bare pointer (`issue #52`) is enough.
- Say the same fact in more than one place; write it once at the most-likely-to-be-read site.

Ref: t_wada's division of How/What/Why/Why not across code, tests, commit log
and comments. The deletion test and the doc-comment rules are house rules.
