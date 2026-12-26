#!/usr/bin/env bash
# Runs the unit tests of emergence.py (standard library only).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
python3 "$here/test_emergence.py"
