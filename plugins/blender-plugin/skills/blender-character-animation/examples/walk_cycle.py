"""Walk cycle on a production rig (Blender Studio's Rain), with measured foot contact.

blender -b --factory-startup --disable-autoexec rain.blend -P walk_cycle.py -- --out DIR [--still 30]
"""

import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/walk", still=0, samples=32, loops=3)
scene = bpy.context.scene
rig = bpy.data.objects["RIG-rain"]
bone = rig.pose.bones
STEP, HALF = 0.56, 12  # metres and frames per step; a cycle is two steps
END = args.loops * 2 * HALF
scene.render.fps, scene.frame_start, scene.frame_end = 24, 1, END

switches = bone["Properties_IKFK"]
switches["ik_arm_left"] = switches["ik_arm_right"] = 0.0  # arms swing in arcs: FK
switches["ik_leg_left"] = switches["ik_leg_right"] = 1.0  # feet stay planted: IK
bone["ROLL-Foot_Control.L"].rotation_mode = bone[
    "ROLL-Foot_Control.R"
].rotation_mode = "XYZ"

# Blocking: one table per step, mirrored for the other leg. f = frame in the step.
#         f   hips z  hip yaw  hip roll  lead arm swing
BODY = [
    (0, -0.060, 9, 0.0, 26),
    (3, -0.085, 6, 2.5, 20),
    (6, -0.040, 0, 3.5, 2),
    (9, -0.022, -5, 1.0, -16),
]
start_y = 0.5 * STEP * 2 * args.loops

for step in range(args.loops * 2 + 1):
    side = 1 if step % 2 == 0 else -1  # 1: the left foot lands in front on this contact
    for f, drop, yaw, roll, swing in BODY:
        frame = 1 + step * HALF + f
        if frame > END + HALF:
            break
        y = start_y - STEP * (step + f / HALF)
        kit.key_pose(
            bone["MSTR-Pelvis"],
            frame,
            (side * 0.018 * math.sin(math.pi * f / HALF), y, drop),
            (4, side * roll, -side * yaw),
        )
        kit.key_pose(
            bone["MSTR-Chest"],
            frame,
            turn=(2 + drop * 30, -side * roll * 0.6, side * yaw * 1.6),
        )
        # The head cancels most of the torso's turn, so the gaze stays on the path.
        kit.key_pose(
            bone["FK-Head"], frame + 1, turn=(-3 - drop * 30, 0, -side * yaw * 0.6)
        )
        for name, arm in (("L", 1), ("R", -1)):
            reach = -side * arm * swing  # opposite the leg of the same side
            kit.key_pose(
                bone[f"FK-Upperarm.{name}"],
                frame + 1,
                turn=(-reach, arm * 72, 0),
                order="YXZ",
            )
            kit.key_pose(
                bone[f"FK-Forearm.{name}"],
                frame + 2,
                turn=(0, 0, -arm * (24 + 0.7 * max(reach, 0))),
            )
            kit.key_pose(
                bone[f"FK-Hand.{name}"],
                frame + 3,
                turn=(0, 0, -arm * (6 + 0.35 * reach)),
            )

for name, side, offset in (("L", 1, 0), ("R", -1, HALF)):
    foot, rolling = bone[f"MSTR-Foot.{name}"], bone[f"ROLL-Foot_Control.{name}"]
    for cycle in range(-1, args.loops + 1):
        land = 1 + cycle * 2 * HALF + offset
        # Planted foot lands half a step ahead of the hips and leaves half a step behind.
        planted = start_y - STEP * (cycle * 2 + offset / HALF) - STEP / 2
        inward = -side * 0.035
        for frame, y, lift in (
            (land, planted, 0),
            (land + HALF, planted, 0),
            (land + HALF + 4, planted - 0.55 * STEP, 0.075),
            (land + HALF + 9, planted - 1.75 * STEP, 0.045),
        ):
            kit.key_pose(foot, frame, (inward, y, lift))
        for frame, angle in (
            (land, -0.38),
            (land + 2, 0.0),
            (land + 7, 0.0),
            (land + HALF, 0.55),
            (land + HALF + 4, 0.45),
            (land + HALF + 9, -0.25),
        ):
            kit.key(rolling, "rotation_euler", frame, angle, index=0)

for name, arm in (("L", 1), ("R", -1)):  # relaxed hands
    for finger, curl in (("Index", 14), ("Middle", 20), ("Ring", 25), ("Pinky", 30)):
        for joint in (1, 2, 3):
            kit.pose(bone[f"FK-{finger}{joint}.{name}"], turn=(0, arm * curl, 0))

# Default handles are AUTO_CLAMPED: a planted foot stays put between two equal keys.
# With AUTO handles the same keys slid the foot 59 mm. The hips move at constant speed.
for curve in kit.fcurves_of(rig):
    if "MSTR-Pelvis" in curve.data_path and curve.data_path.endswith("location"):
        values = [p.co.y for p in curve.keyframe_points]
        if max(values) - min(values) > STEP:
            for point in curve.keyframe_points:
                point.interpolation = "LINEAR"

kit.spring_chain(
    rig,
    [f"FK-Hair_Ponytail{i}" for i in (1, 2, 3, 4)],
    "FK-Head",
    1,
    END,
    gain=120,
    loop=True,
    droop=17,
)
kit.spring_chain(
    rig, ["FK-Hair_Strand1", "FK-Hair_Strand2"], "FK-Head", 1, END, gain=120, loop=True
)

# ---- measure what the eye forgives in a still and not in motion
shoes = bpy.data.objects["GEO-rain-shoes"]


def shoe_points(frame):
    scene.frame_set(frame)
    mesh = shoes.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    cloud = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", cloud)
    return cloud.reshape(-1, 3)


clouds = {frame: shoe_points(frame) for frame in range(1, END + 1)}
first = clouds[1]
left = first[:, 0] > 0
slides = []
for mask, offset in ((left, 0), (~left, HALF)):
    for cycle in range(args.loops):
        land = 1 + cycle * 2 * HALF + offset
        flat = [f for f in range(land + 2, land + 8) if f <= END]
        if len(flat) > 1:
            sole = clouds[flat[0]][mask][:, 2].argsort()[:200]
            track = np.array([clouds[f][mask][sole].mean(axis=0) for f in flat])
            slides.append(np.linalg.norm(track - track[0], axis=1).max())
kit.log("planted_foot_slide_mm", f"{max(slides) * 1000:.1f}")
kit.log(
    "deepest_floor_penetration_mm",
    f"{-min(c[:, 2].min() for c in clouds.values()) * 1000:.1f}",
)

# ---- shot
scene.world = scene.world or bpy.data.worlds.new("World")
kit.studio(scene, (0, 0, 1), 1.5, sky=(0.16, 0.2, 0.26), floor=(0.42, 0.36, 0.3))
cam = kit.camera(scene, (2.5, -3.0, 1.2), (0, -0.05, 0.82), lens=68)
offset = cam.location.y
for frame in (1, END + 1):
    kit.key(
        cam,
        "location",
        frame,
        start_y - STEP * (frame - 1) / HALF + offset,
        index=1,
        interpolation="LINEAR",
    )
for light in [o for o in scene.objects if o.type == "LIGHT"]:
    base = light.location.y
    for frame in (1, END + 1):
        kit.key(
            light,
            "location",
            frame,
            start_y - STEP * (frame - 1) / HALF + base,
            index=1,
            interpolation="LINEAR",
        )
for index in range(-12, 13):  # marks on the floor show sliding at a glance
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, index * STEP, 0.001))
    mark = bpy.context.object
    mark.scale = (0.9, 0.02, 1)
    mark.data.materials.append(
        bpy.data.materials.get("Mark") or kit.material("Mark", (0.75, 0.7, 0.62), 0.6)
    )
kit.output(scene, 720, 720)
kit.use_cycles(scene, args.samples, need_mib=5000)
if args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
