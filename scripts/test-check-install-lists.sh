#!/usr/bin/env bash
# Fixture test for scripts/check-install-lists.sh: copy the repo's tracked
# files to a temp git repo, break install/autoload.txt one way at a time, and
# expect the copied checker to exit 1 with that case's message. A listed guide
# padded to exactly the byte cap must pass and one byte more must fail. The
# unmodified copy must exit 0, otherwise the failing cases prove nothing.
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

# expect_pass <label> [function that rewrites the fixture]
expect_pass() {
  fresh_copy
  if (($# > 1)); then
    "$2" "$fixture/install/autoload.txt"
    git -C "$fixture" add -A
  fi
  run_checker
  if ((status == 0)); then echo "ok: $1"; else fail "$1: expected exit 0, got ${status}"; fi
}

# expect_fail <label> <function that rewrites the fixture> <text the output must contain>
expect_fail() {
  fresh_copy
  "$2" "$fixture/install/autoload.txt"
  git -C "$fixture" add -A
  run_checker
  if ((status != 1)); then
    fail "$1: expected exit 1, got ${status}"
  elif [[ $output != *"$3"* ]]; then
    fail "$1: output lacks '$3'"
  else
    echo "ok: $1 (fails as expected)"
  fi
}

# Appends to a listed guide so its frontmatter stays valid.
pad_guide() {
  local guide="$fixture/comments.md" size
  size=$(($(wc -c <"$guide")))
  # Not left to `head`: GNU head reads a negative count as "all but the last
  # N", which never ends on /dev/zero.
  if ((size > $1)); then
    echo "cannot pad comments.md to $1 bytes: it is already $size" >&2
    exit 1
  fi
  head -c "$(($1 - size))" /dev/zero | tr '\0' 'x' >>"$guide"
}

m_no_newline() { printf '%s' "$(cat "$1")" >"$1"; }
m_blank_line() { printf '\n' >>"$1"; }
m_crlf() { sed -i.bak '1s/$/\r/' "$1" && rm -f "$1.bak"; }
m_missing_file() { printf 'languages/nonexistent.md\n' >>"$1"; }
m_duplicate() { printf '%s\n' "$(sed -n '1p' "$1")" >>"$1"; }
m_dropped() { sed -i.bak '1d' "$1" && rm -f "$1.bak"; }
m_extra_no_paths() { printf 'patterns/http.md\n' >>"$1"; }
m_at_cap() { pad_guide 24000; }
m_over_cap() { pad_guide 24001; }

expect_pass "unmodified copy passes"
expect_fail "missing trailing newline" m_no_newline "install/autoload.txt does not end with a newline"
expect_fail "blank line" m_blank_line "invalid line: ''"
expect_fail "CRLF line" m_crlf "install/autoload.txt contains CR characters"
expect_fail "nonexistent path" m_missing_file "not tracked by git: languages/nonexistent.md"
expect_fail "duplicate line" m_duplicate "duplicate line: "
expect_fail "dropped entry" m_dropped "has paths: frontmatter but is not listed: "
expect_fail "extra entry without paths:" m_extra_no_paths "listed but has no paths: frontmatter: patterns/http.md"
expect_pass "listed guide of exactly 24000 bytes" m_at_cap
expect_fail "listed guide of 24001 bytes" m_over_cap "over the 24000-byte auto-load cap: comments.md (24001 bytes)"

if ((failures > 0)); then
  echo "${failures} case(s) failed" >&2
  exit 1
fi
echo "all cases passed"
