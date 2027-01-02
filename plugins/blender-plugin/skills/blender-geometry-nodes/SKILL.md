---
name: blender-geometry-nodes
description: Procedural Blender worlds from Python: geometry-nodes scattering, staged growth, flocks in simulation zones. Use when generating terrain, forests or crowds, or when scattered points flicker.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-02
modified: 2027-01-02
reviewed: 2027-01-02
---

# Blender Geometry Nodes

`examples/island.py`: an island rises from the sea, trees sprout on it and a flock of
birds circles. `blender-scripting` explains the command line and how to set modifier
inputs.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/island.py" -- --out DIR --still 100 --seed 11
```

Build trees with `Tree` from `scripts/bl_kit.py`: `t.add(kind, {"Input": value})`,
`t.math("ADD", a, b)`, `t.finish(geometry)`. Set modes such as `data_type` as keywords,
because they decide which inputs exist.

## Traps

- **Points scattered on a moving surface are dealt again every frame**, so the forest
  flickers. Scatter on the finished shape, then move the points with the same field that
  moves the ground.
- **A simulation zone advances only when frames play in order.** Before a still, or when
  a render resumes, step `scene.frame_set` through every frame from 1.
- **Every seed gives a different island.** Render four or five seeds small, compare them,
  then fix the best one as the default.
- **Slope colours need the face normal.** Store it as a face attribute; the smoothed
  normal blurs rock into grass.
- **Instances are not in the mesh statistics.** Count them in
  `evaluated_depsgraph_get().object_instances`; a count of 0 is the quickest sign of a
  broken link.

## Nodes that did the work

| Want | Nodes |
|---|---|
| Things that grow one after another | Map Range (Smoothstep) on frame minus a random delay, into the instance scale |
| No trees on cliffs or beach | A density factor from height and the Z of `True Normal` |
| A flock that keeps its distance | Index of Nearest and Sample Index: push away from the nearest neighbour |
| A flock that stays together | Field Average of position and of velocity |
| Birds that face their way | Axes to Rotation with velocity as the primary axis |
| Flapping without a rig | A V-shaped mesh, its Z scale driven from 1 to -1 |

## Cost

168 frames at 48 samples with 67 pines, 96 leafy trees, 22 rocks and 70 birds: 387 s on
an RTX 4090.
