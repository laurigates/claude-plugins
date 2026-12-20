---
name: in-app-feedback-loop
description: In-app dev feedback loop - a hotkey captures screenshot, note and repro state into a queue an agent fixes. Use when building games, web, mobile or desktop apps.
allowed-tools: Read, Edit, Write, Grep, Glob, TodoWrite
created: 2026-12-17
modified: 2026-12-17
reviewed: 2026-12-17
---

# In-App Feedback Loop

When an agent builds something the user tests by using it — a game, a web UI,
a mobile app, a device — most of the loop's time goes into *describing* what
went wrong: stop, screenshot, switch to the agent, write "the menu top-left
slides and the character clips into the wall", switch back. The description
is lossy, and the state that produced the bug is gone by the time the agent
reads it.

The fix is to capture **at the point of observation**: one key press inside
the running app grabs what the user sees plus the state that produced it,
takes a one-line note, and drops all of it into a queue the agent works
through. The user never leaves the app; the agent gets evidence instead of
a paraphrase.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| A human is manually testing an app the agent is changing, and bug reports are the slow part | The value is a continuous tuning parameter only the user can judge — `expose-tunable-knob` |
| Bugs are visual or stateful (layout, animation, collision, a stuck entity) and hard to put in words | The check is automatable — write a Playwright / screenshot regression test instead |
| The user wants to batch notes during a play- or test-session and have them fixed afterwards | The check must run on the user's machine and report back once — `local-run-handoff` |

## The loop

```
capture (in app) ──► queue (note + artifacts) ──► processor (agent) ──► one commit per note
```

Every implementation has these three parts. Pick one option per part; the
note format between them stays the same, so parts can be swapped later
(add a phone capture surface without touching the processor).

| Part | Options | Default |
|---|---|---|
| **Capture** | In-app hotkey overlay · dev-only floating button (web) · shake / debug menu (mobile) · OS-level hotkey (no app code) · log "mark" (headless, CLI, embedded) | In-app hotkey: it can read app state, the others mostly cannot |
| **Queue** | Gitignored folder in the repo (`.devnotes/`) · issue tracker · paste into the live session | Folder: local, no network, trivially idempotent |
| **Processor** | Slash command run in the open agent session · headless `claude -p` watcher · scheduled batch | Slash command: a human sees each fix land |

Platform-specific capture recipes, the note schema and a processor prompt
template are in [REFERENCE.md](REFERENCE.md).

## Invariants

These hold for every engine, framework and platform:

1. **Dev builds only.** The capture code, its hotkey and its endpoint compile
   or register only behind the project's existing dev/debug flag. Verify by
   building the release target and confirming the symbol or route is absent.
2. **Screenshot before the overlay.** Grab the frame first, then open the note
   UI; otherwise the note window is in the shot.
3. **Isolate input while the overlay is open.** Typing a note must not move
   the player, submit a form or fire shortcuts. Pause or swallow game/app
   input; the cancel key resumes exactly where it was.
4. **Carry the build identity.** Every note records the commit hash and
   whether the tree was dirty. A note from an older build is triaged against
   that build, not HEAD.
5. **Carry reproduction state, not only pixels.** Whatever makes the moment
   reproducible: scene/route, seed, camera, player position, a save-state or
   serialized store, the last N log lines. A screenshot shows *what*; state
   lets the agent reproduce *why* and test its own fix.
6. **Downscale or crop the image.** A full 4K frame costs tokens and buries
   the problem; cap the long edge (≈1280 px) or let the user drag a region.
7. **Queue is gitignored and processing is idempotent.** Each note carries a
   `status` (`new` → `processing` → `done` / `failed`); the processor claims
   by status, so no note is handled twice and a crash leaves a visible
   `processing` entry, not a silent loss.
8. **One commit per note, citing the note.** Any single fix reverts alone.
   The message cites the note id; it quotes the note text only after a check
   for secrets and personal data, because commit history outlives the queue.
   The processor writes its summary back into the note.
9. **Headless processors get a tool allowlist.** A watcher that runs
   `claude -p` per note passes `--allowedTools` scoped to edit, read and the
   project's test command — never an open permission mode.

## Execution

Execute this setup when asked to add the loop to a project:

1. **Detect the stack** from the project files: engine or framework, language,
   input system, UI layer, the existing dev/debug build flag. State it.
2. **Check the hotkey.** Search input maps and keybinding code for the chosen
   key (F1/F8/F12 are common defaults, and often taken). Propose a free one.
3. **Propose one option per part** (capture, queue, processor) with a sentence
   each on why, and the state fields this app can supply (invariant 5).
   Wait for approval before writing code.
4. **Implement capture** behind the dev flag, honouring invariants 1–6. Write
   notes in the schema from REFERENCE.md.
5. **Gitignore the queue** and add the processor (slash command or watcher)
   with the claim/commit/summary behaviour of invariants 7–9.
6. **Run it once end to end**: launch the dev build, capture a note against a
   deliberately broken element, process it, and confirm a commit landed with
   the note in its message and the note marked `done`. Then build the release
   target and confirm the capture code is absent (invariant 1).
7. Report what was wired, the hotkey, the queue path and the e2e result.

## Variations worth offering

- **Voice notes**: hold the hotkey to record, transcribe locally after the
  session; the user never types mid-play.
- **Annotation**: draw a box or arrow on the frozen frame before sending.
- **Batch mode**: notes pile up during a session; the processor runs once at
  the end, which costs fewer agent turns than one run per note.
- **Live state endpoint** instead of snapshots: a dev-only API or MCP server
  the agent queries for current state; pair it with capture for visuals.
- **Self-verification**: when a save-state is attached, the processor loads
  it after the fix and checks the reported symptom is gone.
