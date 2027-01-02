---
name: blender-grease-pencil
description: 2D drawn animation in Blender by script with Grease Pencil 3: strokes, fills, boiling lines, drawings in a 3D set. Use when animating a cartoon or line art, or when fills do not show.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-02
modified: 2027-01-02
reviewed: 2027-01-02
---

# Blender Grease Pencil

`examples/hop.py`: a drawn character runs across a 3D desk, hops onto a stack of books and
waves. All 66 drawings are computed.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/hop.py" -- --out DIR --sheet
```

## Drawing from Python (Blender 5.x)

```python
pencil = bpy.data.grease_pencils.new("Character")
drawing = pencil.layers.new("Body").frames.new(1).drawing
drawing.add_strokes([12])  # one stroke of 12 points
stroke = drawing.strokes[-1]
stroke.cyclic, stroke.fill_id, stroke.hide_stroke = True, 1, False
stroke.points[0].position, stroke.points[0].radius = (0, 0, 1), 0.01
```

A material needs `bpy.data.materials.create_gpencil_data(mat)`; its colours are
`mat.grease_pencil.color` and `.fill_color`.

## Traps

- **A new stroke has no fill.** `fill_id` starts at 0, which means "a line". The
  material's `show_fill` does not change that. Give each filled shape its own number.
- **The outline stays although the material hides it.** Set `stroke.hide_stroke`.
- **A layer keeps its last drawing** until the next one. Where something disappears,
  insert an empty drawing.
- **Cycles casts no shadow from a drawing.** Draw one: a flat, half-transparent ellipse a
  few millimetres over the ground, smaller and fainter as the character rises.
- **AgX greys the ink.** Use the `Standard` view transform, and weaker lights than AgX
  needs.
- **Turn off `layer.use_lights`** for flat colour.

## What makes it look drawn

| Want | How |
|---|---|
| Hand-drawn timing | A new drawing every second frame |
| A living line | Shift every point a few millimetres at random, with the frame as seed |
| Pen pressure | Radius that tapers to the ends, or swells along one side of a closed shape |
| Weight | Squash before the jump and on landing, stretch in between; widen by 1/√height |
| Feet that do not slide | Step length = distance per run cycle; a planted foot moves back at the speed of the body |
| Overlap | Far limbs, body, face, near limbs on separate layers |
| Follow-through | A scarf as a chain of points that lags behind the neck |

Keep the acting in one function that returns numbers for a frame, and the drawing in
another. Timing can then change without touching a shape.
