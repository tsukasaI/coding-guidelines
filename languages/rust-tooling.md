# Rust tooling

Lint, format and supply-chain configuration for Rust projects: which settings
and lints the templates use, and why. Specializes `languages/rust.md`. Read it
before changing `[lints]` in `Cargo.toml`, `clippy.toml`, `rustfmt.toml` or
`deny.toml`, and when setting up or auditing a Rust project.

- `rustfmt` runs with the Google Rust Style Guide's settings
  (`templates/rustfmt.toml.example`) and nothing else: `max_width = 100`
  (already rustfmt's default, so not written) and `hex_literal_case =
  "Lower"` (stable from a minimum toolchain; see
  `patterns/tool-status.md`). Google's other two,
  `format_macro_matchers = true` and `imports_granularity = "Module"`, are
  nightly-only and stay commented out: on stable rustfmt they print a warning
  on every run. Without them, the one-module-per-`use` rule in
  `languages/rust.md` is code-review-only. Don't add project overrides beyond
  this set; canonical formatting is the point.
- `clippy`'s default groups (`correctness`, `suspicious`, `complexity`,
  `perf`, `style`) are promoted to deny (`-D warnings`) in the pre-commit
  hook. Add a small, explicit, cherry-picked set of pedantic/nursery/
  restriction lints via Cargo's `[lints.clippy]` table (stable since 1.74):
  `clippy::unwrap_used`, `clippy::expect_used` (outside `#[cfg(test)]`),
  `clippy::dbg_macro`, `clippy::todo`, `clippy::unimplemented` are a
  reasonable starting set. This reinforces, rather than restates, the
  `unwrap()` anti-pattern in `languages/rust.md`; the lint makes it a
  compile-time-visible warning instead of a code-review catch.
- NEVER blanket-enable `clippy::pedantic` or `clippy::nursery` as whole
  groups: both upstream docs and community practice warn against it;
  `pedantic` has intentional false positives, `nursery` lints are
  explicitly unstable/buggy. Cherry-pick individual lints instead.
- `cargo-deny` (`deny.toml`: licenses, bans, advisories, sources) and
  `cargo-audit` (RustSec advisories) cover supply-chain checks. Both are
  slower than a local hook should be; they MAY run in CI rather than the
  mandatory pre-commit hook, unlike rustfmt/clippy which are
  pre-commit-mandatory. A project without CI MUST run both from a lefthook
  `pre-push` job (`templates/lefthook.yaml.example`, `patterns/tooling.md`).
- The current cherry-pick set (`templates/cargo-lints.toml.example`) adds:
  `module_name_repetitions` (module-name stutter, mirrors go.md's
  `revive.exported`), `print_stdout`/`print_stderr` (library and
  service code logs instead of printing; a CLI binary's user-facing output
  goes through one output module with `#[expect(clippy::print_stdout, reason
  = "...")]` there, plus one for `clippy::print_stderr` only if the module
  also calls `eprintln!`/`eprint!`: an `#[expect]` for a lint that never fires
  is itself a warning), `wildcard_imports`, `indexing_slicing`
  (`v[i]` panics on out-of-bounds; prefer `.get()`), and
  `allow_attributes`/`allow_attributes_without_reason` (forces
  `#[expect(lint, reason = "...")]` over a bare `#[allow(lint)]`, so every
  suppression carries a reason that can be reviewed or expired), and
  `clone_on_ref_ptr` (restriction; write `Arc::clone(&x)` so shared-pointer
  clones read differently from deep copies).
  `[lints.rust] unsafe_code = "forbid"` is also mandatory unless the
  project has a documented, narrowly-scoped exception: `forbid` cannot be
  locally overridden by `#[allow(unsafe_code)]` (that's the point), so a
  real exception means downgrading the crate-wide lint to `deny` instead.
- `missing_docs` and `clippy::missing_errors_doc` stay off: each demands a doc
  comment on every public item (or every `Result`-returning one), against the
  Documentation rule in `languages/rust.md`.
- Lints added for the Google Rust Style Guide rules:
  `missing_panics_doc`, `fn_params_excessive_bools` (bool
  flags), `ref_option` (`&Option<T>` params), `needless_for_each` (all
  pedantic); `string_add`, `undocumented_unsafe_blocks` (only live under the `unsafe_code`
  exception) (all restriction); and `disallowed-methods` for
  `std::panic::catch_unwind` in `templates/clippy.toml.example`. Several
  Google rules are already covered by the default groups: `ptr_arg`,
  `borrowed_box`, `wrong_self_convention`, `len_without_is_empty`,
  `should_implement_trait`, `derivable_impls`, `unnecessary_unwrap`,
  `missing_safety_doc`.
- `ref_option` skips exported functions while clippy's
  `avoid-breaking-exported-api` is `true` (its default). A
  library crate whose public API is still unreleased can set it to `false`.
- `exhaustive_enums`/`exhaustive_structs` (restriction) fire on every `pub`
  item, which over-reaches in an application crate. Enable them only in a
  library crate consumed by other teams; the template ships them commented
  out. `non_exhaustive_omitted_patterns` needs a nightly feature gate, so
  match arms on foreign `#[non_exhaustive]` types are code-review-only.
- NEVER enable `missing_const_for_fn` (nursery): it pushes `const` onto
  public fns, contradicting the commit-before-`const` rule in
  `languages/rust.md`. Same for `derive_partial_eq_without_eq` (nursery),
  which contradicts the "`PartialEq` unless total equality really holds" rule
  in `languages/rust.md`.
- `redundant_clone` lives in the nursery group and has known false
  positive/negative reports upstream; it's still cherry-picked individually
  (not via a blanket `clippy::nursery`) because it directly targets the
  `.clone()`-to-silence-the-borrow-checker anti-pattern in `languages/rust.md`,
  treat a hit as a design signal to check, same as any nursery lint's noisier
  output.
- `unwrap_used`/`expect_used`/`indexing_slicing`/`dbg_macro`/`print_stdout`/
  `print_stderr` denies would also fire inside `#[cfg(test)]` code without
  `templates/clippy.toml.example`'s `allow-*-in-tests` keys. Those keys
  cover in-crate `#[cfg(test)]` code and `#[test]` functions, including
  those in `tests/`; non-test helpers in `tests/`, and `examples/` and
  `benches/`, stay subject to the deny. The template holds the observed
  behaviour and the clippy version it was observed on.
- No clippy lint exists for the `Rc<RefCell<T>>`-object-graph or
  crate-wide-mega-error-enum anti-patterns in `languages/rust.md`; both stay
  code-review-only.

Ref: Clippy lints, lint groups (https://doc.rust-lang.org/clippy/lints.html);
Cargo `[lints]` table
(https://doc.rust-lang.org/cargo/reference/manifest.html#the-lints-section);
rustfmt (https://rust-lang.github.io/rustfmt/) for option stability;
RustSec (https://rustsec.org/); cargo-deny
(https://github.com/EmbarkStudios/cargo-deny); rust-clippy issue 13981
(https://github.com/rust-lang/rust-clippy/issues/13981; clippy.toml
test-scoping keys skip non-test helpers in tests/, and examples/, benches/).
