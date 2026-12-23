---
name: audio-local-generation
description: Generate sound effects and wordless voice locally with open models (MOSS-SoundEffect, Dia2) on CPU, CUDA or MPS. Use when making reproducible SFX or vocal bits for a game or app.
allowed-tools: Bash(uv venv *), Bash(uv pip install *), Bash(ffmpeg *), Bash(ffprobe *), Read, Write, Edit, Grep, Glob
created: 2026-12-11
modified: 2026-12-23
reviewed: 2026-12-23
---

# Local Audio Generation (SFX + wordless voice)

Placeholder-to-shippable sound effects and short non-verbal vocals ("hup",
giggles, grunts) from open text-to-audio models, run locally and reproducibly.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Rendering SFX or vocal bits from text with local open weights | Evaluating a large TTS model on Apple Silicon — `audio-mlx-eval` |
| Setting up a catalog so clips can be regenerated and credited | Downloading the weights to a big disk — `tools-plugin:hf-downloads` |
| A batch OOMs, produces noise, or runs far slower than expected | Vetting an unusual model licence — `code-quality-plugin:code-license-position` |

## Shape that works: catalog → takes → picked clip

Keep one catalog file (TOML) as the only source of shipped audio. Per sound:
`id`, `model`, `prompt`, `seconds`, `seeds` (2 takes is a good default),
`pick`, optional `gain_db`. Then three commands:

1. **gen**: render one take per seed to an untracked cache
   (`raw/<id>/<id>_seed<N>.wav`) plus a JSON sidecar with model repo,
   **HF revision**, code commit, licence, prompt, seed, steps, device. Skip
   takes that already exist so reruns are cheap.
2. **listen + pick**: a human chooses the take; set `pick`.
3. **post**: trim silence, short fade (~8 ms), level, encode (Ogg Vorbis
   `-q:a 5` is plenty), and regenerate a credits file from the sidecars.
   Commit the encoded clip, the catalog and the credits together; raw takes
   stay out of git.

Levelling that suits short SFX: gain to a target **active** RMS (RMS over the
louder half of 20 ms blocks, e.g. -20 dBFS) so silence does not drag the level,
then scale down to a peak ceiling (-1 dBFS). Plain whole-clip RMS over-boosts
clips with tails.

Pin weights by HF revision and model code by commit. Model code from git (not
PyPI) moves fast and breaks between commits.

## Models

| Model | Use | Licence | Notes |
|---|---|---|---|
| MOSS-SoundEffect v2.0 (`OpenMOSS-Team/MOSS-SoundEffect-v2.0`, code in `OpenMOSS/MOSS-TTS`) | SFX, 48 kHz | Apache-2.0 | 1.3B DiT + Qwen3-1.7B text encoder + DAC VAE, ~11 GB download |
| Dia2-2B (`nari-labs/Dia2-2B`, code `nari-labs/dia2`) | Wordless voice from a `[S1]` script | Apache-2.0; decodes through Kyutai Mimi (CC-BY-4.0: credit it) | CUDA-first upstream; runs on CPU in fp32 |
| Chatterbox | Fallback voice | MIT | |

MOSS and Dia2 pin conflicting numpy versions: give each its own venv
(`uv venv`), CPU torch wheels from `download.pytorch.org/whl/cpu` on Linux
without a GPU.

```bash
uv venv -p 3.12 .venv-moss
uv pip install --python .venv-moss --index-url https://download.pytorch.org/whl/cpu torch torchaudio
uv venv -p 3.12 .venv-dia2
ffmpeg -v error -y -i take.wav -c:a libvorbis -q:a 5 clip.ogg
ffprobe -v error -show_entries format=duration -of csv=p=0 clip.ogg
```

## MOSS-SoundEffect gotchas (measured)

- **It always needs the full 30 s latent.** It was trained on a fixed 30 s
  window; asking for a shorter latent produces broadband noise. So a 1 s clip
  costs as much as 30 s: ~230-270 s per take at 40 steps on a 4-core CPU.
  CUDA/MPS are far faster. Generate 30 s, keep the first N seconds.
- **Crop latents before VAE decode.** Wrap `vae.decode` to slice
  `latents[..., :frames]` (50 latent frames/s at 48 kHz, plus ~10 frames
  margin). Decoding the full 30 s wastes time and memory.
- **Store DiT parameters in bf16.** Upstream keeps the DiT in fp32 and relies
  on CUDA autocast; on CPU that is 5.6 GB wasted. Convert *parameters only*:
  the RoPE `freqs` buffer is complex and must stay complex.
- **Return memory between takes**: `gc.collect()` then
  `ctypes.CDLL("libc.so.6").malloc_trim(0)` (Linux). Without all three fixes RSS
  creeps to ~14 GB over a batch and the process is OOM-killed; with them a long
  CPU batch stays near 10 GB.
- Set `TORCHDYNAMO_DISABLE=1` and `torch.set_num_threads(os.cpu_count())` on CPU.

## Dia2 gotchas

- No seed argument: call `torch.manual_seed(seed)` before each `generate`.
- ~20 s per short take on CPU fp32; bf16 only on CUDA.
- Load with `Dia2.from_local(config.json, model.safetensors, tokenizer_id=...,
  mimi_id=..., device="cpu", dtype="float32")`, ids from the snapshot's
  `dia2_assets.json`. `device` defaults to `"cuda"`.

## Operational constraints

- **Do not run a MOSS batch next to a big compile** (cargo, C++) on a
  ≤16 GB machine: the two together OOM-kill the generator.
- Watching a background batch: `pgrep -f "<cli> gen"` inside a shell wait loop
  matches the loop's own command line and never exits. Match on the venv
  interpreter path or keep the PID.
- Prompts describe the sound, not a franchise or a recognisable product sound.
- Ship output only from permissive models (Apache/MIT-class). Non-commercial or
  research-licensed models need an explicit, recorded decision with their
  conditions (attribution notice, no consentless cloning, revenue caps).

## Verify

- Every committed clip has a credits entry with revision, commit, prompt, seed.
- Post-processed clips: peak ≤ ceiling, not silent, no clipped start
  (`ffprobe`/numpy check).
- Unit-test catalog parsing and the post step without loading any model.
