#!/usr/bin/env bash
# Bind gate results to the exact content of a Git worktree.
#
# The revision is a Git tree hash of the whole working state: tracked, modified
# and untracked files, excluding ignored ones. Any edit changes it; committing
# the same content does not. The worktree and its real index are never modified.
#
#   evidence.sh tree   <worktree>
#   evidence.sh run    <state-dir> <worktree> <repo> <gate> -- <command> [args...]
#   evidence.sh review <state-dir> <worktree> <repo> <gate> <reviewed-tree> <pass|fail> <note>
#   evidence.sh check  <state-dir> <worktree> <repo> <gate>...
#
# run    executes the command in the worktree, logs it, records pass or fail.
# review records a reviewer verdict; refuses it if the tree is no longer the reviewed one.
# check  succeeds only if every gate's latest record is a pass for the current tree.
set -euo pipefail

die() { echo "evidence: $*" >&2; exit 2; }
usage() { sed -n '3,15p' "$0" >&2; exit 2; }

tree_of() {
  local index tmp tree
  git -C "$1" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a Git worktree: $1"
  # Uncommitted submodule content cannot be represented in the parent's tree.
  if git -C "$1" status --porcelain=v2 | grep -Eq '^[12] .. S.(M.|.U) '; then
    die "submodule with uncommitted changes in $1; verify that submodule as its own repository"
  fi
  index=$(git -C "$1" rev-parse --path-format=absolute --git-path index)
  tmp=$(mktemp -d)
  if [ -f "$index" ]; then cp "$index" "$tmp/index"; fi
  if ! tree=$(cd "$1" && cd "$(git rev-parse --show-toplevel)" &&
    export GIT_INDEX_FILE="$tmp/index" && git add -A >/dev/null 2>&1 && git write-tree); then
    rm -rf "$tmp"
    die "could not fingerprint $1"
  fi
  rm -rf "$tmp"
  echo "$tree"
}

valid_name() { [[ $1 =~ ^[A-Za-z0-9._-]+$ ]] || die "names may use only letters, digits, dot, underscore, hyphen: $1"; }

record() { # state repo gate result tree detail
  local detail
  detail=$(printf '%s' "$6" | tr '\t\r\n' '   ')
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$2" "$3" "$4" "$5" "$detail" >>"$1/evidence.tsv"
  echo "$4 $2/$3 tree=$5 $detail"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in
tree)
  [ $# -eq 1 ] || usage
  tree_of "$1"
  ;;
run)
  [ $# -ge 6 ] && [ "$5" = -- ] || usage
  state=$1 wt=$2 repo=$3 gate=$4
  shift 5
  valid_name "$repo"; valid_name "$gate"
  mkdir -p "$state/logs"
  state=$(cd "$state" && pwd -P)
  before=$(tree_of "$wt")
  log="$state/logs/$repo-$gate-${before:0:12}-$$.log"
  status=0
  (cd "$wt" && "$@") >"$log" 2>&1 </dev/null || status=$?
  after=$(tree_of "$wt")
  if [ "$status" -ne 0 ]; then
    record "$state" "$repo" "$gate" fail "$before" "exit=$status cmd=[$*] log=$log"
    exit 1
  elif [ "$before" != "$after" ]; then
    record "$state" "$repo" "$gate" fail "$before" "command changed the worktree to $after cmd=[$*] log=$log"
    exit 1
  fi
  record "$state" "$repo" "$gate" pass "$before" "exit=0 cmd=[$*] log=$log"
  ;;
review)
  [ $# -eq 7 ] || usage
  state=$1 wt=$2 repo=$3 gate=$4 reviewed=$5 verdict=$6 note=$7
  valid_name "$repo"; valid_name "$gate"
  [ "$verdict" = pass ] || [ "$verdict" = fail ] || usage
  mkdir -p "$state"
  current=$(tree_of "$wt")
  if [ "$current" != "$reviewed" ]; then
    record "$state" "$repo" "$gate" fail "$reviewed" "void: worktree is now $current; $note"
    exit 1
  fi
  record "$state" "$repo" "$gate" "$verdict" "$reviewed" "$note"
  ;;
check)
  [ $# -ge 4 ] || usage
  state=$1 wt=$2 repo=$3
  shift 3
  current=$(tree_of "$wt")
  bad=0
  for gate in "$@"; do
    valid_name "$gate"
    last=
    [ -f "$state/evidence.tsv" ] &&
      last=$(awk -F '\t' -v r="$repo" -v g="$gate" '$2==r && $3==g {l=$4 "\t" $5} END {print l}' "$state/evidence.tsv")
    if [ -z "$last" ]; then
      echo "MISSING $repo/$gate"; bad=1
    elif [ "${last#*$'\t'}" != "$current" ]; then
      echo "STALE   $repo/$gate recorded=${last#*$'\t'} current=$current"; bad=1
    elif [ "${last%%$'\t'*}" != pass ]; then
      echo "FAIL    $repo/$gate"; bad=1
    else
      echo "PASS    $repo/$gate"
    fi
  done
  echo "tree=$current"
  exit "$bad"
  ;;
*) usage ;;
esac
