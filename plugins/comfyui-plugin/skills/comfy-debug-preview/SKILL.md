---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-debug-preview
description: >-
  ComfyUI debug/preview nodes: show text/numbers/JSON/tensor shapes, image previews, counts, VRAM/CPU telemetry, timing. Use when inspecting a value mid-graph without changing it.
allowed-tools: Read, Grep, Glob
---

# ComfyUI debug & preview

Inspect values mid-graph without changing them: show, log, count, time.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Inspecting a value mid-graph without changing it (show/log/preview nodes) | Extracting metadata from a finished output file -> `comfy-metadata` |
| Checking VRAM/CPU/timing during a run | Computing the value being displayed -> `comfy-math-strings` |

## Node names

Tables give the **registered type**. pysssss types end in `|pysssss`, Crystools
types in ` [Crystools]`, essentials types in `+` (except `DisplayAny`); bjornulf
types start with `Bjornulf_` and easy-use types with `easy `.

## Show this value

| Value | Core node | Pack alternative |
|---|---|---|
| Anything, as text | `PreviewAny` ("Preview as Text") | `easy showAnything`, `Show any [Crystools]` |
| STRING | `PreviewAny` | `ShowText\|pysssss` |
| JSON | `PreviewAny` | `Bjornulf_ShowJson` (takes a STRING), `Show any to JSON [Crystools]` |
| Shape of an image, mask or latent tensor | none | `easy showTensorShape`, `DisplayAny` in "tensor shape" mode |
| Image | `PreviewImage` | `PreviewImageOrMask`, `FastPreview` (kjnodes) |
| Mask | `MaskPreview` | `PreviewImageOrMask` |
| Two images against each other | `ImageCompare` | |
| Image, with a mask editor and a stop switch | none | `PreviewBridge` (Impact Pack) |
| A list of FLOATs as a line graph | none | `Floats Visualizer` (yvann): returns an IMAGE |

Core `PreviewImage`, `MaskPreview`, `PreviewAny` and `SaveImage` also pass their
value on through an output, so a preview can sit **in** the wire. On older
ComfyUI versions they are end points; branch off the wire there.

`PreviewAny` prints a tensor's raw values. For the shape, use one of the nodes in
the table.

### Where the output goes

| Destination | Nodes |
|---|---|
| In the node | everything in the table |
| Server log | `ConsoleDebug+`, `DebugTensorShape+`, `Show any [Crystools]` with `console` on |
| API: `/history/<prompt_id>`, under `outputs` | `PreviewAny`, `ShowText\|pysssss` and other nodes that return UI text |
| A text file | `SaveText` (core), `DreamLogFile` (dream-project, appends) |

For a run through the API, `PreviewAny` is the simplest probe: its text is in
the history entry, so there is no log to read.

## Counts and sizes

| Need | Node | Outputs |
|---|---|---|
| Image | `GetImageSize` (core) | width, height, batch_size |
| Image, inline | `GetImageSizeAndCount` (kjnodes) | image, width, height, count |
| Mask | `GetMaskSizeAndCount` (kjnodes) | mask, width, height, count |
| Latent | `GetLatentSizeAndCount` (kjnodes) | latent, batch_size, channels, frames, height, width |
| Only the batch size, any type | `BatchCount+` | INT |
| Image files in a directory | `easy imagesCountInDirectory` | count |
| Size, orientation, transparency | `Bjornulf_ImageDetails` | from an IMAGE |
| Video file | `Bjornulf_VideoDetails` | from a path; needs ffprobe |

## System telemetry and timing

`VRAM_Debug`, `TimerNodeKJ`, `Stats system [Crystools]`, and how to find the
slow node: [references/telemetry-and-profiling.md](references/telemetry-and-profiling.md).

## When a preview stays empty

- **An `ExecutionBlocker` upstream.** The executor skips every node that
  receives one, previews and `PreviewBridge` included, and passes it on. The run
  still succeeds. Put the preview before the blocker, or show the BOOLEAN that
  drives it. Semantics: `comfy-conditionals`.
- **The branch was not selected.** Nodes that feed only the unselected side of a
  lazy switch do not run.
- **Nothing changed.** Cached nodes are not run again. The editor keeps showing
  their previous output.
- **`PreviewBridge.block`** is set, so it stops the path on purpose
  (`if_empty_mask`).

## Metadata inside a workflow

Reading the prompt stored in an input image: [references/inline-metadata.md](references/inline-metadata.md).
For finished files and whole directories use `comfy-metadata`.

## Recipes

[references/recipes.md](references/recipes.md): the prompt that really reaches
the encoder, timing each sampler, VRAM around a step, checking a batch's size.

## Gotchas

[references/gotchas.md](references/gotchas.md): timers, `VRAM_Debug` side
effects, log nodes that log nothing.

## Cross-refs

- `comfy-math-strings`: formatting a value before showing it.
- `comfy-flow-control`: where a preview sits on a routed path or in a loop.
- `comfy-conditionals`: predicates and blockers.
- `comfy-workflow-layout`: making a tangled graph readable.
- `comfyui-pack-live-smoke`: checking a node pack in a running instance.
