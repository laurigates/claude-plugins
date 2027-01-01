#!/usr/bin/env bash
# test-bl-kit.sh — the helper module and the API facts the skills state, inside Blender.
# Skipped without Blender 5.2 or later ($BLENDER or `blender` on PATH).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
blender=${BLENDER:-blender}
command -v "$blender" >/dev/null 2>&1 || { echo "SKIP: blender not found"; exit 0; }
version=$("$blender" --version | sed -n 's/^Blender \([0-9]*\)\.\([0-9]*\).*/\1 \2/p' | head -1)
read -r major minor <<<"$version"
((major > 5 || (major == 5 && minor >= 2))) || { echo "SKIP: Blender $major.$minor is older than 5.2"; exit 0; }

"$blender" -b --factory-startup --python-exit-code 1 -P "$here/check_bl_kit.py"
