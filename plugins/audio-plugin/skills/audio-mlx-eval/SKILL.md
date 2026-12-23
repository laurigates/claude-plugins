---
name: audio-mlx-eval
description: Evaluate a TTS or audio model on Apple Silicon with mlx-audio — peak memory, real-time factor, Whisper check of tags, licence. Use when trying a big speech model on a Mac.
allowed-tools: Bash(uv venv *), Bash(uv pip install *), Bash(hf download *), Bash(df -h *), Read, Write, Grep, Glob
created: 2026-12-11
modified: 2026-12-23
reviewed: 2026-12-23
---

# Evaluate an Audio Model on Apple Silicon (MLX)

Decide whether a speech/audio model is usable locally on a Mac: does it fit,
how fast is it, does it follow the prompt, and may the output be shipped.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| A TTS/audio model has an MLX port (`mlx-community/*`) and you want numbers on a Mac | Producing shipped SFX/voice with small open models — `audio-local-generation` |
| Comparing quantisations or models on unified memory | Downloading to a big disk / gated repos — `tools-plugin:hf-downloads` |
| | Reading a non-standard licence — `code-quality-plugin:code-license-position` |

## Before downloading

- **Licence first.** Read the repo's LICENSE file, not just the HF metadata
  tag (they can disagree). Note: commercial terms, revenue caps, attribution
  notice, voice-cloning consent, "no training on output".
- **Disk**: the 4-bit MLX snapshot of a 35B MoE TTS was 23.8 GB. Check free
  space (`df -h ~`) against the snapshot size plus ~10% before starting; reclaim
  rebuildable caches (cargo `target/`, uv/npm/brew caches) if short.
- **Memory**: model weights + activations must fit unified memory with room
  for the OS. A 4-bit 35B-A3B model peaked at 28.3 GB MLX / 37.2 GB process
  footprint on a 48 GB machine.

## Setup

```bash
uv venv -p 3.12 .venv
uv pip install --python .venv mlx-audio
hf download <repo> --revision <sha>        # pin by commit
```

- **Load offline by snapshot path**, not repo id. Downloading by sha leaves no
  `refs/main`, so `load("<repo>")` with `HF_HUB_OFFLINE=1` raises
  `LocalEntryNotFoundError`. Pass
  `~/.cache/huggingface/hub/models--<org>--<name>/snapshots/<sha>`.
- Record versions: `mlx-audio`, `mlx`, Python, model revision.

## Measure

One process, model loaded once, a fixed prompt set covering what you need
(short non-verbal bits, bracket tags like `[laughs]`, multi-speaker, each
target language). Per clip:

```python
from mlx_audio.tts.utils import load
model = load(snapshot_path)              # once, outside the timing

mx.random.seed(1)
mx.reset_peak_memory()
t0 = time.perf_counter()
results = list(model.generate(text=text))   # a generator: no work until consumed
audio = mx.concatenate([r.audio for r in results])
mx.eval(audio)                           # MLX is lazy: force it inside the timing
wall = time.perf_counter() - t0
peak_gb = mx.get_peak_memory() / 1e9
audio_s = audio.size / results[0].sample_rate   # write the WAV at this rate
```

- Real-time factor = audio seconds / wall seconds. **Exclude the first clip**
  or report it separately: it includes Metal kernel compilation.
- Whole run: wrap in `/usr/bin/time -l` for peak memory footprint. Max RSS
  understates use because weights are memory-mapped.
- Sanity per clip: max |sample| < 1.0 (no clipping), fraction of 10 ms frames
  above ~0.02 amplitude (not silent), duration plausible for the text.

## Check prompt-following with Whisper

Transcribe each clip (MLX Whisper, `language=` set per clip) to catch tags or
speaker markers being read aloud and to check other languages. Use
`mlx-community/whisper-large-v3-turbo-asr-fp16`; the plain
`whisper-large-v3-turbo` repo has no tokenizer files (`Processor not found`).
Whisper cannot judge non-verbal sounds: a laugh transcribes as noise or
nothing. Duration is the better hint there.

## Report

A results file next to the clips: setup table (versions, revision, reference
voice or none, sampling, seed), a per-clip table (text, wall, audio s, peak GB,
transcript, tag verdict), whole-run numbers, issues hit and their fixes, and an
explicit **"still needs a human listen"** list (voice quality, accent,
distinct speakers, clipped starts). Numbers verbatim; the listen is the
person's call, not the agent's.

Without a reference clip, a voice-cloning TTS picks a different voice per clip;
use one reference per character for consistency, and only with consent.
