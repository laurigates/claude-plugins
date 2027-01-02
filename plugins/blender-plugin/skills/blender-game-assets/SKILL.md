---
name: blender-game-assets
description: Game-ready assets from Blender by script: high-to-low baking, packed PBR textures, GLB export with animation. Use when baking normal maps, exporting glTF, or when a bake is black or never ends.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-02
modified: 2027-01-02
reviewed: 2027-01-02
---

# Blender Game Assets

`examples/chest.py`: a treasure chest of 397,796 triangles becomes one of 166 with three
textures and a lid animation. The script exports a GLB, imports it back, checks it, and
films both beside each other.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/chest.py" -- --out DIR --still 70 --size 1024
```

Look at `chest_color.png`, `chest_normal.png` and `chest_orm.png` before the render: bake
faults are easier to see there.

## Traps

- **Hundreds of selected objects make a bake crawl.** With about 600 parts the first map
  was not finished after 10 minutes. Joined into one mesh per baked part, a map takes
  1 to 3 s.
- **A `DIFFUSE` colour bake is black where Metallic is 1.** Connect Base Color, Roughness
  and Metallic to an Emission shader in turn and bake `EMIT`.
- **Neighbours end up in the texture.** Coins that touched the walls were baked onto the
  wood. Bake each part on its own and move the others away first.
- **Olive patches in the normal map** are rays that hit a back side. Either a face of the
  low model points inward (`bmesh.ops.recalc_face_normals` on a closed mesh), or the
  detail stands further out than `cage_extrusion`.
- **`use_clear` wipes the image on every call.** Use it for the first part only.
- **The bake writes to the active image node**, not to the one that is connected.
- **Importing a GLB can fail on your own node group.** Occlusion is exported from a group
  named `glTF Material Output`. The importer reuses a group of that name and stops with
  `KeyError: "Iridescence Factor"` if it has only your socket. Rename yours first.

## What glTF expects

| Texture | Content | Color space |
|---|---|---|
| Base color | Colour without light | sRGB |
| ORM | Red occlusion, green roughness, blue metallic, in one image | Non-Color |
| Normal | Tangent space, +Y up (the Blender default) | Non-Color |

## Check the result

Import the GLB in the same script and assert the triangle count, the number of textures
and that an object is animated. An exported file says nothing about what was left out.

## Cost

The GLB is 3.3 MB, nearly all textures: at `--size 512` a quarter of the pixels remain.
