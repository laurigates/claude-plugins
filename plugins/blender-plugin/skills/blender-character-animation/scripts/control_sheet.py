"""Learn a rig you did not build: list its controls, then see what each one does.

List controls, action-constraint ranges and custom properties:
  blender -b --factory-startup --disable-autoexec RIG.blend -P control_sheet.py -- --list
Render one tile per pose (armature axes: metres and degrees, see bl_kit.pose;
`local:` uses the bone's own channels, rotations in radians):
  ... -- --out DIR --view face --poses "MSTR-Jaw:rx=15; local:ACT-Lips_Corner.L:y=0.03,local:ACT-Lips_Corner.R:y=0.03"
"""

import os
import re
import sys

import bpy
import numpy as np

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(
    rig="",
    out="/tmp/control_sheet",
    poses="",
    view="body",
    head="",
    size=320,
    list=False,
    setup="",
)
scene = bpy.context.scene
rigs = [o for o in bpy.data.objects if o.type == "ARMATURE"]
rig = (
    bpy.data.objects[args.rig]
    if args.rig
    else max(rigs, key=lambda o: len(o.data.bones))
)


def list_controls():
    shaped = [b for b in rig.pose.bones if b.custom_shape]
    kit.log("rig", f"{rig.name} bones={len(rig.pose.bones)} controls={len(shaped)}")
    for group in rig.data.collections_all:
        names = [b.name for b in group.bones if rig.pose.bones[b.name].custom_shape]
        if names:
            print(f"GROUP {group.name}: {', '.join(names)}")
    ranges = {}
    for bone in rig.pose.bones:
        for c in bone.constraints:
            if c.type == "ACTION" and c.action:
                ranges.setdefault(
                    (
                        c.subtarget,
                        c.transform_channel,
                        round(c.min, 3),
                        round(c.max, 3),
                    ),
                    c.action.name,
                )
    for (control, channel, low, high), action in sorted(ranges.items()):
        print(f"RANGE {control} {channel} {low}..{high} ({action})")
    for bone in rig.pose.bones:
        values = {k: bone[k] for k in bone.keys() if isinstance(bone[k], (int, float))}
        if values:
            print(f"PROPS {bone.name}: {values}")


def apply(spec):
    """`Bone:rx=30,z=0.1` in armature axes; `local:Bone:y=0.03` on raw channels; `Bone:[prop]=0`."""
    bone_name = None
    moves = {}
    for part in filter(None, re.split(r"[,]\s*", spec.strip())):
        head, _, assignment = part.rpartition(":")
        bone_name = head or bone_name
        channel, _, value = assignment.partition("=")
        moves.setdefault(bone_name, {})[channel.strip()] = float(value)
    for name, channels in moves.items():
        local = name.startswith("local:")
        bone = rig.pose.bones[name.removeprefix("local:")]
        for prop in [c for c in channels if c.startswith("[")]:
            key = prop.strip("[]")
            bone[key] = type(bone[key])(channels.pop(prop))
        if local:
            if bone.rotation_mode == "QUATERNION":
                bone.rotation_mode = "XYZ"
            for channel, value in channels.items():
                target = (
                    bone.rotation_euler if channel.startswith("r") else bone.location
                )
                target["xyz".index(channel[-1])] = value
        elif channels:
            kit.pose(
                bone,
                [channels.get(a, 0) for a in "xyz"],
                [channels.get("r" + a, 0) for a in "xyz"],
            )


def points():
    bpy.context.view_layer.update()
    graph = bpy.context.evaluated_depsgraph_get()
    clouds = []
    for obj in scene.objects:
        if obj.type == "MESH" and not obj.hide_render and obj.find_armature():
            mesh = obj.evaluated_get(graph).data
            cloud = np.empty(len(mesh.vertices) * 3, np.float32)
            mesh.vertices.foreach_get("co", cloud)
            clouds.append(cloud.reshape(-1, 3))
    return np.concatenate(clouds)


if args.list:
    list_controls()
else:
    scene.world = scene.world or bpy.data.worlds.new("World")
    height = points()[:, 2].max()
    kit.studio(scene, (0, 0, height * 0.6), height / 2.5)
    if args.view == "face":
        level = height * 0.88
        kit.camera(
            scene, (0.07 * height, -0.45 * height, level), (0, 0, level), lens=60
        )
    else:
        kit.camera(
            scene,
            (0.9 * height, -2.1 * height, 0.75 * height),
            (0, 0, 0.47 * height),
            lens=50,
        )
    kit.output(scene, args.size, args.size)
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 16
    if args.setup:
        apply(args.setup)
    rest = points()
    for index, spec in enumerate(
        ["", *filter(None, (p.strip() for p in args.poses.split(";")))]
    ):
        for bone in rig.pose.bones:
            bone.matrix_basis.identity()
        for part in (args.setup, spec):
            if part:
                apply(part)
        now = points()
        moved = np.linalg.norm(now - rest, axis=1)
        # 0 moved means the control is driven, locked or switched off: not a pose.
        kit.log(
            f"tile_{index:02d}",
            f"{spec or 'rest'} | moved={int((moved > 1e-4).sum())} max={moved.max():.3f} m",
        )
        kit.render_still(scene, os.path.join(args.out, f"{index:02d}.png"))
