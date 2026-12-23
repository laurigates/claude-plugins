# ComfyUI conditionals — Recipes

Worked predicate → branch graphs. Entry point: [`../SKILL.md`](../SKILL.md) § Recipes.

## Skip a face detailer when no face is detected

```
LoadImage ─┬─► detector ─► MASK ─► ImpactIsNotEmptyMask ─ BOOLEAN ─┐
           │                                                       ▼ continue
           └──────────────────────────────────────► easy blocker (in) ─► detailer ─► SaveImage
```

An empty mask gives False, the blocker fires, and the detailer and `SaveImage`
are skipped without an error. If the undetailed image should still be saved,
replace the blocker with `ComfySwitchNode`: detailer output on `on_true`, the
original image on `on_false`.

## Gate on several criteria

Run the upscale chain only when the image is wide, the optional reference mask
is not empty, and the encoder is not SDXL:

```
GetImageSize ─ width ─► ComfyMathExpression "a > 1024" ─ BOOL ─┐
ImpactIsNotEmptyMask ─ BOOLEAN ────────────────────────────────┼─► ComfyAndNode ─► ComfySwitchNode.switch
easy isSDXL ─ BOOLEAN ─► ComfyNotNode ─────────────────────────┘                     on_true  = upscale chain
                                                                                     on_false = original image
```

`ComfySwitchNode` is lazy, so the upscale chain does not run when any criterion
is False. The probes themselves always run.

## Reuse a result between runs

ComfyUI already skips a node whose inputs did not change since the last run, so
a graph does not need a "does the cached file exist" branch for that. Such a
branch does not work with `LoadImage` either: the first run is rejected because
the file is missing, even though the branch is not selected.
