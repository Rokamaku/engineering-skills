#!/usr/bin/env bash
# Deterministic tests for scripts/evidence.sh. No agents, no network.
set -uo pipefail
ev="$(cd "$(dirname "$0")/.." && pwd -P)/skills/multi-agent/scripts/evidence.sh"
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
wt="$t/work tree" st="$t/state dir"
fails=0
ok() { echo "ok   $1"; }
no() { echo "FAIL $1"; fails=$((fails + 1)); }
yes() { local n=$1; shift; if "$@" >/dev/null 2>&1; then ok "$n"; else no "$n"; fi; }
not() { local n=$1; shift; if "$@" >/dev/null 2>&1; then no "$n"; else ok "$n"; fi; }
E() { bash "$ev" "$@"; }

git init -q -b main "$wt"
cd "$wt" || exit 1
git config user.name t; git config user.email t@example.invalid
echo a >a.txt; echo ignored >.gitignore; git add -A; git commit -qm init

base=$(E tree "$wt")
[ "$base" = "$(git rev-parse 'HEAD^{tree}')" ] && ok "clean tree equals HEAD tree" || no "clean tree equals HEAD tree"
echo x >ignored
[ "$(E tree "$wt")" = "$base" ] && ok "ignored file does not count" || no "ignored file does not count"
echo n >new.txt
t1=$(E tree "$wt")
[ "$t1" != "$base" ] && ok "untracked file counts" || no "untracked file counts"
[ "$(git status --porcelain)" = "?? new.txt" ] && ok "real index untouched" || no "real index untouched"
mkdir -p sub
[ "$(E tree "$wt/sub")" = "$t1" ] && ok "same tree from a subdirectory" || no "same tree from a subdirectory"

yes "run records a pass" E run "$st" "$wt" repo test -- true
yes "check passes" E check "$st" "$wt" repo test
not "check needs every gate" E check "$st" "$wt" repo test code-review
yes "review accepted for the current tree" E review "$st" "$wt" repo code-review "$t1" pass "none"
yes "all gates pass" E check "$st" "$wt" repo test code-review
git add -A; git commit -qm work
yes "evidence survives committing the same content" E check "$st" "$wt" repo test code-review
printf b >>new.txt
not "one-byte edit makes evidence stale" E check "$st" "$wt" repo test code-review
not "review of an older tree is void" E review "$st" "$wt" repo code-review "$t1" pass "late"
not "failing command fails" E run "$st" "$wt" repo test -- bash -c 'exit 3'
not "latest failure wins" E check "$st" "$wt" repo test
not "command that edits the worktree fails" E run "$st" "$wt" repo lint -- bash -c 'echo z >gen.txt'
rm -f gen.txt
yes "arguments with spaces survive" E run "$st" "$wt" repo args -- bash -c '[ "$1" = "a b" ]' _ "a b"
yes "note with tab and newline" E review "$st" "$wt" repo note "$(E tree "$wt")" pass $'a\tb\nc'
yes "ledger stays well-formed" awk -F '\t' 'NF != 6 {exit 1}' "$st/evidence.tsv"
not "changes_requested blocks" bash -c 'bash "$1" review "$2" "$3" repo code-review "$(bash "$1" tree "$3")" fail f; bash "$1" check "$2" "$3" repo code-review' _ "$ev" "$st" "$wt"
not "non-repository is refused" E tree "$t"
not "check without gates is refused" E check "$st" "$wt" repo
not "invalid gate name is refused" E run "$st" "$wt" repo 'a/../b' -- true

# Concurrent checks must not lose or corrupt records.
for i in 1 2 3 4 5 6; do E run "$st" "$wt" repo "par$i" -- true >/dev/null & done; wait
yes "parallel runs all recorded" E check "$st" "$wt" repo par1 par2 par3 par4 par5 par6

# A dirty submodule cannot be fingerprinted, so it must be refused.
git init -q -b main "$t/lib"; git -C "$t/lib" -c user.name=t -c user.email=t@e.invalid commit -q --allow-empty -m i
git -c protocol.file.allow=always submodule --quiet add "$t/lib" lib >/dev/null 2>&1; git commit -qm sub
yes "clean submodule is fine" E tree "$wt"
echo d >lib/dirty
not "dirty submodule is refused" E tree "$wt"

echo; [ "$fails" -eq 0 ] && echo "all passed" || echo "$fails failed"
exit "$((fails > 0))"
