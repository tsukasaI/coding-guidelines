#!/usr/bin/env bash
# Fixture test for scripts/check-enforced-tags.sh: copy the repo's docs and
# templates to a temp dir, break one enforced rule at a time, and expect the
# copied checker to exit 1 with "missing: <name>". The unmodified copy must
# exit 0, otherwise the failing cases prove nothing.
# Needs bash, perl, cp, mktemp, diff, grep, sed.
set -euo pipefail

cd "$(dirname "$0")/.."

# Not bare `mktemp -d`: on macOS it ignores $TMPDIR and fails in a sandbox.
work=$(mktemp -d "${TMPDIR:-/tmp}/enforced-tags-test.XXXXXX")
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

# Applies a perl substitution to a fixture template; false if it changed nothing.
apply_edit() {
  perl -pi -e "$2" "$fixture/templates/$1"
  if diff -q "templates/$1" "$fixture/templates/$1" >/dev/null; then
    output="substitution changed nothing"
    return 1
  fi
}

# expect_pass <label> [<template> <perl-substitution>]
expect_pass() {
  fresh_copy
  if [[ -n ${2:-} ]] && ! apply_edit "$2" "$3"; then
    fail "$1: the fixture edit did not apply"
    return
  fi
  run_checker
  if ((status == 0)); then echo "ok: $1"; else fail "$1: expected exit 0, got ${status}"; fi
}

# expect_missing <label> <rule name> <template> <perl-substitution>
expect_missing() {
  fresh_copy
  if ! apply_edit "$3" "$4"; then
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

OX=oxlintrc.json.example
CARGO=cargo-lints.toml.example

expect_pass "unmodified copy passes"

expect_missing "oxlint rule commented out" typescript/no-floating-promises \
  $OX 's{^(\s*)("typescript/no-floating-promises")}{$1// $2}'
expect_missing "oxlint rule set to off" typescript/no-floating-promises \
  $OX 's{("typescript/no-floating-promises":\s*)"error"}{$1"off"}'
expect_missing "oxlint rule set to numeric 0" typescript/no-floating-promises \
  $OX 's{("typescript/no-floating-promises":\s*)"error"}{${1}0}'
expect_missing "oxlint rule set to off in array form" typescript/switch-exhaustiveness-check \
  $OX 's{("typescript/switch-exhaustiveness-check":\s*)"error"}{$1\["off"\]}'
expect_missing "oxlint rule set to off with options" typescript/switch-exhaustiveness-check \
  $OX 's{("typescript/switch-exhaustiveness-check":\s*)"error"}{$1\["off", \{ "x": 1 \}\]}'
expect_missing "oxlint rule set to off on the line after the bracket" eslint/no-restricted-imports \
  $OX 'if ($f) { s/"error"/"off"/; $f = 0 } $f = 1 if /^\s*"eslint\/no-restricted-imports": \[\s*$/'
expect_missing "oxlint rule set to off after a comment line in the array" eslint/no-restricted-imports \
  $OX 'if ($f && /"error"/) { s/"error"/"off"/; $f = 0 } if (/^(\s*)"eslint\/no-restricted-imports": \[\s*$/) { $_ .= "$1  // note\n"; $f = 1 }'
expect_missing "oxlint rule set to allow" oxc/no-barrel-file \
  $OX 's{("oxc/no-barrel-file":\s*)"error"}{$1"allow"}'
expect_pass "oxlint rule with an off line and an enabled line passes" $OX \
  's{^(\s*)("typescript/no-floating-promises": "error",)}{$1$2\n$1"typescript/no-floating-promises": "off",}'

expect_missing "clippy lint commented out" clippy::missing_panics_doc \
  $CARGO 's{^(missing_panics_doc\s*=)}{# $1}'
expect_missing "clippy lint set to allow" clippy::unwrap_used \
  $CARGO 's{^(unwrap_used\s*=\s*)"warn"}{$1"allow"}'
expect_missing "clippy lint set to single-quoted allow" clippy::unwrap_used \
  $CARGO 's{^(unwrap_used\s*=\s*)"warn"}{$1\x27allow\x27}'
expect_missing "clippy lint set to allow in table form" clippy::needless_for_each \
  $CARGO 's|^(needless_for_each\s*=\s*)"warn"|$1\{ level = "allow", priority = 1 \}|'
expect_missing "clippy default-group lint set to allow" clippy::ptr_arg \
  $CARGO 'if (eof) { $_ .= qq(ptr_arg = "allow"\n) }'

expect_pass "clippy lint in table form with a real level passes" $CARGO \
  's|^(needless_for_each\s*=\s*)"warn"|$1\{ level = "warn", priority = 1 \}|'
expect_pass "clippy table with allow in another field passes" $CARGO \
  's|^(needless_for_each\s*=\s*)"warn"|$1\{ level = "warn", other = "allow" \}|'

if ((failures > 0)); then
  echo "${failures} case(s) failed" >&2
  exit 1
fi
echo "all cases passed"
