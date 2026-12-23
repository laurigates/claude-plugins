#!/usr/bin/env bash
# test-add-screenshots.sh — what every generated capture pipeline must contain.
#
# The "What's new" popup arrives over the network after the startup dialog is
# dismissed, and covered the shot; core deprecates API routes without the /api
# prefix; and assigning the deprecated `canvas.selected_nodes` leaves
# `selectedItems` empty, so packs that read the current field paint nothing.
#
# Requires python3; SKIPs cleanly when it is unavailable.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GEN="${SCRIPT_DIR}/../../add_screenshots.py"

if ! command -v python3 >/dev/null 2>&1; then
    echo "SKIP: python3 not available" >&2
    exit 0
fi

WORK="$(mktemp -d)"
[ -n "$WORK" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
has() { # has <description> <fixed string> <file>
    if grep -qF -- "$2" "$3"; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        printf 'FAIL: %s\n  missing: %s\n' "$1" "$2" >&2
    fi
}

for variant in modal gesture-affordance gesture-overlay; do
    pack="$WORK/$variant/comfyui-x"
    mkdir -p "$pack"
    printf 'default:\n    @just --list\n' >"$pack/justfile"
    python3 "$GEN" --name comfyui-x --variant "$variant" --node KSampler \
        --widget seed --flag _xPatched --out x.png --dir "$pack" >/dev/null 2>&1 ||
        { echo "FAIL: generator exited non-zero for $variant" >&2; fail=$((fail + 1)); continue; }
    shots="$pack/screenshots"
    has "$variant hides the release popup" ".whats-new-popup-container" "$shots/capture.mjs"
    has "$variant polls the /api route" '/api/system_stats"' "$shots/entrypoint.sh"
    # The browser build and the client library must be the same release.
    pin="$(sed -nE 's/.*"playwright": *"([0-9.]+)".*/\1/p' "$shots/package.json")"
    has "$variant pins one Playwright version" "playwright:v${pin:-MISSING}-" "$shots/Dockerfile"
done
has "affordance selects through selectedItems" "canvas.selectedItems.add(node)" \
    "$WORK/gesture-affordance/comfyui-x/screenshots/capture.mjs"

echo "test-add-screenshots: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
