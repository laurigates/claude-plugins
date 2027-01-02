---
name: blender-cinematography
description: Camera work and lighting in Blender by script: cuts on markers, rack focus, tracking shots, light bars in haze. Use when filming a scene with several shots or when a render looks flat.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-02
modified: 2027-01-02
reviewed: 2027-01-02
---

# Blender Cinematography

`examples/opening.py`: a chess opening in four shots: crane, tracking shot, rack focus
and push-in.

```bash
blender -b --factory-startup --python-exit-code 1 -P "${CLAUDE_SKILL_DIR}/examples/opening.py" -- --out DIR --sheet
```

`--sheet` renders two frames of every shot. Judge framing, focus and light there before
rendering the film.

## Method

- **One timeline, one camera per shot.** A marker with a camera is a cut:
  `scene.timeline_markers.new("rack", frame=121).camera = cam`.
- **Aim and focus at empties.** The camera tracks one empty and `dof.focus_object` is
  another, so a rack focus is an animated empty.
- **Model at real size.** The board has 6 cm squares. Depth of field depends on distance,
  so a board two metres wide would need a false f-number.
- **Light from behind and one side.** The key light comes through blinds; a large, weak,
  cool light fills the shadows.
- **Handheld** is a `NOISE` modifier on the location curves, strength 0.005 (a few
  millimetres) at this size.

## Traps

- **Lamps show up as glowing blobs** when the air scatters light. Set
  `visible_camera = False` on each of them.
- **Film pieces from their open side.** From behind the back row the tracking shot saw
  only kings and knights in front of the pawns.
- **After a rack focus the near subject is a large blur.** Move the camera sideways so
  that it does not cover the far one.
- **Light bars miss the subject easily.** Their place depends on the height of the blinds
  and the angle of the sun together. Check the first sheet for where they fall.
- **Dark wood on a dark ground needs a rim light**, or only its highlights are seen.

## Settings that shaped the result

| Want | Setting |
|---|---|
| Visible shafts of light | Volume Scatter in a box round the set, density 0.11 |
| Blinds that are not in the picture | `visible_camera = False` on the slats |
| Soft movement | `use_motion_blur`, shutter 0.5 |
| Wide-screen frame | 1280 x 536 |

## Cost

3 to 4 s a frame at 96 samples on an RTX 4090 that two other renders were using as well.
