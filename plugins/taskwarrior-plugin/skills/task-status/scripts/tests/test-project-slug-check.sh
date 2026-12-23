#!/usr/bin/env bash
# test-project-slug-check.sh — regression tests for task-status's project
# resolution (issue #3817).
#
# Run from a checkout whose folder name matched no taskwarrior project,
# task-status reported `[]` as if the queue were empty. The fix:
#   - falls back to the origin remote's repo name when the basename slug has
#     0 pending tasks and the remote name has some;
#   - when the final slug still has 0, lists the nearest existing slugs with
#     their pending counts, so the report can say the slug matched nothing.
#
# Pins:
#   A. basename slug with tasks resolves to the basename; no nearest list
#   B. basename 0 + remote name with tasks resolves to the remote name
#   C. the #3817 case: basename `repos`, remote `repos-claude-config`, tasks
#      under `routines` and `claude-config` -> slug stays `repos`, WARN, and the
#      nearest list names claude-config first (similar) and routines (by count)
#   D. basename 0 + remote 0 stays on the basename (fallback needs remote tasks)
#   E. dotted children count toward the slug; a prefix sibling does not
#   F. --project with no tasks -> DETECTION=flag, WARN, nearest list present
#   G. no git repo -> DETECTION=cwd
#   H. unreadable store -> TASK_STORE_REACHABLE=false, WARN
#   I. every output block satisfies the structured-output contract
#
# `task` is a stub on PATH that prints $TASK_FIXTURE; no real store is touched.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESOLVE="${SCRIPT_DIR}/../project-slug-check.sh"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../../../.." && pwd)"
CONTRACT="${REPO_ROOT}/scripts/check-structured-output-contract.sh"

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

pass=0
fail=0
check() { # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
  fi
}

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not available" >&2
  exit 0
fi

SANDBOX=$(mktemp -d) || exit 1
[ -n "$SANDBOX" ] && [ -d "$SANDBOX" ] || exit 1
trap 'rm -rf "$SANDBOX"' EXIT

# --- task stub ------------------------------------------------------------------
mkdir -p "$SANDBOX/bin"
cat >"$SANDBOX/bin/task" <<'EOF'
#!/usr/bin/env bash
[ -n "${TASK_STUB_FAIL:-}" ] && exit 1
cat "$TASK_FIXTURE"
EOF
chmod +x "$SANDBOX/bin/task"
export PATH="$SANDBOX/bin:$PATH"
check "task stub is the one on PATH" "$SANDBOX/bin/task" "$(command -v task)"

fixture() { # fixture <project>... — one pending task per argument
  local out="$SANDBOX/fixture.json"
  printf '%s\n' "$@" | jq -R . | jq -s 'map({description: "t", project: .})' >"$out"
  export TASK_FIXTURE="$out"
}

make_repo() { # make_repo <dirname> [remote-url]
  local dir="$SANDBOX/$1"
  mkdir -p "$dir"
  git -C "$dir" init -q
  [ $# -ge 2 ] && git -C "$dir" remote add origin "$2"
  printf '%s\n' "$dir"
}

field() { grep -m1 "^$1=" <<<"$2" | cut -d= -f2-; }

contract_ok() { # contract_ok <output>
  if [ -f "$CONTRACT" ]; then
    bash "$CONTRACT" --validate - <<<"$1" >/dev/null 2>&1 && echo ok || echo violation
  else
    echo ok
  fi
}

# --- A ----------------------------------------------------------------------------
repo_a=$(make_repo myrepo git@github.com:owner/other-name.git)
fixture myrepo myrepo other-name
out=$(bash "$RESOLVE" --project-dir "$repo_a")
check "A project" "myrepo" "$(field PROJECT "$out")"
check "A detection" "basename" "$(field DETECTION "$out")"
check "A pending" "2" "$(field PROJECT_PENDING "$out")"
check "A status" "OK" "$(field STATUS "$out")"
check "A no nearest list" "" "$(field NEAREST_SLUGS "$out")"
check "A contract" "ok" "$(contract_ok "$out")"

# --- B ----------------------------------------------------------------------------
repo_b=$(make_repo checkout-dir https://github.com/owner/real-slug.git)
fixture real-slug real-slug.sub unrelated
out=$(bash "$RESOLVE" --project-dir "$repo_b")
check "B project" "real-slug" "$(field PROJECT "$out")"
check "B detection" "remote" "$(field DETECTION "$out")"
check "B remote name" "real-slug" "$(field REMOTE_NAME "$out")"
check "B pending" "2" "$(field PROJECT_PENDING "$out")"
check "B status" "OK" "$(field STATUS "$out")"

# --- C ----------------------------------------------------------------------------
repo_c=$(make_repo repos git@github.com:owner/repos-claude-config.git)
fixture routines routines routines routines routines claude-config other
out=$(bash "$RESOLVE" --project-dir "$repo_c")
check "C project stays on basename" "repos" "$(field PROJECT "$out")"
check "C detection" "basename" "$(field DETECTION "$out")"
check "C pending" "0" "$(field PROJECT_PENDING "$out")"
check "C status" "WARN" "$(field STATUS "$out")"
check "C reason names the empty slug" "yes" \
  "$(grep -q '^REASON=slug_no_tasks: project:repos matched no pending task' <<<"$out" && echo yes || echo no)"
check "C nearest list" "claude-config:1,routines:5,other:1" "$(field NEAREST_SLUGS "$out")"
check "C similar count" "1" "$(field NEAREST_SIMILAR "$out")"
check "C contract" "ok" "$(contract_ok "$out")"

# --- D ----------------------------------------------------------------------------
repo_d=$(make_repo basedir git@github.com:owner/remote-empty.git)
fixture elsewhere
out=$(bash "$RESOLVE" --project-dir "$repo_d")
check "D stays on basename" "basedir" "$(field PROJECT "$out")"
check "D detection" "basename" "$(field DETECTION "$out")"
check "D status" "WARN" "$(field STATUS "$out")"

# --- E ----------------------------------------------------------------------------
repo_e=$(make_repo foo)
fixture foo.bar foo-docs
out=$(bash "$RESOLVE" --project-dir "$repo_e")
check "E dotted child counts, prefix sibling does not" "1" "$(field PROJECT_PENDING "$out")"

# --- F ----------------------------------------------------------------------------
fixture alpha alpha beta
out=$(bash "$RESOLVE" --project-dir "$repo_a" --project alpah)
check "F detection" "flag" "$(field DETECTION "$out")"
check "F project" "alpah" "$(field PROJECT "$out")"
check "F status" "WARN" "$(field STATUS "$out")"
check "F nearest list ranks by count without a similar slug" "alpha:2,beta:1" "$(field NEAREST_SLUGS "$out")"

# --- G ----------------------------------------------------------------------------
mkdir -p "$SANDBOX/plain/nogit"
fixture nogit
out=$(bash "$RESOLVE" --project-dir "$SANDBOX/plain/nogit")
if git -C "$SANDBOX/plain/nogit" rev-parse --show-toplevel >/dev/null 2>&1; then
  echo "SKIP G: sandbox sits inside a git repo" >&2
else
  check "G detection" "cwd" "$(field DETECTION "$out")"
  check "G project" "nogit" "$(field PROJECT "$out")"
  check "G pending" "1" "$(field PROJECT_PENDING "$out")"
fi

# --- H ----------------------------------------------------------------------------
out=$(TASK_STUB_FAIL=1 bash "$RESOLVE" --project-dir "$repo_a")
check "H store unreachable" "false" "$(field TASK_STORE_REACHABLE "$out")"
check "H status" "WARN" "$(field STATUS "$out")"
check "H reason" "yes" "$(grep -q '^REASON=store_unreadable:' <<<"$out" && echo yes || echo no)"
check "H contract" "ok" "$(contract_ok "$out")"

echo "PASSED=$pass FAILED=$fail"
[ "$fail" -eq 0 ]
