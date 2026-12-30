#!/usr/bin/env bash
# Stop hook - reminds about git stashes created DURING the current session
#
# Baselines are written by git-stash-session-init.sh at SessionStart, keyed by
# (session_id, stash namespace). Three independent, layered defences keep a
# pre-existing stash from being reported as a session stash (issue #2306):
#
#   1. Per-(session, stash-namespace) baseline lookup. The baseline was
#      previously keyed by session alone but compared against whatever repo the
#      cwd pointed at when the Stop hook ran. A session that started in one
#      repo and later moved into another (nested checkout, sibling repo,
#      vendored tree) therefore judged repo B's stashes against repo A's
#      baseline, and every pre-existing stash in B counted as new.
#
#      The key is the git COMMON dir, not `--show-toplevel`: `refs/stash` lives
#      in the common dir and is shared by every linked worktree of a repo, so
#      keying on the toplevel would hand ONE stash namespace TWO baselines and
#      reintroduce the same first-observation miss through a worktree.
#
#      A repo with no baseline is one this session has not observed before.
#      Capture what was already there — bounded by the session start, so a
#      stash the session itself created is NOT absorbed — and then judge the
#      remainder normally. Capturing everything and exiting would swallow a
#      genuine session stash made in a repo the session had not yet Stopped in.
#
#   2. An empty baseline file is treated as UNKNOWN, not as "no stashes were
#      here". A 0-byte file used to satisfy the `-f` guard and then match no
#      hash, so every stash counted as new (defect 1 reliably produced 0-byte
#      baselines, which is how the two defects compounded). Every baseline
#      written by this hook family carries a `# <stash-namespace>` header line,
#      so a repo that legitimately had no stashes still yields a NON-empty file
#      and stays distinguishable from a capture that failed. An empty one is
#      re-captured and this Stop stays silent.
#
#   3. Age filter. A stash whose creation timestamp predates the session start
#      cannot have been created during the session, whatever the baseline
#      says. Session start is the mtime of the `.session-start` marker written
#      by git-stash-session-init.sh. When that marker is absent — the plugin
#      was installed mid-session — it falls back to the mtime of the per-repo
#      baseline file, i.e. the moment this session first observed the repo.
#      That is the best bound available and is never earlier than the true
#      session start, so the filter can only ever be conservative (it never
#      lets an older stash through). The baseline is therefore captured even
#      for a repo holding NO stashes, so entering a repo establishes that bound
#      before any stash exists there.
#
# An unusable baseline and the pre-#2306 legacy flat baseline (a plain file at
# <dir>/<session-id>) both degrade to SILENCE — never to a false alarm. A stash
# genuinely created during the session is still reported, in the SessionStart
# repo, in a repo entered later, and through a linked worktree.
#
# Four further filters keep the block SATISFIABLE (issues #2686, #2735). A
# Stop hook that cannot be cleared teaches the agent to ignore it, which is
# strictly worse than a hook that never fires:
#
#   4. Redundancy. A stash whose tree already equals the working tree holds
#      nothing the tree does not, so reporting it is pure noise. That is the
#      shape auto-checkpoint.sh produces (`git stash create` + `git stash
#      store`, since #2610/#2641) whenever the checkpointed command changed
#      nothing in the repo. `git diff` cannot see untracked files, so a stash
#      carrying an untracked payload — a 3rd parent, which only
#      `git stash push -u` creates — is NEVER called redundant; that payload
#      is exactly the content #2610 was filed to protect.
#
#   5. Report-once memory. Hashes that were actually reported are appended to
#      a sibling `<baseline>.reported` file, so a stash surfaced once and
#      consciously kept stops re-blocking every Stop for the life of the
#      session. The key is the commit hash, not `stash@{N}`, so the memory
#      survives reindexing when an earlier stash is dropped. It is a SIBLING
#      of the baseline on purpose: appending to the baseline itself would make
#      a session stash indistinguishable from a pre-existing one and would
#      collide with defence 2's 0-byte path.
#
#   6. Provenance-aware remedy. `git stash pop` is the wrong verb for an
#      auto-checkpoint — at best a no-op, at worst it restores a deliberate
#      mutation the session made on purpose. Checkpoint entries are worded
#      "verify …, then git stash drop"; hand-made stashes keep `pop`.
#
#   7. Committed content (#2735, split out of #2652). A stash whose tree is
#      already present among the trees of commits reachable from HEAD, the
#      local branches, the remote refs and the tags holds nothing that is not
#      recoverable from the history itself — the exact shape the #2652 thread
#      records: checkpoints taken before a deletion whose files then landed
#      in commits (`637f3c8a`, `ddd852ff`). Reporting one blocks Stop on work
#      that already exists on a branch, and an agent under auto mode cannot
#      drop it (the classifier refuses `git stash drop` as irreversible
#      destruction). The scan is bounded twice, both bounds fail toward
#      reporting: commits are limited to those CREATED SINCE THE SESSION
#      START (an older bound would be a lie that suppresses; a missing bound
#      disables the filter entirely), and to a fixed max-count so a large
#      repo cannot stretch the Stop timeout. Refs/stash is deliberately
#      EXCLUDED from the walk (`--branches --remotes --tags` + HEAD, not
#      `--all`): with stash refs included every stash would trivially
#      suppress its own and its neighbours' trees, including the case where
#      the only other copy sits in another stash the user later drops. The
#      3rd-parent guard from filter 4 applies here too: a tracked-tree match
#      says nothing about a `push -u` stash's untracked payload.
#
#   8. Opt-in checkpoints (#2652). auto-checkpoint.sh is off unless
#      CLAUDE_HOOKS_ENABLE_AUTO_CHECKPOINT=1, and this hook's checkpoint
#      branch goes with it: without the flag, an `auto-checkpoint before …`
#      entry is not reported. Hand-made stashes are judged as before.
#
#   9. Source worktree (#3055). Filter 4 compares against the Stop hook's
#      cwd, but refs/stash is shared, so a checkpoint a worktree subagent
#      took never matched the parent's checkout. auto-checkpoint.sh tags its
#      message `[worktree: <toplevel>]`; when that directory is still a
#      worktree of this stash namespace the filter 4 comparison runs there,
#      and once it is gone the stash is redundant only if every path in its
#      tree matches one local or origin/* branch (bounded branch scan). The
#      tag is part of the subject, so the report names the source. Untagged
#      stashes keep filter 4 alone.
#
# All new filters fail toward REPORTING: an unreadable `.reported` file, an
# errored `git diff` or any failure in the committed-content walk leaves the
# stash in the report. Silence is the safe degradation for a false ALARM
# (defences 1-3); reporting is the safe degradation for information LOSS.
#
# Opt out entirely with CLAUDE_HOOKS_DISABLE_GIT_STASH_REMINDER=1, matching the
# convention in repo-deletion-safety.sh and its ten siblings.
set -euo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

# Opt out (#2686). Checked first so a disabled hook costs nothing.
if [ "${CLAUDE_HOOKS_DISABLE_GIT_STASH_REMINDER:-}" = "1" ]; then
  exit 0
fi

# Stable per-namespace filename. MUST stay byte-identical to the copy in
# git-stash-session-init.sh — the two scripts have to agree on where a repo's
# baseline lives.
repo_key() {
  local root="$1" key=""
  if command -v shasum >/dev/null 2>&1; then
    key=$(printf '%s' "$root" | shasum -a 256 2>/dev/null | cut -d' ' -f1)
  elif command -v sha256sum >/dev/null 2>&1; then
    key=$(printf '%s' "$root" | sha256sum 2>/dev/null | cut -d' ' -f1)
  fi
  if [ -z "$key" ]; then
    key=$(printf '%s' "$root" | tr -c 'a-zA-Z0-9_-' '_')
  fi
  printf '%s' "${key:0:64}"
}

# Absolute, symlink-resolved path of the git COMMON dir — the directory that
# holds refs/stash. Every linked worktree of a repo resolves to the SAME value,
# which is what makes one stash namespace map to one baseline. MUST stay
# byte-identical to the copy in git-stash-session-init.sh.
stash_namespace() { # stash_namespace <cwd>
  local cwd="$1" gcd=""
  gcd=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
  if [ -z "$gcd" ]; then
    # git < 2.31 has no --path-format; the bare form is relative to <cwd>.
    gcd=$(git -C "$cwd" rev-parse --git-common-dir 2>/dev/null || true)
    case "$gcd" in
    '' | /*) ;;
    *) gcd="$cwd/$gcd" ;;
    esac
  fi
  if [ -z "$gcd" ]; then
    return 0
  fi
  (cd "$gcd" 2>/dev/null && pwd -P) || printf '%s' "$gcd"
}

# Portable mtime in epoch seconds (GNU stat, then BSD stat, then 0).
file_mtime() {
  local mt
  mt=$(stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0)
  case "$mt" in
  '' | *[!0-9]*) printf '0' ;;
  *) printf '%s' "$mt" ;;
  esac
}

# True when the stash commit's tree already equals the working tree, i.e. the
# stash holds nothing the tree does not (#2686, filter 4).
#
# The 3rd-parent guard is load-bearing, not defensive padding: `git diff`
# compares tracked content only, so a stash carrying untracked files could have
# a matching tracked tree while still holding the one kind of content that
# cannot be recovered from anywhere else. Only `git stash push -u` produces
# that 3rd parent — `git stash create`, which takes no options, does not
# (verified on git 2.43), which is why auto-checkpoint stashes are exactly comparable.
#
# Any git failure returns non-zero, i.e. "not redundant", so an odd repo state
# degrades to reporting rather than to silent information loss.
stash_is_redundant() { # stash_is_redundant <cwd> <stash-sha>
  if git -C "$1" rev-parse --verify --quiet "$2^3" >/dev/null 2>&1; then
    return 1
  fi
  git -C "$1" diff --quiet "$2" -- >/dev/null 2>&1
}

# The source worktree auto-checkpoint.sh names in a checkpoint's message as a
# trailing `[worktree: <toplevel>]` tag (#3055, filter 9). Prints nothing for
# an untagged subject.
checkpoint_source() { # checkpoint_source <subject>
  case "$1" in
  *" [worktree: "*"]") ;;
  *) return 0 ;;
  esac
  local src="${1##*" [worktree: "}"
  printf '%s' "${src%]}"
}

# True when every path in the stash's tree has the same blob (and mode) on ONE
# local or origin/* branch, i.e. the stash holds nothing a branch does not
# (#3055, filter 9, option B). Paths the branch has and the stash lacks are
# ignored: a branch may carry later files. The branch scan is bounded to the
# most recently committed refs so a repo with many branches cannot stretch
# the 10s Stop budget; a miss there costs a report, never a silence. Any git
# failure, and a stash with an untracked payload (3rd parent, see
# stash_is_redundant), returns non-zero: "not contained".
STASH_CONTAINMENT_MAX_BRANCHES=50
stash_contained_in_branch() { # stash_contained_in_branch <cwd> <stash-sha>
  if git -C "$1" rev-parse --verify --quiet "$2^3" >/dev/null 2>&1; then
    return 1
  fi
  local refs ref out
  refs=$(git -C "$1" for-each-ref --sort=-committerdate \
    --count="$STASH_CONTAINMENT_MAX_BRANCHES" --format='%(objectname)' \
    refs/heads refs/remotes/origin 2>/dev/null || true)
  while IFS= read -r ref; do
    [ -z "$ref" ] && continue
    # A = in the stash, not on the branch; M/T = differs. Empty = contained.
    if out=$(git -C "$1" diff-tree -r --no-renames --name-only \
      --diff-filter=AMT "$ref" "$2" 2>/dev/null) && [ -z "$out" ]; then
      return 0
    fi
  done <<<"$refs"
  return 1
}

# Filter 9 (#3055): judge a worktree-tagged stash where it came from. When the
# tagged directory is still a worktree of THIS stash namespace, run the filter
# 4 comparison there (option A); otherwise (removed, or a path now belonging
# to something else) fall back to branch containment (option B). An untagged
# stash returns non-zero, keeping the pre-#3055 behaviour.
stash_redundant_at_source() { # stash_redundant_at_source <cwd> <stash-sha> <subject>
  local src
  src=$(checkpoint_source "$3")
  [ -n "$src" ] || return 1
  if [ -d "$src" ] && [ "$(stash_namespace "$src")" = "$STASH_ROOT" ]; then
    stash_is_redundant "$src" "$2"
    return
  fi
  stash_contained_in_branch "$1" "$2"
}

# Trees of commits whose content this session could not have added anything
# to (#2735, filter 7): HEAD, the local branches, the remote refs and the
# tags — NOT --all, which walks refs/stash and would let stashes suppress one
# another (see the header). Bounded by the session start (filter 3's bound, so
# the first observation is authoritative for THIS session) and by max-count,
# so neither a long session nor a huge repo can stretch the 10s Stop budget.
# A prune that misses an eligible commit costs a report, never a silence.
#
# An errored walk yields nothing; an EMPTY index leaves the caller's fixed-
# string comparison unmatched, so the stash is REPORTED and a repo where git
# log fails behaves exactly as it did before this filter existed.
STASH_DEDUP_MAX_COMMITS=2000
committed_trees() { # committed_trees <cwd> <bound-epoch>
  git -C "$1" log --max-count="$STASH_DEDUP_MAX_COMMITS" \
    HEAD --branches --remotes --tags --format='%T %ct' 2>/dev/null |
    awk -v b="$2" '!seen[$1]++ && (b == 0 || ($2 + 0) >= b + 0) { print $1 }' ||
    true
}

# Read JSON input from stdin and extract fields
INPUT=$(cat)
CWD=$(echo "$INPUT" | jq -r '.cwd // empty')
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // empty')
STOP_HOOK_ACTIVE=$(echo "$INPUT" | jq -r '.stop_hook_active // false')

# Guard: stop_hook_active - prevent infinite loops
# When Claude is already acting on a previous stop hook's feedback,
# do not block again
if [ "$STOP_HOOK_ACTIVE" = "true" ]; then
  exit 0
fi

# Guard: no working directory provided
if [ -z "$CWD" ]; then
  exit 0
fi

# Guard: not a git repository
if ! git -C "$CWD" rev-parse --git-dir >/dev/null 2>&1; then
  exit 0
fi

# Sanitize session_id (keep only alnum, hyphens, underscores)
SESSION_ID=$(echo "$SESSION_ID" | tr -cd 'a-zA-Z0-9_-')
if [ -z "$SESSION_ID" ]; then
  exit 0
fi

# Resolve the stash namespace the stashes actually belong to. This is the key
# the baseline must be looked up by — NOT the session alone, not the
# SessionStart cwd, and not the worktree toplevel (defence 1).
STASH_ROOT=$(stash_namespace "$CWD")
if [ -z "$STASH_ROOT" ]; then
  exit 0
fi
# Only used to name the location in the message the user reads.
REPO_ROOT=$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null || printf '%s' "$CWD")

BASELINE_ROOT="${CLAUDE_STASH_BASELINE_DIR:-/tmp/claude-stash-baselines}"
SESSION_BASELINE_DIR="${BASELINE_ROOT}/${SESSION_ID}.d"
BASELINE_FILE="${SESSION_BASELINE_DIR}/$(repo_key "$STASH_ROOT")"
# Sibling of the baseline, never the baseline itself (see the header): hashes
# this session has ALREADY surfaced to the user (#2686, filter 5).
REPORTED_FILE="${BASELINE_FILE}.reported"

CURRENT_STASHES=$(git -C "$CWD" stash list --format='%H|%gd|%ct|%gs' 2>/dev/null || true)

# Defence 3's bound, read BEFORE the capture below so the capture itself can
# use it (see the header for the fallback rationale).
SESSION_START=$(file_mtime "${SESSION_BASELINE_DIR}/.session-start")

if [ -f "$BASELINE_FILE" ] && [ ! -s "$BASELINE_FILE" ]; then
  # Defence 2: present but 0 bytes. Every baseline this hook family writes
  # carries a `# <namespace>` header, so a repo that legitimately had no
  # stashes still yields a non-empty file. An empty one therefore means the
  # capture failed or predates #2306 — the state is UNKNOWN, so treat
  # everything present as pre-existing and say nothing this Stop.
  {
    printf '# %s\n' "$STASH_ROOT"
    printf '%s\n' "$CURRENT_STASHES" | cut -d'|' -f1 | grep -v '^$' || true
  } >"$BASELINE_FILE" 2>/dev/null || true
  exit 0
fi

if [ ! -f "$BASELINE_FILE" ]; then
  # Defence 1: first time this session has observed this stash namespace.
  # Record what was already here — bounded by the session start, so a stash
  # the session itself created is NOT absorbed into the baseline — then fall
  # through and judge the remainder normally. Without a session-start bound
  # the only safe reading is that everything present is pre-existing, which
  # degrades this namespace to silence.
  mkdir -p "$SESSION_BASELINE_DIR" 2>/dev/null || true
  {
    printf '# %s\n' "$STASH_ROOT"
    printf '%s\n' "$CURRENT_STASHES" | awk -F'|' -v s="$SESSION_START" '
            $1 == "" { next }
            s > 0 && $3 ~ /^[0-9]+$/ && $3 + 0 >= s + 0 { next }
            { print $1 }
        '
  } >"$BASELINE_FILE" 2>/dev/null || true
  if [ ! -s "$BASELINE_FILE" ]; then
    # The capture could not be written (read-only baseline dir, full disk).
    # A successful one always contains at least the header, so an unwritten
    # or empty file here means this session has NO record of the namespace
    # and no bound derived from it — there is no basis for any claim.
    exit 0
  fi
  if [ "$SESSION_START" -eq 0 ]; then
    # No marker and no prior observation: the capture we just made is the
    # earliest bound available. It suppresses every stash present right now.
    SESSION_START=$(file_mtime "$BASELINE_FILE")
  fi
fi

# Fast path: nothing to report. Runs AFTER the capture so that entering a
# stash-free repo still establishes its baseline (and, with no `.session-start`
# marker, the session-start bound) before any stash exists there.
if [ -z "$CURRENT_STASHES" ]; then
  exit 0
fi

BASELINE_HASHES=$(cat "$BASELINE_FILE" 2>/dev/null || true)
# Unreadable/absent memory reads as "nothing reported yet", which re-reports a
# stash rather than swallowing it — the conservative direction for this filter.
REPORTED_HASHES=$(cat "$REPORTED_FILE" 2>/dev/null || true)
if [ "$SESSION_START" -eq 0 ]; then
  SESSION_START=$(file_mtime "$BASELINE_FILE")
fi

# Filter 7's index (#2735), built once per Stop and shared by every stash.
# "Unknown bound" (no marker, no prior observation) leaves SESSION_START at 0,
# and committed_trees treats a 0 bound as "no epoch bound": the max-count cap
# alone bounds the walk, and the filter stays available rather than
# disappearing for exactly the sessions that lack a marker. On untracked-only
# repos, `--branches --remotes --tags` can legitimately find no refs and walk
# only what HEAD reaches — same intent as today, just cheaper.
COMMITTED_TREES=$(committed_trees "$CWD" "$SESSION_START")

# Compare: find stashes whose hashes are NOT in the baseline
NOW=$(date +%s)
NEW_STASHES=""
NEW_COUNT=0
# Appended to REPORTED_FILE in one write once the report is built.
REPORTED_NOW=""
# Set when at least one reported entry came from auto-checkpoint.sh, which
# changes the remedy wording (#2686, filter 6).
HAS_CHECKPOINT=0
# Filter 8 (#2652): checkpoint entries are judged only when the session opted
# in to auto-checkpoint.sh. Only the literal "1" counts, matching that hook.
CHECKPOINTS_ENABLED=0
if [ "${CLAUDE_HOOKS_ENABLE_AUTO_CHECKPOINT:-}" = "1" ]; then
  CHECKPOINTS_ENABLED=1
fi

while IFS='|' read -r hash ref ts subject; do
  [ -z "$hash" ] && continue
  [ -z "$ts" ] && continue
  # A non-numeric timestamp cannot be reasoned about; skip rather than guess.
  case "$ts" in
  *[!0-9]*) continue ;;
  esac

  # Skip stashes that existed at session start (in the baseline)
  if [ -n "$BASELINE_HASHES" ] && grep -qF "$hash" <<<"$BASELINE_HASHES" 2>/dev/null; then
    continue
  fi

  # Defence 3: a stash created before this session began cannot be a session
  # stash, regardless of what the baseline does or does not contain.
  if [ "$SESSION_START" -gt 0 ] && [ "$ts" -lt "$SESSION_START" ]; then
    continue
  fi

  # Filter 8 (#2652): auto-checkpoint.sh is opt-in, and its reminder branch
  # goes with it. Without CLAUDE_HOOKS_ENABLE_AUTO_CHECKPOINT=1 a checkpoint
  # entry (left by a peer session or subagent that opted in) is not reported;
  # hand-made stashes are unaffected. Same subject match as filter 6 below.
  if [ "$CHECKPOINTS_ENABLED" -eq 0 ]; then
    case "$subject" in
    "auto-checkpoint before "* | *": auto-checkpoint before "*) continue ;;
    esac
  fi

  # Filter 5: already surfaced to the user earlier in this session. Reviewing
  # a stash and keeping it deliberately must clear the block; only deleting
  # the stash used to, which made the block unsatisfiable (#2686).
  if [ -n "$REPORTED_HASHES" ] && grep -qF "$hash" <<<"$REPORTED_HASHES" 2>/dev/null; then
    continue
  fi

  # Filter 4: nothing to recover. Runs LAST of the filters because it is the
  # only one that costs a tree comparison (this hook's Stop timeout is 10s).
  if stash_is_redundant "$CWD" "$hash"; then
    continue
  fi

  # Filter 9 (#3055): a checkpoint from a linked worktree, judged there or,
  # once that worktree is gone, against the branches.
  if stash_redundant_at_source "$CWD" "$hash" "$subject"; then
    continue
  fi

  STASH_TREE=$(git -C "$CWD" rev-parse --quiet --verify "$hash^{tree}" 2>/dev/null || true)

  # Filter 7 (#2735): the same, for content already committed on a branch —
  # a checkpoint taken before a deletion whose files then landed in commits.
  # When the tree hash cannot be resolved, or the index is EMPTY (an errored
  # walk, a repo with no eligible refs and no commits), the comparison cannot
  # match and the stash is REPORTED, consistent with this filter's fail-
  # toward-reporting contract. A NON-EMPTY index only suppresses trees
  # actually present in it, so a walk that stopped early (the max-count cap)
  # can only over-report, never under-report.
  if ! grep -qFx "$STASH_TREE" <<<"$COMMITTED_TREES"; then
    NEW_COUNT=$((NEW_COUNT + 1))
    AGE=$((NOW - ts))
    HOURS=$((AGE / 3600))
    MINS=$(((AGE % 3600) / 60))
    if [ "$HOURS" -gt 0 ]; then
      AGE_STR="${HOURS}h ${MINS}m ago"
    else
      AGE_STR="${MINS}m ago"
    fi
    # Filter 6: `pop` is wrong for a checkpoint this hook family made itself.
    # auto-checkpoint.sh writes its message through `git stash store -m`, which
    # stores it verbatim; `git stash push -m` would prefix "On <branch>: ".
    # Match both so the wording survives a change of mechanism.
    case "$subject" in
    "auto-checkpoint before "* | *": auto-checkpoint before "*)
      ACTION="verify against the working tree, then git stash drop"
      HAS_CHECKPOINT=1
      ;;
    *)
      ACTION="git stash pop"
      ;;
    esac
    NEW_STASHES="${NEW_STASHES}  ${ref} (${AGE_STR}): ${subject} → ${ACTION}\n"
    REPORTED_NOW="${REPORTED_NOW}${hash}"$'\n'
  fi
done <<<"$CURRENT_STASHES"

# No new stashes → exit silently
if [ "$NEW_COUNT" -eq 0 ]; then
  exit 0
fi

# Remember what is about to be reported so the next Stop does not re-block on
# it (#2686, filter 5). Written BEFORE the block is emitted: a failed write
# degrades to today's re-reporting behaviour, never to silence about a stash
# the user has not seen. The braces put the redirection failure itself inside
# the suppressed group.
if [ -n "$REPORTED_NOW" ]; then
  { printf '%s' "$REPORTED_NOW" >>"$REPORTED_FILE"; } 2>/dev/null || true
fi

# Build the reason message for new session stashes only
REASON="Found ${NEW_COUNT} git stash(es) created during this session in ${REPO_ROOT}. Review before exiting:\n"
if [ "$HAS_CHECKPOINT" -eq 1 ]; then
  # At least one entry is an auto-checkpoint, for which "pop or apply" is the
  # wrong instruction; each line carries its own verb instead.
  REASON="${REASON}\nSession stashes — review each one:\n${NEW_STASHES}"
else
  REASON="${REASON}\nSession stashes — pop or apply them:\n${NEW_STASHES}"
fi
REASON="${REASON}\nRun 'git stash list' to inspect, or 'git stash show -p stash@{N}' to review contents."
REASON="${REASON}\nEach stash is reported once per session, so reviewing and keeping one clears this block. Set CLAUDE_HOOKS_DISABLE_GIT_STASH_REMINDER=1 to silence the hook entirely."

# Output block decision with proper JSON escaping via jq
FORMATTED_REASON=$(printf '%b' "$REASON")
# shellcheck disable=SC2016  # jq expression, not shell expansion
jq -n --arg reason "$(hook_block_msg "$FORMATTED_REASON")" '{"decision": "block", "reason": $reason}'
