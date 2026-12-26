#!/usr/bin/env bash
# Finish the stash entry git leaves behind when it could not reapply an autostash.
#
#   autostash.sh find            is this an autostash conflict, and which entry is it
#   autostash.sh compare <hash>  the user's edits before the pull against the edits now
#   autostash.sh drop <hash>     drop that entry, wherever it is in the stash list
#
# find prints STATE=autostash with HASH=, or STATE=other. An entry counts only when
# one of its edits is a side of the current conflict, so an old autostash does not
# match. OPERATION= names what git has in progress; any operation means STATE=other.
#
# compare prints EDITS=same, or EDITS=different and a diff ("<" before the pull,
# ">" now). It covers content, modes, renames, new and binary files, and does not
# depend on the user's diff settings. Run it while the resolved files are staged.
#
# Exit 0 for OK, 1 for ERROR. Only drop changes the stash list. Runs on bash 3.2.
set -uo pipefail
export LC_ALL=C
unset GIT_DIFF_OPTS # it overrides -U0

emit() {
  echo "=== AUTOSTASH ==="
  printf '%s\n' "$@"
  echo "=== END AUTOSTASH ==="
}
fail() {
  emit "STATUS=ERROR" "REASON=$(printf '%.190s' "$1")" "ISSUE_COUNT=1"
  exit 1
}

top=$(git rev-parse --show-toplevel 2>/dev/null) || fail "not_a_worktree: no git working tree here"
cd "$top" || fail "not_a_worktree: cannot enter $top"

has_ref() { git rev-parse -q --verify "$1" >/dev/null 2>&1; }
has_file() { [ -e "$(git rev-parse --git-path "$1")" ]; }
operation() {
  if has_ref MERGE_HEAD; then echo merge
  elif has_file rebase-apply/applying; then echo am
  elif has_file rebase-merge || has_file rebase-apply; then echo rebase
  elif has_ref CHERRY_PICK_HEAD; then echo cherry-pick
  elif has_ref REVERT_HEAD; then echo revert
  elif has_file sequencer; then echo sequencer
  elif has_file BISECT_LOG; then echo bisect
  else echo none; fi
}

# in_conflict <hash>: an edit in the entry is the incoming side (stage 3) of an
# unmerged path, or it deleted a path that has no incoming side. When the pull moved
# that file, the conflict is at the new path, with the deleted content as its base.
in_conflict() {
  awk -F '\t' '
    NR == FNR { split($1, u, " "); path[$2]; if (u[3] == 1) base[$2] = u[2]; if (u[3] == 3) { blob[u[2]]; incoming[$2] } next }
    { split($1, e, " ") }
    e[5] == "D" { for (p in base) if (base[p] == e[3] && !(p in incoming)) { found = 1; exit } }
    (e[4] in blob) || (e[5] == "D" && ($2 in path) && !($2 in incoming)) { found = 1; exit }
    END { exit !found }' <(git ls-files -u) <(git diff-tree -r "$1^1" "$1")
}

# edits <diff-tree or diff-index>: plumbing, because `git diff` follows the user's
# prefix, colour, context and external diff settings. Line numbers and blob ids are
# left out, they move with the pull; a binary file shows its new blob id instead of
# its content.
edits() {
  "$@" -p -U0 --full-index | awk '
    /^index / { sub(/.*\.\./, "", $2); blob = $2; next }
    /^@@/ { next }
    /^Binary files / { print $0, blob; next }
    { print }'
}

mode="${1:-}"
hash="${2:-}"
case "$mode" in
  find) [ $# -eq 1 ] || fail "usage: autostash.sh find" ;;
  compare | drop)
    [ $# -eq 2 ] || fail "usage: autostash.sh $mode <hash>"
    [[ "$hash" =~ ^[0-9a-f]{40,64}$ ]] || fail "bad_hash: give the full hash that find printed"
    [ -z "$(git ls-files -u)" ] || fail "unmerged_paths: resolve and git add every file first"
    ;;
  *) fail "usage: autostash.sh find | compare <hash> | drop <hash>" ;;
esac

case "$mode" in
  find)
    in_progress=$(operation)
    if [ "$in_progress" = none ] && [ -n "$(git ls-files -u)" ]; then
      while read -r entry subject; do
        if [ "$subject" = autostash ] && in_conflict "$entry"; then
          emit "STATE=autostash" "HASH=$entry" "OPERATION=none" "STATUS=OK" "ISSUE_COUNT=0"
          exit 0
        fi
      done < <(git stash list --format='%H %gs')
    fi
    emit "STATE=other" "OPERATION=$in_progress" "STATUS=OK" "ISSUE_COUNT=0"
    ;;
  compare)
    git stash list --format=%H | grep -xF "$hash" >/dev/null || fail "not_in_list: no stash entry has the hash $hash"
    before=$(edits git diff-tree "$hash^1" "$hash" 2>/dev/null) || fail "bad_hash: $hash is not a stash entry"
    now=$(edits git diff-index HEAD) || fail "diff_failed: could not read the working tree"
    if [ "$before" = "$now" ]; then
      emit "EDITS=same" "STATUS=OK" "ISSUE_COUNT=0"
    else
      emit "EDITS=different" "STATUS=OK" "ISSUE_COUNT=0" "DIFF:" \
        "$(diff <(printf '%s\n' "$before") <(printf '%s\n' "$now"))"
    fi
    ;;
  drop)
    line=$(git stash list --format=%H | grep -nxF "$hash") \
      || fail "not_in_list: nothing dropped, no stash entry has the hash $hash"
    dropped=$(git stash drop "stash@{$((${line%%:*} - 1))}" 2>&1) || fail "drop_failed: $dropped"
    # Another worktree can push an entry between the lookup and the drop.
    [[ "$dropped" == *"$hash"* ]] || fail "wrong_entry: put it back with git stash store: $dropped"
    emit "DROPPED=$hash" "STATUS=OK" "ISSUE_COUNT=0"
    ;;
esac
