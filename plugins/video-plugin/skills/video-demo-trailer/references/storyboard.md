# Storyboard Reference

Every key that `trailer.py` accepts. Only `parts` is required. Any key not listed
here is an error. Paths are relative to the storyboard file, except recordings,
which come from `--dir`.

## Top Level

| Key | Default | Meaning |
|---|---|---|
| `size`, `fps` | `1920x1080`, 30 | Frame size in even pixels, frame rate |
| `fade` | 0.4 | Seconds of crossfade between parts; 0 for hard cuts |
| `end_fade` | 0.5 | Fade to black at the end; 0 for none |
| `target_seconds` | – | `[low, high]`: a cut outside it fails |
| `share_max_mb` | – | Size limit in units of 1,000,000 bytes; `check` makes a smaller copy |
| `min_hold_seconds` | 2 | Shortest time a part with text is fully visible before a warning |
| `loudness` | -16 LUFS, -1.5 dBTP | `{"lufs": -16, "true_peak": -1.5}` |
| `languages` | – | `["en", "fi"]`: one film per language, `<out>-<lang>.mp4` |
| `style` | – | Caption look: `text` and `panel` colours, `position` (`top`, `bottom`), `size` and `margin` from that edge (shares of the frame height, 0.045 and 0.07; a larger margin clears a game's HUD), `font` (a file) |
| `sources` | – | The project's record of where sounds and pictures came from. A file of the cut that it doesn't name, by file or by folder (`voice/en/`), is a warning |
| `project` | – | Free space for the project's own settings; ignored |

Recordings are converted to BT.709. One that names no colour matrix is taken as BT.709
from 720 lines up, and as BT.601 below that.

## Parts

The film is the parts in order. Each is one of:

| Kind | Keys |
|---|---|
| Shot, 2 frames or longer | `recording`, `from`, `to`, and optionally `event`, `nth`, `caption`, `db` (level of its own sound) |
| Card | `card` (`title`, optionally `subtitle`, `detail`, `accent`, `background`), `seconds` |
| Picture | `image`, `seconds`, and optionally `caption`. Use it for title art made with the app's own look |

All of them also take:

| Key | Meaning |
|---|---|
| `id` | A name, which the [timed lists](#timed-lists) use |
| `fade` | The fade *into* this part, in place of the top-level one. 0 is a hard cut. On the first part, a fade from black |
| `note` | What the shot shows. Printed on the slate that stands in for it in a draft |
| `staged` | What in this part the app doesn't do by itself. Listed as `STAGED=` lines |

## Timed Lists

Items in these lists have times of their own. `at` and `until` are seconds from
the start of the part named in `part`, or from the start of the film without it.
`until_part` in place of `until` ends the item with the part of that `id`, so music
over several parts survives a change in their lengths.

```json
"captions": [{"part": "flood", "at": 0.5, "until": 2.5, "text": "It has rained since Tuesday."}],
"overlays": [{"file": "stamp.mov", "part": "flood", "at": 1}],
"voice":    [{"file": "voice/{lang}/01.wav", "part": "flood", "at": 0.3, "until": 3,
              "text": {"en": "Help is on its way.", "fi": "Apu on matkalla."}}],
"cues":     [{"file": "fx/tune.ogg", "at": 0, "loop": true, "db": -8, "fade_out": 2},
             {"file": "fx/step.wav", "event": "step", "every": true, "min_gap": 0.4, "db": -6}]
```

| List | Keys beyond `part`, `at`, `until`, `until_part` |
|---|---|
| `captions` | `text`, `position` |
| `overlays` | `file`: a picture or a video, with its transparency, fitted to the frame |
| `voice` | `file`, `text`, `db`, `position`. The text is shown as a caption unless `"caption": false`. Without an end, it is the recording's own plus 0.35 s, within its part. A recording that runs past the end is an error; the rest of the sound makes room for it |
| `cues` | `file`, `db`, `fade_in`, `fade_out`, `loop`, `skip` (seconds to leave out at the start of the file), `hit` (the moment in the file that must land on the cue, such as the impact after a whoosh) |

A cue takes its time from `at`, or from an event in the logs of the shots used:

| Cue key | Meaning |
|---|---|
| `event` | Play when this event is on screen. `at` is then an offset from it |
| `nth` | Which one within the cut (default first) |
| `every` | All of them. One whose sound would fall outside the film is left out. An event that nothing logged is a warning, not an error |
| `min_gap` | With `every`: skip one that comes sooner than this after the last |

This gives a silent recording its sound: log what the app would play, and map
each event to a file.

## Languages

With `languages`, any `caption`, `text`, `title`, `subtitle` or `detail` is
either one string for all of them or `{"en": "…", "fi": "…"}`, and `{lang}` in a
`file`, `image` or `recording` is replaced. A missing language is an error.
`--lang fi` renders one of them.

## Drafts

`--draft` renders fast, at low quality, and needs no footage. A missing recording
or picture becomes a slate with the part's `note`, a missing voice line is timed
from its text at 15 characters a second, and a missing sound is left out. Each is
a `not_recorded` warning. The length and voice slots are warnings too,
and so is a cue whose event is in no recorded shot yet.
