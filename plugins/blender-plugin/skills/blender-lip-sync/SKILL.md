---
name: blender-lip-sync
description: Make a Blender character speak a recording — lip sync, blinks, brows, head and hand gestures timed to the voice. Use when animating dialogue or a talking character.
allowed-tools: Bash(blender *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/voice_cues.py *), Read, Write, Edit
created: 2027-01-01
modified: 2027-01-01
reviewed: 2027-01-01
---

# Blender Lip Sync

From a voice recording to a character that speaks with its whole body. Learn the rig first
with `blender-character-animation`.

## 1. Cues from the voice

```bash
python3 "${CLAUDE_SKILL_DIR}/scripts/voice_cues.py" voice.ogg cues.json --text "the spoken words"
```

Needs ffmpeg and [Rhubarb Lip Sync](https://github.com/DanielSWolf/rhubarb-lip-sync)
(`--rhubarb` or `$RHUBARB`). It writes mouth shapes, loudness per 10 ms and the times of
stressed syllables. For a language other than English pass `--language fi`: that selects
Rhubarb's phonetic recognizer, and `--text` is not used.

Word times for gestures come from any speech recognizer with word timestamps.

## 2. Map the rig

Copy `assets/rain_map.json` and name your rig's controls. Mouth shapes are Rhubarb's:

| Shape | Sound | Mouth |
|---|---|---|
| A | M, B, P | closed, lips pressed |
| B | K, S, T, EE | slightly open, teeth |
| C / D | EH / AA | open / wide open |
| E / F | ER / OO, W | rounded / puckered |
| G | F, V | lower lip under the teeth |
| H | L | open, tongue up |
| X | silence | rest |

Check the nine shapes on one `control_sheet.py --view face` sheet before animating.

## 3. Write the score

A JSON file times what the audio cannot tell: gestures with the word they belong to,
blinks and glances. See `examples/pawn_score.json`, where the hand shows two fingers on
"two squares" and one on "only one". Poses are in `ARMS` in `talk.py`.

## 4. Render

```bash
blender -b --factory-startup --disable-autoexec rain.blend -P "${CLAUDE_SKILL_DIR}/scripts/talk.py" -- \
  --cues cues.json --map rain_map.json --score score.json --out DIR --still 50
```

Drop `--still` for the film with sound.

## How the timing works

- **The mouth leads the sound** by 1/30 s, and a gesture's stroke lands two frames before its word.
- **Closures win.** A missed M, B or P is what people notice. A and G keep their frame and
  push neighbouring open shapes away. The `closures` log line counts them and gives the
  widest lip gap among them: 6 of 6 and 1% here.
- **Loudness scales open shapes only.** Loud vowels open wider; closed shapes stay closed.
- **Stress drives the body**: the head lifts before a stressed syllable and drops on it,
  the brows rise, the chest follows two frames later.
- **Eyes jump in two frames and hold**; a slow eye movement looks drowsy. The gaze goes to
  the hand just before the hand shows something.
- The character breathes in before the first word, which needs `--lead-in` of half a second.
- `mouth_vs_sound` correlates opening with loudness. Read its lag, which should be 0 or
  slightly negative, and not its strength: S and F are audible with a closed mouth.
