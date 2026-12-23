#!/usr/bin/env bash
# blueprint-derive-tests analysis (read-only)
# Classifies fix/feat commits from git history, detects whether each commit
# carried an inline test-file change, and assigns a severity via the fixed
# matrix. The generative TRP document and recommendation output stay with
# the model — this script only emits the deterministic classification.
#
# Usage: bash blueprint-derive-tests.sh --project-dir <path> [--home-dir <path>]
#          [--limit N] [--since DATE] [--scope AREA]
#
# --project-dir is the git repo to analyse (the injectable seam: tests plant
# a tiny repo with feat/fix commits and point --project-dir at it so the run
# is fully offline). --limit caps how many commits are scanned (default 200;
# with --since the default is no cap). --scope keeps commits whose conventional
# scope is AREA or that touch a file under a directory named AREA.

set -uo pipefail

home_dir=""
project_dir=""
commit_limit=""
since_date=""
scope_area=""

while [ $# -gt 0 ]; do
  case "$1" in
    # `shift 2` past the end fails without shifting, so the loop would not end.
    --home-dir | --project-dir | --limit | --since | --scope)
      [ $# -ge 2 ] || { echo "missing value for $1" >&2; exit 2; } ;;
  esac
  case "$1" in
    --home-dir) home_dir="$2"; shift 2 ;;
    --project-dir) project_dir="$2"; shift 2 ;;
    --limit) commit_limit="${2:-}"; shift 2 ;;
    --since) since_date="${2:-}"; shift 2 ;;
    --scope) scope_area="${2:-}"; scope_area="${scope_area%/}"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

: "${home_dir:=$HOME}"
: "${project_dir:=$(pwd)}"
if [ -z "$commit_limit" ]; then
  if [ -n "$since_date" ]; then commit_limit="-1"; else commit_limit="200"; fi
fi

echo "=== BLUEPRINT DERIVE-TESTS ==="

run_status="OK"
issue_count=0
issues_list=""

add_issue() {
  issues_list="${issues_list}  - SEVERITY=$1 TYPE=$2 $3\n"
  issue_count=$((issue_count + 1))
}

if ! command -v git >/dev/null 2>&1; then
  echo "GIT_AVAILABLE=false"
  echo "STATUS=ERROR"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=missing_tool MSG=git is required but not installed"
  echo "=== END BLUEPRINT DERIVE-TESTS ==="
  exit 1
fi
echo "GIT_AVAILABLE=true"

# A scanned commit is a gap iff it modified no test file. Severity matrix:
#   fix:  + no inline test file -> CRITICAL  (bug fix shipped untested)
#   feat: + no inline test file -> MEDIUM    (feature shipped untested)
#   any   + inline test file    -> (not a gap; classified COVERED)
classify_severity() {
  # $1 = commit type (fix|feat), $2 = has_test (true|false)
  if [ "$2" = "true" ]; then
    echo "COVERED"
  elif [ "$1" = "fix" ]; then
    echo "CRITICAL"
  else
    echo "MEDIUM"
  fi
}

git_dir="${project_dir}/.git"
if [ ! -d "$git_dir" ] && ! git -C "$project_dir" rev-parse --git-dir >/dev/null 2>&1; then
  echo "GIT_REPO=false"
  echo "STATUS=ERROR"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=not_a_repo MSG=${project_dir} is not a git repository"
  echo "=== END BLUEPRINT DERIVE-TESTS ==="
  exit 1
fi
echo "GIT_REPO=true"

# A test path: a file in a test directory, or a file named by a test convention
# (test_x.py, x_test.go, x.test.ts, x.spec.js, XTest.java, conftest.py).
# Anchored on path separators so "latest.js" and "inspector.ts" do not count.
test_path_re='(^|/)(tests?|spec|__tests__|e2e)/|(^|/)test_[^/]*$|[._-](test|tests|spec)\.[^/]+$|(Test|Tests|Spec)\.[A-Za-z]+$|(^|/)conftest\.py$'

log_args=(--max-count="$commit_limit")
[ -n "$since_date" ] && log_args+=(--since="$since_date")

# in_scope <subject> <newline-separated files>: true when no --scope was given,
# the conventional scope equals AREA, or a file lies under a directory AREA.
in_scope() {
  [ -n "$scope_area" ] || return 0
  case "$1" in
    *"(${scope_area}):"* | *"(${scope_area})!:"*) return 0 ;;
  esac
  local changed_file
  while IFS= read -r changed_file; do
    case "$changed_file" in
      "${scope_area}"/* | */"${scope_area}"/*) return 0 ;;
    esac
  done <<< "$2"
  return 1
}

commits_scanned="$(git -C "$project_dir" log --format='%H' "${log_args[@]}" 2>/dev/null | grep -c . || true)"
newest_date="$(git -C "$project_dir" log --format='%cs' "${log_args[@]}" 2>/dev/null | sed -n '1p')"
oldest_date="$(git -C "$project_dir" log --format='%cs' "${log_args[@]}" 2>/dev/null | sed -n '$p')"

# Classify each fix/feat commit in scope and detect inline test changes.
fix_count=0; feat_count=0
critical_count=0; medium_count=0; covered_count=0
shas="$(git -C "$project_dir" log --format='%H %s' "${log_args[@]}" 2>/dev/null \
  | grep -E '^[a-f0-9]+ (fix|feat)(\([^)]*\))?(!)?:' || true)"

while IFS= read -r line; do
  [ -n "$line" ] || continue
  commit_sha="${line%% *}"
  subject="${line#* }"
  # `git show --name-only` handles root commits (which `diff-tree -r` skips
  # without --root); `--format=` strips the commit header so only paths print.
  changed_files="$(git -C "$project_dir" show --name-only --format= "$commit_sha" 2>/dev/null)"
  in_scope "$subject" "$changed_files" || continue
  case "$subject" in
    fix*) commit_type="fix"; fix_count=$((fix_count + 1)) ;;
    feat*) commit_type="feat"; feat_count=$((feat_count + 1)) ;;
    *) continue ;;
  esac

  # Inline test-file detection: did this commit touch a test path?
  if grep -qE "$test_path_re" <<< "$changed_files"; then
    has_test="true"
  else
    has_test="false"
  fi

  severity="$(classify_severity "$commit_type" "$has_test")"
  case "$severity" in
    CRITICAL)
      critical_count=$((critical_count + 1))
      add_issue ERROR coverage_gap "SHA=${commit_sha:0:12} TYPE=fix SEVERITY=CRITICAL SUBJECT=${subject}"
      ;;
    MEDIUM)
      medium_count=$((medium_count + 1))
      add_issue WARN coverage_gap "SHA=${commit_sha:0:12} TYPE=feat SEVERITY=MEDIUM SUBJECT=${subject}"
      ;;
    COVERED)
      covered_count=$((covered_count + 1))
      ;;
  esac
done <<< "$shas"

echo "COMMIT_LIMIT=${commit_limit}"
echo "COMMITS_SCANNED=${commits_scanned}"
echo "DATE_RANGE=${oldest_date:-none} to ${newest_date:-none}"
[ -n "$scope_area" ] && echo "SCOPE=${scope_area}"
echo "FIX_COMMITS=${fix_count}"
echo "FEAT_COMMITS=${feat_count}"
echo "GAPS_CRITICAL=${critical_count}"
echo "GAPS_MEDIUM=${medium_count}"
echo "COVERED_COMMITS=${covered_count}"
echo "GAPS_TOTAL=$((critical_count + medium_count))"

if [ "$critical_count" -gt 0 ]; then
  run_status="ERROR"
elif [ "$medium_count" -gt 0 ]; then
  run_status="WARN"
fi

echo "STATUS=${run_status}"
echo "ISSUE_COUNT=${issue_count}"
if [ -n "$issues_list" ]; then
  echo "ISSUES:"
  printf '%b' "$issues_list" | sed '/^$/d'
fi
echo "=== END BLUEPRINT DERIVE-TESTS ==="

[ "$run_status" = "ERROR" ] && exit 1
exit 0
