#!/usr/bin/env bash
# Fixture test for scripts/check-install-lists.sh: copy the repo's tracked
# files to a temp git repo, break install/autoload.txt one way at a time, and
# expect the copied checker to exit 1. The unmodified copy must exit 0,
# otherwise the failing cases prove nothing.
# Needs bash, git, cp, mktemp, sed, printf.
set -euo pipefail

# Not inherited: under a git hook these point at the outer repo, so the
# fixture's `git init` / `git add` would write to its config and index.
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_PREFIX GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

cd "$(dirname "$0")/.."

# Not bare `mktemp -d`: on macOS it ignores $TMPDIR and fails in a sandbox.
work=$(mktemp -d "${TMPDIR:-/tmp}/install-lists-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
fixture="$work/repo"

failures=0

# The checker reads `git ls-files`, so the copy is its own git repo. Files
# come from the working tree, so uncommitted edits are tested too.
fresh_copy() {
  rm -rf "$fixture"
  mkdir -p "$fixture"
  cp -R install scripts templates languages frontend patterns README.md principles.md comments.md "$fixture/"
  git -C "$fixture" init -q
  git -C "$fixture" add -A
}

run_checker() {
  status=0
  output=$(bash "$fixture/scripts/check-install-lists.sh" 2>&1) || status=$?
}

fail() {
  echo "FAIL: $1"
  echo "$output" | sed 's/^/    /'
  failures=$((failures + 1))
}

expect_pass() {
  fresh_copy
  run_checker
  if ((status == 0)); then echo "ok: $1"; else fail "$1: expected exit 0, got ${status}"; fi
}

# expect_fail <label> <function that rewrites the fixture's autoload.txt>
expect_fail() {
  fresh_copy
  "$2" "$fixture/install/autoload.txt"
  git -C "$fixture" add -A
  run_checker
  if ((status == 1)); then echo "ok: $1 (fails as expected)"; else fail "$1: expected exit 1, got ${status}"; fi
}

m_no_newline() { printf '%s' "$(cat "$1")" >"$1"; }
m_blank_line() { printf '\n' >>"$1"; }
m_crlf() { sed -i.bak '1s/$/\r/' "$1" && rm -f "$1.bak"; }
m_missing_file() { printf 'languages/nonexistent.md\n' >>"$1"; }
m_duplicate() { printf '%s\n' "$(sed -n '1p' "$1")" >>"$1"; }
m_dropped() { sed -i.bak '1d' "$1" && rm -f "$1.bak"; }
m_extra_no_paths() { printf 'patterns/http.md\n' >>"$1"; }

expect_pass "unmodified copy passes"
expect_fail "missing trailing newline" m_no_newline
expect_fail "blank line" m_blank_line
expect_fail "CRLF line" m_crlf
expect_fail "nonexistent path" m_missing_file
expect_fail "duplicate line" m_duplicate
expect_fail "dropped entry" m_dropped
expect_fail "extra entry without paths:" m_extra_no_paths

if ((failures > 0)); then
  echo "${failures} case(s) failed" >&2
  exit 1
fi
echo "all cases passed"
