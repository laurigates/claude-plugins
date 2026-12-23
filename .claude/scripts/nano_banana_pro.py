#!/usr/bin/env python3
"""Pointer: the image generator ships with tools-plugin:generate-image (#3669).

The script lives at plugins/tools-plugin/skills/generate-image/scripts/nano_banana_pro.py,
where the skill runs it as ${CLAUDE_SKILL_DIR}/scripts/nano_banana_pro.py. This
file runs that copy, so callers of the old path keep working until they move.
"""

import runpy
import sys
from pathlib import Path

TARGET = (
    Path(__file__).resolve().parents[2]
    / "plugins/tools-plugin/skills/generate-image/scripts/nano_banana_pro.py"
)

if __name__ == "__main__":
    sys.argv[0] = str(TARGET)
    runpy.run_path(str(TARGET), run_name="__main__")
else:
    globals().update(runpy.run_path(str(TARGET)))
