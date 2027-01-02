#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal $ in single quotes is deliberate
# test-template-smoke.sh — the cargo-generate template produces a complete,
# fully substituted module for every variant, and the commands the skills print
# run as written.
#
# It replaces the parity test that compared the template with the Python
# generator it grew out of (#2223). What that comparison caught, this asserts
# directly:
#   1. TREE: each variant emits exactly the expected files, every .json parses,
#      and no Liquid expression survives.
#   2. VALUES: every value, none of them a default, reaches the files it belongs
#      in. A parity run on defaults once passed with two fields hardcoded.
#   3. REQUIRED VALUES: leaving out the owner or the author fails instead of
#      writing someone else's account into module.json (#3308, #3658).
#   4. NAMES: what happens to a repo name outside the convention.
#   5. DOCUMENTED COMMANDS: the `cargo-generate` line of each skill is run as
#      printed, without a terminal. The line once lacked --silent, and then
#      fails with "not a terminal".
#
# Requires python3 and cargo-generate; SKIPs when either is unavailable. In CI a
# SKIP fails the run (scripts/required-to-run-tests.txt, #2221).

set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
# shellcheck source=lib-generate.sh
. "${SCRIPT_DIR}/lib-generate.sh"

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

require_generator

WORK=$(mktemp -d) || { echo "FAIL: mktemp failed" >&2; exit 1; }
if [ -z "$WORK" ] || [ ! -d "$WORK" ]; then
    echo "FAIL: bad sandbox dir" >&2
    exit 1
fi
trap 'rm -rf "$WORK"' EXIT

NAME=foundryvtt-smoke-probe
ID=smoke-probe

BASE_FILES=".gitattributes
.github/workflows/ci.yml
.github/workflows/release-please.yml
.gitignore
.release-please-manifest.json
CLAUDE.md
LICENSE
README.md
biome.json
docs/adr/0001-vite-bun-typescript.md
justfile
lang/en.json
module.json
package.json
release-please-config.json
renovate.json
src/constants.ts
src/foundry-shims.d.ts
src/module.ts
src/settings.ts
styles/${ID}.css
tests/manifest.test.ts
tests/module.test.ts
tests/setup.ts
tsconfig.json
vite.config.ts
vitest.config.ts"

expected_files() { # expected_files <variant>
    {
        printf '%s\n' "$BASE_FILES"
        case "$1" in
            app) printf '%s\n' src/app.ts templates/app.hbs ;;
            libwrapper) echo src/patches.ts ;;
        esac
    } | LC_ALL=C sort
}

# leftovers <module-dir> — Liquid the template failed to render. `${{ }}` is
# GitHub Actions and templates/app.hbs is Handlebars, so both are expected.
leftovers() {
    grep -rnE '\{\{|\{%' "$1" --exclude=app.hbs | grep -vE '\$\{\{' | head -5
}

echo "=== TREE ==="

for variant in basic app libwrapper; do
    mkdir -p "${WORK}/${variant}"
    if ! generate "${WORK}/${variant}" "$NAME" "$variant" >"${WORK}/${variant}.log" 2>&1; then
        check "${variant}: generates" "ok" "failed"
        tail -10 "${WORK}/${variant}.log" >&2
        continue
    fi
    module="${WORK}/${variant}/${NAME}"
    check "${variant}: emits exactly the expected files" "" \
        "$(diff <(expected_files "$variant") <(cd "$module" && find . -type f | sed 's|^\./||' | LC_ALL=C sort))"
    check "${variant}: every .json parses" "" "$(python3 -I - "$module" <<'PY'
import json, sys
from pathlib import Path
for path in sorted(Path(sys.argv[1]).rglob("*.json")):
    try:
        json.loads(path.read_text())
    except ValueError as exc:
        print(f"{path.name}: {exc}")
PY
)"
    check "${variant}: no unrendered Liquid" "" "$(leftovers "$module")"
done

# The GitHub Actions expressions in both workflows must survive: Liquid renders
# an unescaped one to the empty string.
for wf in ci.yml release-please.yml; do
    check "${wf} keeps its GitHub expressions" "yes" \
        "$(grep -q '\${{ [a-z]' "${WORK}/basic/${NAME}/.github/workflows/${wf}" && echo yes || echo no)"
done

echo "=== VALUES ==="

cargo-generate generate --path "$TEMPLATE" --destination "$WORK" \
    --name foundryvtt-initiative-tweaks --vcs none --silent \
    --define "display_name=Turn Order" --define "description=Tweaks the rolls." \
    --define variant=app --define github_owner=acme-probe \
    --define "author_name=A Dev" --define fvtt_min=11 --define fvtt_verified=14.367 \
    >"${WORK}/values.log" 2>&1 </dev/null
module="${WORK}/foundryvtt-initiative-tweaks"
check "module.json carries every value" \
    "initiative-tweaks|Turn Order|Tweaks the rolls.|A Dev|11|14.367" \
    "$(python3 -I - "${module}/module.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
c = m["compatibility"]
print("|".join([m["id"], m["title"], m["description"], m["authors"][0]["name"], c["minimum"], c["verified"]]))
PY
)"
check "module.json URLs name the owner and the repo" "3" \
    "$(grep -cE '"(url|manifest|download)": "https://github\.com/acme-probe/foundryvtt-initiative-tweaks' "${module}/module.json")"
check "LICENSE names the author" "yes" \
    "$(grep -q '^Copyright (c) [0-9]* A Dev$' "${module}/LICENSE" && echo yes || echo no)"
check "README names the verified version" "yes" \
    "$(grep -q '14\.367' "${module}/README.md" && echo yes || echo no)"
check "no maintainer account in the output" "" "$(grep -rniE 'laurigates|lauri' "$module" | head -3)"

echo "=== REQUIRED VALUES ==="

# without <key> [<replacement>] — generate with one value dropped or replaced.
# Prints the exit code; the log stays in $WORK/without.log.
without() {
    local args=(--define "display_name=P" --define "description=P." --define variant=basic)
    [ "$1" = github_owner ] || args+=(--define github_owner=acme-probe)
    [ "$1" = author_name ] || args+=(--define "author_name=A Dev")
    [ -z "${2:-}" ] || args+=(--define "$1=$2")
    local dir="${WORK}/without-$1-${2:+bad}"
    mkdir -p "$dir"
    cargo-generate generate --path "$TEMPLATE" --destination "$dir" --name "$NAME" \
        --vcs none --silent "${args[@]}" >"${WORK}/without.log" 2>&1 </dev/null
    echo "$?"
}
for key in github_owner author_name; do
    check "leaving out ${key} fails" "1" "$(without "$key")"
    check "the error names ${key}" "yes" \
        "$(grep -q "variable \`${key}\` is missing" "${WORK}/without.log" && echo yes || echo no)"
done
# The literal placeholder from the docs, and a value that would break the URLs.
check "github_owner=<owner> is refused" "1" "$(without github_owner '<owner>')"
check "github_owner with a slash is refused" "1" "$(without github_owner 'acme/x')"
# Control: the same call with nothing missing succeeds.
check "a complete call succeeds" "0" "$(without none)"

echo "=== NAMES ==="

mkdir -p "${WORK}/names"
generate "${WORK}/names" my-module basic >/dev/null 2>&1
check "a name without the prefix is used whole as the id" '"id": "my-module",' \
    "$(grep -m1 '"id"' "${WORK}/names/my-module/module.json" 2>/dev/null | sed 's/^ *//')"

# cargo-generate kebab-cases the name before any hook runs, so the repo is
# renamed rather than refused.
generate "${WORK}/names" foundryvtt-Bad_Id basic >/dev/null 2>&1
check "a name that is not kebab-case is renamed" '"id": "bad-id",' \
    "$(grep -m1 '"id"' "${WORK}/names/foundryvtt-bad-id/module.json" 2>/dev/null | sed 's/^ *//')"

echo mine >"${WORK}/names/my-module/README.md"
generate "${WORK}/names" my-module basic >/dev/null 2>&1
check "an existing directory is refused" "1" "$?"
check "and left as it was" "mine" "$(cat "${WORK}/names/my-module/README.md")"

echo "=== DOCUMENTED COMMANDS ==="

# documented <skill> — run that skill's first `cargo-generate` line as printed,
# with the <owner> and <author> placeholders filled in.
documented() {
    local skill_dir="${SKILLS_DIR}/$1" dir="${WORK}/doc-$1" line
    line="$(grep -m1 '^cargo-generate generate ' "${skill_dir}/SKILL.md")"
    if [ -z "$line" ]; then
        echo "no cargo-generate line"
        return
    fi
    line="${line//<owner>/acme-probe}"
    line="${line//<author>/A Dev}"
    mkdir -p "$dir"
    if (cd "$dir" && CLAUDE_SKILL_DIR="$skill_dir" bash -c "$line") \
        >"${dir}.log" 2>&1 </dev/null; then
        [ -f "${dir}/foundryvtt-initiative-tweaks/module.json" ] && echo ok || echo "no module"
    else
        tail -2 "${dir}.log" | tr '\n' ' '
    fi
}
for skill in foundryvtt-module-scaffold foundryvtt-module; do
    check "${skill}: the printed command works" "ok" "$(documented "$skill")"
done

echo "=== SUMMARY ==="
echo "PASS_COUNT=${pass}"
echo "FAIL_COUNT=${fail}"
if [ "$fail" -eq 0 ]; then
    echo "STATUS=OK"
    exit 0
fi
echo "STATUS=FAIL"
exit 1
