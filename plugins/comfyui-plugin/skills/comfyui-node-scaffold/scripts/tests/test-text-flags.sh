#!/usr/bin/env bash
# test-text-flags.sh — free-text flags must not break the generated files.
#
# --display/--desc/... are substituted into quoted TOML, JSON, Python and
# TypeScript strings and into SVG. A double quote or backslash used to produce a
# pack whose pyproject.toml and package.json did not parse, and a bare `&` made
# the SVGs malformed, with exit 0. The generator now refuses the first kind and
# escapes the second. This test EXECUTES it and parses what comes out.
#
# Requires python3 3.11+ (tomllib); SKIPs cleanly when it is unavailable.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCAFFOLD="${SCRIPT_DIR}/../../scaffold.py"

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

refused() { # refused <description> <name> <display> <desc>
    python3 "$SCAFFOLD" --name "$2" --display "$3" --desc "$4" --variant shim \
        --dir "$WORK" >/dev/null 2>&1
    check "$1: exit code" 2 "$?"
    check "$1: nothing written" absent "$([ -e "$WORK/$2" ] && echo present || echo absent)"
}

# shellcheck disable=SC2016  # the literal ${ is the input under test
refused 'template-literal ${ in --desc' comfyui-t1 'Fine' 'uses ${x}'
refused 'double quote in --display' comfyui-t2 'A "Quick" Pick' 'x'
refused 'backslash in --desc' comfyui-t3 'Fine' 'a\b'
refused 'upper case --name' Comfyui-T4 'Fine' 'x'
refused 'underscore --name' comfyui_t5 'Fine' 'x'

for variant in frontend backend gesture shim; do
    name="comfyui-ok-$variant"
    python3 "$SCAFFOLD" --name "$name" --display "Bob's Pick & Mix" \
        --desc "Don't lose a seed & keep <it>." --author "Sinéad O'Neil" \
        --variant "$variant" --dir "$WORK" >/dev/null 2>&1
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
