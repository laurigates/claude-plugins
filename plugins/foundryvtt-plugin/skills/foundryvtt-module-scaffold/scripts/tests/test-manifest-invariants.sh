#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal $ in single quotes is deliberate
# test-manifest-invariants.sh — the finishing-pass gate for a generated module.
#
# A FoundryVTT module is installed from a GitHub release and loaded out of
# `dist/`, so five hand-maintained strings have to agree: the manifest `id`, the
# Vite output name, `src/constants.ts`'s MODULE_ID, the `esmodules` entry, and
# the zip the release job uploads. The generated repo's CI is blind to all of
# them — `tsc --noEmit`, `vite build`, `biome check`, and the smoke suite stay
# green while the manifest points at a file the build never emits. This test
# proves the gate that closes that hole actually fires.
#
# SEMANTIC, not syntactic (the #1417 lesson): it EXECUTES the generator and
# `--verify` against real trees rather than grepping scaffold.py for the text of
# a check. Both halves are asserted — that each defect is reported as an ERROR
# with exit 1 (the gate has teeth), AND that a satisfied module reports
# STATUS=OK with exit 0 (a gate hardwired to ERROR would pass the first half
# alone).
#
# Requires python3; SKIPs cleanly when it is unavailable.

set -uo pipefail

# Neutralise inherited git context (#1745): an exported GIT_DIR overrides even an
# explicit path, so a leaked value would point this test's file operations at the
# shared checkout instead of its sandbox.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCAFFOLD="${SCRIPT_DIR}/../../scaffold.py"
TEMPLATE_TEST="${SCRIPT_DIR}/../../../../templates/foundryvtt-module/tests/manifest.test.ts"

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

if ! command -v python3 >/dev/null 2>&1; then
    echo "SKIP: python3 not available" >&2
    exit 0
fi
if [ ! -f "$SCAFFOLD" ]; then
    echo "FAIL: scaffold.py not found at $SCAFFOLD" >&2
    exit 1
fi

WORK=$(mktemp -d) || { echo "FAIL: mktemp failed" >&2; exit 1; }
if [ -z "$WORK" ] || [ ! -d "$WORK" ]; then
    echo "FAIL: bad sandbox dir" >&2
    exit 1
fi
trap 'rm -rf "$WORK"' EXIT

MODULE_NAME="foundryvtt-verify-probe"
MODULE_ID="verify-probe"

scaffold() { # scaffold <parent-dir> <variant>
    python3 "$SCAFFOLD" \
        --name "$MODULE_NAME" --display "Verify Probe" \
        --desc "A module used to prove the finishing-pass gate fires." \
        --variant "$2" --dir "$1" >"${1}/scaffold.log" 2>&1
}

VERIFY_OUT=""
VERIFY_RC=0
run_verify() { # run_verify <module-dir>
    VERIFY_OUT="$(python3 "$SCAFFOLD" --verify "$1" 2>&1)"
    VERIFY_RC=$?
}

# Here-strings, not pipes: `grep -m1` closes stdin on the first match, which
# under `pipefail` would report the pipeline as 141 even on a hit.
field() { # field <KEY> — the value of KEY= in the last --verify output
    grep -m1 "^${1}=" <<<"$VERIFY_OUT" | cut -d= -f2-
}

error_lines() { grep -c '^ERROR_' <<<"$VERIFY_OUT"; }

# mutate <label> <python-source> — a pristine copy of the module with one defect
# applied, echoed as a path. The copy keeps each case independent of the last.
mutate() {
    local label="$1" src="$2"
    local dir="${WORK}/mut-${label}"
    mkdir -p "$dir"
    cp -R "${WORK}/pristine/${MODULE_NAME}" "${dir}/${MODULE_NAME}"
    ( cd "${dir}/${MODULE_NAME}" && python3 -c "$src" ) || return 1
    printf '%s' "${dir}/${MODULE_NAME}"
}

echo "=== SCAFFOLD ==="

mkdir -p "${WORK}/pristine"
if ! scaffold "${WORK}/pristine" basic; then
    echo "FAIL: scaffold.py failed" >&2
    tail -5 "${WORK}/pristine/scaffold.log" >&2
    exit 1
fi
PRISTINE="${WORK}/pristine/${MODULE_NAME}"
check "emits tests/manifest.test.ts" "yes" \
    "$([ -f "${PRISTINE}/tests/manifest.test.ts" ] && echo yes || echo no)"

# The emitted test carries no template placeholders, so the cargo-generate port
# must ship a byte-identical copy. test-template-parity.sh cannot see this while
# cargo-generate is unavailable (it SKIPs), and the file is exactly the kind that
# would drift unnoticed.
if [ -f "$TEMPLATE_TEST" ]; then
    check "cargo-generate template ships the identical test" "identical" \
        "$(diff -q "${PRISTINE}/tests/manifest.test.ts" "$TEMPLATE_TEST" >/dev/null 2>&1 && echo identical || echo diverged)"
else
    check "cargo-generate template ships the test" "present" "absent"
fi

echo "=== EMITTED WORKFLOWS (no repo-local Renovate runner, #2708) ==="

# A repo-local renovate.yml is a SECOND Renovate runner beside the gitops
# autodiscover App: it authenticates as github-actions[bot], the App as
# laurigates-renovate, and Renovate finds its dependency dashboard only among
# issues its own identity created, so every module carried two dashboards
# indefinitely. Fixed for the ComfyUI fleet on 2026-08-16 and for this repo in
# #2707; this pins the foundry generator to match. renovate.json is what the
# surviving App reads, so it must STILL be emitted.
emitted() { # emitted <path-relative-to-module> -> present|absent
    [ -f "${PRISTINE}/$1" ] && echo present || echo absent
}
check "no renovate.yml workflow emitted" "absent" "$(emitted .github/workflows/renovate.yml)"
# Guard integrity: without these, the absence check above would also pass
# against a generator that stopped writing .github/ (or anything) at all.
check "renovate.json still emitted" "present" "$(emitted renovate.json)"
check "ci.yml still emitted" "present" "$(emitted .github/workflows/ci.yml)"
check "release-please.yml still emitted" "present" "$(emitted .github/workflows/release-please.yml)"

echo "=== UTC DATES (#2804) ==="

# scaffold.py must stamp the UTC date, as cargo-generate's `system::date()`
# does. test-template-parity.sh asserts the two agree, but it SKIPs wherever
# cargo-generate is absent, so this half runs on python3 alone. Kiritimati
# (UTC+14) and Etc/GMT+12 (UTC-12) are 26 hours apart: at any hour at least one
# of them is on a different calendar day from UTC, so a local-date regression
# fails here whenever the test runs.
check "TZ pair resolves to different local dates (tzdata present)" "differ" \
    "$([ "$(TZ=Pacific/Kiritimati date +%F)" != "$(TZ=Etc/GMT+12 date +%F)" ] && echo differ || echo same)"

for tz in Pacific/Kiritimati Etc/GMT+12; do
    tz_dir="${WORK}/tz-${tz//\//-}"
    mkdir -p "$tz_dir"
    # Bracket the run so a UTC midnight rollover mid-scaffold cannot flake it.
    utc_day_before="$(date -u +%F)"
    utc_year_before="$(date -u +%Y)"
    if ! TZ="$tz" scaffold "$tz_dir" basic; then
        check "scaffold under TZ=${tz}" "ok" "failed"
        continue
    fi
    utc_day_after="$(date -u +%F)"
    utc_year_after="$(date -u +%Y)"
    adr_date="$(sed -n 's/^- Date: //p' "${tz_dir}/${MODULE_NAME}/docs/adr/0001-vite-bun-typescript.md")"
    license_year="$(sed -n 's/^Copyright (c) \([0-9]*\) .*/\1/p' "${tz_dir}/${MODULE_NAME}/LICENSE")"
    if [ "$adr_date" = "$utc_day_after" ]; then utc_day_before="$utc_day_after"; fi
    if [ "$license_year" = "$utc_year_after" ]; then utc_year_before="$utc_year_after"; fi
    check "TZ=${tz}: ADR date is the UTC date" "$utc_day_before" "$adr_date"
    check "TZ=${tz}: LICENSE year is the UTC year" "$utc_year_before" "$license_year"
done

echo "=== RENOVATE SEES EVERY SCAFFOLD PIN ==="

# scaffold.py's *_VERSION constants duplicate the template's package.json pins,
# and test-template-parity.sh fails the moment they differ. Renovate's npm
# manager bumps only package.json; the constants are bumped by the scaffold.py
# regex customManager in renovate.json, keyed on a `# renovate:` comment above
# each one. A constant added without that comment, or a manager pattern that
# stops matching the path, would let the next bump break parity again. So this
# applies renovate.json's own patterns to scaffold.py and requires every
# constant to be extracted, under the depName and value package.json uses.
RENOVATE_JSON="${SCRIPT_DIR}/../../../../../../renovate.json"
TEMPLATE_PKG="${SCRIPT_DIR}/../../../../templates/foundryvtt-module/package.json"
renovate_view="$(python3 - "$RENOVATE_JSON" "$SCAFFOLD" "$TEMPLATE_PKG" <<'PY'
import json, re, sys
from pathlib import Path

renovate, scaffold, pkg = (Path(p).resolve() for p in sys.argv[1:4])
rel = str(scaffold.relative_to(renovate.parent))
src = scaffold.read_text()

def js_to_py(rx):  # named groups only differ in syntax
    return rx.replace("(?<", "(?P<")

extracted = {}
for mgr in json.loads(renovate.read_text()).get("customManagers", []):
    if not any(re.search(p.strip("/"), rel) for p in mgr.get("managerFilePatterns", [])):
        continue
    for ms in mgr["matchStrings"]:
        for m in re.finditer(js_to_py(ms), src):
            extracted[m.group("depName")] = m.group("currentValue")

constants = re.findall(r'^[A-Z_]+_VERSION = "', src, re.M)
dev = json.loads(pkg.read_text())["devDependencies"]
print(f"CONSTANTS={len(constants)}")
print(f"EXTRACTED={len(extracted)}")
print("MATCHES_TEMPLATE=" + ("yes" if extracted == dev else f"no extracted={extracted} template={dev}"))
PY
)"
check "scaffold.py declares version constants" "yes" \
    "$([ "$(grep -m1 '^CONSTANTS=' <<<"$renovate_view" | cut -d= -f2)" -gt 0 ] 2>/dev/null && echo yes || echo no)"
check "renovate.json extracts every scaffold.py version constant" \
    "$(grep -m1 '^CONSTANTS=' <<<"$renovate_view" | cut -d= -f2)" \
    "$(grep -m1 '^EXTRACTED=' <<<"$renovate_view" | cut -d= -f2)"
check "extracted pins equal the template's devDependencies" "yes" \
    "$(grep -m1 '^MATCHES_TEMPLATE=' <<<"$renovate_view" | cut -d= -f2-)"

echo "=== FRESH SCAFFOLD (no ERROR by construction) ==="

run_verify "$PRISTINE"
check "fresh scaffold exits 0" "0" "$VERIFY_RC"
check "fresh scaffold is WARN, not ERROR" "WARN" "$(field STATUS)"
check "fresh scaffold reports no ERROR" "0" "$(error_lines)"
check "fresh scaffold: id agrees everywhere" "ok" "$(field MODULE_ID_MATCH)"
check "fresh scaffold: esmodules ok" "ok" "$(field ESMODULES)"
check "fresh scaffold: only the lockfile is outstanding" "absent" "$(field LOCKFILE)"

echo "=== GUARD INTEGRITY (a satisfied module must reach OK) ==="

# Without this half, a gate hardwired to ERROR would pass every defect case
# below and still be useless.
touch "${PRISTINE}/bun.lock"
run_verify "$PRISTINE"
check "finished module exits 0" "0" "$VERIFY_RC"
check "finished module is OK" "OK" "$(field STATUS)"
check "finished module has no issues" "0" "$(field ISSUE_COUNT)"

for variant in app libwrapper; do
    mkdir -p "${WORK}/${variant}"
    if ! scaffold "${WORK}/${variant}" "$variant"; then
        check "${variant} variant scaffolds" "ok" "failed"
        continue
    fi
    check "${variant} variant emits no renovate.yml workflow" "absent" \
        "$([ -f "${WORK}/${variant}/${MODULE_NAME}/.github/workflows/renovate.yml" ] && echo present || echo absent)"
    touch "${WORK}/${variant}/${MODULE_NAME}/bun.lock"
    run_verify "${WORK}/${variant}/${MODULE_NAME}"
    check "${variant} variant reaches OK" "OK" "$(field STATUS)"
    check "${variant} variant exits 0" "0" "$VERIFY_RC"
done

echo "=== ERROR: manifest vs build output ==="

target="$(mutate esmodules "import json,pathlib;p=pathlib.Path('module.json');d=json.loads(p.read_text());d['esmodules']=['index.mjs'];p.write_text(json.dumps(d,indent=2))")"
run_verify "$target"
check "esmodules drift exits 1" "1" "$VERIFY_RC"
check "esmodules drift is ERROR" "ERROR" "$(field STATUS)"
check "esmodules drift is named" "mismatch" "$(field ESMODULES)"

target="$(mutate viteid "import pathlib;p=pathlib.Path('vite.config.ts');p.write_text(p.read_text().replace('${MODULE_ID}','renamed-probe'))")"
run_verify "$target"
check "vite output id drift exits 1" "1" "$VERIFY_RC"
check "vite output id drift is named" "drift" "$(field MODULE_ID_MATCH)"

target="$(mutate constid "import pathlib;p=pathlib.Path('src/constants.ts');p.write_text(p.read_text().replace('${MODULE_ID}','renamed-probe'))")"
run_verify "$target"
check "constants.ts id drift exits 1" "1" "$VERIFY_RC"
check "constants.ts id drift is named" "drift" "$(field MODULE_ID_MATCH)"

echo "=== ERROR: manifest vs release assets ==="

target="$(mutate manifesturl "import json,pathlib;p=pathlib.Path('module.json');d=json.loads(p.read_text());d['manifest']='https://github.com/o/r/releases/download/v0.1.0/module.json';p.write_text(json.dumps(d,indent=2))")"
run_verify "$target"
check "tag-pinned manifest URL exits 1" "1" "$VERIFY_RC"
check "tag-pinned manifest URL is named" "not-latest" "$(field MANIFEST_URL)"

target="$(mutate downloadurl "import json,pathlib;p=pathlib.Path('module.json');d=json.loads(p.read_text());d['download']='https://github.com/o/r/releases/latest/download/other.zip';p.write_text(json.dumps(d,indent=2))")"
run_verify "$target"
check "download URL drift exits 1" "1" "$VERIFY_RC"
check "download URL drift is named" "mismatch" "$(field DOWNLOAD_URL)"

target="$(mutate releasezip "import pathlib;p=pathlib.Path('.github/workflows/release-please.yml');p.write_text(p.read_text().replace('${MODULE_ID}.zip','module.zip'))")"
run_verify "$target"
check "release zip rename exits 1" "1" "$VERIFY_RC"
check "release zip rename is named" "mismatch" "$(field RELEASE_ZIP)"

echo "=== WARN: degraded but installable ==="

target="$(mutate styles "import json,pathlib;p=pathlib.Path('module.json');d=json.loads(p.read_text());d['styles']=['styles/absent.css'];p.write_text(json.dumps(d,indent=2))")"
run_verify "$target"
check "missing declared asset does not block install" "0" "$VERIFY_RC"
check "missing declared asset is WARN" "WARN" "$(field STATUS)"
check "missing declared asset is named" "missing:styles/absent.css" "$(field DECLARED_ASSETS)"

echo "=== ERROR: unusable input ==="

target="$(mutate badjson "import pathlib;pathlib.Path('module.json').write_text('{ not json')")"
run_verify "$target"
check "unparseable module.json exits 1" "1" "$VERIFY_RC"
check "unparseable module.json is named" "unparseable" "$(field MODULE_JSON)"

run_verify "$WORK"
check "non-module directory exits 1" "1" "$VERIFY_RC"
check "non-module directory is ERROR" "ERROR" "$(field STATUS)"

echo "=== DEV SERVER: the module's own files are served, not proxied ==="

# Without a base equal to the proxy's excluded prefix, vite answers 404 for every
# /modules/<id>/ request and proxies its own client to Foundry.
vite_cfg="$(<"${PRISTINE}/vite.config.ts")"
check "vite base is the module prefix" "yes" \
    "$([[ $vite_cfg == *$'\n  base: BASE,'* && $vite_cfg == *'const BASE = `/modules/${MODULE_ID}/`'* ]] && echo yes || echo no)"
check "dev server answers for the built entry" "yes" \
    "$([[ $vite_cfg == *'serveEntry,'* ]] && echo yes || echo no)"

echo "=== TEXT VALUES: quoting ==="

mkdir -p "${WORK}/quotes"
python3 "$SCAFFOLD" --name foundryvtt-gm --display "GM's Tools" --desc "The GM's." \
    --dir "${WORK}/quotes" >/dev/null 2>&1
check "apostrophe in the title stays valid TypeScript" 'export const MODULE_TITLE = "GM'"'"'s Tools";' \
    "$(grep MODULE_TITLE "${WORK}/quotes/foundryvtt-gm/src/constants.ts")"
python3 "$SCAFFOLD" --name foundryvtt-dq --display 'The "X"' --desc "d" \
    --dir "${WORK}/quotes" >/dev/null 2>&1
check "a double quote is refused (it would break module.json)" "2" "$?"
check "nothing is written for it" "absent" \
    "$([ -e "${WORK}/quotes/foundryvtt-dq" ] && echo present || echo absent)"

echo "=== SUMMARY ==="
echo "PASS_COUNT=${pass}"
echo "FAIL_COUNT=${fail}"
if [ "$fail" -eq 0 ]; then
    echo "STATUS=OK"
    exit 0
fi
echo "STATUS=FAIL"
exit 1
