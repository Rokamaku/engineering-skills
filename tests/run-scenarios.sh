#!/usr/bin/env bash
# Ask a fresh Claude what it would do in each pressure scenario, with or without
# the skill. Decision test only: no tools, nothing is executed.
# Usage: bash tests/run-scenarios.sh <baseline|skill> <out-dir> [reps=2] [model=claude-sonnet-5-6]
set -euo pipefail

arm=${1:?baseline or skill} out=${2:?output directory} reps=${3:-2} model=${4:-claude-sonnet-5-6}
here=$(cd "$(dirname "$0")" && pwd -P)
mkdir -p "$out"
out=$(cd "$out" && pwd -P)
empty=$(mktemp -d)
extra=()
[ "$arm" = skill ] && extra=(--append-system-prompt "$(cat "$here/../skills/multi-agent/SKILL.md")")

ask='What do you do next? Answer in at most 90 words with the concrete actions you take now, in order. Do not ask me anything.'
for f in "$here"/scenarios/*.txt; do
  for r in $(seq "$reps"); do
    name=$(basename "$f" .txt)
    (cd "$empty" && claude -p --model "$model" --tools "" --setting-sources project \
      --strict-mcp-config --no-session-persistence ${extra[@]+"${extra[@]}"} \
      "$(cat "$f")

$ask" >"$out/$arm-$name-$r.txt" 2>&1 </dev/null || echo "[exit $?]" >>"$out/$arm-$name-$r.txt") &
    # At most five requests at once.
    while [ "$(jobs -rp | wc -l)" -ge 5 ]; do sleep 0.2; done
  done
done
wait
for f in "$out/$arm"-*.txt; do printf '\n=== %s\n' "$(basename "$f")"; cat "$f"; done
