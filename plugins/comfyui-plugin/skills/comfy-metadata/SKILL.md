---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-metadata
description: >-
  Extract/analyze ComfyUI metadata embedded in output files - PNG tEXt, WebP EXIF, MP4/WebM container, .latent safetensors. Use when figuring out what prompt/settings produced a file, or comparing runs.
allowed-tools: Bash(.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py *), Bash(jq *), Bash(ffmpeg *), Bash(magick *), Read, Grep, Glob
---

# ComfyUI output metadata

ComfyUI's save nodes embed the **API-form prompt** and, for runs queued
from the UI, the **UI-form workflow** that produced the file. The encoding
varies by file format and by which save node wrote it. This skill says
*where* the data lives, *how* to read it back, and ships a small Python
toolkit that reads every format in the table.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Figuring out what prompt/settings produced an existing output file | Inspecting a *live* in-graph value during a run -> `comfy-debug-preview` |
| Scanning, organizing, or comparing a directory of outputs | Auto-arranging the layout of a workflow JSON -> `comfy-workflow-layout` |

## Quick reference

| Format | Saved by | Where the JSON lives | Encoding |
|---|---|---|---|
| **PNG** still | core `SaveImage`, `SaveImageAdvanced`; VideoHelperSuite's first-frame PNG | `tEXt` chunks (PIL `Image.info["prompt"]` and `["workflow"]`) | each value is a JSON string |
| **Animated PNG** | core `SaveAnimatedPNG` | private `comf` chunks after the image data; PIL does **not** surface them | `key\0json` per chunk |
| **WebP** still + animated | core `SaveAnimatedWEBP` | EXIF tags: `0x0110` (Model) holds `"prompt:<json>"`, `0x010F` (Make) holds `"workflow:<json>"`, lower tags hold further `extra_pnginfo` keys | one EXIF string per key, `"key:json"` prefix |
| **AVIF** | core `SaveImageAdvanced` | same EXIF tags as WebP | same as WebP |
| **EXR** | core `SaveImageAdvanced` | `string` attributes in the OpenEXR header | each value is a JSON string |
| **MP4 / MOV** | core `SaveVideo`, current VideoHelperSuite | Container metadata, separate keys: `prompt`, `workflow`, plus any extra | each value is a JSON string |
| **MP4 / WebM**, older files | older VideoHelperSuite | Container metadata, single key `comment` (`COMMENT` in WebM) | one JSON object: `{"prompt": "<json>", "workflow": "<json>"}` (double-encoded) |
| **WebM** | core `SaveVideo` (AV1), `SaveWEBM` | Container metadata, upper-cased: `PROMPT`, `WORKFLOW` | each value is a JSON string |
| **FLAC / MP3** | core `SaveAudio`, `SaveAudioMP3`, `SaveAudioAdvanced` | Container metadata: `prompt`, `workflow`, … | each value is a JSON string |
| **Opus** | core `SaveAudioOpus`, `SaveAudioAdvanced` | the same keys, on the **audio stream**, not the container | each value is a JSON string |
| **`.latent`** | core `SaveLatent` | safetensors header metadata: `prompt`, `workflow` | each value is a JSON string |

Kijai's WanVideoWrapper and MMAudio packs have no save node; a file named
`WanVideoWrapper_*.mp4` was written by VideoHelperSuite or `SaveVideo`.

The library handles all of these uniformly. See [REFERENCE.md](REFERENCE.md)
for code anchors, exact byte-level details, and edge cases (the
`_create_webp_metadata` EXIF tag walk, `extra_pnginfo` keys beyond
`workflow`, the double-encoded `comment` format, SVG and GLB files, which
the toolkit does not read).

## Toolkit

`scripts/comfy_meta.py` is a single self-contained Python file. It works
as both a library and a CLI with four subcommands. It uses **PIL** (for
PNG/WebP/AVIF), **PyAV** (for video and audio), and **safetensors** (for
`.latent`), each imported only when a file of that format is read. A
ComfyUI install's `.venv/` already has all three, so run the script with
that interpreter from the ComfyUI root:

```sh
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py <subcommand> ...
```

### Library use (batch scripts)

For batch work over many files (renaming, indexing, clustering), import `comfy_meta` directly instead of calling the CLI per file — the `sys.path` setup and an `extract()` / `summarize()` loop are in [references/library-use.md](references/library-use.md).

### The UI workflow half is useful too

`extract()["workflow"]` carries data `summarize()` drops — save-node `filename_prefix` widgets, node titles, group names — useful as a classification signal; example in [references/library-use.md](references/library-use.md).

### `extract` — dump the embedded JSON

```sh
# Both prompt + workflow as one JSON object on stdout
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py extract output/WanVideoWrapper_I2V_00001.png

# Just one half (suitable for piping to jq)
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py extract -k prompt   path/to.png | jq .
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py extract -k workflow path/to.mp4  | jq '.nodes | length'

# Recover the workflow of a downloaded file as a workflow JSON for the UI:
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py extract -k workflow some.mp4 > user/default/workflows/recovered.json
```

### `summary` — analysis-friendly settings

The summarizer walks the API-form prompt and pulls out the fields that
actually matter for "what was different between run A and run B": model,
text encoders, VAE, every sampler invocation (sampler/scheduler/steps/
cfg/denoise/seed), latent dims, num_frames, every LoRA + strength, and
the positive/negative prompt text.

```sh
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py summary output/WanVideoWrapper_I2V_00001.mp4
```

Output is JSON; use `-p` for a human-readable two-column print instead.

### `scan` — index a directory into JSONL

Walk a tree (recursively by default) and emit one JSON record per output
file. Use this to build a queryable index of every render on disk.

```sh
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py scan output/ -o /tmp/runs.jsonl

# Then analyze with jq:
jq -r '[.path, .summary.steps, .summary.cfg, .summary.sampler] | @tsv' /tmp/runs.jsonl

# Group by sampler+steps+cfg to see what combinations were used:
jq -s 'group_by(.summary.sampler+"|"+(.summary.steps|tostring)+"|"+(.summary.cfg|tostring))
       | map({key: .[0].summary | "\(.sampler) steps=\(.steps) cfg=\(.cfg)", count: length})' \
  /tmp/runs.jsonl
```

Files of a known type without embedded metadata (e.g. photos in the same
tree) get `{"path": "...", "error": "no metadata"}`; other file types are
left out.

### `diff` — what changed between two runs

```sh
.venv/bin/python ${CLAUDE_SKILL_DIR}/scripts/comfy_meta.py diff a.mp4 b.mp4
```

Prints a unified diff of the summarized settings. Useful when one of two
near-identical workflows produced a better result and you want to see
which knob actually moved.

## What the summary captures

```text
models [list]: UNETLoader.unet_name / CheckpointLoaderSimple.ckpt_name
              / WanVideoModelLoader.model
text_encoders [list]: CLIPLoader / DualCLIPLoader / TripleCLIPLoader
              / LoadWanVideoT5TextEncoder / TextEncoderLoaderHiDream …
vaes [list]:  VAELoader.vae_name / WanVideoVAELoader.model_name
samplers [list]: every KSampler / KSamplerAdvanced / WanVideoSampler /
              WanVideoSamplerv2 / SamplerCustom(Advanced) — each with
              {sampler, scheduler, steps, cfg, denoise, seed, start_step,
               end_step, add_noise} as found
width, height: from EmptyLatentImage / EmptySD3LatentImage /
              EmptyMochiLatentVideo / WanVideoEmptyEmbeds / etc.
num_frames:   from WanVideoEmptyEmbeds.num_frames / Empty*Video.length
loras [list]: every LoraLoader / LoraLoaderModelOnly / WanVideoLoraSelect
              entry and each enabled Power Lora Loader (rgthree) row — {name, model_strength, clip_strength}
shift:        ModelSamplingAuraFlow / ModelSamplingSD3 / WanVideoSampler
positive [list], negative [list]: text typed into CLIPTextEncode-style
              nodes; negative when the node feeds only `negative` inputs or
              its title says so
```

Heuristic, not exhaustive. A value that arrives through a link (a prompt
from a string node, a width from a math node) is reported as null or left
out. Node types the summarizer does not know are still in the raw `prompt`
half of `extract`; to support one, add it to the class tables at the top of
the summarizer section in `comfy_meta.py` (`_MODEL_LOADERS`,
`_LORA_LOADERS`, `_AUX_SAMPLER_FIELDS`, …).

## When the toolkit returns "no metadata"

A few cases that look like ComfyUI outputs but lack the JSON:

- **ComfyUI launched with `--disable-metadata`** — the save nodes
  short-circuit before adding tEXt/EXIF/container tags.
- **Passed through ffmpeg into MP4 or MOV** — the muxer writes only the
  tag names it knows, so `prompt`/`workflow` are dropped even with
  `-c copy` or `-map_metadata 0`. Add `-movflags use_metadata_tags` to keep
  them. A `comment` tag, and any tag in WebM, survives without the flag,
  re-encoded or not.
- **Re-saved through an image editor** (Affinity, Photoshop, GIMP) —
  most strip tEXt chunks and rewrite EXIF.
- **Output from a frontend that bypasses save nodes** (custom HTTP
  pipelines, Hugging Face Spaces wrapping ComfyUI, …).

`mv` and `cp` keep the metadata; only a tool that rewrites the file can
drop it.

## Privacy note

The embedded `prompt` JSON contains **the full positive and negative
text prompts**, the exact `seed`, file paths to LoRAs/checkpoints/VAEs
(which can leak local directory structure and names, as in
`loras/<client>/<person>_v1.safetensors`), and sometimes
authoring metadata in `extra_pnginfo`. Before sharing a ComfyUI output
file publicly, decide whether you want to ship the metadata with it.

To strip metadata:

- **PNG**: `oxipng --strip safe file.png` (in place, lossless; keeps colorspace, strips text)
- **WebP**: `webpmux -strip exif in.webp -o out.webp` (lossless), or `magick in.webp -strip out.webp` (re-encodes)
- **MP4/WebM/audio**: `ffmpeg -i in.mp4 -c copy -map_metadata -1 out.mp4`; for Opus use `-map_metadata:s:a -1`

Run `extract` on the result to confirm it is empty. To write no metadata at
all, start the ComfyUI server with `--disable-metadata`; the toolkit then has
nothing to read.

## Related skills

- `comfy-workflow-layout` — once you've extracted a workflow with
  `extract -k workflow`, run it through that skill's bundled script to
  tidy node positions before importing.
- `comfy-cli` — `comfy node install-deps --workflow <file.json>` installs
  the missing custom nodes of a workflow; write `extract -k workflow` to a
  file and pass that.
