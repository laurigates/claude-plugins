#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal $ in single quotes is deliberate
# test-template-smoke.sh — the cargo-generate template produces a complete,
# fully substituted pack for every shape, and the commands the skills print run
# as written.
#
# It replaces a byte-for-byte comparison with the Python generator the template
# grew out of (#2224). What that comparison caught, this asserts directly:
#   1. TREE: each shape emits exactly the expected files, with the right source
#      file, every .json parses, and no Liquid expression survives.
#   2. VALUES: every value, none of them a default, reaches the files it
#      belongs in.
#   3. REQUIRED VALUES: leaving out the publisher or the author fails instead of
#      writing someone else's account into pyproject.toml (#3308, #3658).
#   4. NAMES: what happens to a repo name outside the convention.
#   5. DOCUMENTED COMMANDS: every `cargo-generate` line in the skills is run as
#      printed, without a terminal.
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
has() { # has <fixed-string> <file> — yes/no
    if grep -qF -- "$1" "$2" 2>/dev/null; then echo yes; else echo no; fi
}

require_generator

WORK=$(mktemp -d) || { echo "FAIL: mktemp failed" >&2; exit 1; }
if [ -z "$WORK" ] || [ ! -d "$WORK" ]; then
    echo "FAIL: bad sandbox dir" >&2
    exit 1
fi
trap 'rm -rf "$WORK"' EXIT

NAME=comfyui-smoke-probe

BASE_FILES=".bun-version
.comfyignore
.editorconfig
.gitattributes
.github/workflows/ci.yml
.github/workflows/clear-autorelease-labels.yml
.github/workflows/publish.yml
.github/workflows/registry-health.yml
.github/workflows/release-please.yml
.gitignore
.pre-commit-config.yaml
.release-please-manifest.json
.vscode/extensions.json
.vscode/settings.json
CLAUDE.md
LICENSE
README.md
RELEASE-CHECKLIST.md
__init__.py
banner.svg
biome.json
docs/blueprint/adrs/0001-adopt-typescript-bun-build.md
icon.svg
justfile
knip.json
package.json
pyproject.toml
release-please-config.json
renovate.json
src/comfyui-shims.d.ts
src/index.ts
tests/js/__mocks__/app.js
tests/js/index.test.js
tests/test_init.py
tests/test_publish_hygiene.py
tsconfig.json
vitest.config.js"

expected_files() { # expected_files <variant>
    {
        printf '%s\n' "$BASE_FILES"
        [ "$1" != backend ] || printf '%s\n' smoke_probe.py tests/conftest.py
    } | LC_ALL=C sort
}

# source_shape <pack-dir> — which of the four src/index.*.ts files was kept,
# read from what only that one contains.
source_shape() {
    local src="$1/src/index.ts"
    if [ "$(has "const TARGET_WIDGETS" "$src")" = yes ]; then echo widget
    elif [ "$(has registerHubEntry "$src")" = yes ]; then echo standalone
    elif [ "$(has shimSettings "$src")" = yes ]; then echo shim
    else echo gesture; fi
}

echo "=== TREE ==="

# <label> <variant> <source shape> [<placeholder>=<value>]
tree_case() {
    local label="$1" variant="$2" shape="$3" pack
    shift 3
    mkdir -p "${WORK}/${label}"
    if ! generate "${WORK}/${label}" "$NAME" "$variant" "$@" >"${WORK}/${label}.log" 2>&1; then
        check "${label}: generates" "ok" "failed"
        tail -10 "${WORK}/${label}.log" >&2
        return
    fi
    pack="${WORK}/${label}/${NAME}"
    check "${label}: emits exactly the expected files" "" \
        "$(diff <(expected_files "$variant") <(cd "$pack" && find . -type f | sed 's|^\./||' | LC_ALL=C sort))"
    check "${label}: src/index.ts is the ${shape} one" "$shape" "$(source_shape "$pack")"
    check "${label}: every .json parses" "" "$(python3 -I - "$pack" <<'PY'
import json, sys
from pathlib import Path
for path in sorted(Path(sys.argv[1]).rglob("*.json")):
    try:
        json.loads(path.read_text())
    except ValueError as exc:
        print(f"{path.name}: {exc}")
PY
)"
    # `${{ }}` is GitHub Actions, so it is expected.
    check "${label}: no unrendered Liquid" "" \
        "$(grep -rnE '\{\{|\{%' "$pack" | grep -vE '\$\{\{' | head -5)"
}
tree_case widget frontend widget widgets=seed,cfg
tree_case backend backend widget widgets=seed
tree_case standalone frontend standalone
tree_case gesture gesture gesture
tree_case shim shim shim

# Liquid renders an unescaped GitHub expression to the empty string.
for wf in ci publish registry-health release-please; do
    check "${wf}.yml is copied unchanged" "" \
        "$(diff "${TEMPLATE}/.github/workflows/${wf}.yml" "${WORK}/shim/${NAME}/.github/workflows/${wf}.yml")"
done
check "clear-autorelease-labels.yml keeps its GitHub expressions" \
    "$(grep -o '\${{[^}]*}}' "${TEMPLATE}/.github/workflows/clear-autorelease-labels.yml")" \
    "$(grep -o '\${{[^}]*}}' "${WORK}/shim/${NAME}/.github/workflows/clear-autorelease-labels.yml")"

echo "=== VALUES ==="

cargo-generate generate --path "$TEMPLATE" --destination "$WORK" \
    --name comfyui-value-probe --vcs none --silent \
    --define "display_name=Odd Dials" --define "description=Turns the odd dials." \
    --define variant=backend --define "widgets=alpha_w, beta_w" \
    --define "tagline=Dials in one place" --define subfamily=info \
    --define publisher=acme-probe --define "author_name=A Dev" \
    --define workflows_repo=acme-probe/shared-ci \
    >"${WORK}/values.log" 2>&1 </dev/null
pack="${WORK}/comfyui-value-probe"
for want in 'name = "comfyui-value-probe"' 'description = "Turns the odd dials.' \
    'name = "A Dev"' 'PublisherId = "acme-probe"' 'DisplayName = "Odd Dials"' \
    'https://raw.githubusercontent.com/acme-probe/comfyui-value-probe/main/icon.png'; do
    check "pyproject.toml has ${want}" "yes" "$(has "$want" "${pack}/pyproject.toml")"
done
check "both widgets reach src/index.ts" "yes yes" \
    "$(has '"alpha_w"' "${pack}/src/index.ts") $(has '"beta_w"' "${pack}/src/index.ts")"
check "the tagline is on the banner" "yes" "$(has 'Dials in one place' "${pack}/banner.svg")"
check "subfamily=info is blue, without a trace of orange" "yes no" \
    "$(has '#6ba6ff' "${pack}/icon.svg") $(has '#ffb02e' "${pack}/icon.svg")"
check "LICENSE names the author" "yes" \
    "$(grep -q '^Copyright (c) [0-9]* A Dev$' "${pack}/LICENSE" && echo yes || echo no)"
check "the workflows repository is the one given" "yes" \
    "$(has 'uses: acme-probe/shared-ci/.github/workflows/' "${pack}/.github/workflows/clear-autorelease-labels.yml")"
# The modal kit and the issue references are public names, not an owner value.
check "no maintainer account in the output" "" \
    "$(grep -rniE 'laurigates|lauri' "$pack" | grep -vE '@laurigates/comfy-modal-kit|laurigates/[a-z-]+#[0-9]+' | head -3)"

echo "=== REQUIRED VALUES ==="

# without <key> [<replacement>] — generate with one value dropped or replaced.
# Prints the exit code; the log stays in $WORK/without.log.
without() {
    local args=(--define "display_name=P" --define "description=P." --define variant=shim)
    [ "$1" = publisher ] || args+=(--define publisher=acme-probe)
    [ "$1" = author_name ] || args+=(--define "author_name=A Dev")
    [ -z "${2:-}" ] || args+=(--define "$1=$2")
    local dir
    dir="$(mktemp -d "${WORK}/without.XXXXXX")"
    cargo-generate generate --path "$TEMPLATE" --destination "$dir" --name "$NAME" \
        --vcs none --silent "${args[@]}" >"${WORK}/without.log" 2>&1 </dev/null
    echo "$?"
}
for key in publisher author_name; do
    check "leaving out ${key} fails" "1" "$(without "$key")"
    check "the error names ${key}" "yes" \
        "$(has "variable \`${key}\` is missing" "${WORK}/without.log")"
done
# The literal placeholder from the docs, and a value that would break the URLs.
check "publisher=<owner> is refused" "1" "$(without publisher '<owner>')"
check "publisher with a slash is refused" "1" "$(without publisher 'acme/x')"
# Control: the same call with nothing missing succeeds.
check "a complete call succeeds" "0" "$(without none)"

echo "=== NAMES ==="

mkdir -p "${WORK}/names"
generate "${WORK}/names" Comfyui-Upper shim >/dev/null 2>&1
check "an upper-case name is lowercased" "yes" \
    "$(has 'name = "comfyui-upper"' "${WORK}/names/comfyui-upper/pyproject.toml")"
generate "${WORK}/names" comfyui_under shim >/dev/null 2>&1
check "an underscore is refused" "1" "$?"

echo mine >"${WORK}/names/comfyui-upper/README.md"
generate "${WORK}/names" comfyui-upper shim >/dev/null 2>&1
check "an existing directory is refused" "1" "$?"
check "and left as it was" "mine" "$(cat "${WORK}/names/comfyui-upper/README.md")"

echo "=== DOCUMENTED COMMANDS ==="

# Every `cargo-generate` line, run as printed from its skill's directory with
# the <owner> and <author> placeholders filled in.
documented=0
for doc in comfyui-node-scaffold/SKILL.md comfyui-node-scaffold/references/invocation.md \
    comfy-node/SKILL.md; do
    while IFS= read -r line; do
        documented=$((documented + 1))
        name="$(printf '%s\n' "$line" | sed -E 's/.* --name ([^ ]+) .*/\1/')"
        line="${line//<owner>/acme-probe}"
        line="${line//<author>/A Dev}"
        dir="${WORK}/doc-${documented}"
        mkdir -p "$dir"
        if (cd "$dir" && CLAUDE_SKILL_DIR="${SKILLS_DIR}/${doc%%/*}" bash -c "$line") \
            >"${dir}.log" 2>&1 </dev/null; then
            result="$([ -f "${dir}/${name}/pyproject.toml" ] && echo ok || echo "no pack")"
        else
            result="$(tail -2 "${dir}.log" | tr '\n' ' ')"
        fi
        check "${doc}: the printed command for ${name} works" "ok" "$result"
    done < <(grep '^cargo-generate generate ' "${SKILLS_DIR}/${doc}")
done
check "every printed command was found" "6" "$documented"

echo "=== SUMMARY ==="
echo "PASS_COUNT=${pass}"
echo "FAIL_COUNT=${fail}"
if [ "$fail" -eq 0 ]; then
    echo "STATUS=OK"
    exit 0
fi
echo "STATUS=FAIL"
exit 1
