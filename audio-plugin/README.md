# audio-plugin

Generating and evaluating audio with local models: reproducible sound effects
and wordless vocal bits for games and apps, and measuring whether a large
speech model is usable on an Apple Silicon Mac.

## Skills

| Skill | Description |
|-------|-------------|
| [audio-local-generation](skills/audio-local-generation/SKILL.md) | SFX and wordless voice from MOSS-SoundEffect and Dia2: catalog → takes → picked clip, levelling, credits, and the measured memory/latent gotchas |
| [audio-mlx-eval](skills/audio-mlx-eval/SKILL.md) | Evaluate a TTS/audio model on a Mac with mlx-audio: licence and disk first, offline load by snapshot, peak memory, real-time factor, Whisper check of tags |

## When to Use

| Scenario | Skill |
|----------|-------|
| A game needs placeholder or shippable SFX and grunts/giggles | `audio-local-generation` |
| A MOSS batch OOMs or outputs noise | `audio-local-generation` |
| Trying an `mlx-community` TTS model on a Mac | `audio-mlx-eval` |

## Requirements

- `uv`, `ffmpeg`; PyTorch (CPU, CUDA or MPS) for generation
- Apple Silicon with enough unified memory for MLX evaluation
