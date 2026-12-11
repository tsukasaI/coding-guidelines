#!/usr/bin/env bash
# Check install/autoload.txt: it exists, ends with a newline, has no CR, every
# line is a flat-nameable `*.md` path naming a tracked regular file, there are
# no duplicates or flattened-name collisions (`/` -> `-`), and the listed set
# equals the tracked `*.md` files whose frontmatter has a `paths:` key, and no
# listed guide is over max_bytes (it is auto-loaded into the agent's context).
# Prints each problem and exits 1. Needs bash, git, grep, awk, sort, tr, wc.
set -euo pipefail

cd "$(dirname "$0")/.."

list=install/autoload.txt
max_bytes=24000
problems=0

problem() {
  echo "problem: $1"
  problems=$((problems + 1))
}

if [[ ! -f $list ]]; then
  echo "problem: $list does not exist"
  exit 1
fi

[[ ! -s $list || $(tail -c 1 "$list" | wc -l) -eq 1 ]] || problem "$list does not end with a newline"
if [[ -n $(tr -dc '\r' <"$list") ]]; then problem "$list contains CR characters"; fi

entries=()
while IFS= read -r line || [[ -n $line ]]; do
  entries+=("${line%$'\r'}")
done <"$list"

for e in "${entries[@]}"; do
  if [[ ! $e =~ ^[a-z0-9-]+(/[a-z0-9-]+)*\.md$ ]]; then
    problem "invalid line: '$e'"
    continue
  fi
  if ! git ls-files --error-unmatch -- "$e" >/dev/null 2>&1; then
    problem "not tracked by git: $e"
  elif [[ -L $e || ! -f $e ]]; then
    problem "not a regular file: $e"
  else
    size=$(($(wc -c <"$e")))
    if ((size > max_bytes)); then
      problem "over the ${max_bytes}-byte auto-load cap: $e ($size bytes); move reference material to an on-demand guide without paths:"
    fi
  fi
done

dups=$(printf '%s\n' "${entries[@]}" | sort | uniq -d)
[[ -z $dups ]] || while IFS= read -r d; do problem "duplicate line: $d"; done <<<"$dups"

collisions=$(printf '%s\n' "${entries[@]}" | sort -u | awk '{ n = $0; gsub("/", "-", n); c[n]++; p[n] = p[n] " " $0 }
  END { for (n in c) if (c[n] > 1) print n ":" p[n] }')
[[ -z $collisions ]] || while IFS= read -r c; do problem "flattened names collide: $c"; done <<<"$collisions"

has_paths() {
  awk 'NR == 1 { if ($0 != "---") exit 1; next }
       $0 == "---" { exit found ? 0 : 1 }
       /^paths:/ { found = 1 }
       END { exit found ? 0 : 1 }' "$1"
}

with_paths=()
while IFS= read -r f; do
  if has_paths "$f"; then with_paths+=("$f"); fi
done < <(git ls-files -- '*.md')

listed=$(printf '%s\n' "${entries[@]}" | sort -u)
expected=$(printf '%s\n' "${with_paths[@]}" | sort -u)

while IFS= read -r f; do
  [[ -n $f ]] && problem "has paths: frontmatter but is not listed: $f"
done < <(comm -13 <(printf '%s\n' "$listed") <(printf '%s\n' "$expected"))
while IFS= read -r f; do
  [[ -n $f ]] && problem "listed but has no paths: frontmatter: $f"
done < <(comm -23 <(printf '%s\n' "$listed") <(printf '%s\n' "$expected"))

if ((problems > 0)); then
  echo "${problems} problem(s) found checking $list" >&2
  exit 1
fi
echo "OK: ${#entries[@]} entries in $list match the guides with paths: frontmatter, each within ${max_bytes} bytes"
