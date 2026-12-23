#!/usr/bin/env bash
# Tests for the bundled comfy_meta.py, standard library only (no PIL/PyAV).
# Pins:
#   - SaveAnimatedPNG's private `comf` chunks are read (PIL ignores them, so
#     every animated PNG was reported as having no metadata);
#   - SaveImageAdvanced's OpenEXR `prompt`/`workflow` string attributes are read;
#   - a seed or start step of 0 survives (an `or` chain turned it into null);
#   - an encoder wired only into `negative` is negative without a title hint;
#   - Power Lora Loader (rgthree) rows are listed, disabled rows are not;
#   - SamplerCustom picks up sampler/steps from its helper nodes.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
command -v python3 >/dev/null || { echo "SKIP: python3 not installed"; exit 0; }

work="$(mktemp -d)" || exit 1
[ -n "$work" ] || exit 1
trap 'rm -rf "$work"' EXIT

PYTHONDONTWRITEBYTECODE=1 python3 - "$here/.." "$work" <<'PY'
import json
import pathlib
import struct
import sys

sys.path.insert(0, sys.argv[1])
import comfy_meta as m

work = pathlib.Path(sys.argv[2])
failed = 0


def check(name, got, want):
    global failed
    ok = got == want
    failed += not ok
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else f": {got!r}"))


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + b"\0\0\0\0"


png = work / "a.png"
png.write_bytes(
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", b"\0" * 13)
    + chunk(b"IDAT", b"xyz")
    + chunk(b"comf", b'prompt\0{"1": {}}')
    + chunk(b"comf", b'workflow\0{"nodes": []}')
    + chunk(b"comf", b"other\0{}")
    + chunk(b"IEND", b"")
)
check(
    "animated PNG comf chunks",
    m._read_png_comf(png),
    {"prompt": '{"1": {}}', "workflow": '{"nodes": []}'},
)


def attr(name, kind, data):
    return name + b"\0" + kind + b"\0" + struct.pack("<i", len(data)) + data


exr = work / "a.exr"
exr.write_bytes(
    b"\x76\x2f\x31\x01\x02\0\0\0"
    + attr(b"compression", b"compression", b"\x03")
    + attr(b"prompt", b"string", b'{"1": {}}')
    + b"\0pixels"
)
check("EXR string attributes", m.extract(exr), {"prompt": {"1": {}}})

enc = {"title": "CLIP Text Encode (Prompt)"}
s = m.summarize(
    {
        "6": {"class_type": "CLIPTextEncode", "inputs": {"text": "cat"}, "_meta": enc},
        "7": {"class_type": "CLIPTextEncode", "inputs": {"text": "ugly"}, "_meta": enc},
        "9": {
            "class_type": "ControlNetApplyAdvanced",
            "inputs": {"positive": ["6", 0], "negative": ["7", 0]},
        },
        "8": {
            "class_type": "Power Lora Loader (rgthree)",
            "inputs": {
                "lora_1": {"on": True, "lora": "x.safetensors", "strength": 0.5},
                "lora_2": {"on": False, "lora": "y.safetensors", "strength": 1},
            },
        },
        "3": {
            "class_type": "KSamplerAdvanced",
            "inputs": {
                "noise_seed": 0,
                "steps": 4,
                "start_at_step": 0,
                "positive": ["9", 0],
                "negative": ["9", 1],
            },
        },
    }
)
check("seed 0 is kept", (s.seed, s.samplers[0].start_step), (0, 0))
check("negative found by wiring", (s.positive, s.negative), (["cat"], ["ugly"]))
check(
    "enabled Power Lora rows only",
    [(x.name, x.model_strength) for x in s.loras],
    [("x.safetensors", 0.5)],
)

s = m.summarize(
    {
        "1": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "2": {"class_type": "KarrasScheduler", "inputs": {"steps": 12}},
        "3": {
            "class_type": "SamplerCustom",
            "inputs": {"noise_seed": 5, "cfg": 2.0, "sampler": ["1", 0], "sigmas": ["2", 0]},
        },
    }
)
check("SamplerCustom helpers", (s.sampler, s.steps, s.cfg, s.seed), ("euler", 12, 2.0, 5))

sys.exit(1 if failed else 0)
PY
echo "PASS: comfy-meta"
