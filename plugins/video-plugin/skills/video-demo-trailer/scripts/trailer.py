"""Cut a captioned trailer from recordings of an app, and check the file before it is shared.

    trailer.py assemble <storyboard.json> --dir <recordings> --out <out.mp4>
                        [--lang en] [--dry-run | --draft] [--crf 18] [--preset medium]
    trailer.py check <video> [--storyboard <storyboard.json>] [--seconds LO-HI] [--codec h264]
                     [--lufs -16] [--true-peak -1.5] [--share-max-mb N]

assemble reads the storyboard (schema: this skill's SKILL.md and references/storyboard.md) and, for
every recording it names, <dir>/<name>.mp4 (or .webm, .mov, .mkv) and the event log
<dir>/<name>.jsonl. Shots are cut relative to logged events, scaled and padded to the storyboard's
size, captioned, and joined with cards and pictures by crossfades or hard cuts. The recordings' own
sound, the cues and the voice are mixed and normalised with two-pass loudnorm. Output: H.264 + AAC,
BT.709, one chapter per part, and one file per language when the storyboard has several.
--draft renders fast and puts a slate or a warning where a file does not exist yet.

check fails on duration, a picture that ends before the sound, codec, loudness and true peak. Over the
size limit it writes a smaller
copy, <video>-share.mp4, at up to 720 lines. The storyboard supplies the targets; flags override it.

Cards come from video-timeline-bar's title-card.sh and captions from ImageMagick, both as images,
because many ffmpeg builds have no drawtext. Font: the storyboard's style.font, else $VIDEO_FONT
(default macOS Helvetica). Prints KEY=VALUE lines, STATUS=OK|WARN|ERROR and, when not OK, a REASON.
Exit 1 on ERROR, 2 on usage. Stdlib only (Python 3.9+); needs ffmpeg and ffprobe with libx264, and
ImageMagick (`magick`, or `convert` from version 6) for cards and captions.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

RATE = 48000
READ_CPS = 15  # reading speed for captions and cards, characters per second
SHARE_MARK = "smaller copy made by trailer.py check"  # the comment tag of a share copy
PICTURE_TOLERANCE = 0.5  # how far the sound may run past the last frame, seconds
LUFS_TOLERANCE = 1.0
PEAK_AIM = 0.4  # how far over the target the cut may leave the encoded peak, dB
AAC = "-c:a aac -b:a 192k".split()
PEAK_TOLERANCE = 0.5  # AAC encoding raises the peak loudnorm limited
VOICE_TAIL = (
    0.35  # how long a line without an end keeps its caption and the ducking, seconds
)
VOICE_TOLERANCE = 0.05  # how far a voice recording may run past its slot, seconds
CLICK = 0.004  # sound that starts or stops at a cut is ramped over this many seconds
VIDEO_SUFFIXES = (".mp4", ".webm", ".mov", ".mkv")
IMAGE_SUFFIXES = (".png", ".jpg", ".jpeg", ".webp")
# RGB pictures become BT.709, which players assume at HD sizes, and the output says so.
BT709 = "out_color_matrix=bt709:out_range=tv"
TAGS = "setparams=colorspace=bt709:color_primaries=bt709:color_trc=bt709:range=tv"
TITLE_CARD = (
    Path(__file__).resolve().parents[2] / "video-timeline-bar/scripts/title-card.sh"
)

LOUDNESS = {"lufs": -16, "true_peak": -1.5}
STYLE = {
    "text": "white",
    "panel": "#0a0c10b3",
    "position": "bottom",
    "size": 0.045,
    "margin": 0.07,
}
DEFAULTS = {
    "size": "1920x1080",
    "fps": 30,
    "fade": 0.4,
    "end_fade": 0.5,
    "min_hold_seconds": 2.0,
}
TOP_KEYS = {
    *DEFAULTS,
    *("loudness", "target_seconds", "share_max_mb", "languages", "style", "sources"),
    *("parts", "captions", "overlays", "voice", "cues", "project"),
}
PART_KEYS = {"id", "fade", "note", "staged"}
SHOT_KEYS = {"recording", "event", "nth", "from", "to", "caption", "db"} | PART_KEYS
CARD_KEYS = {"title", "subtitle", "detail", "accent", "background"}
PLACED = {"part", "at", "until", "until_part"}
# What each timed list accepts, and what it needs.
LISTS = {
    "captions": (PLACED | {"text", "position"}, ("at", "text")),
    "overlays": (PLACED | {"file"}, ("file", "at")),
    "voice": (
        PLACED | {"file", "text", "caption", "position", "db"},
        ("file", "at", "text"),
    ),
    "cues": (
        PLACED
        | {"file", "event", "nth", "every", "min_gap", "loop"}
        | {"hit", "skip", "db", "fade_in", "fade_out"},
        ("file",),
    ),
}
LOCAL_TEXT = {"caption", "text", "title", "subtitle", "detail"}
LOCAL_FILES = {"file", "image", "recording"}


class Fail(Exception):
    """An error for the user: printed as REASON, exit 1."""


def run(cmd, **kw):
    r = subprocess.run(
        [str(c) for c in cmd], stdin=subprocess.DEVNULL, capture_output=True, **kw
    )
    if r.returncode:
        err = (
            r.stderr if isinstance(r.stderr, str) else r.stderr.decode(errors="replace")
        )
        tail = " / ".join((err.strip() or "no message").splitlines()[-3:])
        raise Fail(f"{Path(cmd[0]).name} exited {r.returncode}: {tail}")
    return r


def ffmpeg(*args):
    run(["ffmpeg", "-v", "error", "-y", *args])


def imagemagick():
    """`magick`, or version 6's `convert`, which Linux distributions still ship."""
    return shutil.which("magick") or shutil.which("convert")


def need(*tools):
    for tool in tools:
        if not (imagemagick() if tool == "magick" else shutil.which(tool)):
            raise Fail(f"{tool} not found on PATH")


# ---------------------------------------------------------------- storyboard


def check_keys(what, got, allowed, required=()):
    if not isinstance(got, dict):
        raise Fail(f"{what}: expected an object, got {got!r}")
    unknown = sorted(set(got) - set(allowed))
    if unknown:
        raise Fail(
            f"{what}: unknown key {unknown[0]!r} (allowed: {', '.join(sorted(allowed))})"
        )
    for key in required:
        if key not in got:
            raise Fail(f"{what}: missing {key!r}")


NUMBERS = {
    *("from", "to", "seconds", "fade", "end_fade", "min_hold_seconds", "share_max_mb"),
    *("at", "until", "db", "hit", "skip", "fade_in", "fade_out", "min_gap"),
    *LOUDNESS,
}
WHOLE = {"fps", "nth"}
FLAGS = {"every", "loop"}
TEXT = {
    *(
        "recording",
        "event",
        "size",
        "id",
        "note",
        "staged",
        "image",
        "file",
        "part",
        "until_part",
    ),
    *("position", "sources"),
    *CARD_KEYS,
    *LOCAL_TEXT,
}
NOT_NEGATIVE = {"fade", "end_fade", "hit", "skip", "fade_in", "fade_out", "min_gap"}


def check_types(what, got):
    for key, value in got.items():
        if key in LOCAL_TEXT and isinstance(value, dict):
            for text in value.values():
                check_types(f"{what} {key}", {key: text})
            continue
        for keys, kind, name in (
            (NUMBERS, (int, float), "a number"),
            (WHOLE, int, "a whole number"),
            (TEXT, str, "text"),
        ):
            if key in keys and (isinstance(value, bool) or not isinstance(value, kind)):
                raise Fail(f"{what}: {key} must be {name}, got {value!r}")
        if key in FLAGS and not isinstance(value, bool):
            raise Fail(f"{what}: {key} must be true or false, got {value!r}")
        if isinstance(value, float) and not math.isfinite(value):
            raise Fail(f"{what}: {key} must be finite, got {value!r}")
        if key in NOT_NEGATIVE and value < 0:
            raise Fail(f"{what}: {key} must not be negative, got {value!r}")
        if key == "position" and value not in ("top", "bottom"):
            raise Fail(f"{what}: position must be top or bottom, got {value!r}")


def check_part(what, part):
    if isinstance(part, dict) and "card" in part:
        check_keys(what, part, {"card", "seconds"} | PART_KEYS, ("seconds",))
        check_keys(f"{what} card", part["card"], CARD_KEYS, ("title",))
        check_types(f"{what} card", part["card"])
    elif isinstance(part, dict) and "image" in part:
        check_keys(
            what, part, {"image", "seconds", "caption"} | PART_KEYS, ("seconds",)
        )
    else:
        check_keys(what, part, SHOT_KEYS, ("recording", "from", "to"))
    check_types(what, part)


def check_lists(data):
    """The timed lists, whose items name parts by id."""
    ids = Counter(p["id"] for p in data["parts"] if "id" in p)
    double = [name for name, n in ids.items() if n > 1]
    if double:
        raise Fail(f"storyboard: two parts have the id {double[0]!r}")
    for name, (allowed, required) in LISTS.items():
        items = data.get(name, [])
        if not isinstance(items, list):
            raise Fail(f"storyboard: {name!r} must be a list, got {items!r}")
        for i, item in enumerate(items, 1):
            what = f"{name} {i}"
            check_keys(what, item, allowed, required)
            if name == "voice" and "caption" in item:
                if item["caption"] is not False:
                    raise Fail(f"{what}: caption can only be false; its text is 'text'")
                item = {k: v for k, v in item.items() if k != "caption"}
            check_types(what, item)
            if name == "cues":
                if "at" not in item and "event" not in item:
                    raise Fail(f"{what}: needs 'at' or 'event'")
                extra = sorted({"every", "min_gap", "nth"} & set(item))
                if extra and "event" not in item:
                    raise Fail(f"{what}: {extra[0]!r} needs 'event'")
                if item.get("every") and "nth" in item:
                    raise Fail(f"{what}: 'every' and 'nth' exclude each other")
                if item.get("hit", item.get("skip", 0)) < item.get("skip", 0):
                    raise Fail(f"{what}: the hit is before the part that is played")
            if "until" in item and "until_part" in item:
                raise Fail(f"{what}: 'until' and 'until_part' exclude each other")
            if name == "captions" and not {"until", "until_part"} & set(item):
                raise Fail(f"{what}: needs 'until' or 'until_part'")
            if "until_part" in item and "event" in item:
                raise Fail(f"{what}: 'until_part' needs 'at', not 'event'")
            for key in ("part", "until_part"):
                if key in item and item[key] not in ids:
                    raise Fail(
                        f"{what}: no part has the id {item[key]!r} (ids: {', '.join(ids) or 'none'})"
                    )


def localised(node, lang, key=None):
    """The storyboard in one language: its texts as plain strings, {lang} in file names filled in."""
    if key in LOCAL_TEXT and isinstance(node, dict):
        if lang is None:
            raise Fail(
                f"storyboard: {key} has several languages, but 'languages' is missing"
            )
        if lang not in node:
            raise Fail(f"storyboard: {key} has no {lang!r} text: {node!r}")
        return node[lang]
    if key in LOCAL_FILES and isinstance(node, str) and lang:
        return node.replace("{lang}", lang)
    if isinstance(node, dict):
        return {
            k: v if k == "project" else localised(v, lang, k) for k, v in node.items()
        }
    if isinstance(node, list):
        return [localised(v, lang) for v in node]
    return node


def load_storyboard(path):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        raise Fail(f"storyboard {path}: {e}") from None
    check_keys("storyboard", data, TOP_KEYS, ("parts",))
    check_types("storyboard", data)
    if not isinstance(data["parts"], list) or not data["parts"]:
        raise Fail("storyboard: 'parts' must be a list with at least one part")
    for i, part in enumerate(data["parts"], 1):
        check_part(f"part {i}", part)
    check_lists(data)
    check_keys("loudness", data.get("loudness", {}), LOUDNESS)
    check_types("loudness", data.get("loudness", {}))
    style = data.get("style", {})
    check_keys("style", style, {*STYLE, "font"})
    check_types("style", {k: v for k, v in style.items() if k == "position"})
    for key in ("size", "margin"):
        share = style.get(key, STYLE[key])
        if isinstance(share, bool) or not isinstance(share, (int, float)):
            share = 0
        if not 0 < share < 1:
            raise Fail(
                f"style: {key} is a share of the frame, above 0 and below 1, got {style[key]!r}"
            )
    for key in ("font", "text", "panel"):
        if key in style and not isinstance(style[key], str):
            raise Fail(f"style: {key} must be text, got {style[key]!r}")
    target = data.get("target_seconds", [0, 0])
    if not (isinstance(target, list) and len(target) == 2):
        raise Fail(f"storyboard: target_seconds must be [low, high], got {target!r}")
    for value in target:
        check_types("target_seconds", {"seconds": value})
    languages = data.get("languages", [])
    if not isinstance(languages, list) or not all(
        isinstance(x, str) and re.fullmatch(r"[A-Za-z0-9-]+", x) for x in languages
    ):
        raise Fail(
            f"storyboard: languages must be a list such as ['en'], got {languages!r}"
        )
    for lang in languages or [None]:
        localised(data, lang)
    sb = {
        **DEFAULTS,
        **data,
        "languages": languages,
        "style": {**STYLE, **style},
        "loudness": {**LOUDNESS, **data.get("loudness", {})},
    }
    if sb["fps"] < 1:
        raise Fail(f"storyboard: fps must be at least 1, got {sb['fps']}")
    if not re.fullmatch(r"\d*[1-9]\d*x\d*[1-9]\d*", sb["size"]) or any(
        int(d) % 2 for d in sb["size"].split("x")
    ):
        raise Fail(f"storyboard: size must be WxH in even pixels, got {sb['size']!r}")
    return sb


def read_events(path):
    """(seconds, name) of every logged event, in time order. Lines without "event" are skipped."""
    if not path.is_file():
        raise Fail(f"event log not found: {path}")
    events = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        try:
            entry = json.loads(line)
            if "event" in entry:
                events.append((float(entry["t"]), str(entry["event"])))
        except (ValueError, KeyError, TypeError) as e:
            raise Fail(f"{path.name}:{n}: not an event line ({e!r})") from None
    return sorted(events)


def resolve_shot(shot, events, length):
    """Start and end of a shot in seconds of its recording."""
    rec, base, where = shot["recording"], 0.0, f"recording {shot['recording']}"
    if "event" in shot:
        name, nth = shot["event"], shot.get("nth", 1)
        times = [t for t, e in events if e == name]
        if not 1 <= nth <= len(times):
            logged = ", ".join(
                f"{e} x{k}" for e, k in Counter(e for _, e in events).items()
            )
            raise Fail(
                f"recording {rec}: no event {name} #{nth} (logged: {logged or 'none'})"
            )
        base = times[nth - 1]
        where += f", {name} #{nth} at {base:.2f} s"
    start, end = base + shot["from"], base + shot["to"]
    if not 0 <= start < end <= length + 0.05:
        raise Fail(f"{where}: shot {start:.2f}-{end:.2f} s is outside 0-{length:.2f} s")
    return start, end


def fade_frames(parts, default, fps):
    """The crossfade into each part in frames; 0 is a hard cut. The first part has one only when it
    asks for it, from black."""
    frames = []
    for i, part in enumerate(parts, 1):
        seconds = part.get("fade", default if i > 1 else 0)
        n = round(seconds * fps)
        if seconds and not n:
            raise Fail(f"part {i}: a fade is 0 or at least one frame ({1 / fps:.3f} s)")
        frames.append(n)
    return frames


def timeline(lengths, fades):
    """Start of each part and the total, all in frames; part i overlaps the one before by fades[i]."""
    starts, at = [], 0
    for i, (n, fade, after) in enumerate(zip(lengths, fades, [*fades[1:], 0]), 1):
        if n < 2:  # ffmpeg's concat drops a stream of one frame
            raise Fail(
                f"part {i} is {n} frame long, and the shortest a part can be is 2"
            )
        if n <= fade + after:
            raise Fail(
                f"part {i} is {n} frames, too short for its fades of {fade} and {after}"
            )
        at -= fade if i > 1 else 0
        starts.append(at)
        at += n
    return starts, at


def reading_issue(text, hold, minimum):
    wanted = max(minimum, len(text) / READ_CPS)
    if hold + 1e-6 >= wanted:
        return None
    return f"fully visible for {hold:.1f} s, needs {wanted:.1f} s for {len(text)} characters"


def part_text(part):
    card = part.get("card")
    if card:
        return " ".join(card[k] for k in ("title", "subtitle", "detail") if card.get(k))
    return part.get("caption", "")


def chapter_title(part):
    if "card" in part:
        return part["card"]["title"]
    return (
        part.get("caption")
        or part.get("event")
        or part.get("id")
        or part.get("recording")
        or Path(part["image"]).stem
    )


# ---------------------------------------------------------------- captions, voice and cues


def sound_length(path, what):
    """Seconds of a sound file."""
    fields = "stream=codec_type:format=duration"
    cmd = f"ffprobe -v error -select_streams a -show_entries {fields} -of json".split()
    data = json.loads(run([*cmd, path], text=True).stdout)
    if not data.get("streams"):
        raise Fail(f"{what}: no sound in {path}")
    return float(data["format"]["duration"])


def set_ends(sb, origins, ends, total, base):
    """Give the timed items their `until`: from `until_part`, and for a voice line without one from the
    length of its file, or of its text while there is no file. It stays within the line's part."""
    for name in LISTS:
        for i, item in enumerate(sb.get(name, []), 1):
            origin = origins[item["part"]] if "part" in item else 0.0
            if "until_part" in item:
                item["until"] = ends[item.pop("until_part")] - origin
            elif name == "voice" and "until" not in item:
                path = base / item["file"]
                known = path.is_file()
                length = (
                    sound_length(path, f"voice {i}")
                    if known
                    else len(item["text"]) / READ_CPS
                )
                last = ends[item["part"]] if "part" in item else total
                item["until"] = min(item["at"] + length + VOICE_TAIL, last - origin)


def place(item, what, origins, total, until=None):
    """Film time from and to of a caption, overlay or voice line, in seconds. Its own times count from the
    start of its part, or of the film."""
    base = origins[item["part"]] if "part" in item else 0.0
    start = base + item["at"]
    end = (
        base + item["until"] if "until" in item else (total if until is None else until)
    )
    if not -1e-6 <= start < end <= total + 0.05:
        raise Fail(
            f"{what}: {start:.2f}-{end:.2f} s of the film is outside 0-{total:.2f} s"
        )
    return max(start, 0.0), min(end, total)


def overlaps(spans):
    """Pairs of (start, end, position, text) that are on screen at the same place and time."""
    spans = sorted(spans)
    return [
        (a[3], b[3])
        for i, a in enumerate(spans)
        for b in spans[i + 1 :]
        if b[0] < a[1] - 1e-6 and a[2] == b[2]
    ]


def event_times(cue, what, parts, spans, starts, logs):
    """Film times at which a cue's event is on screen, in order; `starts` in seconds."""
    name = cue["event"]
    times = []
    for part, (a, b), start in zip(parts, spans, starts):
        if part.get("recording") in logs and cue.get("part") in (None, part.get("id")):
            times += [
                start + t - a
                for t, e in logs[part["recording"]]
                if e == name and a <= t < b
            ]
    times.sort()
    if cue.get("every"):
        kept = []
        for t in times:
            if not kept or t - kept[-1] >= cue.get("min_gap", 0) - 1e-6:
                kept.append(t)
        return kept
    nth = cue.get("nth", 1)
    if not 1 <= nth <= len(times):
        raise Fail(
            f"{what}: event {name} #{nth} is not in the cut (it is there {len(times)} times)"
        )
    return [times[nth - 1]]


def sound_span(cue, what, origin, seconds, total):
    """Where one sound starts in the film, where in its file, and for how long. `hit` is the moment
    in the file that lands on the cue's time. `seconds` is the file's length."""
    at, skip = origin + cue.get("at", 0), cue.get("skip", 0)
    start = at - (cue.get("hit", skip) - skip)
    if start < 0:  # The file begins before the film: play it from inside.
        start, skip = 0.0, skip - start
    end = min(origin + cue["until"], total) if "until" in cue else total
    length = end - start if cue.get("loop") else min(end - start, seconds - skip)
    if not 0 <= at <= total or length <= 0:
        raise Fail(f"{what}: nothing of {cue['file']} would be heard at {at:.2f} s")
    return start, skip, length


def unlisted(files, sources):
    """Files whose name or folder does not appear in the text that records where they came from."""
    return [
        f
        for f in dict.fromkeys(files)
        if not re.search(rf"(?<![\w.-]){re.escape(Path(f).name)}(?![\w-])", sources)
        and not any(
            re.search(rf"(?<![\w./-]){re.escape(d.as_posix())}/(?![\w.{{-])", sources)
            for d in Path(f).parents
            if d.name
        )
    ]


# ---------------------------------------------------------------- media


def probe(video):
    fields = "stream=codec_type,codec_name,pix_fmt,duration,height,color_space:format=duration"
    r = run(
        ["ffprobe", *f"-v error -show_entries {fields} -of json".split(), video],
        text=True,
    )
    data = json.loads(r.stdout)

    def first(kind):
        return next((s for s in data["streams"] if s["codec_type"] == kind), None)

    picture = first("video")
    if not picture:
        raise Fail(f"no video stream in {video}")
    whole = data["format"].get("duration")
    if whole is None:
        raise Fail(f"{video} has no duration; remux it (ffmpeg -i in -c copy out)")
    return {
        "video": picture,
        "audio": first("audio"),
        "seconds": float(whole),
        # WebM and Matroska carry a duration for the file only.
        "picture_seconds": float(picture.get("duration", whole)),
    }


def color_in(picture):
    """scale's option for a recording that doesn't name its colour matrix. ffmpeg takes such a file as
    BT.601; screen recorders write HD as BT.709."""
    named = picture.get("color_space", "unknown") != "unknown"
    return "" if named or picture["height"] < 720 else ":in_color_matrix=bt709"


def overlay_input(path):
    """ffmpeg's arguments for an overlay. Its own VP8 and VP9 decoders drop the transparency of a WebM."""
    if path.suffix.lower() in IMAGE_SUFFIXES:
        return ["-i", path]
    r = run(
        [
            "ffprobe",
            *"-v error -select_streams v:0 -show_streams -of json".split(),
            path,
        ],
        text=True,
    )
    stream = next(iter(json.loads(r.stdout)["streams"]), {})
    tags = {k.lower(): v for k, v in stream.get("tags", {}).items()}
    decoder = {"vp8": "libvpx", "vp9": "libvpx-vp9"}.get(stream.get("codec_name"))
    clear = decoder and tags.get("alpha_mode") == "1"
    return [*(("-c:v", decoder) if clear else ()), "-i", path]


def picture_end(video):
    """When the last frame ends, from its packets: the file's duration may be the sound's."""
    r = run(
        [
            "ffprobe",
            *"-v error -select_streams v:0 -show_entries packet=pts_time,duration_time".split(),
            *("-of", "json", video),
        ],
        text=True,
    )
    return max(
        (
            float(p["pts_time"]) + float(p.get("duration_time", 0))
            for p in json.loads(r.stdout)["packets"]
            if "pts_time" in p
        ),
        default=0.0,
    )


def need_picture(video, seconds, tolerance):
    end = picture_end(video)
    if abs(end - seconds) > tolerance:
        raise Fail(f"the rendered picture is {end:.2f} s, expected {seconds:.2f} s")


def find_recording(folder, name):
    found = [p for p in (folder / f"{name}{s}" for s in VIDEO_SUFFIXES) if p.is_file()]
    if len(found) != 1:
        got = ", ".join(p.name for p in found) or "none"
        raise Fail(
            f"recording {name}: expected one {name}.mp4/.webm/.mov/.mkv in {folder}, found {got}"
        )
    return found[0]


def loudness(path, lufs, peak):
    """loudnorm's first-pass measurement of a file."""
    measure = f"-af loudnorm=I={lufs}:TP={peak}:LRA=11:print_format=json -f null -"
    r = run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-map", "0:a:0"]
        + measure.split(),
        text=True,
    )
    return json.loads(r.stderr[r.stderr.rindex("{") : r.stderr.rindex("}") + 1])


def magick_text(text):
    """Text that ImageMagick draws as written: no % or \\ escapes, no @file."""
    text = text.replace("\\", "\\\\").replace("%", "%%")
    return f"\\{text}" if text.startswith("@") else text


def draw_card(card, size, out, font=None):
    cmd = ["bash", TITLE_CARD, out, "--size", size]
    for key, value in card.items():
        cmd += [
            f"--{key}",
            value if key in ("accent", "background") else magick_text(value),
        ]
    env = {**os.environ, **({"VIDEO_FONT": str(font)} if font else {})}
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, env=env)
    if r.returncode:
        raise Fail(f"title-card.sh: {(r.stdout + r.stderr).strip().splitlines()[-1]}")


def font_args(font):
    font = font or os.environ.get("VIDEO_FONT", "/System/Library/Fonts/Helvetica.ttc")
    return ["-font", font] if Path(font).is_file() else []


def draw_caption(text, width, height, out, style=STYLE, font=None):
    """Text on a translucent panel, wrapped at 80% of the frame width."""
    points = round(min(width, height) * style["size"])
    panel = style["panel"]
    run(
        [imagemagick(), "-background", panel, "-fill", style["text"]]
        + font_args(font)
        + f"-pointsize {points} -size {round(width * 0.8)}x -gravity center".split()
        + [f"caption:{magick_text(text)}", "-trim", "+repage"]
        + ["-bordercolor", panel, "-compose", "Copy"]
        + ["-border", f"{points // 2}x{points // 3}", out]
    )


def draw_slate(part, width, height, out, font=None):
    """What a draft shows in place of a recording or picture that does not exist yet."""
    name = part.get("id") or part.get("recording") or part["image"]
    text = f"[{name}]\n\n{part.get('note', 'not recorded yet')}"
    points = round(min(width, height) * 0.05)
    run(
        [imagemagick(), "-background", "#3a3f4b", "-fill", "#e6e9ef"]
        + font_args(font)
        + f"-pointsize {points} -size {round(width * 0.8)}x -gravity center".split()
        + [f"caption:{magick_text(text)}", "-extent", f"{width}x{height}", out]
    )


# ---------------------------------------------------------------- assemble


def shown(start, end, fps):
    """An overlay's `enable`: on from the frame at `start` up to the frame before `end`."""
    half = 0.5 / fps
    return f"enable='gte(t,{start - half:.4f})*lt(t,{end - half:.4f})'"


def video_graph(film, captions, overlays, timed):
    """The filter graph for the picture. Inputs: one per part, then `captions` (one image for each
    captioned part), `overlays` ((start, end, is it a still) of each file) and `timed` ((start, end,
    position) of each caption image)."""
    sb, fps = film["sb"], film["sb"]["fps"]
    w, h = sb["size"].split("x")
    fades, starts, total = film["fades"], film["starts"], film["total"]
    edge = sb["style"]["margin"]
    margin = {"bottom": f"H-h-H*{edge}", "top": f"H*{edge}"}
    fit = f"scale={w}:{h}:force_original_aspect_ratio=decrease:flags=lanczos:{BT709}"
    drawn = f"format=rgba,scale=iw:ih:{BT709},format=yuva420p"
    n_in = len(film["parts"])
    chains = []
    for i, (part, (a, _), n) in enumerate(
        zip(film["parts"], film["spans"], film["frames"])
    ):
        # A screen capture may write no frame while nothing moves. fps and tpad repeat the last
        # one from 0 s on, and the shot is cut after that: seeking to its start would drop the
        # frame on screen at that moment.
        first = round(a * fps)
        media = film["media"].get(part.get("recording"))
        fitted = f"{fit}{color_in(media['video']) if media else ''},pad={w}:{h}:(ow-iw)/2:(oh-ih)/2,setsar=1,format=yuv420p"
        chain = (
            f"[{i}:v]fps={fps}:start_time=0,tpad=stop=-1:stop_mode=clone,"
            f"trim=start_frame={first}:end_frame={first + n},setpts=PTS-STARTPTS,{fitted}"
        )
        if not media:
            # Fitted first, from plain RGB: with a palette image, or after another filter, ffmpeg
            # converts to YUV on its own, as BT.601.
            chain = (
                f"[{i}:v]format=rgb24,{fitted},fps={fps}:start_time=0,tpad=stop=-1:stop_mode=clone,"
                f"trim=end_frame={n},setpts=PTS-STARTPTS"
            )
        if i in captions:
            place_at = margin[sb["style"]["position"]]
            chains.append(f"[{n_in}:v]{drawn}[t{i}]")
            chain += f"[s{i}];[s{i}][t{i}]overlay=(W-w)/2:{place_at},format=yuv420p"
            n_in += 1
        chains.append(f"{chain}[v{i}]")

    # Parts joined by hard cuts become one stream; the streams are then crossfaded.
    runs = []
    for i, fade in enumerate(fades):
        if i and not fade:
            runs[-1].append(i)
        else:
            runs.append([i])
    prev = ""
    for k, members in enumerate(runs):
        links = "".join(f"[v{i}]" for i in members)
        join = f"concat=n={len(members)}:v=1:a=0," if len(members) > 1 else ""
        chains.append(f"{links}{join}fps={fps},settb=1/{fps}[r{k}]")
        if k:
            i = members[0]
            chains.append(
                f"[{prev}][r{k}]xfade=transition=fade:duration={fades[i] / fps:.6f}"
                f":offset={starts[i] / fps:.6f}[x{k}]"
            )
        prev = f"x{k}" if k else "r0"

    for k, (start, end, still) in enumerate(overlays):
        timing = "" if still else f"fps={fps},setpts=PTS-STARTPTS+{start:.4f}/TB,"
        chains.append(
            f"[{n_in}:v]{timing}format=rgba,{fit},"
            f"pad={w}:{h}:(ow-iw)/2:(oh-ih)/2:color=black@0,format=yuva420p[p{k}]"
        )
        ends = "repeat" if still else "pass"
        chains.append(
            f"[{prev}][p{k}]overlay=eof_action={ends}:{shown(start, end, fps)}[q{k}]"
        )
        prev = f"q{k}"
        n_in += 1
    for k, (start, end, position) in enumerate(timed):
        chains.append(f"[{n_in}:v]{drawn}[c{k}]")
        chains.append(
            f"[{prev}][c{k}]overlay=(W-w)/2:{margin[position]}:{shown(start, end, fps)}[z{k}]"
        )
        prev = f"z{k}"
        n_in += 1

    last = []
    if fades[0]:
        last.append(f"fade=t=in:st=0:d={fades[0] / fps:.4f}")
    if sb["end_fade"]:
        last.append(
            f"fade=t=out:st={total / fps - sb['end_fade']:.4f}:d={sb['end_fade']}"
        )
    chains.append(f"[{prev}]{','.join([*last, 'format=yuv420p', TAGS])}[out]")
    return ";".join(chains)


def sound_chain(label, sounds, first_input, out):
    """Every sound of one group at its place in the film, summed onto the stream `label`."""
    chains, links = [], f"[{label}]"
    by_input = {}
    for s in sounds:
        by_input.setdefault(s["input"], []).append(s)
    k = 0
    for number, uses in by_input.items():
        source = f"[{first_input + number}:a:0]aresample={RATE},aformat=sample_fmts=fltp:channel_layouts=stereo"
        names = [f"{out}{k + j}" for j in range(len(uses))]
        chains.append(
            f"{source},asplit={len(uses)}" + "".join(f"[{name}s]" for name in names)
        )
        for name, s in zip(names, uses):
            fade_out = min(s["fade_out"], s["length"])
            chains.append(
                f"[{name}s]atrim=start={s['skip']:.4f}:duration={s['length']:.4f},asetpts=PTS-STARTPTS,"
                f"volume={s['db']}dB,afade=t=in:d={s['fade_in']},"
                f"afade=t=out:st={s['length'] - fade_out:.4f}:d={fade_out},"
                f"adelay={round(s['start'] * RATE)}S:all=1[{name}]"
            )
            links += f"[{name}]"
        k += len(uses)
    chains.append(f"{links}amix=inputs={k + 1}:normalize=0:duration=first[{out}]")
    return chains


def audio_graph(film, has_audio, cues=(), voice=()):
    """The filter graph for the sound. Inputs: one per part, then the files of the cues and the voice;
    each sound's `input` counts from the first of those."""
    parts, fps, total = film["parts"], film["sb"]["fps"], film["total"]
    fades, end_fade = film["fades"], film["sb"]["end_fade"]
    chains = []
    for i, (part, (a, _), n) in enumerate(zip(parts, film["spans"], film["frames"])):
        first, samples = round(a * RATE), round(n * RATE / fps)
        if not has_audio.get(part.get("recording")):
            chains.append(
                f"anullsrc=r={RATE}:cl=stereo,atrim=end_sample={samples},"
                f"aformat=sample_fmts=fltp:channel_layouts=stereo[a{i}]"
            )
            continue
        # A hard cut inside a sound would click.
        ramps = ""
        if i and not fades[i]:
            ramps += f",afade=t=in:d={CLICK}"
        if i + 1 < len(parts) and not fades[i + 1]:
            ramps += f",afade=t=out:st={n / fps - CLICK:.4f}:d={CLICK}"
        chains.append(
            f"[{i}:a:0]aresample={RATE}:async=1:first_pts=0,"
            f"aformat=sample_fmts=fltp:channel_layouts=stereo,apad,"
            f"atrim=start_sample={first}:end_sample={first + samples},asetpts=PTS-STARTPTS,"
            f"volume={part.get('db', 0)}dB{ramps}[a{i}]"
        )
    prev = "a0"
    for i in range(1, len(parts)):
        how = "concat=n=2:v=0:a=1"
        if fades[i]:
            how = f"acrossfade=ns={round(fades[i] * RATE / fps)}:c1=qsin:c2=qsin"
        chains.append(f"[{prev}][a{i}]{how}[y{i}]")
        prev = f"y{i}"
    if cues:
        chains += sound_chain(prev, cues, len(parts), "bed")
        prev = "bed"
    if voice:
        # Everything else makes room for the voice.
        chains.append(
            f"anullsrc=r={RATE}:cl=stereo,atrim=duration={total / fps:.4f}[quiet]"
        )
        chains += sound_chain("quiet", voice, len(parts), "say")
        chains.append("[say]asplit[said][key]")
        chains.append(
            f"[{prev}][key]sidechaincompress=threshold=0.03:ratio=4:attack=30:release=300[ducked]"
        )
        chains.append("[ducked][said]amix=inputs=2:normalize=0:duration=first[mixed]")
        prev = "mixed"
    last = ["anull"]
    if fades[0]:
        last.append(f"afade=t=in:d={fades[0] / fps:.4f}")
    if end_fade:
        last.append(f"afade=t=out:st={total / fps - end_fade:.4f}:d={end_fade}")
    chains.append(f"[{prev}]{','.join(last)}[out]")
    return ";".join(chains)


def normalised_audio(inputs, graph, target, work):
    """The mix as a WAV at the target loudness, or as it is when it is silent."""
    lufs, peak = target["lufs"], target["true_peak"]
    raw, out = work / "raw.wav", work / "mix.wav"
    pcm = "-c:a pcm_f32le".split()
    ffmpeg(*inputs, "-filter_complex", graph, "-map", "[out]", *pcm, raw)
    m = loudness(raw, lufs, peak)
    if m["input_i"] == "-inf":
        return raw
    fields = {"I": "i", "TP": "tp", "LRA": "lra", "thresh": "thresh"}
    measured = ":".join(f"measured_{k}={m[f'input_{v}']}" for k, v in fields.items())
    second_pass = (
        f"loudnorm=I={lufs}:TP={peak}:LRA=11:{measured}"
        f":offset={m['target_offset']}:linear=true"
    )
    ffmpeg("-i", raw, "-af", second_pass, "-ar", RATE, *pcm, out)
    # AAC can raise the peak, most of all where a loud sound starts at once. Turn the mix down by what
    # is too much, as far as the loudness allows; `check` reports the rest.
    trial, quieter = work / "trial.m4a", work / "quieter.wav"
    ffmpeg("-i", out, *AAC, trial)
    m = loudness(trial, lufs, peak)
    over = float(m["input_tp"]) - peak
    room = float(m["input_i"]) - (lufs - LUFS_TOLERANCE) - 0.2
    if over <= PEAK_AIM or room <= 0:
        return out
    down = min(over - PEAK_AIM / 2, room)
    print(
        f"TURNED_DOWN={down:.2f} dB, because encoding left the peak {over:.2f} dB too high"
    )
    ffmpeg("-i", out, "-af", f"volume=-{down:.2f}dB", *pcm, quieter)
    return quieter


def chapters(parts, starts, total, fps):
    lines = [";FFMETADATA1"]
    for part, a, b in zip(parts, starts, [*starts[1:], total]):
        title = "".join(f"\\{c}" if c in "=;#\\\n" else c for c in chapter_title(part))
        lines += ["[CHAPTER]", "TIMEBASE=1/1000", f"START={round(a / fps * 1000)}"]
        lines += [f"END={round(b / fps * 1000)}", f"title={title}"]
    return "\n".join(lines) + "\n"


def find_media(sb, args):
    """The recordings' files, lengths and event logs. In a draft a missing recording is left out."""
    media, logs, issues = {}, {}, []
    parts = sb["parts"]
    anchored = {p["recording"] for p in parts if "event" in p}
    listening = any("event" in c for c in sb.get("cues", []))
    for name in dict.fromkeys(p["recording"] for p in parts if "recording" in p):
        if args.draft and not any(
            (args.dir / f"{name}{s}").is_file() for s in VIDEO_SUFFIXES
        ):
            issues.append(("not_recorded", f"recording {name} does not exist yet"))
            continue
        path = find_recording(args.dir, name)
        media[name] = {"path": path, **probe(path)}
        log = args.dir / f"{name}.jsonl"
        if name in anchored or (listening and log.is_file()):
            logs[name] = read_events(log)
    return media, logs, issues


def plan_film(sb, media, logs):
    """Every part's span in its source, and its place in the film in frames."""
    parts, fps = sb["parts"], sb["fps"]
    spans = []
    for part in parts:
        if "recording" not in part:
            spans.append((0.0, part["seconds"]))
        elif part["recording"] in media:
            rec = part["recording"]
            length = media[rec]["picture_seconds"]
            spans.append(resolve_shot(part, logs.get(rec, []), length))
        elif part["to"] > part["from"]:
            spans.append((0.0, part["to"] - part["from"]))
        else:
            raise Fail(f"recording {part['recording']}: 'to' is not after 'from'")
    frames = [round((b - a) * fps) for a, b in spans]
    fades = fade_frames(parts, sb["fade"], fps)
    starts, total = timeline(frames, fades)
    if sb["end_fade"] * fps >= frames[-1]:
        raise Fail(f"the last part is shorter than end_fade ({sb['end_fade']} s)")
    return {
        "sb": sb,
        "media": media,
        "parts": parts,
        "spans": spans,
        "frames": frames,
        "fades": fades,
        "starts": starts,
        "total": total,
    }


def plan_texts(film, origins, seconds):
    """Overlays, and the captions with times of their own, those of the voice included."""
    sb, issues = film["sb"], []
    overlays, timed = [], []
    for i, item in enumerate(sb.get("overlays", []), 1):
        start, end = place(item, f"overlays {i}", origins, seconds)
        still = Path(item["file"]).suffix.lower() in IMAGE_SUFFIXES
        overlays.append((start, end, still, item["file"]))
    for name in ("captions", "voice"):
        for i, item in enumerate(sb.get(name, []), 1):
            if item.get("caption") is False:
                continue
            start, end = place(item, f"{name} {i}", origins, seconds)
            position = item.get("position", sb["style"]["position"])
            timed.append((start, end, position, item["text"]))
            issue = reading_issue(item["text"], end - start, 0.8)
            if issue:
                issues.append(
                    ("reading_time", f"{name} {i} ({item['text']}) is {issue}")
                )
    # Captions of neighbouring parts share their crossfade, so those count from its middle.
    spans, position = list(timed), sb["style"]["position"]
    after = [*film["fades"][1:], 0]
    for part, start, n, a, b in zip(
        film["parts"], film["starts"], film["frames"], film["fades"], after
    ):
        if part.get("caption"):
            first, last = start + a / 2, start + n - b / 2
            spans.append(
                (first / sb["fps"], last / sb["fps"], position, part["caption"])
            )
    for one, other in overlaps(spans):
        issues.append(("caption_overlap", f"on screen together: {one!r} and {other!r}"))
    return overlays, sorted(timed), issues


def plan_sounds(film, origins, seconds, logs, base, draft):
    """The cues and voice lines as sounds with a place in the film, and their files."""
    sb, issues, files = film["sb"], [], []
    lengths = {}

    def source(item, what):
        """The number of the sound's input and its length; None for a file a draft can miss."""
        path = base / item["file"]
        if not path.is_file():
            if not draft:
                raise Fail(f"{what}: file not found: {path}")
            issues.append(
                ("not_recorded", f"{what}: {item['file']} does not exist yet")
            )
            return None
        key = (path, bool(item.get("loop")))
        if key not in files:
            files.append(key)
            lengths[key] = sound_length(path, what)
        return files.index(key), lengths[key]

    def sound(item, number, start, skip, length):
        return {
            "input": number,
            "start": start,
            "skip": skip,
            "length": length,
            "db": item.get("db", 0),
            "fade_in": item.get("fade_in", CLICK),
            "fade_out": item.get("fade_out", CLICK if "until" in item else 0) or CLICK,
        }

    cues, voice = [], []
    starts = [s / sb["fps"] for s in film["starts"]]
    logged = {e for events in logs.values() for _, e in events}
    for i, cue in enumerate(sb.get("cues", []), 1):
        what = f"cues {i}"
        found = source(cue, what)
        if "event" not in cue:
            times = [origins[cue["part"]] if "part" in cue else 0.0]
        elif cue["event"] not in logged and (cue.get("every") or draft):
            issues.append(("unused_cue", f"{what}: no recording logged {cue['event']}"))
            continue
        else:
            try:
                times = event_times(
                    cue, what, film["parts"], film["spans"], starts, logs
                )
            except Fail as e:
                if not draft:
                    raise
                issues.append(("unused_cue", str(e)))
                continue
        heard = []
        for t in times if found else ():
            try:
                span = sound_span(cue, what, t, found[1], seconds)
            except Fail:
                if not cue.get("every"):
                    raise
                continue  # one of many, moved over an end of the film
            heard.append(t)
            cues.append(sound(cue, found[0], *span))
        if found:
            times = heard
            if not heard:
                issues.append(("unused_cue", f"{what}: {cue['file']} is never heard"))
        at = ",".join(f"{t + cue.get('at', 0):.2f}" for t in times)
        print(f"CUE={i} file={cue['file']} at={at}")
    for i, line in enumerate(sb.get("voice", []), 1):
        what = f"voice {i}"
        start, end = place(line, what, origins, seconds)
        found = source(line, what)
        length = found[1] if found else len(line["text"]) / READ_CPS
        late = start + length - end
        print(f"VOICE={i} file={line['file']} at={start:.2f} spare={-late:.2f}")
        if late > VOICE_TOLERANCE:
            message = f"{what} ({line['text']}) ends {late:.2f} s after its slot"
            if found and not draft:
                raise Fail(message)
            issues.append(
                ("voice_overrun", message + ("" if found else ", at an estimate"))
            )
        if found:
            voice.append(
                sound(line, found[0], start, 0.0, min(length, seconds - start))
            )
    return cues, voice, files, issues


def check_sources(sb, base):
    """Files of the cut that the project's record of sources does not mention."""
    if "sources" not in sb:
        return []
    path = base / sb["sources"]
    if not path.is_file():
        raise Fail(f"sources: file not found: {path}")
    files = [p["image"] for p in sb["parts"] if "image" in p]
    files += [
        x["file"] for name in ("overlays", "voice", "cues") for x in sb.get(name, [])
    ]
    return [
        ("unlisted_source", f"{f} is not in {sb['sources']}")
        for f in unlisted(files, path.read_text(encoding="utf-8"))
    ]


def assemble(args):
    board = load_storyboard(args.storyboard)
    languages = board["languages"] or [None]
    if args.lang:
        if args.lang not in languages:
            raise Fail(
                f"--lang {args.lang}: the storyboard has {board['languages'] or 'no languages'}"
            )
        languages = [args.lang]
    issues = []
    for lang in languages:
        out = args.out
        if lang:
            print(f"LANG={lang}")
            out = out.with_name(f"{out.stem}-{lang}{out.suffix}")
        found = assemble_one(localised(board, lang), args, out)
        issues += [(kind, f"{lang}: {msg}" if lang else msg) for kind, msg in found]
    return issues


def assemble_one(sb, args, out):
    parts, fps, base = sb["parts"], sb["fps"], args.storyboard.resolve().parent
    texts = [part_text(p) for p in parts] + sb.get("captions", []) + sb.get("voice", [])
    need("ffprobe", *([] if args.dry_run else ["ffmpeg"] + ["magick"] * any(texts)))

    media, logs, issues = find_media(sb, args)
    listed = [x["file"] for name in LISTS for x in sb.get(name, []) if "file" in x]
    listed += [p["image"] for p in parts if "image" in p]
    listed += [sb[k] for k in ("sources",) if k in sb]
    used = [args.storyboard, *(m["path"] for m in media.values())]
    for name in dict.fromkeys(p["recording"] for p in parts if "recording" in p):
        log = args.dir / f"{name}.jsonl"
        if out.exists() and log.exists() and out.samefile(log):
            raise Fail(f"--out would replace the event log {log}")
    for path in used + [base / name for name in listed]:
        if out.exists() and path.exists() and out.samefile(path):
            raise Fail(f"--out would replace {path}, which the film is made from")
    font = None
    if "font" in sb["style"]:
        font = base / sb["style"]["font"]
        if not font.is_file():
            raise Fail(f"style: font not found: {font}")

    film = plan_film(sb, media, logs)
    spans, frames, fades = film["spans"], film["frames"], film["fades"]
    starts, total = film["starts"], film["total"]
    seconds = total / fps
    for i, (part, (a, b)) in enumerate(zip(parts, spans)):
        after = fades[i + 1] / fps if i + 1 < len(parts) else sb["end_fade"]
        hold = frames[i] / fps - fades[i] / fps - after
        text = part_text(part)
        issue = text and reading_issue(text, hold, sb["min_hold_seconds"])
        if issue:
            issues.append(
                ("reading_time", f"part {i + 1} ({chapter_title(part)}) is {issue}")
            )
        source = "card" if "card" in part else part.get("recording") or part["image"]
        print(
            f"PART={i + 1} source={source} start={starts[i] / fps:.2f} from={a:.2f} to={b:.2f}"
            f" text={part_text(part)}"
        )
        if part.get("staged"):
            print(f"STAGED={i + 1} {part.get('id', source)}: {part['staged']}")
    print(
        "CUTS="
        + ",".join(f"{(s + f / 2) / fps:.2f}" for s, f in zip(starts[1:], fades[1:]))
    )
    print(f"SECONDS={seconds:.2f}")
    if "target_seconds" in sb:
        lo, hi = sb["target_seconds"]
        if not lo <= seconds <= hi:
            message = f"the trailer would be {seconds:.2f} s, outside {lo}-{hi} s"
            if not args.draft:
                raise Fail(message)
            issues.append(("duration", message))

    origins = {p["id"]: s / fps for p, s in zip(parts, starts) if "id" in p}
    ends = {
        p["id"]: (s + n) / fps for p, s, n in zip(parts, starts, frames) if "id" in p
    }
    set_ends(sb, origins, ends, seconds, base)
    overlays, timed, found = plan_texts(film, origins, seconds)
    issues += found
    cues, voice, sound_files, found = plan_sounds(
        film, origins, seconds, logs, base, args.draft
    )
    issues += found
    if not args.draft:
        issues += check_sources(sb, base)
    pictures = [p["image"] for p in parts if "image" in p] + [o[3] for o in overlays]
    for name in dict.fromkeys(pictures):
        if not (base / name).is_file():
            if not args.draft:
                raise Fail(f"picture not found: {base / name}")
            issues.append(("not_recorded", f"{name} does not exist yet"))
    overlays = [o for o in overlays if (base / o[3]).is_file()]
    if args.dry_run:
        return issues

    out.parent.mkdir(parents=True, exist_ok=True)
    size = tuple(map(int, sb["size"].split("x")))
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        inputs, captions, extras = [], {}, []
        for i, (part, (_, b)) in enumerate(zip(parts, spans)):
            still = work / f"part{i}.png"
            if part.get("recording") in media:
                inputs += ["-i", media[part["recording"]]["path"]]
            else:
                if "card" in part:
                    draw_card(part["card"], sb["size"], still, font)
                elif "image" in part and (base / part["image"]).is_file():
                    still = base / part["image"]
                else:
                    draw_slate(part, *size, still, font)
                inputs += [*f"-loop 1 -framerate {fps} -t {b} -i".split(), still]
            if part.get("caption"):
                captions[i] = work / f"caption{i}.png"
                draw_caption(part["caption"], *size, captions[i], sb["style"], font)
        for *_, name in overlays:
            extras += overlay_input(base / name)
        for k, (*_, text) in enumerate(timed):
            image = work / f"timed{k}.png"
            draw_caption(text, *size, image, sb["style"], font)
            extras += ["-i", image]

        has_audio = {name: bool(m["audio"]) for name, m in media.items()}
        sources = [*inputs, *(x for c in captions.values() for x in ("-i", c)), *extras]
        extra = sources.count("-i")
        maps = ["-map", "[out]"]
        if any(has_audio.values()) or cues or voice:
            sounds = list(inputs)
            for path, loop in sound_files:
                sounds += [*("-stream_loop", "-1") * loop, "-i", path]
            graph = audio_graph(film, has_audio, cues, voice)
            sources += ["-i", normalised_audio(sounds, graph, sb["loudness"], work)]
            maps += ["-map", f"{extra}:a", *AAC]
            extra += 1
        meta = work / "chapters.txt"
        meta.write_text(chapters(parts, starts, total, fps), encoding="utf-8")
        partial = out.with_name(f"{out.stem}.partial.mp4")
        crf, preset = (28, "ultrafast") if args.draft else (args.crf, args.preset)
        graph = video_graph(
            film, captions, [o[:3] for o in overlays], [t[:3] for t in timed]
        )
        try:
            ffmpeg(
                *sources,
                *("-f", "ffmetadata", "-i", meta, "-filter_complex", graph),
                *maps,
                *f"-map_metadata {extra} -map_chapters {extra} -t {seconds:.4f}".split(),
                *f"-c:v libx264 -preset {preset} -crf {crf} -g {2 * fps}".split(),
                *("-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc"),
                *("bt709", "-pix_fmt", "yuv420p", "-movflags", "+faststart", partial),
            )
            need_picture(partial, seconds, 1 / fps)
            partial.replace(out)
        finally:
            partial.unlink(missing_ok=True)
    print(f"OUT={out}")
    print(f"SIZE_MB={out.stat().st_size / 1e6:.2f}")
    return issues


# ---------------------------------------------------------------- check


def need_own_copy(path):
    """Stop unless the file at the share copy's path is one that check wrote, or there is none."""
    if not path.exists():
        return
    r = run(
        [
            "ffprobe",
            *"-v error -show_entries format_tags=comment -of json".split(),
            path,
        ],
        text=True,
    )
    tags = json.loads(r.stdout).get("format", {}).get("tags", {})
    if tags.get("comment") != SHARE_MARK:
        raise Fail(
            f"the smaller copy would replace {path}, which check did not make; move or delete it"
        )


def share_copy(video, dst, limit_mb):
    """A copy at up to 720 lines, at the best quality step that fits; None when none does."""
    short = "trunc(min(720\\,{0})/2)*2"
    scale = (
        f"scale=w='if(gt(iw,ih),-2,{short.format('iw')})':"
        f"h='if(gt(iw,ih),{short.format('ih')},-2)':flags=lanczos"
    )
    partial = dst.with_name(f"{dst.stem}.partial.mp4")
    try:
        for crf in (24, 28, 32, 36, 40):
            ffmpeg(
                *(
                    "-i",
                    video,
                    *"-map 0:v:0 -map 0:a? -map_chapters 0 -vf".split(),
                    scale,
                ),
                *f"-c:v libx264 -preset medium -crf {crf} -pix_fmt yuv420p".split(),
                *("-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart"),
                *("-metadata", f"comment={SHARE_MARK}", partial),
            )
            if partial.stat().st_size <= limit_mb * 1e6:
                need_picture(partial, picture_end(video), PICTURE_TOLERANCE)
                partial.replace(dst)
                return crf
        return None
    finally:
        partial.unlink(missing_ok=True)


def check(args):
    sb = load_storyboard(args.storyboard) if args.storyboard else {"loudness": LOUDNESS}
    lufs = sb["loudness"]["lufs"] if args.lufs is None else args.lufs
    peak = sb["loudness"]["true_peak"] if args.true_peak is None else args.true_peak
    span = args.seconds or sb.get("target_seconds")
    limit = args.share_max_mb or sb.get("share_max_mb")
    need("ffmpeg", "ffprobe")
    if not args.video.is_file():
        raise Fail(f"video not found: {args.video}")
    info = probe(args.video)
    issues = []

    print(f"SECONDS={info['seconds']:.2f}")
    if span and not span[0] <= info["seconds"] <= span[1]:
        issues.append(
            ("duration", f"{info['seconds']:.2f} s is outside {span[0]}-{span[1]} s")
        )

    picture = picture_end(args.video)
    if info["seconds"] - picture > PICTURE_TOLERANCE:
        issues.append(
            ("picture", f"the last frame ends at {picture:.2f} s, before the sound")
        )

    codec, pixels = info["video"]["codec_name"], info["video"].get("pix_fmt")
    print(f"VIDEO={codec} {pixels}")
    if codec != args.codec:
        issues.append(("codec", f"video is {codec}, expected {args.codec}"))
    if pixels != "yuv420p":
        issues.append(
            ("codec", f"pixel format {pixels} does not play everywhere, use yuv420p")
        )

    print(f"AUDIO={info['audio']['codec_name'] if info['audio'] else 'none'}")
    if info["audio"]:
        if info["audio"]["codec_name"] != "aac":
            issues.append(
                ("codec", f"audio is {info['audio']['codec_name']}, expected aac")
            )
        m = loudness(args.video, lufs, peak)
        print(f"LUFS={m['input_i']}")
        print(f"TRUE_PEAK={m['input_tp']}")
        if m["input_i"] == "-inf":
            issues.append(("silent", "the audio track is silent"))
        else:
            if abs(float(m["input_i"]) - lufs) > LUFS_TOLERANCE:
                issues.append(("loudness", f"{m['input_i']} LUFS, target {lufs}"))
            if float(m["input_tp"]) > peak + PEAK_TOLERANCE:
                issues.append(("true_peak", f"{m['input_tp']} dBTP, target {peak}"))

    size = args.video.stat().st_size / 1e6
    print(f"SIZE_MB={size:.2f}")
    share = args.video.with_name(f"{args.video.stem}-share.mp4")
    if not limit:
        print("SHARE_COPY=no_limit_set")
    elif issues:
        failed = ", ".join(dict.fromkeys(kind for kind, _ in issues))
        print(f"SHARE_COPY=skipped until this is fixed: {failed}")
    else:
        need_own_copy(share)
        share.unlink(missing_ok=True)  # a copy of an earlier cut
        if size <= limit:
            print("SHARE_COPY=not_needed")
        else:
            crf = share_copy(args.video, share, limit)
            if crf is None:
                issues.append(
                    ("share_size", f"no 720p copy fits {limit} MB; shorten the video")
                )
            else:
                print(f"SHARE_COPY={share}")
                print(f"SHARE_CRF={crf}")
                print(f"SHARE_MB={share.stat().st_size / 1e6:.2f}")
    return issues


# ---------------------------------------------------------------- command line


def seconds_range(text):
    lo, dash, hi = text.partition("-")
    try:
        return float(lo), float(hi)
    except ValueError:
        raise argparse.ArgumentTypeError(
            f"expected LO-HI in seconds, got {text!r}"
        ) from None


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="command", required=True)
    a = sub.add_parser("assemble", help="cut the trailer a storyboard describes")
    a.add_argument("storyboard", type=Path)
    a.add_argument(
        "--dir", type=Path, required=True, help="folder with the recordings and logs"
    )
    a.add_argument("--out", type=Path, required=True)
    a.add_argument("--lang", help="only this one of the storyboard's languages")
    how = a.add_mutually_exclusive_group()
    how.add_argument(
        "--dry-run",
        action="store_true",
        help="resolve shots and timing, render nothing",
    )
    how.add_argument(
        "--draft",
        action="store_true",
        help="render fast, with slates for recordings that do not exist yet",
    )
    a.add_argument("--crf", type=int, default=18)
    a.add_argument("--preset", default="medium", help="x264 preset")
    c = sub.add_parser(
        "check", help="check a finished video; make a smaller copy over the size limit"
    )
    c.add_argument("video", type=Path)
    c.add_argument("--storyboard", type=Path)
    c.add_argument("--seconds", type=seconds_range, metavar="LO-HI")
    c.add_argument("--codec", default="h264")
    c.add_argument("--lufs", type=float)
    c.add_argument("--true-peak", type=float)
    c.add_argument("--share-max-mb", type=float)
    args = ap.parse_args()

    status, issues = "OK", []
    print(f"=== TRAILER {args.command.upper()} ===")
    try:
        if args.command == "assemble":
            issues = [("WARN", kind, msg) for kind, msg in assemble(args)]
        else:
            issues = [("ERROR", kind, msg) for kind, msg in check(args)]
    except (Fail, OSError, UnicodeDecodeError) as e:
        issues = [("ERROR", "failed", str(e))]
    if issues:
        status = issues[0][0]
    print(f"STATUS={status}")
    if issues:
        _, kind, msg = issues[0]
        more = f" (+{len(issues) - 1} more)" if len(issues) > 1 else ""
        print(f"REASON={kind}: {' '.join(msg.split())[:180]}{more}")
    print(f"ISSUE_COUNT={len(issues)}")
    if issues:
        print("ISSUES:")
        for severity, kind, msg in issues:
            print(f"  - SEVERITY={severity} TYPE={kind} MSG={' '.join(msg.split())}")
    print(f"=== END TRAILER {args.command.upper()} ===")
    sys.exit(1 if status == "ERROR" else 0)


if __name__ == "__main__":
    main()
