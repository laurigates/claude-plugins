# blender-plugin

Blender 5.x from Python, without opening its interface. Each skill comes from a worked
example that was rendered, looked at and measured; the example is included, and the
skill records what went wrong on the way.

## Skills

| Skill | Description | Example |
|-------|-------------|---------|
| [blender-scripting](skills/blender-scripting/SKILL.md) | Headless runs, what 5.x changed in the API, render order, GPU sharing | 8,100 pins moved by a geometry-nodes wave |
| [blender-geometry-nodes](skills/blender-geometry-nodes/SKILL.md) | Scattering, staged growth and flocks in simulation zones | An island that grows a forest, with birds |
| [blender-physics](skills/blender-physics/SKILL.md) | Rigid bodies, chains and cloth, baked and measured | A wrecking ball, a brick wall and a banner |
| [blender-fluids](skills/blender-fluids/SKILL.md) | Mantaflow liquid with foam, fire with smoke | A dam break; a log fire |
| [blender-hair-fur](skills/blender-hair-fur/SKILL.md) | The bundled hair node groups and Hair Dynamics | A hopping furry creature |
| [blender-character-animation](skills/blender-character-animation/SKILL.md) | Learning an unfamiliar rig, posing in character axes, a walk cycle | Blender Studio's Rain walking |
| [blender-lip-sync](skills/blender-lip-sync/SKILL.md) | A recording to mouth, face, head and hands | Rain explaining a chess rule |
| [blender-cinematography](skills/blender-cinematography/SKILL.md) | Cuts, camera moves, focus and light | A chess opening in four shots |
| [blender-grease-pencil](skills/blender-grease-pencil/SKILL.md) | Drawn 2D animation in a 3D set | A cartoon character hopping onto books |
| [blender-game-assets](skills/blender-game-assets/SKILL.md) | High-to-low baking, packed textures, GLB export and re-import | A treasure chest, 397,796 to 166 triangles |

`scripts/bl_kit.py` is the helper module the examples share.

## Requirements

- Blender 5.2 or later as `blender` on PATH (checked on 5.3.1). The geometry-nodes
  modifier API used here does not exist before 5.2.
- `ffmpeg` with `libx264` for videos
- [Rhubarb Lip Sync](https://github.com/DanielSWolf/rhubarb-lip-sync) for
  `blender-lip-sync`
- A character rig for `blender-character-animation` and `blender-lip-sync`. Rain is free under CC-BY from
  [Blender Studio](https://studio.blender.org/characters/rain/v4/) and is not included.

## Running an example

```bash
blender -b --factory-startup --python-exit-code 1 \
  -P skills/blender-physics/examples/wrecking_ball.py -- --out /tmp/ball --still 42
```

Leave out `--still` to render the whole film.

## Tests

`just test-skill-scripts` checks the cue extraction (`python3`, and `ffmpeg` for the
end-to-end case). Where Blender is installed it also checks the helper module and the
API behaviour the skills describe; set `BLENDER` if it is not on PATH.
