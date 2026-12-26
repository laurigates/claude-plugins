#!/usr/bin/env bash
# Runs test-build-catalogs.py, the regression test for build-catalogs.py
# (issue #4247), from CI: scripts/run-skill-script-tests.sh discovers
# `test-*.sh` only, so the Python file alone is never executed there.
#
# Usage: bash experiments/skill-catalog-routing/scripts/tests/test-build-catalogs.sh
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The test runs the builder with its own interpreter, which needs PyYAML.
if python3 -c 'import yaml' >/dev/null 2>&1; then
  runner=(python3)
elif command -v uv >/dev/null 2>&1; then
  runner=(uv run --quiet --no-project --with 'pyyaml>=6' python)
else
  echo "SKIP: neither python3+PyYAML nor uv is available"
  exit 0
fi

exec "${runner[@]}" "$here/test-build-catalogs.py"
