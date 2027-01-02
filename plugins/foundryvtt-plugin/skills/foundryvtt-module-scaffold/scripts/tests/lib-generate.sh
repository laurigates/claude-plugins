#!/usr/bin/env bash
# lib-generate.sh — sourced by the tests that generate a module from the
# template. Not a test itself (the runner picks up `test-*.sh` only).

TEMPLATE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../templates/foundryvtt-module" && pwd)"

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

# generate <parent-dir> <repo-name> <variant> [<title>] [<description>]
#
# The owner and author are placeholders no real account uses, so a value the
# template hardcodes instead of substituting shows up in the output.
generate() {
    cargo-generate generate --path "$TEMPLATE" --destination "$1" --name "$2" \
        --vcs none --silent \
        --define "variant=$3" \
        --define "display_name=${4:-Probe Module}" \
        --define "description=${5:-A probe module.}" \
        --define "github_owner=acme-probe" \
        --define "author_name=A Dev" </dev/null
}

# The biome version the template pins, which is the one a generated repo runs.
template_biome_version() {
    python3 -I -c 'import json, sys; print(json.load(open(sys.argv[1]))["devDependencies"]["@biomejs/biome"])' \
        "$TEMPLATE/package.json"
}
