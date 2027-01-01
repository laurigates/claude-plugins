---
name: blender-physics
description: Rigid bodies and cloth in Blender from Python, baked headless and measured. Use when simulating falling, breaking, hanging or colliding objects, chains, flags or fabric.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-01
modified: 2027-01-01
reviewed: 2027-01-01
---

# Blender Physics

`examples/wrecking_ball.py`: a 70 kg ball on a nine-link chain breaks a wall of 104
bricks and runs into a cloth banner. Start from it; `blender-scripting` explains the
command line and the helper module.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/wrecking_ball.py" -- --out DIR --still 42
```

## Setup that carries over

- **Operators need a context override**, not a selection:
  `with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]):`
  around `rigidbody.object_add` and `rigidbody.constraint_add`.
- **The rigid body world has its own frame range**: set
  `scene.rigidbody_world.point_cache.frame_end`, and `frame_end` on each cloth's
  `point_cache`. The default 250 stops a longer shot without a message.
- **Cloth does not see rigid bodies.** Each object the cloth should touch also needs a
  `COLLISION` modifier. The coupling goes one way: the cloth never slows the ball.
- **Bake once for everything**: `bpy.ops.ptcache.bake_all(bake=True)` works headless and
  bakes both solvers in order. Check `point_cache.is_baked` afterwards.
- A chain is one `POINT` constraint on an empty per joint, with
  `disable_collisions = True` between neighbours.

## Measure it

Step through the baked frames and print numbers. The example logs how many bricks moved
at chosen frames, how far the chain stretched and the lowest brick centre (below half a
brick means it sank into the floor).

What the numbers said about common advice, in this scene:

| Change | Result |
|---|---|
| 20 substeps and 40 iterations instead of 10 and 10 | chain stretch 0.9% down to 0.0% |
| Links of 0.5 kg instead of 6 kg under the 70 kg ball | stretch 0.5%; the ball swings later |
| Bricks not asleep at the start | 1 brick moved before the hit |

The defaults were good enough to look right. Raise substeps when a measurement says so,
not in advance.
