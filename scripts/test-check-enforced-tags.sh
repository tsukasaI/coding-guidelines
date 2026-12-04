#!/usr/bin/env bash
# Fixture test for scripts/check-enforced-tags.sh: copy the repo's docs and
# templates to a temp dir, break one enforced rule at a time, and expect the
# copied checker to exit 1 with "missing: <name>". The unmodified copy must
# exit 0, otherwise the failing cases prove nothing. Needs bash, perl, cp.
set -euo pipefail

cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fixture="$work/repo"

failures=0

fresh_copy() {
  rm -rf "$fixture"
  mkdir -p "$fixture"
  cp -R scripts templates languages frontend patterns principles.md "$fixture/"
}

run_checker() {
  status=0
  output=$(bash "$fixture/scripts/check-enforced-tags.sh" 2>&1) || status=$?
}

fail() {
  echo "FAIL: $1"
  echo "$output" | sed 's/^/    /'
  failures=$((failures + 1))
}

# expect_pass <label> <template> <perl-substitution>
expect_pass() {
  fresh_copy
  [[ -z ${3:-} ]] || perl -pi -e "$3" "$fixture/templates/$2"
  run_checker
  if ((status == 0)); then echo "ok: $1"; else fail "$1: expected exit 0, got ${status}"; fi
}

# expect_missing <label> <rule name> <template> <perl-substitution>
expect_missing() {
  fresh_copy
  perl -pi -e "$4" "$fixture/templates/$3"
  if diff -q "templates/$3" "$fixture/templates/$3" >/dev/null; then
    output="substitution changed nothing"
    fail "$1: the fixture edit did not apply"
    return
  fi
  run_checker
  if ((status == 1)) && grep -qF "missing: $2 (" <<<"$output"; then
    echo "ok: $1"
  else
    fail "$1: expected exit 1 with 'missing: $2', got exit ${status}"
  fi
}

expect_pass "unmodified copy passes" oxlintrc.json.example ""

expect_missing "oxlint rule commented out" typescript/no-floating-promises \
  oxlintrc.json.example 's{^(\s*)("typescript/no-floating-promises")}{$1// $2}'
expect_missing "oxlint rule set to off" typescript/no-floating-promises \
  oxlintrc.json.example 's{("typescript/no-floating-promises":\s*)"error"}{$1"off"}'
expect_missing "oxlint rule set to off in array form" typescript/switch-exhaustiveness-check \
  oxlintrc.json.example 's{("typescript/switch-exhaustiveness-check":\s*)"error"}{$1\["off"\]}'
expect_missing "oxlint rule set to allow" oxc/no-barrel-file \
  oxlintrc.json.example 's{("oxc/no-barrel-file":\s*)"error"}{$1"allow"}'

expect_missing "clippy lint commented out" clippy::missing_panics_doc \
  cargo-lints.toml.example 's{^(missing_panics_doc\s*=)}{# $1}'
expect_missing "clippy lint set to allow" clippy::unwrap_used \
  cargo-lints.toml.example 's{^(unwrap_used\s*=\s*)"warn"}{$1"allow"}'
expect_missing "clippy lint set to allow in table form" clippy::needless_for_each \
  cargo-lints.toml.example 's|^(needless_for_each\s*=\s*)"warn"|$1\{ level = "allow", priority = 1 \}|'

expect_pass "clippy lint in table form with a real level passes" cargo-lints.toml.example \
  's|^(needless_for_each\s*=\s*)"warn"|$1\{ level = "warn", priority = 1 \}|'

if ((failures > 0)); then
  echo "${failures} case(s) failed" >&2
  exit 1
fi
echo "all cases passed"
