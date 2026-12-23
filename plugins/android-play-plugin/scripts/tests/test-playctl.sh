#!/usr/bin/env bash
# Regression tests for playctl.py: config loading, listing validation,
# CHANGELOG -> release notes, repo/console drift, push idempotency, upload and
# promote request bodies. Auto-discovered by scripts/run-skill-script-tests.sh
# via plugins/*-plugin/scripts/tests/test-*.sh.
#
# Semantic, not syntactic: the unit tests drive playctl's CLI against an
# in-memory Play API (FakePlay) and assert on what reached it. The cases that
# matter most: push re-uploads only images whose sha256 differs and a second
# push is a no-op, diff and every --dry-run never commit an edit, and release
# notes drop build/ci entries and stay within Play's 500-character limit.
# No network and no google-auth: the script imports it lazily.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v python3 >/dev/null 2>&1; then
    echo "SKIP: python3 not on PATH"
    exit 0
fi

python3 -m unittest discover -s "$SCRIPT_DIR" -p 'test_playctl.py' 2>&1
rc=$?

# --help and validate must run on the stdlib alone: -S hides site-packages, so a
# module-level third-party import (an autofix once added typing_extensions) fails here.
if ! python3 -S "$SCRIPT_DIR/../playctl.py" --help >/dev/null 2>&1; then
    echo "FAIL: playctl.py --help needs a non-stdlib module" >&2
    rc=1
fi

# CI runs `uv run --locked --script`, so the action holds the Play key only
# with the locked google-auth/requests. The lock must match the inline metadata.
if command -v uv >/dev/null 2>&1; then
    if ! uv lock --check --script "$SCRIPT_DIR/../playctl.py" >/dev/null 2>&1; then
        echo "FAIL: playctl.py.lock is stale; run uv lock --script playctl.py" >&2
        rc=1
    fi
fi

# Skill descriptions holding ": " must be quoted, or the frontmatter is not YAML
# (play-bootstrap, play-release and play-status once failed to parse that way).
for skill in "$SCRIPT_DIR"/../../skills/*/SKILL.md; do
    desc=$(sed -n '2,/^---$/{/^description: /p}' "$skill")
    case "$desc" in
        'description: "'*) ;;
        *': '*': '*) echo "FAIL: unquoted ': ' in description of $skill" >&2; rc=1 ;;
    esac
done

exit "$rc"
