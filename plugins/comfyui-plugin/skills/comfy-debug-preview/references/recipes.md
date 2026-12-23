# ComfyUI debug & preview — Recipes

Worked inspection graphs. Entry point: [`../SKILL.md`](../SKILL.md) § Recipes.

## What prompt reaches the encoder?

```
(wildcards, triggers, string nodes) ─► PreviewAny ─► CLIPTextEncode
```

`PreviewAny` shows the final string and passes it on. Unresolved wildcards
(`__styles__`) and empty trigger words are visible at once.

## Time each sampler

```
latent ─► TimerNodeKJ (start) ─ any_output ─► KSampler ─► TimerNodeKJ (stop) ─ any_output ─► (next stage)
                  └──────────── timer ─────────────────────► timer    └─ time (ms) ─► PreviewAny
```

Use one pair per sampler. The time includes everything that runs between the two
nodes, model loading included, so ignore the first run after a model change.

## VRAM around a step

```
latent ─► VRAM_Debug ─► KSampler ─► VRAM_Debug ─► VAEDecode
             └─ freemem_before ─► PreviewAny   └─ freemem_before ─► PreviewAny
```

Use the `any_input` and `any_output` sockets, with `empty_cache` and `gc_collect`
off.

## Check a batch before sampling

```
images ─► GetImageSize ─ batch_size ─► PreviewAny
```

Select `PreviewAny` and queue only that output node, so that the sampler does not
run. If the count is right, queue the whole graph.
