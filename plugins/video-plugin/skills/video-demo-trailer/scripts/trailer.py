"""Cut a captioned trailer from recordings of an app, and check the file before it is shared.

    trailer.py assemble <storyboard.json> --dir <recordings> --out <out.mp4>
                        [--dry-run] [--crf 18] [--preset medium]
    trailer.py check <video> [--storyboard <storyboard.json>] [--seconds LO-HI] [--codec h264]
                     [--lufs -16] [--true-peak -1.5] [--share-max-mb N]

assemble reads the storyboard (schema: this skill's SKILL.md) and, for every recording it names,
<dir>/<name>.mp4 (or .webm, .mov, .mkv) and the event log <dir>/<name>.jsonl. Shots are cut
relative to logged events, scaled and padded to the storyboard's size, captioned, and joined with
the cards by crossfades; the recordings' own audio crossfades over the same spans and is
normalised with two-pass loudnorm. Output: H.264 + AAC, one chapter per part.

check fails on duration, a picture that ends before the sound, codec, loudness and true peak. Over the size limit it writes a smaller
copy, <video>-share.mp4, at up to 720 lines. The storyboard supplies the targets; flags override it.

Cards come from video-timeline-bar's title-card.sh and captions from ImageMagick, both as images,
because many ffmpeg builds have no drawtext. Font: $VIDEO_FONT (default macOS Helvetica).
Prints KEY=VALUE lines, STATUS=OK|WARN|ERROR and, when not OK, a REASON. Exit 1 on ERROR, 2 on
usage. Stdlib only (Python 3.9+); needs ffmpeg and ffprobe with libx264, and ImageMagick 7
(`magick`) for cards and captions.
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
END_FADE = 0.5  # the last part fades to black and silence over this many seconds
READ_CPS = 15  # reading speed for captions and cards, characters per second
PICTURE_TOLERANCE = 0.5  # how far the sound may run past the last frame, seconds
LUFS_TOLERANCE = 1.0
PEAK_TOLERANCE = 0.5  # AAC encoding raises the peak loudnorm limited
VIDEO_SUFFIXES = (".mp4", ".webm", ".mov", ".mkv")
TITLE_CARD = (
    Path(__file__).resolve().parents[2] / "video-timeline-bar/scripts/title-card.sh"
)

LOUDNESS = {"lufs": -16, "true_peak": -1.5}
DEFAULTS = {"size": "1920x1080", "fps": 30, "fade": 0.4, "min_hold_seconds": 2.0}
TOP_KEYS = {
    *DEFAULTS,
    "loudness",
    "target_seconds",
    "share_max_mb",
    "parts",
    "project",
}
SHOT_KEYS = {"recording", "event", "nth", "from", "to", "caption"}
CARD_KEYS = {"title", "subtitle", "detail", "accent", "background"}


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


def need(*tools):
    for tool in tools:
        if not shutil.which(tool):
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


NUMBERS = {"from", "to", "seconds", "fade", "min_hold_seconds", "share_max_mb"} | {
    *LOUDNESS
}
WHOLE = {"fps", "nth"}
TEXT = {"recording", "event", "caption", "size"} | CARD_KEYS


def check_types(what, got):
    for key, value in got.items():
        for keys, kind, name in (
            (NUMBERS, (int, float), "a number"),
            (WHOLE, int, "a whole number"),
            (TEXT, str, "text"),
        ):
            if key in keys and (isinstance(value, bool) or not isinstance(value, kind)):
                raise Fail(f"{what}: {key} must be {name}, got {value!r}")
        if isinstance(value, float) and not math.isfinite(value):
            raise Fail(f"{what}: {key} must be finite, got {value!r}")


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
        what = f"part {i}"
        if isinstance(part, dict) and "card" in part:
            check_keys(what, part, {"card", "seconds"}, ("seconds",))
            check_keys(f"{what} card", part["card"], CARD_KEYS, ("title",))
            check_types(f"{what} card", part["card"])
        else:
            check_keys(what, part, SHOT_KEYS, ("recording", "from", "to"))
        check_types(what, part)
    check_keys("loudness", data.get("loudness", {}), LOUDNESS)
    check_types("loudness", data.get("loudness", {}))
    target = data.get("target_seconds", [0, 0])
    if not (isinstance(target, list) and len(target) == 2):
        raise Fail(f"storyboard: target_seconds must be [low, high], got {target!r}")
    for value in target:
        check_types("target_seconds", {"seconds": value})
    sb = {**DEFAULTS, **data, "loudness": {**LOUDNESS, **data.get("loudness", {})}}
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


def timeline(lengths, fade):
    """Start of each part and the total, all in frames, with parts overlapping by `fade`."""
    for i, n in enumerate(lengths, 1):
        if n <= 2 * fade:
            raise Fail(
                f"part {i} is {n} frames, too short for its {fade}-frame crossfades"
            )
    starts, at = [], 0
    for n in lengths:
        starts.append(at)
        at += n - fade
    return starts, at + fade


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
    return part.get("caption") or part.get("event") or part["recording"]


# ---------------------------------------------------------------- media


def probe(video):
    fields = "stream=codec_type,codec_name,pix_fmt,duration:format=duration"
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


def draw_card(card, size, out):
    cmd = ["bash", TITLE_CARD, out, "--size", size]
    for key, value in card.items():
        cmd += [
            f"--{key}",
            value if key in ("accent", "background") else magick_text(value),
        ]
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True)
    if r.returncode:
        raise Fail(f"title-card.sh: {(r.stdout + r.stderr).strip().splitlines()[-1]}")


def draw_caption(text, width, height, out):
    """White text on a translucent panel, wrapped at 80% of the frame width."""
    font = os.environ.get("VIDEO_FONT", "/System/Library/Fonts/Helvetica.ttc")
    points = round(min(width, height) * 0.045)
    panel = "#0a0c10b3"
    run(
        ["magick", *f"-background {panel} -fill white".split()]
        + (["-font", font] if Path(font).is_file() else [])
        + f"-pointsize {points} -size {round(width * 0.8)}x -gravity center".split()
        + [f"caption:{magick_text(text)}", "-trim", "+repage"]
        + f"-bordercolor {panel} -compose Copy".split()
        + ["-border", f"{points // 2}x{points // 3}", out]
    )


# ---------------------------------------------------------------- assemble


def video_graph(parts, spans, frames, starts, total, fade, sb):
    """The filter graph for the picture. Inputs: one per part, then one caption image per captioned shot."""
    w, h = sb["size"].split("x")
    fps = sb["fps"]
    chains, caption_input = [], len(parts)
    for i, (part, (a, _), n) in enumerate(zip(parts, spans, frames)):
        # A screen capture may write no frame while nothing moves. fps and tpad repeat the last
        # one from 0 s on, and the shot is cut after that: seeking to its start would drop the
        # frame on screen at that moment.
        first = round(a * fps)
        chain = (
            f"[{i}:v]fps={fps}:start_time=0,tpad=stop=-1:stop_mode=clone,"
            f"trim=start_frame={first}:end_frame={first + n},setpts=PTS-STARTPTS,"
            f"scale={w}:{h}:force_original_aspect_ratio=decrease:flags=lanczos,"
            f"pad={w}:{h}:(ow-iw)/2:(oh-ih)/2,setsar=1,format=yuv420p"
        )
        if part.get("caption"):
            chain += f"[s{i}];[s{i}][{caption_input}:v]overlay=(W-w)/2:H-h-H*0.07,format=yuv420p"
            caption_input += 1
        chains.append(f"{chain}[v{i}]")
    prev = "v0"
    for i in range(1, len(parts)):
        offset = starts[i] / fps
        chains.append(
            f"[{prev}][v{i}]xfade=transition=fade:duration={fade / fps:.6f}:offset={offset:.6f}[x{i}]"
        )
        prev = f"x{i}"
    chains.append(
        f"[{prev}]fade=t=out:st={total / fps - END_FADE:.4f}:d={END_FADE}[out]"
    )
    return ";".join(chains)


def audio_graph(parts, spans, frames, has_audio, total, fade, fps):
    chains = []
    for i, (part, (a, _), n) in enumerate(zip(parts, spans, frames)):
        first, samples = round(a * RATE), round(n * RATE / fps)
        if "card" in part or not has_audio[part["recording"]]:
            chains.append(
                f"anullsrc=r={RATE}:cl=stereo,atrim=end_sample={samples}[a{i}]"
            )
        else:
            chains.append(
                f"[{i}:a:0]aresample={RATE}:async=1:first_pts=0,"
                f"aformat=sample_fmts=fltp:channel_layouts=stereo,apad,"
                f"atrim=start_sample={first}:end_sample={first + samples},asetpts=PTS-STARTPTS[a{i}]"
            )
    prev = "a0"
    for i in range(1, len(parts)):
        chains.append(
            f"[{prev}][a{i}]acrossfade=ns={round(fade * RATE / fps)}:c1=qsin:c2=qsin[y{i}]"
        )
        prev = f"y{i}"
    chains.append(
        f"[{prev}]afade=t=out:st={total / fps - END_FADE:.4f}:d={END_FADE}[out]"
    )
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
    return out


def chapters(parts, starts, total, fps):
    lines = [";FFMETADATA1"]
    for part, a, b in zip(parts, starts, [*starts[1:], total]):
        title = "".join(f"\\{c}" if c in "=;#\\\n" else c for c in chapter_title(part))
        lines += ["[CHAPTER]", "TIMEBASE=1/1000", f"START={round(a / fps * 1000)}"]
        lines += [f"END={round(b / fps * 1000)}", f"title={title}"]
    return "\n".join(lines) + "\n"


def assemble(args):
    sb = load_storyboard(args.storyboard)
    parts, fps = sb["parts"], sb["fps"]
    fade = round(sb["fade"] * fps)
    if fade < 1:
        raise Fail(f"fade must be at least one frame ({1 / fps:.3f} s)")
    drawn = any(part_text(p) for p in parts)
    need("ffprobe", *([] if args.dry_run else ["ffmpeg"] + ["magick"] * drawn))

    media, logs = {}, {}
    if args.out.exists() and args.out.samefile(args.storyboard):
        raise Fail(f"--out would replace the storyboard {args.storyboard}")
    for name in dict.fromkeys(p["recording"] for p in parts if "recording" in p):
        path = find_recording(args.dir, name)
        if args.out.exists() and args.out.samefile(path):
            raise Fail(f"--out would replace the recording {path}")
        media[name] = {"path": path, **probe(path)}
        if any(p.get("recording") == name and "event" in p for p in parts):
            logs[name] = read_events(args.dir / f"{name}.jsonl")

    spans, frames = [], []
    for part in parts:
        if "card" in part:
            spans.append((0.0, part["seconds"]))
        else:
            rec = part["recording"]
            spans.append(
                resolve_shot(part, logs.get(rec, []), media[rec]["picture_seconds"])
            )
        frames.append(round((spans[-1][1] - spans[-1][0]) * fps))
    starts, total = timeline(frames, fade)

    warnings = []
    for i, (part, (a, b)) in enumerate(zip(parts, spans)):
        edges = (fade / fps if i else 0) + (
            fade / fps if i + 1 < len(parts) else END_FADE
        )
        issue = reading_issue(
            part_text(part), frames[i] / fps - edges, sb["min_hold_seconds"]
        )
        if issue:
            warnings.append(f"part {i + 1} ({chapter_title(part)}) is {issue}")
        source = "card" if "card" in part else part["recording"]
        print(
            f"PART={i + 1} source={source} start={starts[i] / fps:.2f} from={a:.2f} to={b:.2f}"
            f" text={part_text(part)}"
        )
    print("CUTS=" + ",".join(f"{(s + fade / 2) / fps:.2f}" for s in starts[1:]))
    print(f"SECONDS={total / fps:.2f}")
    if "target_seconds" in sb:
        lo, hi = sb["target_seconds"]
        if not lo <= total / fps <= hi:
            raise Fail(f"the trailer would be {total / fps:.2f} s, outside {lo}-{hi} s")
    if args.dry_run:
        return warnings

    args.out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        inputs, captions = [], []
        for i, (part, (_, b)) in enumerate(zip(parts, spans)):
            if "card" in part:
                draw_card(part["card"], sb["size"], work / f"card{i}.png")
                inputs += f"-loop 1 -framerate {fps} -t {b} -i".split()
                inputs.append(work / f"card{i}.png")
            else:
                source = media[part["recording"]]["path"]
                inputs += ["-i", source]
                if part.get("caption"):
                    image = work / f"caption{i}.png"
                    draw_caption(
                        part["caption"], *map(int, sb["size"].split("x")), image
                    )
                    captions += ["-i", image]

        has_audio = {name: bool(m["audio"]) for name, m in media.items()}
        sources = [*inputs, *captions]
        extra = len(parts) + len(captions) // 2
        maps = ["-map", "[out]"]
        if any(has_audio.values()):
            graph = audio_graph(parts, spans, frames, has_audio, total, fade, fps)
            sources += ["-i", normalised_audio(inputs, graph, sb["loudness"], work)]
            maps += f"-map {extra}:a -c:a aac -b:a 192k".split()
            extra += 1
        meta = work / "chapters.txt"
        meta.write_text(chapters(parts, starts, total, fps), encoding="utf-8")
        partial = args.out.with_name(f"{args.out.stem}.partial.mp4")
        try:
            ffmpeg(
                *sources,
                *("-f", "ffmetadata", "-i", meta, "-filter_complex"),
                video_graph(parts, spans, frames, starts, total, fade, sb),
                *maps,
                *f"-map_metadata {extra} -map_chapters {extra} -t {total / fps:.4f}".split(),
                *f"-c:v libx264 -preset {args.preset} -crf {args.crf} -g {2 * fps}".split(),
                *("-pix_fmt", "yuv420p", "-movflags", "+faststart", partial),
            )
            need_picture(partial, total / fps, 1 / fps)
            partial.replace(args.out)
        finally:
            partial.unlink(missing_ok=True)
    print(f"OUT={args.out}")
    print(f"SIZE_MB={args.out.stat().st_size / 1e6:.2f}")
    return warnings


# ---------------------------------------------------------------- check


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
                *("-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", partial),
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
        print("SHARE_COPY=skipped")
    else:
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
    a.add_argument(
        "--dry-run",
        action="store_true",
        help="resolve shots and timing, render nothing",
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
            issues = [("WARN", "reading_time", msg) for msg in assemble(args)]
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
