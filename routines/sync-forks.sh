#!/usr/bin/env bash
# Fast-forward the default branch of mxinden-bot forks to their upstream.
# Usage: sync-forks.sh [repo...]   (default: every fork of mxinden-bot)
# Never forces. Exits 1 if any fork was not synced.
set -uo pipefail
export GIT_TERMINAL_PROMPT=0
OWNER=mxinden-bot
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# Upstreams are outside the git proxy's scope, so skip its global config.
up() { GIT_CONFIG_GLOBAL=/dev/null timeout 600 git "$@"; }

sync_one() {
  local r=$1 info branch parent pbranch fork tip url since days depth found dir="$WORK/$1.git" log="$WORK/$1.log"
  info=$(gh api "repos/$OWNER/$r" --jq '[.default_branch,.parent.full_name,.parent.default_branch]|@tsv' 2>"$log") ||
    { echo "NOT ATTACHED $r: $(tail -c 200 "$log" | tr '\n' ' ')"; return 1; }
  read -r branch parent pbranch <<<"$info"
  [ -n "$pbranch" ] || { echo "FAILED $r: no upstream found"; return 1; }
  [ "$branch" = "$pbranch" ] ||
    { echo "FAILED $r: default branch is $branch, upstream's is $pbranch"; return 1; }
  url="https://github.com/$parent.git"
  fork=$(git ls-remote "https://github.com/$OWNER/$r.git" "refs/heads/$branch" 2>"$log" | cut -f1)
  tip=$(up ls-remote "$url" "refs/heads/$branch" 2>>"$log" | cut -f1)
  [ -n "$fork" ] && [ -n "$tip" ] ||
    { echo "FAILED $r: cannot read branch tips: $(tail -c 200 "$log" | tr '\n' ' ')"; return 1; }
  [ "$fork" != "$tip" ] || { echo "IN SYNC $r ($branch)"; return 0; }

  since=$(gh api "repos/$OWNER/$r/commits/$fork" --jq .commit.committer.date 2>"$log") ||
    { echo "FAILED $r: cannot read fork tip date"; return 1; }
  git init -q --bare "$dir"
  git -C "$dir" remote add up "$url"
  # Commit dates can be out of order, so widen the window until no commit
  # between the fork's tip and upstream's is cut off.
  for days in 3 90 400 all; do
    [ $days = 3 ] || [ -f "$dir/shallow" ] || break
    if [ $days = all ]; then depth=--unshallow
    else depth=--shallow-since=$(date -u -d "$since - $days days" +%s); fi
    up -C "$dir" fetch -q --no-tags --filter=blob:none "$depth" up "$tip" 2>"$log" ||
      { echo "FAILED $r: upstream fetch: $(tail -c 300 "$log" | tr '\n' ' ')"; return 1; }
    found=
    git -C "$dir" rev-list "$tip" >"$WORK/$r.revs"
    grep -qx "$fork" "$WORK/$r.revs" || continue
    git -C "$dir" rev-list "$tip" "^$fork" >"$WORK/$r.revs"
    [ -f "$dir/shallow" ] && grep -qxFf "$dir/shallow" "$WORK/$r.revs" && continue
    found=1; break
  done
  [ -n "$found" ] ||
    { echo "DIVERGED $r ($branch): fork tip $fork is not in $parent"; return 1; }
  # Download the blobs the push needs while upstream is reachable.
  printf '%s\n^%s\n' "$tip" "$fork" | up -C "$dir" pack-objects -q --revs --stdout 2>"$log" >/dev/null ||
    { echo "FAILED $r: blob download: $(tail -c 300 "$log" | tr '\n' ' ')"; return 1; }
  git -C "$dir" push -q "https://github.com/$OWNER/$r.git" "$tip:refs/heads/$branch" 2>"$log" ||
    { echo "FAILED $r: push: $(tail -c 300 "$log" | tr '\n' ' ')"; return 1; }
  echo "UPDATED $r ($branch): $(git -C "$dir" rev-list --count "$tip" "^$fork") commits, https://github.com/$OWNER/$r/commit/$tip"
}

if [ $# -eq 0 ]; then
  list=$(gh api -X GET search/repositories -f q="user:$OWNER fork:only" -f per_page=100 --jq '.items[].name') &&
    [ -n "$list" ] || { echo "FAILED: cannot list forks"; exit 1; }
  set -- $list
fi

pids=()
for r in "$@"; do sync_one "$r" & pids+=($!); done
rc=0
for p in "${pids[@]}"; do wait "$p" || rc=1; done
exit $rc
