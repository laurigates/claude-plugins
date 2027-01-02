#!/usr/bin/env bash
# test-text-flags.sh — free-text placeholders must not break the generated files.
#
# display_name, description, ... are substituted into quoted TOML, JSON, Python and
# TypeScript strings and into SVG. A double quote or backslash used to produce a
# pack whose pyproject.toml and package.json did not parse, and a bare `&` made
# the SVGs malformed, with exit 0. The generator now refuses the first kind and
# escapes the second. This test EXECUTES it and parses what comes out.
#
# Requires cargo-generate and python3 3.11+ (tomllib); SKIPs cleanly without them.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-generate.sh
source "${SCRIPT_DIR}/lib-generate.sh"

require_generator
if ! python3 -c 'import tomllib' >/dev/null 2>&1; then
    echo "SKIP: python3 with tomllib not available" >&2
    exit 0
fi

WORK="$(mktemp -d)"
[ -n "$WORK" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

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

# cargo-generate creates the directory before it validates, so a refused run
# leaves an empty one behind.
files_in() { # files_in <name>
    find "$WORK/$1" -type f 2>/dev/null | wc -l | tr -d ' '
}

refused() { # refused <description> <name> <display> <desc> [<placeholder>=<value>]...
    local what="$1" name="$2" display="$3" desc="$4"
    shift 4
    local outcome=yes
    generate "$WORK" "$name" shim "display_name=$display" "description=$desc" "$@" \
        >/dev/null 2>&1 && outcome=no
    check "$what: refused" yes "$outcome"
    check "$what: no file written" 0 "$(files_in "$name")"
}

# shellcheck disable=SC2016  # the literal ${ is the input under test
refused 'template-literal ${ in description' comfyui-t1 'Fine' 'uses ${x}'
refused 'double quote in display_name' comfyui-t2 'A "Quick" Pick' 'x'
refused 'backslash in description' comfyui-t3 'Fine' 'a\b'
# cargo-generate lowercases the name before the template sees it.
generate "$WORK" Comfyui-T4 shim >/dev/null 2>&1
check "an upper case name is lowercased" '"name": "comfyui-t4",' \
    "$(grep -m1 -o '"name": .*' "$WORK/comfyui-t4/package.json")"
refused 'underscore in the name' comfyui_t5 'Fine' 'x'
refused 'widget that is not an identifier' comfyui-t6 'Fine' 'x' 'widgets=seed,a"b'
refused 'double quote in author_name' comfyui-t7 'Fine' 'x' 'author_name=A "B" C'
refused 'empty publisher' comfyui-t8 'Fine' 'x' 'publisher='

# The publisher and author have no default: a pack must not be born under
# somebody else's account.
for missing in publisher author_name; do
    outcome=yes
    args=()
    for pair in variant=shim display_name=Fine description=x publisher=p author_name=a; do
        [ "${pair%%=*}" = "$missing" ] || args+=(--define "$pair")
    done
    cargo-generate generate --path "$TEMPLATE" --destination "$WORK" --name comfyui-t9 \
        --vcs none --silent "${args[@]}" </dev/null >/dev/null 2>&1 && outcome=no
    check "no $missing: refused" yes "$outcome"
    check "no $missing: no file written" 0 "$(files_in comfyui-t9)"
done

for variant in frontend backend gesture shim; do
    name="comfyui-ok-$variant"
    generate "$WORK" "$name" "$variant" "display_name=Bob's Pick & Mix" \
        "description=Don't lose a seed & keep <it>." "author_name=Sinéad O'Neil" >/dev/null 2>&1
    check "$variant: exit code" 0 "$?"
    out="$(python3 - "$WORK/$name" <<'PY'
import ast, json, sys, tomllib
import xml.dom.minidom as xml
from pathlib import Path

root = Path(sys.argv[1])
try:
    meta = tomllib.loads((root / "pyproject.toml").read_text())
    assert meta["tool"]["comfy"]["DisplayName"] == "Bob's Pick & Mix"
    json.loads((root / "package.json").read_text())
    for svg in root.glob("*.svg"):
        xml.parse(str(svg))
    for py in root.rglob("*.py"):
        ast.parse(py.read_text())
except Exception as err:
    print(type(err).__name__, err)
else:
    print("parses")
PY
)"
    check "$variant: generated files parse" parses "$out"
done

# `selected_nodes` is deprecated and warns on every read, so the gesture layer
# may only reach it after `selectedItems`.
order="$(grep -nE 'c\.selectedItems instanceof|= c\.selected_nodes' \
    "$WORK/comfyui-ok-gesture/src/index.ts" | sed -E 's/.*c\.(selected[A-Za-z_]+).*/\1/' | paste -sd, -)"
check "gesture reads selectedItems first" "selectedItems,selected_nodes" "$order"

echo "test-text-flags: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
