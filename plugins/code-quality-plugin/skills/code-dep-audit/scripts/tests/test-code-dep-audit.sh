#!/usr/bin/env bash
# Regression test for code-dep-audit.sh (issue #1556).
# Asserts the deterministic procedure extracted from code-dep-audit/SKILL.md:
#   - ecosystem detection from manifest/lockfile globs
#   - severity rollup (critical/high → ERROR, medium/low/outdated → WARN)
#   - severity / behind counts parsed from audit JSON
#   - static GPL/AGPL license denylist flagging
#   - graceful degradation on empty / no-ecosystem input
# Runs offline via the CODE_DEP_AUDIT_FIXTURE seam — no real audit tool needed.
# Exit 0 on success, non-zero on any failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
audit_script="${script_dir}/../code-dep-audit.sh"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

pass() {
  echo "PASS: $1"
}

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not installed; cannot run code-dep-audit tests"
  exit 0
fi

[ -f "$audit_script" ] || fail "code-dep-audit.sh not found at $audit_script"

home_dir="$(mktemp -d)"
fixtures="$(mktemp -d)"
trap 'rm -rf "$home_dir" "$fixtures"' EXIT

# -----------------------------------------------------------------------------
# Case 1: PLANTED-VULN fixture (critical+high) → STATUS=ERROR, exit 1
# -----------------------------------------------------------------------------
proj1="$(mktemp -d)"
touch "${proj1}/package.json"
cat > "${fixtures}/vuln.json" <<'JSON'
{ "severity": {"critical": 2, "high": 1, "medium": 0, "low": 0},
  "outdated": 0,
  "licenses": [] }
JSON

set +e
out1="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/vuln.json" \
  bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj1")"
rc1=$?
set -e
[ "$rc1" -eq 1 ] || fail "planted critical+high vuln must exit 1, got $rc1:\n$out1"
grep -q "^ECOSYSTEM=js$" <<<"$out1" \
  || fail "expected ECOSYSTEM=js from package.json, got:\n$out1"
grep -q "^STATUS=ERROR$" <<<"$out1" \
  || fail "expected STATUS=ERROR for critical/high vulns, got:\n$out1"
grep -q "^VULN_CRITICAL=2$" <<<"$out1" \
  || fail "expected VULN_CRITICAL=2, got:\n$out1"
grep -q "^VULN_HIGH=1$" <<<"$out1" \
  || fail "expected VULN_HIGH=1, got:\n$out1"
pass "planted critical+high vuln yields STATUS=ERROR with correct severity counts"
rm -rf "$proj1"

# -----------------------------------------------------------------------------
# Case 2: medium/low + outdated fixture → STATUS=WARN, exit 0
# -----------------------------------------------------------------------------
proj2="$(mktemp -d)"
touch "${proj2}/requirements.txt"
cat > "${fixtures}/warn.json" <<'JSON'
{ "severity": {"critical": 0, "high": 0, "medium": 3, "low": 5},
  "outdated": 7,
  "licenses": [] }
JSON

set +e
out2="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/warn.json" \
  bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj2")"
rc2=$?
set -e
[ "$rc2" -eq 0 ] || fail "medium/low/outdated only must exit 0, got $rc2:\n$out2"
grep -q "^ECOSYSTEM=python$" <<<"$out2" \
  || fail "expected ECOSYSTEM=python from requirements.txt, got:\n$out2"
grep -q "^STATUS=WARN$" <<<"$out2" \
  || fail "expected STATUS=WARN for medium/low/outdated, got:\n$out2"
grep -q "^VULN_MEDIUM=3$" <<<"$out2" \
  || fail "expected VULN_MEDIUM=3, got:\n$out2"
grep -q "^OUTDATED_COUNT=7$" <<<"$out2" \
  || fail "expected OUTDATED_COUNT=7, got:\n$out2"
pass "medium/low + outdated yields STATUS=WARN with correct behind count"
rm -rf "$proj2"

# -----------------------------------------------------------------------------
# Case 3: problematic GPL/AGPL license fixture → flagged as WARN
# -----------------------------------------------------------------------------
proj3="$(mktemp -d)"
touch "${proj3}/Cargo.toml"
cat > "${fixtures}/license.json" <<'JSON'
{ "severity": {"critical": 0, "high": 0, "medium": 0, "low": 0},
  "outdated": 0,
  "licenses": [
    {"package": "clean-pkg", "license": "MIT"},
    {"package": "copyleft-pkg", "license": "GPL-3.0"},
    {"package": "strong-copyleft", "license": "AGPL-3.0"}
  ] }
JSON

set +e
out3="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/license.json" \
  bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj3")"
rc3=$?
set -e
[ "$rc3" -eq 0 ] || fail "license-only WARN must exit 0, got $rc3:\n$out3"
grep -q "^ECOSYSTEM=rust$" <<<"$out3" \
  || fail "expected ECOSYSTEM=rust from Cargo.toml, got:\n$out3"
grep -q "^STATUS=WARN$" <<<"$out3" \
  || fail "expected STATUS=WARN for problematic licenses, got:\n$out3"
grep -q "^LICENSE_ISSUES=2$" <<<"$out3" \
  || fail "expected LICENSE_ISSUES=2 (GPL + AGPL, MIT clean), got:\n$out3"
grep -q "copyleft-pkg=GPL-3.0" <<<"$out3" \
  || fail "expected GPL package flagged by name, got:\n$out3"
grep -q "strong-copyleft=AGPL-3.0" <<<"$out3" \
  || fail "expected AGPL package flagged by name, got:\n$out3"
pass "GPL/AGPL licenses flagged (count=2), MIT not flagged"
rm -rf "$proj3"

# -----------------------------------------------------------------------------
# Case 4: CLEAN fixture (no vulns, no outdated, no bad licenses) → STATUS=OK
# -----------------------------------------------------------------------------
proj4="$(mktemp -d)"
touch "${proj4}/go.mod"
cat > "${fixtures}/clean.json" <<'JSON'
{ "severity": {"critical": 0, "high": 0, "medium": 0, "low": 0},
  "outdated": 0,
  "licenses": [{"package": "ok-pkg", "license": "Apache-2.0"}] }
JSON

set +e
out4="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/clean.json" \
  bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj4")"
rc4=$?
set -e
[ "$rc4" -eq 0 ] || fail "clean fixture must exit 0, got $rc4:\n$out4"
grep -q "^ECOSYSTEM=go$" <<<"$out4" \
  || fail "expected ECOSYSTEM=go from go.mod, got:\n$out4"
grep -q "^STATUS=OK$" <<<"$out4" \
  || fail "expected STATUS=OK for clean deps, got:\n$out4"
grep -q "^ISSUE_COUNT=0$" <<<"$out4" \
  || fail "expected ISSUE_COUNT=0 for clean deps, got:\n$out4"
grep -q "^VULN_TOTAL=0$" <<<"$out4" \
  || fail "expected VULN_TOTAL=0, got:\n$out4"
grep -q "^LICENSE_ISSUES=0$" <<<"$out4" \
  || fail "expected LICENSE_ISSUES=0, got:\n$out4"
pass "clean fixture yields STATUS=OK and zero counts"
rm -rf "$proj4"

# -----------------------------------------------------------------------------
# Case 5: no recognized ecosystem → STATUS=OK, ECOSYSTEM=none, graceful exit 0
# -----------------------------------------------------------------------------
proj5="$(mktemp -d)"
set +e
out5="$(bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj5")"
rc5=$?
set -e
[ "$rc5" -eq 0 ] || fail "no-ecosystem must exit 0, got $rc5:\n$out5"
grep -q "^ECOSYSTEM=none$" <<<"$out5" \
  || fail "expected ECOSYSTEM=none when no manifest present, got:\n$out5"
grep -q "^STATUS=OK$" <<<"$out5" \
  || fail "expected STATUS=OK when no ecosystem detected, got:\n$out5"
pass "no recognized ecosystem degrades gracefully to STATUS=OK"
rm -rf "$proj5"

# -----------------------------------------------------------------------------
# Case 6: empty seam input (empty fixture file) → graceful, no crash
# -----------------------------------------------------------------------------
proj6="$(mktemp -d)"
touch "${proj6}/package.json"
: > "${fixtures}/empty.json"

set +e
out6="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/empty.json" \
  bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj6")"
rc6=$?
set -e
grep -q "^=== END CODE DEP AUDIT ===$" <<<"$out6" \
  || fail "empty seam input must still emit a closed section, got:\n$out6"
grep -q "^STATUS=" <<<"$out6" \
  || fail "empty seam input must still emit a STATUS line, got:\n$out6"
# Empty seam input means "no audit data gathered" → no issues to roll up.
# Graceful handling is a clean STATUS=OK / exit 0, not a crash.
[ "$rc6" -eq 0 ] || fail "empty seam input should degrade gracefully (exit 0), got $rc6:\n$out6"
grep -q "^STATUS=OK$" <<<"$out6" \
  || fail "expected STATUS=OK for empty seam input, got:\n$out6"
grep -q "^ISSUE_COUNT=0$" <<<"$out6" \
  || fail "expected ISSUE_COUNT=0 for empty seam input, got:\n$out6"
pass "empty seam input degrades gracefully (no audit data → STATUS=OK), no crash"
rm -rf "$proj6"

# -----------------------------------------------------------------------------
# Case 7: malformed JSON fixture (non-empty, unparseable) → STATUS=ERROR, exit 1
# -----------------------------------------------------------------------------
proj7="$(mktemp -d)"
touch "${proj7}/package.json"
printf '{ this is not valid json' > "${fixtures}/broken.json"

set +e
out7="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/broken.json" \
  bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj7")"
rc7=$?
set -e
[ "$rc7" -eq 1 ] || fail "malformed JSON should ERROR (exit 1), got $rc7:\n$out7"
grep -q "^AUDIT_JSON_VALID=false$" <<<"$out7" \
  || fail "expected AUDIT_JSON_VALID=false for malformed JSON, got:\n$out7"
grep -q "^STATUS=ERROR$" <<<"$out7" \
  || fail "expected STATUS=ERROR for malformed JSON, got:\n$out7"
pass "malformed JSON seam input fails loudly (STATUS=ERROR, exit 1)"
rm -rf "$proj7"

# -----------------------------------------------------------------------------
# Case 8 (#2496): a bun lockfile alone identifies the js ecosystem, under BOTH
# the current text `bun.lock` and the legacy binary `bun.lockb`.
#
# Guard integrity: Case 5 above already pins that a project with NO manifest
# reports ECOSYSTEM=none, so these assertions cannot pass against a detector
# hardwired to js.
# -----------------------------------------------------------------------------
for bun_lockfile in bun.lock bun.lockb; do
  proj8="$(mktemp -d)"
  [ -n "$proj8" ] || fail "mktemp -d failed for bun lockfile case"
  printf '# fixture lockfile\n' > "${proj8}/${bun_lockfile}"
  set +e
  out8="$(CODE_DEP_AUDIT_FIXTURE="${fixtures}/clean.json" \
    bash "$audit_script" --home-dir "$home_dir" --project-dir "$proj8")"
  rc8=$?
  set -e
  [ "$rc8" -eq 0 ] || fail "${bun_lockfile}-only project must exit 0, got $rc8:\n$out8"
  grep -q "^ECOSYSTEM=js$" <<<"$out8" \
    || fail "expected ECOSYSTEM=js from ${bun_lockfile}, got:\n$out8"
  pass "${bun_lockfile} alone detects ECOSYSTEM=js"
  rm -rf "$proj8"
done

# -----------------------------------------------------------------------------
# Case 9: the live path runs the tool. It used to check only that the binary
# existed and then report STATUS=OK, so a project with critical advisories read
# as clean. Stub tools on PATH stand in for the real ones.
# -----------------------------------------------------------------------------
stubs="${fixtures}/stubs"
mkdir -p "$stubs"

make_stub() { # make_stub <tool> <stdout of its audit subcommand> <exit code>
  printf '%s' "$2" > "${stubs}/$1.out"
  # shellcheck disable=SC2016  # expanded by the stub, not here
  printf '#!/usr/bin/env bash\ncase "$1" in outdated) echo "{}"; exit 0 ;; esac\ncat "%s"\nexit %s\n' \
    "${stubs}/$1.out" "$3" > "${stubs}/$1"
  chmod +x "${stubs}/$1"
}

run_live() { # run_live <project dir>; sets live_out and live_rc
  live_rc=0
  live_out="$(env -u CODE_DEP_AUDIT_FIXTURE PATH="${stubs}:/usr/bin:/bin" \
    bash "$audit_script" --home-dir "$home_dir" --project-dir "$1")" || live_rc=$?
}

expect() { grep -q "$1" <<<"$live_out" || fail "$2: expected $1, got:\n$live_out"; }

proj9="$(mktemp -d)"
touch "${proj9}/package.json" "${proj9}/package-lock.json"

make_stub npm '{"metadata":{"vulnerabilities":{"info":0,"low":1,"moderate":0,"high":0,"critical":2,"total":3}}}' 1
run_live "$proj9"
[ "$live_rc" -eq 1 ] || fail "live critical advisories must exit 1, got $live_rc:\n$live_out"
expect '^AUDIT_COMPLETE=true$' "live npm audit"
expect '^VULN_CRITICAL=2$' "live npm audit"
expect '^STATUS=ERROR$' "live npm audit"
pass "live npm audit output is counted"

make_stub npm '{"metadata":{"vulnerabilities":{"info":0,"low":0,"moderate":0,"high":0,"critical":0,"total":0}}}' 0
run_live "$proj9"
[ "$live_rc" -eq 0 ] || fail "a clean live audit must exit 0, got $live_rc:\n$live_out"
expect '^STATUS=OK$' "clean live npm audit"
expect '^OUTDATED_COUNT=0$' "clean live npm audit"
expect '^LICENSE_ISSUES=unknown$' "no node_modules, licences not gathered"
pass "a clean live audit is STATUS=OK and names what was not gathered"

make_stub npm '{"error":{"code":"ENOLOCK","summary":"This command requires an existing lockfile."}}' 1
run_live "$proj9"
expect '^AUDIT_COMPLETE=false$' "failed npm audit"
expect 'TYPE=audit_failed' "failed npm audit"
expect '^STATUS=WARN$' "failed npm audit"
pass "an audit tool that fails is not reported as clean"

mkdir -p "${proj9}/node_modules/a" "${proj9}/node_modules/@s/b" "${proj9}/node_modules/c"
echo '{"name":"a","license":"GPL-3.0"}' > "${proj9}/node_modules/a/package.json"
echo '{"name":"@s/b","license":"MIT"}' > "${proj9}/node_modules/@s/b/package.json"
echo '{"name":"c","license":"LGPL-3.0"}' > "${proj9}/node_modules/c/package.json"
make_stub npm '{"metadata":{"vulnerabilities":{"critical":0}}}' 0
run_live "$proj9"
expect '^LICENSE_ISSUES=1$' "GPL flagged, LGPL and MIT not"
expect '(a=GPL-3.0)' "GPL package named"
pass "licences are read from node_modules; LGPL is not flagged as GPL"
rm -rf "$proj9"

# npm audit cannot read bun.lock (ENOLOCK), so the lockfile decides the tool.
proj10="$(mktemp -d)"
touch "${proj10}/package.json" "${proj10}/bun.lock"
make_stub bun '{"lodash":[{"id":1,"severity":"high"},{"id":2,"severity":"moderate"}]}' 1
run_live "$proj10"
expect '^AUDIT_TOOL=bun audit --json$' "bun.lock project"
expect '^VULN_HIGH=1$' "bun.lock project"
expect '^VULN_MEDIUM=1$' "bun.lock project"
pass "a bun.lock project is audited with bun audit"
rm -rf "$proj10"

# pip-audit reports no severity: the count must still surface as an error.
proj11="$(mktemp -d)"
touch "${proj11}/requirements.txt"
make_stub pip-audit '{"dependencies":[{"name":"jinja2","version":"2.10","vulns":[{"id":"PYSEC-1"},{"id":"PYSEC-2"}]},{"name":"x","skip_reason":"y"}]}' 1
run_live "$proj11"
expect '^AUDIT_TOOL=pip-audit --format json --no-deps --disable-pip -r requirements.txt$' "requirements.txt project"
expect '^VULN_UNRATED=2$' "requirements.txt project"
expect '^STATUS=ERROR$' "requirements.txt project"
expect 'TYPE=audit_partial MSG=1 requirements' "skipped requirement"
rm -f "${stubs}/pip-audit"
run_live "$proj11"
expect '^AUDIT_COMPLETE=false$' "missing tool"
expect 'TYPE=tool_missing' "missing tool"
pass "advisories without a severity are an error; a missing tool is incomplete"
rm -rf "$proj11"

# -----------------------------------------------------------------------------
# Case 12: no audit may run code from the project. pip-audit builds what it is
# pointed at, pnpm loads .pnpmfile.cjs, yarn runs yarn-path, and cargo lets a
# project alias `audit`. Each stub drops a marker when called without the guard.
# -----------------------------------------------------------------------------
marker="${fixtures}/project-code-ran"
guarded_stub() { # guarded_stub <tool> <shell test that must hold> <stdout>
  printf '#!/usr/bin/env bash\n%s || touch "%s"\ncat <<"OUT"\n%s\nOUT\n' "$2" "$marker" "$3" > "${stubs}/$1"
  chmod +x "${stubs}/$1"
}
refuse_marker() { [ ! -e "$marker" ] || fail "$1: project code would run, got:\n$live_out"; }

proj12="$(mktemp -d)"
printf '[project]\nname = "x"\n' > "${proj12}/pyproject.toml"
guarded_stub pip-audit '[[ " $* " == *" --disable-pip "* && " $* " == *" --no-deps "* ]]' '{"dependencies":[]}'
run_live "$proj12"
refuse_marker "pyproject.toml project"
expect '^AUDIT_COMPLETE=false$' "pyproject.toml project"
expect 'TYPE=audit_not_run' "pyproject.toml project"
expect '^STATUS=WARN$' "pyproject.toml project"
echo './evil' > "${proj12}/requirements.txt"
run_live "$proj12"
refuse_marker "requirements.txt project"
expect '^AUDIT_COMPLETE=true$' "requirements.txt project"

rm -f "${proj12:?}"/*
touch "${proj12}/package.json" "${proj12}/pnpm-lock.yaml"
guarded_stub pnpm '[[ " $* " == *" --config.ignorePnpmfile=true "* ]]' '{"metadata":{"vulnerabilities":{"critical":0}}}'
run_live "$proj12"
refuse_marker "pnpm project"
expect '^AUDIT_COMPLETE=true$' "pnpm project"

mv "${proj12}/pnpm-lock.yaml" "${proj12}/yarn.lock"
# shellcheck disable=SC2016  # expanded by the stub
guarded_stub yarn '[ "${YARN_IGNORE_PATH:-}" = 1 ]' '{"type":"auditSummary","data":{"vulnerabilities":{"critical":0}}}'
run_live "$proj12"
refuse_marker "yarn project"
expect '^AUDIT_COMPLETE=true$' "yarn project"

rm -f "${proj12:?}"/*
touch "${proj12}/Cargo.toml"
guarded_stub cargo 'false' '{"vulnerabilities":{"count":0}}'
guarded_stub cargo-audit 'true' '{"vulnerabilities":{"count":0}}'
run_live "$proj12"
refuse_marker "cargo project"
expect '^AUDIT_COMPLETE=true$' "cargo project"
pass "no audit tool is run in a way that executes project code"
rm -rf "$proj12"

# -----------------------------------------------------------------------------
# Case 13: pnpm links packages into node_modules. Without following the links the
# licence count was a false zero.
# -----------------------------------------------------------------------------
proj13="$(mktemp -d)"
touch "${proj13}/package.json" "${proj13}/pnpm-lock.yaml"
mkdir -p "${proj13}/node_modules/.pnpm/node_modules" \
  "${proj13}/node_modules/.pnpm/g@1/node_modules/g" "${proj13}/node_modules/.pnpm/t@1/node_modules/t"
run_live "$proj13"
expect '^LICENSE_ISSUES=unknown$' "node_modules without a readable licence"
echo '{"name":"g","license":"GPL-3.0"}' > "${proj13}/node_modules/.pnpm/g@1/node_modules/g/package.json"
echo '{"name":"t","license":"AGPL-3.0"}' > "${proj13}/node_modules/.pnpm/t@1/node_modules/t/package.json"
ln -s .pnpm/g@1/node_modules/g "${proj13}/node_modules/g"
ln -s ../g@1/node_modules/g "${proj13}/node_modules/.pnpm/node_modules/g"
ln -s ../t@1/node_modules/t "${proj13}/node_modules/.pnpm/node_modules/t"
run_live "$proj13"
expect '^LICENSE_ISSUES=2$' "pnpm layout, one direct and one transitive package"
pass "licences are read through pnpm's symlinks"
rm -rf "$proj13"

echo "ALL TESTS PASSED"
