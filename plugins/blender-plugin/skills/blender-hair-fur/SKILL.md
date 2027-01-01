---
name: blender-hair-fur
description: Hair and fur in Blender 5.x with the bundled hair node groups and Hair Dynamics, from Python. Use when adding fur, hair, grass or fuzz, or when hair does not move with physics.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-01
modified: 2027-01-01
reviewed: 2027-01-01
---

# Blender Hair and Fur

`examples/fur_creature.py`: a hopping creature with about 30,000 simulated hairs. It uses
a Curves object with the node groups that ship with Blender, not the old particle hair.
`blender-scripting` explains the command line and the helper module.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/fur_creature.py" -- --out DIR --still 30
```

## The stack, in order

```python
curves = bpy.data.hair_curves.new("Fur")          # object type CURVES
curves.surface, curves.surface_uv_map = body, "UVMap"
body.add_rest_position_attribute = True
kit.add_nodes(fur, "Generate Hair Curves", Surface_Source="Object", Surface=body, Density=2500.0, ...)
kit.add_nodes(fur, "Hair Dynamics", Mode="Physics (Experimental)", ...)
kit.add_nodes(fur, "Clump Hair Curves", ...)      # then noise, frizz, trim
kit.add_nodes(fur, "Set Hair Curve Profile", Radius=0.0028)
```

`kit.add_nodes` appends the group from `datafiles/assets/nodes/` and sets inputs by name.
Styling comes after the dynamics, so clumps are made from the moved hair and stay cheap to
change: only the simulation is baked.

## Traps

- **Hair Dynamics does no physics by default.** Its `Mode` starts at `Animation`, which
  only follows the surface. It bakes, reports `FINISHED` and nothing sways. Set
  `"Physics (Experimental)"`.
- **Prove that it moved.** `measure()` in the example prints the mean height of
  the tips relative to their roots (`tip_height`) at several frames. With the wrong mode every frame gave 0.015; with
  physics it ran from -0.40 to +0.06.
- **Hair roots are stored as UV coordinates.** The surface needs a UV map without
  overlaps, or hairs land in the wrong place.
- **Bake before rendering**: `object.simulation_nodes_cache_bake(selected=True)` with the
  hair object in a context override, after setting `bake_target = "DISK"` and
  `bake_directory` on the modifier.
- **Several inputs share one name** (`Surface` is a geometry and an object). Match by
  type, not by the first hit.
- Menu inputs take the label shown in the interface, such as `"Object"`.

## Look

- Colour the skin close to the hair root. Skin shows through at any affordable density;
  600 hairs per square metre over dark skin read as spines, 2,500 over matching skin as fur.
- Clump (0.75) gives the fur its depth; frizz and random length take away the plastic look.
- Principled Hair BSDF with a root-to-tip ramp from `Hair Info > Intercept`.
- A `Density Mask` attribute on the surface keeps eyes, mouth and soles bare.
