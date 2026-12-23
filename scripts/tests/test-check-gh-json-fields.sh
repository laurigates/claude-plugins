#!/usr/bin/env bash
# shellcheck disable=SC2016  # file-level: backticks and $PR in planted fixtures are literal markdown
# Regression test for scripts/check-gh-json-fields.py
#
#   DETECTION  — an unknown field is flagged with its file, line and command
#   NARROWNESS — accepted fields, a blockquote, an unlisted command and a second
#                gh command on the same line are read correctly
#   TEETH      — the pre-fix git-plugin files, pinned at 25d4e8d63, are ERROR
#   CONTRACT   — output passes check-structured-output-contract.sh --validate
#   EMPTY      — a tree with nothing to scan is ERROR, not OK
#   REPO       — this repository is clean
#
# Exit codes: 0 all assertions pass, 1 otherwise.
set -uo pipefail

# pre-commit exports GIT_INDEX_FILE (and a hook may export GIT_DIR); clear them
# so every git call below targets the repo or fixture it names (#1745).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
guard="$repo_root/scripts/check-gh-json-fields.py"
contract="$repo_root/scripts/check-structured-output-contract.sh"
prefix_commit="25d4e8d63998a9f165b5c8a3aa5abdc5ee93f0a9"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf '  PASS: %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL: %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/    /'; }

work="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$work" ] || [ ! -d "$work" ]; then echo "mktemp returned no dir" >&2; exit 1; fi
trap 'rm -rf "$work"' EXIT
doc="plugins/demo-plugin/skills/demo/SKILL.md"
mkdir -p "$work/tree/$(dirname "$doc")" "$work/empty"

run_guard() { python3 "$guard" --project-dir "$1" 2>&1; }

# run_case <label> <expected issue text, or "clean"> <body>
run_case() {
  local label="$1" want="$2" body="$3" out rc
  printf '%s\n' "$body" > "$work/tree/$doc"
  out="$(run_guard "$work/tree")"; rc=$?
  if [ "$want" = clean ]; then
    if [ "$rc" -eq 0 ] && grep -q '^STATUS=OK$' <<<"$out"; then ok "$label"; else bad "$label (rc=$rc)" "$out"; fi
  elif [ "$rc" -eq 1 ] && grep -qF -- "$want" <<<"$out"; then
    ok "$label"
  else
    bad "$label (rc=$rc)" "$out"
  fi
}

printf 'test-check-gh-json-fields\n'

run_case "pr checks conclusion" "FILE=$doc LINE=2 MSG=gh pr checks --json has no conclusion;" $'x\n`gh pr checks $PR --json name,state,conclusion`'
run_case "continued line reports its first line" "LINE=1 MSG=gh run list --json has no durationMs;" $'gh run list --limit 10 \\\n  --json databaseId,durationMs'
run_case "field after a variable-free flag" "gh repo view --json has no hasPagesEnabled;" 'gh repo view o/r --json hasPagesEnabled'
run_case "second command on the line is attributed to itself" "gh run list --json has no headRefName;" 'gh pr view 1 --json headRefName && gh run list --json headRefName'

run_case "accepted fields are clean" clean 'gh pr checks $PR --json name,state,bucket,link'
run_case "nested gh call keeps its own field list" clean 'gh run list --branch $(gh pr view $PR --json headRefName --jq .headRefName) --json databaseId'
run_case "blockquote may cite the wrong form" clean '> Not `gh pr checks --json conclusion`.'
run_case "command missing from the table is not checked" clean 'gh stack view --json anything'

printf 'gh pr checks 1 --json conclusion\n' > "$work/tree/$doc"
out="$(run_guard "$work/tree" || true)"
if vout="$(printf '%s\n' "$out" | bash "$contract" --validate 2>&1)"; then ok "ERROR output passes the contract"; else bad "ERROR output contract" "$vout"; fi
printf 'gh pr checks 1 --json name\n' > "$work/tree/$doc"
out="$(run_guard "$work/tree" || true)"
if vout="$(printf '%s\n' "$out" | bash "$contract" --validate 2>&1)"; then ok "OK output passes the contract"; else bad "OK output contract" "$vout"; fi

out="$(run_guard "$work/empty")"; rc=$?
if [ "$rc" -eq 1 ] && grep -q 'TYPE=nothing_scanned' <<<"$out"; then ok "empty tree is ERROR"; else bad "empty tree (rc=$rc)" "$out"; fi

# CI checks out shallow, so the pinned commit may be absent; it is on main.
if ! git -C "$repo_root" cat-file -e "$prefix_commit^{commit}" 2>/dev/null; then
  git -C "$repo_root" fetch --quiet --depth=1 origin "$prefix_commit" 2>/dev/null || true
fi
if git -C "$repo_root" cat-file -e "$prefix_commit^{commit}" 2>/dev/null; then
  for old in plugins/git-plugin/skills/gh-cli-agentic/SKILL.md plugins/git-plugin/skills/git-branch-pr-workflow/scripts/pr-context.sh; do
    mkdir -p "$work/teeth/$(dirname "$old")"
    git -C "$repo_root" show "$prefix_commit:$old" > "$work/teeth/$old"
  done
  out="$(run_guard "$work/teeth")"; rc=$?
  if [ "$rc" -eq 1 ] && grep -q '^ISSUE_COUNT=5$' <<<"$out" && grep -q 'FILE=.*pr-context.sh' <<<"$out"; then ok "pre-fix files are ERROR"; else bad "pre-fix files (rc=$rc)" "$out"; fi
else
  bad "teeth: commit $prefix_commit not in this clone (shallow?)"
fi

out="$(run_guard "$repo_root")"; rc=$?
if [ "$rc" -eq 0 ]; then ok "this repository is clean"; else bad "this repository (rc=$rc)" "$out"; fi

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
