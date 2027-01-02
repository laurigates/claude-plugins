---
name: blender-scripting
description: Script Blender 5.x headless with bpy — scenes, geometry nodes, keyframes, renders. Use when writing or fixing a Blender Python script, or one written for 4.x breaks.
allowed-tools: Bash(blender *), Read, Write, Edit
created: 2027-01-01
modified: 2027-01-01
reviewed: 2027-01-01
---

# Blender Scripting

Build, animate and render scenes from Python without opening the interface.
Checked on Blender 5.3.1.

```bash
blender -b --factory-startup --python-exit-code 1 -P script.py -- --out DIR --still 30
```

- `--python-exit-code 1`: without it a script that raises still exits 0.
- `--factory-startup`: the user's add-ons and startup file stay out of the result.
- With a `.blend` from someone else, add `--disable-autoexec` before the file name.
  Its embedded scripts then do not run; drivers and constraints still work.
- **Script options share a prefix space with Blender's.** The Cycles add-on parses
  the command line too, also after `--`: a script option `--cycles 2` stops with
  `ambiguous option: --cycles could match --cycles-print-stats`. Pick names that do
  not start like `--cycles-…`.

## What changed in 5.x

Code from 4.x tutorials, and from memory, fails on these:

| Before | Now | Since |
|---|---|---|
| `action.fcurves` | `anim_utils.action_get_channelbag_for_slot(action, slot).fcurves` (`kit.fcurves_of(obj)`) | 5.0 |
| `scene.node_tree` (compositor) | `scene.compositing_node_group` (deprecated again, for removal in 6.0) | 5.0 |
| `scene["cycles"]` and other dict access to add-on properties | attribute access | 5.0 |
| `modifier["Socket_2"] = v` on a geometry-nodes modifier | `modifier.properties.inputs.Socket_2.value = v`; an attribute input sets `.type = "ATTRIBUTE"` and `.attribute_name` | 5.2 |
| `modifier.keyframe_insert('["Socket_2"]')` | `modifier.properties.inputs.Socket_2.keyframe_insert("value")` | 5.2 |
| engine `BLENDER_EEVEE_NEXT` | `BLENDER_EEVEE` | 5.0 |
| `image_settings.file_format = "FFMPEG"` | set `image_settings.media_type = "VIDEO"` first; formats depend on it | 5.0 |

For anything else, read the release notes of each version between the script's and
yours: `https://developer.blender.org/docs/release_notes/5.3/python_api/`.

## The helper module

The module `bl_kit.py`, in `scripts/` two folders up from this skill, holds what every example needed: argument
parsing after `--`, render setup, lights and camera, keys, bundled node groups,
posing in character axes, encoding with sound. Import it, or copy the functions into a
script that has to stand alone.

```python
sys.path.insert(0, KIT_FOLDER); import bl_kit as kit
args = kit.parse_args(out="/tmp/shot", still=0, samples=48)
```

## Work order

1. **Evaluate before rendering.** Print facts from the evaluated scene: instance
   counts, bounding heights, distances over time. A render hides what went wrong.
   `obj.evaluated_get(bpy.context.evaluated_depsgraph_get())`.
2. **One still at low samples**, at the frame where the most happens. Look at it.
3. **Then the sequence**, as PNG frames and not a video file, so a killed render
   resumes. `kit.film` keeps existing frames: use a new folder after a change.

## GPU

`kit.use_cycles` takes the GPU only if it is idle and has room, and falls back to the
CPU. Other jobs (a ComfyUI server, a speech model) fill a 24 GB card and come and go,
so a free card at the start is not free an hour later: set `BL_KIT_DEVICE=cpu` for a
long render beside them. On a 12-core CPU a 720x720 character frame at 20 samples
took about 2.5 s. EEVEE also runs headless, on the GPU only.

## Example

`examples/pin_wave.py`: 8,100 instanced pins moved by one node tree built in Python,
coloured by a stored instance attribute, in a seamless loop. It shows a mesh made with
`bmesh` (no operators, so no context errors), a field evaluated per instance, and an
animated modifier input.
