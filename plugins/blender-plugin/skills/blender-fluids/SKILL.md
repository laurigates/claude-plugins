---
name: blender-fluids
description: Mantaflow liquid, fire and smoke in Blender from Python, baked headless. Use when simulating water, splashes, foam, pouring, flames or smoke, or when a fluid bake comes out empty.
allowed-tools: Bash(blender *), Bash(du *), Read, Write, Edit
created: 2027-01-01
modified: 2027-01-01
reviewed: 2027-01-01
---

# Blender Fluids

`examples/fluids.py --kind liquid|fire`: a dam break over an obstacle with foam, and a
log fire with smoke. `blender-scripting` explains the command line and the helper module.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/fluids.py" -- --out DIR --kind liquid --res 64 --still 30
```

Count the baked files afterwards: `du -sh DIR/cache_*`.

## Traps

- **A bake can report success and hold one frame.** `domain.cache_type` defaults to
  `REPLAY`, where `fluid.bake_all()` returns `FINISHED` after writing one frame. Set
  `"ALL"` or `"MODULAR"` and count the files in `cache_directory`.
- **Set `fluid_type` before reading settings.** `modifier.domain_settings` is `None`
  until `modifier.fluid_type = "DOMAIN"`.
- **Do not render every particle system on the domain.** One is named `Liquid`: the
  particles the surface is built from. Given a render object it fills the water with
  specks. Set its `render_type` to `NONE` and style only `Spray + Foam`.
- **Glass resting on a floor renders black.** Leave the tank open at the bottom and
  raise it a few millimetres.
- **A bake writes `waveletNoiseTile.bin` into the working directory**, whatever
  `cache_directory` says. Delete it, and do not commit it.
- **Set `cache_directory` yourself.** The default is a temporary folder.
- `bake_all` needs the domain as active object:
  `temp_override(object=d, active_object=d, selected_objects=[d])`.

## Settings that shaped the result

| Want | Setting |
|---|---|
| Clean flow round curved obstacles | `use_fractions = True` |
| Finer surface without a finer simulation | `mesh_scale = 2` |
| Taller flames | lower `burning_rate` (0.4), more `fuel_amount` |
| Flame colour, not a white blob | drive emission from the `flame` attribute through a colour ramp; strength about 11 |
| Less empty space to compute | `use_adaptive_domain = True` (gas only) |

Water needs something to refract: a bright sky, a visible floor and an object in it.

## Cost

Resolution is cells along the longest side. 64 with foam, 72 frames: 27 s and 0.8 GB,
most of it particles. Fire at 64 with noise: 11 s and 30 MB. (12-core CPU; Mantaflow
does not use the GPU.) Find the framing and materials at 64, then raise it: doubling
gives eight times the cells. The motion changes with resolution, so choose the
still frame again.
