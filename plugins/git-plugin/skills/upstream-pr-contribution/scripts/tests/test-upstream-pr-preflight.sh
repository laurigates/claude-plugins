#!/usr/bin/env bash
# test-upstream-pr-preflight.sh -- regression test for upstream-pr-preflight.sh.
#
# Builds a scratch repo shaped like the Ralim/IronOS#2262 case that motivated
# the script (a QMA6100P driver PR split out of a T90 bring-up), plus a clean
# control branch. Every check must fire on the bad branch and stay quiet on the
# control, so each assertion is paired: a finding on "bad" proves the pattern
# can match, the silence on "clean" proves it is not matching everything.
#
# Cases on "bad":
#   COMMITS     a stray commit from another feature rides along
#   BASE        CONTRIBUTING asks for `develop`, base is main; base moved on
#   ISSUE_FIRST CONTRIBUTING has an issue-first policy, body links nothing
#   EOL         a CRLF file rewritten as LF
#   LAYER       `#ifndef N32L40X` and a HAL_ call in Core/Drivers
#   NAMES       "T90" (from a BSP directory name) in Core/Drivers
#   COMMENTS    "best-effort", "Structurally mirrors", "TODO tune on hardware"
#   CLAIMS      body names `I2CBB2::start()`, which the diff never touches;
#               it also names the base branch and a CI job and image from
#               .github/workflows, which go to CONTEXT_NAME, not NOT_IN_DIFF
# OPEN_PRS needs the network and is run with --offline (reported SKIPPED).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFLIGHT="$(cd "$SCRIPT_DIR/.." && pwd)/upstream-pr-preflight.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "ok: $1"; }
ko() { fail=$((fail + 1)); echo "FAIL: $1"; }

work="$(mktemp -d)" && [ -n "$work" ] && [ -d "$work" ] || { echo "FAIL: mktemp -d"; exit 1; }
trap 'rm -rf "$work"' EXIT
# A leaked GIT_DIR or GIT_WORK_TREE would point git at another repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
repo="$work/repo"
mkdir -p "$repo"
cd "$repo" || exit 1

g() { git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false "$@"; }
g init -q -b main .
git config core.autocrlf false

mkdir -p Core/Drivers Core/BSP/Pinecil Core/BSP/T90 Core/BSP/MHP30
printf 'int i2c(void) { return 0; }\r\nint x;\r\n' > Core/Drivers/I2CBB2.cpp
printf 'void accel(void) {}\n' > Core/Drivers/Accel.cpp
mkdir -p .github/workflows
printf 'jobs:\n  build_multi-lang:\n    container: alpine:3.21\n' > .github/workflows/push.yml
printf 'Send pull requests against `develop`.\n\n## Issue First Policy\nAll PRs must reference an existing issue.\n' > CONTRIBUTING.md
g add -A && g commit -qm base
base_sha="$(git rev-parse HEAD)"

# Control branch: a plain driver with neutral comments.
g switch -qc clean
cat > Core/Drivers/QMA6100P.cpp <<'EOF'
// Reads the QMA6100P orientation register.
int qma6100p_orientation(void) { return 0; }
EOF
g add -A && g commit -qm 'feat: add QMA6100P driver'

# Bad branch: every defect at once.
g switch -q "$base_sha" --detach && g switch -qc bad
printf 'int i2c(void) { return 0; }\nint x;\n' > Core/Drivers/I2CBB2.cpp
cat > Core/Drivers/QMA6100P.cpp <<'EOF'
// Structurally mirrors SC7A20; best-effort orientation for the T90.
#ifndef N32L40X
int qma6100p_orientation(void) { return HAL_GetTick(); }
#endif
// TODO tune on hardware
EOF
g add -A && g commit -qm 'feat: add QMA6100P driver'
printf 'unrelated\n' > Core/BSP/Pinecil/extra.c
g add -A && g commit -qm 'feat(pinecil): unrelated stray commit'

# Base moves on after both branches were cut.
# The newer base also adds a workflow job the branches never saw.
g switch -q main && printf 'x\n' > README && printf 'jobs:\n  lint_newjob:\n' > .github/workflows/lint.yml && g add -A && g commit -qm 'docs: readme'

cp "$SCRIPT_DIR/../../fixtures/ironos.ini" "$work/preflight.ini"

cat > "$work/body-bad.md" <<'EOF'
Adds a QMA6100P driver and a clock-stretch wait in `I2CBB2::start()`.
Measured on `main` with `build_multi-lang` in `alpine:3.21`, as `lint_newjob` does.
EOF
cat > "$work/body-clean.md" <<'EOF'
Adds a QMA6100P driver (`qma6100p_orientation`). Fixes #12
Built against `develop` in `alpine:3.21`.
EOF

run() { # run BRANCH BASE BODY
    g switch -q "$1"
    bash "$PREFLIGHT" --base "$2" --body "$3" --config "$work/preflight.ini" \
        --contributing CONTRIBUTING.md --max-lines 6 --offline
}

# section NAME OUTPUT -- the lines of one section.
section() { awk -v s="=== $1 ===" -v e="=== END $1 ===" '$0 == s { on = 1; next } $0 == e { on = 0 } on' <<<"$2"; }

bad="$(run bad main "$work/body-bad.md")"
# The clean control is checked against a base it is current with and that
# CONTRIBUTING allows, so only the content checks are compared.
g branch -q -f develop "$base_sha"
clean="$(run clean develop "$work/body-clean.md")"

grep -q '^STATUS=WARN$' <<<"$bad" && ok "bad: STATUS=WARN" || ko "bad: STATUS=WARN"
grep -q '^STATUS=OK$' <<<"$clean" && ok "clean: STATUS=OK" || { ko "clean: STATUS=OK"; echo "$clean"; }

section COMMITS "$bad" | grep -q 'COMMIT=.*stray commit' && ok "COMMITS lists the stray commit" || ko "COMMITS lists the stray commit"
grep -q 'diff is [0-9]* lines (limit 6)' <<<"$bad" && ok "COMMITS size limit" || ko "COMMITS size limit"

section BASE "$bad" | grep -q '^BEHIND_BASE=1$' && ok "BASE behind count" || ko "BASE behind count"
section BASE "$bad" | grep -q '^CONTRIBUTING_BRANCH=develop$' && ok "BASE reads develop from CONTRIBUTING" || ko "BASE reads develop from CONTRIBUTING"
section BASE "$clean" | grep -q '^BEHIND_BASE=0$' && ok "BASE clean is current" || ko "BASE clean is current"

section ISSUE_FIRST "$bad" | grep -q '^RESULT=MISSING$' && ok "ISSUE_FIRST missing" || ko "ISSUE_FIRST missing"
section ISSUE_FIRST "$clean" | grep -q '^RESULT=LINKED$' && ok "ISSUE_FIRST linked" || ko "ISSUE_FIRST linked"

section EOL "$bad" | grep -q 'FILE=Core/Drivers/I2CBB2.cpp' && ok "EOL flags CRLF->LF file" || ko "EOL flags CRLF->LF file"
section EOL "$clean" | grep -q '^EOL_CHURN_FILES=0$' && ok "EOL clean" || ko "EOL clean"

section LAYER "$bad" | grep -q 'TEXT=#ifndef N32L40X' && ok "LAYER flags #ifndef N32" || ko "LAYER flags #ifndef N32"
section LAYER "$bad" | grep -q 'TEXT=int qma6100p_orientation.*HAL_GetTick' && ok "LAYER flags HAL_ call" || ko "LAYER flags HAL_ call"
section LAYER "$bad" | grep -q 'extra.c' && ko "LAYER ignores non-shared paths" || ok "LAYER ignores non-shared paths"
section LAYER "$clean" | grep -q '^HITS=0$' && ok "LAYER clean" || ko "LAYER clean"

section NAMES "$bad" | grep -q 'PATTERN=T90' && ok "NAMES flags BSP dir name T90" || ko "NAMES flags BSP dir name T90"
section NAMES "$clean" | grep -q '^HITS=0$' && ok "NAMES clean" || ko "NAMES clean"

for p in 'best\[- \]effort' 'mirrors' 'structurally' 'TODO'; do
    section COMMENTS "$bad" | grep -q "PHRASE=$p" && ok "COMMENTS flags $p" || ko "COMMENTS flags $p"
done
section COMMENTS "$clean" | grep -q '^HITS=0$' && ok "COMMENTS clean" || ko "COMMENTS clean"

section CLAIMS "$bad" | grep -q 'NOT_IN_DIFF=I2CBB2::start()' && ok "CLAIMS flags I2CBB2::start()" || ko "CLAIMS flags I2CBB2::start()"
section CLAIMS "$clean" | grep -q '^MISSING=0$' && ok "CLAIMS clean" || ko "CLAIMS clean"
# Context names (#4058): the base branch and names from .github/workflows are
# reported apart and do not count; a genuine missing name still does.
claims_bad="$(section CLAIMS "$bad")"
claims_clean="$(section CLAIMS "$clean")"
grep -q 'CONTEXT_NAME=main SOURCE=base' <<<"$claims_bad" && ok "CLAIMS base branch is context" || ko "CLAIMS base branch is context"
grep -q 'CONTEXT_NAME=build_multi-lang SOURCE=workflow' <<<"$claims_bad" && ok "CLAIMS workflow job is context" || ko "CLAIMS workflow job is context"
grep -q 'CONTEXT_NAME=alpine:3.21 SOURCE=workflow' <<<"$claims_bad" && ok "CLAIMS workflow image is context" || ko "CLAIMS workflow image is context"
grep -qE 'NOT_IN_DIFF=(main|build_multi-lang|alpine:3.21)$' <<<"$claims_bad" && ko "CLAIMS context not in NOT_IN_DIFF" || ok "CLAIMS context not in NOT_IN_DIFF"
grep -q '^MISSING=1$' <<<"$claims_bad" && ok "CLAIMS counts only the genuine miss" || ko "CLAIMS counts only the genuine miss"
grep -q 'CONTEXT_NAME=lint_newjob SOURCE=workflow' <<<"$claims_bad" && ok "CLAIMS workflow job only on the newer base is context" || ko "CLAIMS workflow job only on the newer base is context"
grep -q '^CONTEXT=4$' <<<"$claims_bad" && ok "CLAIMS context count" || ko "CLAIMS context count"
grep -q 'CONTEXT_NAME=develop SOURCE=base' <<<"$claims_clean" && ok "CLAIMS clean base branch is context" || ko "CLAIMS clean base branch is context"

section OPEN_PRS "$bad" | grep -q '^RESULT=SKIPPED$' && ok "OPEN_PRS skipped offline" || ko "OPEN_PRS skipped offline"

# Without [shared], LAYER and NAMES must report SKIPPED, not a silent OK.
g switch -q bad
noshared="$(bash "$PREFLIGHT" --base main --offline)"
section LAYER "$noshared" | grep -q '^RESULT=SKIPPED$' && ok "LAYER skipped without config" || ko "LAYER skipped without config"

# Usage error exits 2.
bash "$PREFLIGHT" --offline >/dev/null 2>&1
[ $? -eq 2 ] && ok "missing --base exits 2" || ko "missing --base exits 2"

if [ "$fail" -gt 0 ]; then
    echo "$bad"
    echo "FAIL: upstream-pr-preflight ($fail of $((pass + fail)) assertion(s) failed)"
    exit 1
fi
echo "PASS: upstream-pr-preflight ($pass assertion(s))"
