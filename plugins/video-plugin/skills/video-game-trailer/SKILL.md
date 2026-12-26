---
name: video-game-trailer
description: Game trailer from story to release — brief, draft without footage, frame-exact capture, cut, review, rights. Use when planning, filming or releasing a trailer or teaser for a game.
allowed-tools: Bash(node ${CLAUDE_SKILL_DIR}/scripts/film-page.mjs *), Bash(ffmpeg *), Read, Write, Edit, Glob, Grep
created: 2026-12-26
modified: 2026-12-26
reviewed: 2026-12-26
---

# Game Trailer, Story to Release

Six stages, each with a gate. The order matters: a weak story costs minutes to
change as a draft and hours after filming. This skill covers the story, the
filming and the release. The cut itself is `trailer.py`: invoke the skill
`video-plugin:video-demo-trailer` for its path, commands and storyboard keys.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Making a trailer or teaser for a game, from nothing | The recordings exist and only need cutting — `video-demo-trailer` |
| Filming a game without a GPU, a window or trailer hooks | Dressing up a finished video — `video-timeline-bar`, `video-add-music` |
| Checking that a trailer may be published | Making the store thumbnail — `video-thumbnail` |

## Files

Everything lives in the game's repository, so the trailer can be made again when
the game changes:

| Path | In git | What |
|---|---|---|
| `trailer/BRIEF.md` | yes | Audience, one idea, tone, story. Start from [assets/BRIEF.md](assets/BRIEF.md) |
| `trailer/storyboard.json` | yes | Every shot, text and sound. Start from [assets/storyboard.json](assets/storyboard.json) |
| `trailer/SOURCES.md` | yes | Origin and licence of each sound, voice and picture. Start from [assets/SOURCES.md](assets/SOURCES.md) |
| `trailer/shots/` | yes | What drives the game in each recording |
| `trailer/recordings/`, `trailer/out/` | no | Clips with their event logs, and films. Add both to `.gitignore` |

Add the recipes from [assets/trailer.just](assets/trailer.just) when the
repository uses `just`.

## Execution

### Step 1: Brief

Read the game's README, design documents and tone guide, and look at the running
game. Fill in `BRIEF.md`; [references/story.md](references/story.md) has the
rules for a story and its captions. List what the game shows today, because a
trailer can only film that. Write about four short story drafts from different
angles and merge the best beats.

**Gate:** the story works told aloud, without captions. Show it to the user when
the tone, the audience or who may see the film is not written down anywhere.

### Step 2: Draft

Choose the music, if there will be any, and write `storyboard.json` to it, with a
`note` for each shot. Render it with `trailer.py assemble … --draft`. Slates stand in for the shots, at the real
lengths, with the real captions. Then run the cold read in
[references/story.md](references/story.md#cold-read).

**Gate:** a reader who doesn't know the game can say what happens and what the
player does. Every caption stays up long enough.

### Step 3: Film

Pick the method in [references/capture.md](references/capture.md). For a browser
game nothing has to be built:

```bash
node "${CLAUDE_SKILL_DIR}/scripts/film-page.mjs" --url http://localhost:5173/ --out trailer/recordings/flood.mp4 \
    --seconds 6 --seed 7 --ready 'window.gameReady' --drive trailer/shots/flood.mjs
```

First look at a long stretch with `--fps 1 --skip-draws` and a contact sheet, and
choose the moments. Film each shot as its own recording after that.

**Gate:** each clip has its `.jsonl` with build and seed on the first line, and
filming it twice gives the same log. When it can't, as with a live server, hang
every cut and cue on an event, and film again until the take is right.

### Step 4: Cut

Run `trailer.py assemble` without `--draft`, first with `--dry-run`. Give every
sound a line in `SOURCES.md` and name that file in the storyboard's `sources`.

**Gate:** `STATUS=OK`, or each warning has a reason.

### Step 5: Review

Look at the frames around every time in `CUTS=` with `video-frame-review`, and at
a contact sheet of the whole film. Then answer the review list in
[references/story.md](references/story.md#review). Say plainly that you haven't
heard the sound: levels can be measured, but a person has to listen.

**Gate:** `trailer.py check` passes on the final file.

### Step 6: Release

Go through [references/release.md](references/release.md): rights, what is
staged, sizes per platform, share copy. Publishing is the user's step. Deliver
the files, the staged list, and what is still open.

## Rules

- **A staged thing is written down.** Give the part a `staged` text when the game
  doesn't do by itself what the shot shows. `trailer.py` lists them. Prefer to
  build the thing into the game, or to film something else.
- **Film the game's own screen first.** A film-only camera or a hidden HUD is fine
  for a shot or two, and counts as staged. A store trailer has to show what the
  player sees.
- **Run only drive modules from this repository.** They are code, and run with your
  rights.
- **Words last.** If a shot needs its caption to be understood, change the shot.
