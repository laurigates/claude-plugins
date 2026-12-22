#!/usr/bin/env bash
# Regression test for scripts/check-dead-tool-grants.sh.
#
# The bug: LS, BashOutput, KillShell and MultiEdit were granted in 40 files'
# allowed-tools:/tools: frontmatter. None appears in the current tool docs
# (verified 2026-09-03 against https://code.claude.com/docs/en/tools, which
# lists 45 tools including their successors). Two ALWAYS-LOADED authoring rules
# were minting them, so the count grew with every skill written from them.
# TaskOutput joined in #2712: removed in 2.1.277 (upstream CHANGELOG) while
# still granted by plugins/agents-plugin/agents/{debug,test}.md.
#
# The negative cases carry as much weight as the positives: this guard scans a
# corpus where the retired names are legitimately DISCUSSED (the rules that
# document the removal, this file, and the guard itself). A checker that flagged
# every mention would be unusable and switched off.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
CHECK="$repo_root/scripts/check-dead-tool-grants.sh"

pass=0; fail=0
assert() { if [ "$2" = "true" ]; then pass=$((pass+1)); else echo "FAIL: $1" >&2; fail=$((fail+1)); fi; }
has() { grep -qF -- "$2" <<<"$1" && echo true || echo false; }

fx="$(mktemp -d)"; [ -n "$fx" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$fx"' EXIT

mkskill() { # mkskill <dir> <name> <grant-line>
  mkdir -p "$fx/$1/plugins/x-plugin/skills/$2"
  printf -- '---\nname: %s\ndescription: Use when testing.\n%s\n---\n\n# %s\n\nBody.\n' \
    "$2" "$3" "$2" > "$fx/$1/plugins/x-plugin/skills/$2/SKILL.md"
}

# --- A: the real repo is clean, and non-vacuously so -------------------------
echo "=== A: the swept repo is clean ==="
out="$(bash "$CHECK" 2>&1)"; rc=$?
assert "A exits 0" "$([ $rc -eq 0 ] && echo true || echo false)"
assert "A STATUS=OK" "$(has "$out" 'STATUS=OK')"
# Guard integrity: a checker that opened nothing would also print STATUS=OK.
assert "A is not SCANNED_EMPTY" "$(has "$out" 'SCANNED_EMPTY=false')"
assert "A read real grant lines" \
  "$([ "$(has "$out" 'GRANT_LINES=0')" = false ] && echo true || echo false)"

# --- B: each retired name IS caught in a grant -------------------------------
echo "=== B: a retired name in a grant is an ERROR ==="
for pair in "LS|Glob" "BashOutput|Bash" "KillShell|TaskStop" "MultiEdit|Edit" "TaskOutput|Read"; do
  name="${pair%%|*}"; succ="${pair##*|}"
  d="b-$name"
  mkskill "$d" "s" "allowed-tools: Read, Grep, $name, Write"
  out="$(bash "$CHECK" --project-dir "$fx/$d" 2>&1)"; rc=$?
  assert "B $name exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
  assert "B $name is named" "$(has "$out" "TOOL=$name")"
  # The finding must carry the successor, or it is a puzzle rather than a fix.
  assert "B $name names its successor $succ" "$(has "$out" "FIX=$succ")"
done

# --- G: REASON= on ERROR, absent on OK, both contract-valid (#2760) ----------
echo "=== G: REASON= and the structured-output contract ==="
CONTRACT="$repo_root/scripts/check-structured-output-contract.sh"
valid() { printf '%s\n' "$1" | bash "$CONTRACT" --validate - >/dev/null 2>&1 && echo true || echo false; }
mkskill g-bad "s" "allowed-tools: Read, MultiEdit, BashOutput"
out="$(bash "$CHECK" --project-dir "$fx/g-bad" 2>&1)"
assert "G REASON= names the first finding" "$(has "$out" 'REASON=dead_tool_grant: ')"
assert "G REASON= counts the other finding" "$(has "$out" ' (+1 more)')"
assert "G ERROR output satisfies the contract" "$(valid "$out")"
mkskill g-ok "s" "allowed-tools: Read, Glob"
out="$(bash "$CHECK" --project-dir "$fx/g-ok" 2>&1)"
assert "G OK output carries no REASON=" "$([ "$(has "$out" 'REASON=')" = false ] && echo true || echo false)"
assert "G OK output satisfies the contract" "$(valid "$out")"
mkdir -p "$fx/g-empty"
out="$(bash "$CHECK" --project-dir "$fx/g-empty" 2>&1)"
assert "G nothing_scanned carries REASON=" "$(has "$out" 'REASON=nothing_scanned: ')"
assert "G nothing_scanned output satisfies the contract" "$(valid "$out")"
# The scan root is unbounded text; REASON= must still be one collapsed line cut
# to the bound, never the raw path (a 200+ character path overflowed it).
long_dir="$fx/g-long-$(printf 'x%.0s' $(seq 1 120))/$(printf 'y%.0s' $(seq 1 120))"
mkdir -p "$long_dir"
out="$(bash "$CHECK" --project-dir "$long_dir" 2>&1)"
assert "G nothing_scanned under a long root is STATUS=ERROR" "$(has "$out" 'STATUS=ERROR')"
assert "G long-root REASON= is cut to the bound" "$([ "$(sed -n 's/^REASON=//p' <<<"$out" | awk '{ print length($0) }')" -le 180 ] && echo true || echo false)"
assert "G long-root output satisfies the contract" "$(valid "$out")"

# --- C: the verbatim pre-sweep shapes ---------------------------------------
# Real lines from the corpus before the sweep.
echo "=== C: the verbatim pre-sweep grant lines ==="
mkskill c-agent "s" "tools: Glob, Grep, LS, Read, Edit, Write, Bash(npm *), TodoWrite"
out="$(bash "$CHECK" --project-dir "$fx/c-agent" 2>&1)"
assert "C agent tools: line is caught" "$(has "$out" 'TOOL=LS')"
mkskill c-ts "s" "allowed-tools: Glob, Grep, Read, Bash, Edit, Write, TodoWrite, BashOutput, KillShell"
out="$(bash "$CHECK" --project-dir "$fx/c-ts" 2>&1)"
assert "C both names on one line are caught" \
  "$([ "$(has "$out" 'TOOL=BashOutput')" = true ] && [ "$(has "$out" 'TOOL=KillShell')" = true ] && echo true || echo false)"
assert "C reports both, not just the first" "$(has "$out" 'ISSUE_COUNT=2')"
# The two agents that still granted TaskOutput after its 2.1.277 removal
# (#2712), verbatim from plugins/agents-plugin/agents/{debug,test}.md:6 pre-sweep.
mkskill c-debug "s" "tools: Glob, Grep, Read, Edit, Write, Bash(npm *), Bash(yarn *), Bash(bun *), Bash(pytest *), Bash(python *), Bash(node *), Bash(cargo *), Bash(go *), Bash(git status *), Bash(git diff *), Bash(git log *), Bash(git show *), Bash(git add *), Bash(git commit *), TaskOutput, TodoWrite"
out="$(bash "$CHECK" --project-dir "$fx/c-debug" 2>&1)"
assert "C debug.md TaskOutput grant is caught" "$(has "$out" 'TOOL=TaskOutput')"
assert "C debug.md finding names Read as the fix" "$(has "$out" 'FIX=Read')"
mkskill c-test "s" "tools: Glob, Grep, Read, Edit, Write, Bash(npm test *), Bash(npm run test *), Bash(yarn test *), Bash(bun test *), Bash(pytest *), Bash(vitest *), Bash(jest *), Bash(cargo test *), Bash(go test *), Bash(git status *), Bash(git diff *), Bash(git log *), TaskOutput, TodoWrite"
out="$(bash "$CHECK" --project-dir "$fx/c-test" 2>&1)"
assert "C test.md TaskOutput grant is caught" "$(has "$out" 'TOOL=TaskOutput')"
# TaskStop is live and TaskOutputTool is an older, different name: neither is TaskOutput.
mkskill c-near "s" "allowed-tools: Read, TaskStop, TaskOutputTool, TaskCreate"
out="$(bash "$CHECK" --project-dir "$fx/c-near" 2>&1)"; rc=$?
assert "C TaskStop/TaskOutputTool are not mistaken for TaskOutput" "$([ $rc -eq 0 ] && echo true || echo false)"

# --- D: NEGATIVE cases - discussion is not a grant ---------------------------
# Without these the guard would flag the rules that document the removal, this
# test, and its own header - and would be turned off within a day.
echo "=== D: prose and near-misses are NOT flagged ==="
mkdir -p "$fx/d/x-plugin/skills/s"
cat > "$fx/d/x-plugin/skills/s/SKILL.md" <<'MD'
---
name: s
description: Use when testing.
allowed-tools: Read, Glob, Bash, Edit
---

# s

`LS` was removed in favour of `Glob`, and MultiEdit no longer exists.
Do not grant BashOutput or KillShell.
The TaskOutput tool was removed in 2.1.277; Claude reads the output file with Read.
| `TaskOutput` | Removed in 2.1.277 |

| Tool | Status |
|------|--------|
| LS | retired |
MD
out="$(bash "$CHECK" --project-dir "$fx/d" 2>&1)"; rc=$?
assert "D prose mentions are not flagged" "$([ $rc -eq 0 ] && echo true || echo false)"
assert "D STATUS=OK on a discussing file" "$(has "$out" 'STATUS=OK')"
# Non-vacuity: that file must actually have been read.
assert "D the discussing file was scanned" \
  "$([ "$(has "$out" 'FILES_SCANNED=0')" = false ] && echo true || echo false)"

# Substring near-misses must not trip it: LSP and Skill are live tools.
mkskill d2 "s" "allowed-tools: Read, LSP, Skill, Glob"
out="$(bash "$CHECK" --project-dir "$fx/d2" 2>&1)"; rc=$?
assert "D LSP is not mistaken for LS" "$([ $rc -eq 0 ] && echo true || echo false)"

# --- E: a walk that opened nothing is an ERROR, never clean ------------------
echo "=== E: an empty scan is loud ==="
mkdir -p "$fx/empty"
out="$(bash "$CHECK" --project-dir "$fx/empty" 2>&1)"; rc=$?
assert "E exits 1 on an empty corpus" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "E says nothing_scanned" "$(has "$out" 'nothing_scanned')"

# --- F: unknown argument exits 2 (#2057) ------------------------------------
echo "=== F: unknown argument exits 2 ==="
out="$(bash "$CHECK" --nope 2>&1)"; rc=$?
assert "F exits 2" "$([ $rc -eq 2 ] && echo true || echo false)"
assert "F names the flag" "$(has "$out" 'unknown argument')"

echo ""
echo "PASSED=$pass"
echo "FAILED=$fail"
[ "$fail" -gt 0 ] && { echo "STATUS=FAIL"; exit 1; }
echo "STATUS=OK"
