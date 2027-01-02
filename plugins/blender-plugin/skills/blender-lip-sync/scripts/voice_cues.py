#!/usr/bin/env python3
"""Turn a voice recording into mouth cues, loudness and stress times (JSON).

voice_cues.py voice.ogg cues.json [--text "the spoken words"] [--language en]

Needs ffmpeg and Rhubarb Lip Sync (`--rhubarb`, $RHUBARB, or on PATH).
"""

import argparse
import array
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile

RATE = 16000
HOP = 0.01


def loudness(samples):
    """RMS per 10 ms over a 30 ms window, scaled so the clip's 95th percentile is 1."""
    hop, width = int(RATE * HOP), int(RATE * 0.03)
    levels = []
    for start in range(0, len(samples), hop):
        window = samples[max(start - width // 2, 0) : start + width // 2] or [0]
        levels.append(math.sqrt(sum(s * s for s in window) / len(window)))
    top = sorted(levels)[int(len(levels) * 0.95)] or 1
    return [round(min(level / top, 1.2), 3) for level in levels]


def smooth(values, radius):
    return [
        sum(values[max(i - radius, 0) : i + radius + 1])
        / len(values[max(i - radius, 0) : i + radius + 1])
        for i in range(len(values))
    ]


def stresses(levels, gap=0.35, floor=0.55):
    """Times of the strongest syllables, at least `gap` seconds apart."""
    soft = smooth(levels, 6)
    peaks = [
        i
        for i in range(1, len(soft) - 1)
        if soft[i] >= soft[i - 1]
        and soft[i] > soft[i + 1]
        and soft[i] > floor * max(soft)
    ]
    chosen = []
    for peak in sorted(peaks, key=lambda i: -soft[i]):
        if all(abs(peak - other) * HOP >= gap for other in chosen):
            chosen.append(peak)
    return [
        {"time": round(i * HOP, 2), "strength": round(soft[i] / max(soft), 2)}
        for i in sorted(chosen)
    ]


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("audio")
    parser.add_argument("output")
    parser.add_argument("--text", help="the spoken words; improves English recognition")
    parser.add_argument(
        "--language", default="en", help="anything but en uses the phonetic recognizer"
    )
    parser.add_argument(
        "--rhubarb", default=os.environ.get("RHUBARB") or shutil.which("rhubarb")
    )
    args = parser.parse_args()
    if not args.rhubarb:
        sys.exit(
            "rhubarb not found: pass --rhubarb or set RHUBARB (github.com/DanielSWolf/rhubarb-lip-sync)"
        )

    with tempfile.TemporaryDirectory() as folder:
        wav = os.path.join(folder, "voice.wav")
        raw = os.path.join(folder, "voice.raw")
        for target, extra in ((wav, []), (raw, ["-f", "s16le"])):
            subprocess.run(
                [
                    "ffmpeg",
                    "-v",
                    "error",
                    "-y",
                    "-i",
                    args.audio,
                    "-ac",
                    "1",
                    "-ar",
                    str(RATE),
                    *extra,
                    target,
                ],
                check=True,
            )
        command = [args.rhubarb, "-q", "-f", "json", "--extendedShapes", "GHX"]
        command += ["-r", "pocketSphinx" if args.language == "en" else "phonetic"]
        if args.text and args.language == "en":
            dialog = os.path.join(folder, "text.txt")
            with open(dialog, "w", encoding="utf-8") as file:
                file.write(args.text)
            command += ["-d", dialog]
        found = json.loads(
            subprocess.run(
                [*command, wav], check=True, capture_output=True, text=True
            ).stdout
        )
        samples = array.array("h")
        with open(raw, "rb") as file:
            samples.frombytes(file.read())

    levels = loudness(samples)
    result = {
        "audio": os.path.abspath(args.audio),
        "duration": found["metadata"]["duration"],
        "mouth": [
            {"start": c["start"], "end": c["end"], "shape": c["value"]}
            for c in found["mouthCues"]
        ],
        "hop": HOP,
        "loudness": levels,
        "stress": stresses(levels),
    }
    with open(args.output, "w", encoding="utf-8") as file:
        json.dump(result, file)
    shapes = "".join(c["shape"] for c in result["mouth"])
    print(
        f"DURATION={result['duration']}\nCUES={len(shapes)}\nSHAPES={shapes}\nSTRESS={[s['time'] for s in result['stress']]}"
    )


if __name__ == "__main__":
    main()
