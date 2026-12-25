---
name: video-demo-trailer
description: Captioned demo video or trailer cut from scripted app recordings — event-anchored shots, cards, crossfades, output check. Use when cutting recordings of an app into a trailer.
allowed-tools: Bash(python3 -I ${CLAUDE_SKILL_DIR}/scripts/trailer.py *), Bash(ffmpeg *), Read, Write, Edit
created: 2026-12-23
modified: 2026-12-26
reviewed: 2026-12-26
---

# Demo Trailer From a Scripted Run

Record a repeatable run of an app, list the shots in a storyboard, and let
`trailer.py` cut, caption, join and check them. When the app changes, record
again and re-run the same storyboard: shots follow logged events, so they
survive retiming.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Making a trailer or demo video from recordings of an app | A finished video only needs a title card or chapter bar — `video-timeline-bar` |
| Re-cutting a trailer after the app or the script changed | Putting a song under a finished video — `video-add-music` |
| Cutting to a script: hard cuts, captions in several languages, a narrator, sound cues | A game's whole trailer, from the story to the release — `video-game-trailer` |
| Checking a video's length, codec, loudness and size before sharing | Checking what one moment looks like — `video-frame-review` |

## What the Project Provides

The recording hook belongs to the app's own repository. It needs two things:

1. **A deterministic run.** A script, autopilot or browser test that drives the
   app the same way every time: fixed random seed, fixed step or clock, no live
   network data. Look for an existing autoplay, seed or debug flag first.
2. **An event log** next to each recording, one JSON object per line, with the
   time in seconds from the first frame:

   ```json
   {"build": "4f2c9e1", "seed": 4217}
   {"t": 12.4, "event": "route_saved"}
   ```

   Lines without `event` are ignored. Log every moment a shot may need: state
   changes, clicks, page loads, sounds.

For a recording named `tour`, the script reads `tour.mp4` (or `.webm`, `.mov`,
`.mkv`) and `tour.jsonl` from `--dir`. The app's sound, if any, is the
recording's own audio track.

## Storyboard

```json
{
  "size": "1920x1080", "fps": 30, "fade": 0.4,
  "target_seconds": [12, 20],
  "loudness": {"lufs": -16, "true_peak": -1.5},
  "share_max_mb": 25,
  "parts": [
    {"card": {"title": "My App", "subtitle": "Plan trips together"}, "seconds": 3},
    {"recording": "tour", "event": "route_saved", "nth": 2, "from": -1.5, "to": 3, "caption": "Save a route"},
    {"recording": "invite", "from": 6, "to": 10.5, "caption": "Invite your friends"},
    {"card": {"title": "My App", "subtitle": "example.org"}, "seconds": 3}
  ],
  "project": {"seed": 4217}
}
```

| Key | Meaning |
|---|---|
| `event`, `nth` | Anchor: the nth (default first) time this event was logged |
| `from`, `to` | Seconds after the anchor, negative for before it. Without `event`, seconds into the recording |
| `caption` | Drawn at the bottom for the whole shot |
| `card` | `title`, and optionally `subtitle`, `detail`, `accent`, `background`; allowed anywhere in the list |
| `target_seconds`, `share_max_mb` | Optional limits |

Any other key is an error, so a typo cannot drop a caption. The values shown for
`size`, `fps`, `fade` and `loudness` are the defaults.

[references/storyboard.md](references/storyboard.md) has every key. Read it for:

| Need | Keys |
|---|---|
| Hard cuts, or one different transition | `fade` at the top or on a part |
| A film per language | `languages`, `{"en": "…", "fi": "…"}`, `{lang}` in file names |
| Title art made with the app's own look | An `image` part |
| Captions that come and go within a shot | `captions` |
| A narrator | `voice`: fails when a line overruns its slot, and the rest ducks under it |
| Sound for a silent recording, music | `cues`, on a time or on every logged event |
| Something laid over the picture | `overlays`, with transparency |
| A record of what is staged and where sounds came from | `staged`, `sources` |

## Execution

Before anything is recorded, watch the storyboard as a draft. Slates stand in for
the shots, with the real lengths, captions and cuts:

```bash
python3 -I "${CLAUDE_SKILL_DIR}/scripts/trailer.py" assemble storyboard.json --dir recordings --out draft.mp4 --draft
```

Resolve the shots without rendering, and adjust the storyboard until it is `OK`:

```bash
python3 -I "${CLAUDE_SKILL_DIR}/scripts/trailer.py" assemble storyboard.json --dir recordings --out trailer.mp4 --dry-run
```

Render with the same command without `--dry-run`. Look at the frames around
each time in `CUTS=` with `video-frame-review`, and fix shots that start late or
show the wrong moment. Run the check last, after any other step that rewrote the
file:

```bash
python3 -I "${CLAUDE_SKILL_DIR}/scripts/trailer.py" check trailer.mp4 --storyboard storyboard.json
```

| Check | Fails when |
|---|---|
| `duration` | Outside `target_seconds` |
| `picture` | The last frame ends more than 0.5 s before the sound |
| `codec` | Not H.264 (`--codec` to expect another), not `yuv420p`, or audio is not AAC |
| `loudness`, `true_peak` | More than 1 LU off the target, or a peak over 0.5 dB above it |
| `silent` | There is an audio track with nothing in it |
| `share_size` | No 720-line copy fits `share_max_mb` |

`assemble` prints `TURNED_DOWN=` when it lowered the sound because encoding had
raised the peak. If `true_peak` still fails, a loud sound starts at once: lower
that cue's `db`, or give it a short `fade_in`.

A trailer over `share_max_mb` that passes the rest gets a smaller copy,
`trailer-share.mp4`, which replaces the one from an earlier cut. A file of that
name that `check` did not make, such as a recording, is an error and is kept.
Earlier versions of the script did not mark their copies, so `check` refuses
one of those too: delete that `-share.mp4` by hand once.
Without a storyboard, pass `--seconds 30-45`, `--lufs`, `--true-peak` and
`--share-max-mb`.

Both commands print `STATUS=OK|WARN|ERROR` and a `REASON`, and exit 1 on
`ERROR`. Have the user watch the result before it goes out: the check does not
judge pacing or sound.

## Lessons to Apply

- **Hold shots long enough to read.** Aim for 4 s a shot. The dry run warns when
  a part with text is fully visible for less than `min_hold_seconds`, or for less than its
  text takes at 15 characters a second. Shorten the caption or lengthen the
  shot.
- **Thin overlapping sound effects.** A mix that works in play is noise in a
  trailer. In the recorder's mix, drop minor effects, keep one start of a sound
  per 0.5–1 s, and turn repeated ones down. The cut cannot separate them later.
  With a silent recording and `cues`, `min_gap` and `db` do this in the cut.
- **Record again after the app changes, and look at the result.** A seed that
  gave a good run can give a different one. A lost event stops the assembly with
  a list of the events that were logged. An event that moved to a duller moment
  does not, so review the frames. Log the build in the first line to tell which
  version a recording shows.
- **Draw text as images.** Many ffmpeg builds have no `drawtext` filter (check
  with `ffmpeg -filters`). Captions here are ImageMagick images laid over the
  video. Outside macOS, set `VIDEO_FONT` to a font file.

## A Song Instead of the App's Sound

`video-add-music` replaces the audio and keeps the chapters. Bring the song to
the target loudness first, then check the result:

```bash
ffmpeg -i song.m4a -af loudnorm=I=-16:TP=-1.5 -ar 48000 song-level.wav
```

Pass `--shortest` to `video-add-music` when the song is longer than the trailer;
otherwise the check fails with `picture`. To keep the app's sound under music,
add the music as a cue instead.

The trailer has one chapter per part, which `video-timeline-bar` can show. Its
output is AV1, so check that with `--codec av1`.
