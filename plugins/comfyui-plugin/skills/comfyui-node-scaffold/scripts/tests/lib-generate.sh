#!/usr/bin/env bash
# lib-generate.sh — sourced by the tests that generate a pack from the
# template. Not a test itself (the runner picks up `test-*.sh` only).

TEMPLATE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../templates/comfyui-node-pack" && pwd)"
# shellcheck disable=SC2034  # used by the tests that source this file
VERIFY_PACK="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/verify-pack.py"

# Ends the calling test with a SKIP when the generator is missing. In CI that
# SKIP is an error: the tests are listed in scripts/required-to-run-tests.txt.
require_generator() {
    if ! command -v python3 >/dev/null 2>&1; then
        echo "SKIP: python3 not available" >&2
        exit 0
    fi
    if ! command -v cargo-generate >/dev/null 2>&1; then
        echo "SKIP: cargo-generate not available (cargo install cargo-generate --locked)" >&2
        exit 0
    fi
    if [ ! -f "$TEMPLATE/cargo-generate.toml" ]; then
        echo "FAIL: template not found at $TEMPLATE" >&2
        exit 1
    fi
}

# generate <parent-dir> <pack-name> <variant> [<placeholder>=<value>]...
#
# The publisher and author are placeholders no real account uses, so a value the
# template hardcodes instead of substituting shows up in the output. A later
# --define of the same placeholder wins.
generate() {
    local parent="$1" name="$2" variant="$3" pair
    shift 3
    local defines=(
        --define "variant=$variant"
        --define "display_name=Probe Pack"
        --define "description=A probe pack."
        --define "publisher=acme-probe"
        --define "author_name=A Dev"
    )
    for pair in "$@"; do
        defines+=(--define "$pair")
    done
    cargo-generate generate --path "$TEMPLATE" --destination "$parent" --name "$name" \
        --vcs none --silent "${defines[@]}" </dev/null
}
