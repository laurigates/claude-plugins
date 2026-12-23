#!/usr/bin/env bash
# Regression test for plugins/tools-plugin/skills/generate-image: the script's
# exit status must say whether an image was saved.
#
# The defect: main() printed "Error generating image: ..." and exited 0, so an
# API failure (quota, bad key, refused prompt) read as success. A mistyped
# --reference was skipped with a warning and the paid render ran without it.
#
# google-genai and Pillow are replaced by stubs, so nothing reaches the network.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="$script_dir/../../skills/generate-image/scripts/nano_banana_pro.py"

work=$(mktemp -d)
trap '[ -n "$work" ] && rm -r -- "$work"' EXIT
mkdir -p "$work/stubs/google/genai" "$work/stubs/PIL"
: > "$work/stubs/google/__init__.py"
cat > "$work/stubs/google/genai/__init__.py" <<'PY'
import os
from types import SimpleNamespace as NS
from . import types


class Client:
    def __init__(self, api_key):
        self.models = self

    def generate_content(self, **kwargs):
        open(os.environ["STUB_CALLED"], "w").close()
        mode = os.environ["STUB_MODE"]
        if mode == "error":
            raise RuntimeError("402 RESOURCE_EXHAUSTED")
        data = NS(data=b"png") if mode == "image" else None
        part = NS(inline_data=data, text="no can do")
        return NS(candidates=[NS(content=NS(parts=[part]))])
PY
cat > "$work/stubs/google/genai/types.py" <<'PY'
def GenerateContentConfig(**kwargs): return kwargs
def ImageConfig(**kwargs): return kwargs
PY
: > "$work/stubs/PIL/__init__.py"
cat > "$work/stubs/PIL/Image.py" <<'PY'
class Image:
    def save(self, path): open(path, "w").close()


def open_image(_): return Image()


builtin_open, open_ = open, open_image
PY
# Image.open must be the stub while Image.save still uses the builtin.
cat >> "$work/stubs/PIL/Image.py" <<'PY'
Image.save = lambda self, path: builtin_open(path, "w").close()
open = open_
PY

passed=0 failed=0
check() { # name expected actual
  if [ "$2" = "$3" ]; then passed=$((passed + 1)); else
    failed=$((failed + 1)); echo "FAIL: $1 (expected $2, got $3)" >&2; fi
}
run() { # mode args... ; sets rc, called
  export STUB_MODE="$1" STUB_CALLED="$work/called"; shift
  [ ! -e "$STUB_CALLED" ] || rm -- "$STUB_CALLED"
  (cd "$work" && GEMINI_API_KEY=stub GOOGLE_API_KEY='' PYTHONPATH="$work/stubs" python3 "$target" "$@") >"$work/out" 2>&1
  rc=$?
  if [ -e "$STUB_CALLED" ]; then called=yes; else called=no; fi
}

run image "a cat" --output "$work/ok.png"
check "saved image exits 0" 0 "$rc"
check "saved image exists" yes "$([ -e "$work/ok.png" ] && echo yes || echo no)"

run error "a cat" --output "$work/err.png"
check "API error exits 1" 1 "$rc"

run text "a cat" --output "$work/text.png"
check "text-only response exits 1" 1 "$rc"

run image "a cat" --reference "$work/typo.png" --output "$work/ref.png"
check "missing reference exits 2" 2 "$rc"
check "missing reference stops before the API call" no "$called"

echo "PASS=$passed FAIL=$failed"
[ "$failed" -eq 0 ]
