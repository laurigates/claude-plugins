"""Make a rigged character speak a recording: mouth, head, brows, eyes, arms.

blender -b --factory-startup --disable-autoexec RIG.blend -P talk.py -- \
    --cues cues.json --map rain_map.json --score score.json --out DIR [--still 40] [--view face]

cues.json comes from voice_cues.py, the map names the rig's controls, and the
score (optional) times the gestures, blinks and gaze against the recording.
"""

import json
import math
import os
import random
import sys

import bpy
import numpy as np

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(
    cues="",
    map="",
    score="",
    out="/tmp/talk",
    fps=30,
    lead_in=0.5,
    tail=0.6,
    still=0,
    view="bust",
    samples=32,
    size=720,
    measure=True,
    engine="eevee",
)


def load(path):
    with open(path, encoding="utf-8") as file:
        return json.load(file)


cues, rigmap = load(args.cues), load(args.map)
score = load(args.score) if args.score else {}
scene = bpy.context.scene
rig = bpy.data.objects[rigmap["rig"]]
bones = rig.pose.bones
scene.render.fps = args.fps
LAST = round((args.lead_in + cues["duration"] + args.tail) * args.fps)
scene.frame_start, scene.frame_end = 1, LAST
random.seed(1)


def frame_at(seconds):
    return 1 + (args.lead_in + seconds) * args.fps


for name, values in rigmap.get("setup", {}).items():
    for prop, value in values.items():
        bones[name][prop] = value


def channels(pose):
    """{"Bone.rx": v} as [(bone, path, index, v)]; a side-less name drives .L and .R."""
    found = []
    for spec, value in pose.items():
        name, _, channel = spec.rpartition(".")
        names = [name] if name in bones else [f"{name}.L", f"{name}.R"]
        path = "rotation_euler" if channel.startswith("r") else "location"
        found += [(bones[n], path, "xyz".index(channel[-1]), value) for n in names]
    return found


def write(track, smooth=True):
    """Write {(bone, path, index): {frame: value}} as F-curves in one pass."""
    for (bone, path, index), points in track.items():
        if path == "rotation_euler" and bone.rotation_mode == "QUATERNION":
            bone.rotation_mode = "XYZ"
        for frame, value in sorted(points.items()):
            getattr(bone, path)[index] = value
            bone.keyframe_insert(path, index=index, frame=frame)
    if smooth:
        for curve in kit.fcurves_of(rig):
            for point in curve.keyframe_points:
                point.handle_left_type = point.handle_right_type = "AUTO_CLAMPED"
            curve.update()


# ---------------------------------------------------------------- mouth
loud = cues["loudness"]
OPEN = {"C", "D", "E", "H"}  # scaled by loudness; closures and funnels are not
CLOSED = {"A", "G"}  # M, B, P and F, V: the eye catches these when they are missed


def level(start, end):
    window = loud[
        int(start / cues["hop"]) : max(
            int(end / cues["hop"]), int(start / cues["hop"]) + 1
        )
    ]
    return sum(window) / len(window) if window else 0.0


def mouth_keys():
    """One or two keys per cue, `LEAD` early; closures win their frame."""
    lead = 1.0 / 30
    keys = {}
    for cue in cues["mouth"]:
        start, end, shape = cue["start"] - lead, cue["end"] - lead, cue["shape"]
        gain = 0.55 + 0.55 * level(cue["start"], cue["end"]) if shape in OPEN else 1.0
        first, last = frame_at(start), frame_at(end)
        # Ease into a long shape over 2 frames and leave it 2 frames before its end.
        at = (
            [round((first + last) / 2)]
            if last - first < 5
            else [round(first + 2), round(last - 2)]
        )
        for frame in at:
            if frame in keys and keys[frame][0] in CLOSED and shape not in CLOSED:
                continue
            keys[frame] = (shape, gain)
    for frame in [f for f, (shape, _) in keys.items() if shape in CLOSED]:
        for near in (frame - 1, frame + 1):  # room to close and open again
            if near in keys and keys[near][0] not in CLOSED:
                del keys[near]
    keys.setdefault(1, ("X", 1.0))
    keys.setdefault(LAST, ("X", 1.0))
    return keys


mouth = mouth_keys()
controls = {
    (b, p, i) for pose in rigmap["mouth"].values() for b, p, i, _ in channels(pose)
}
track = {control: {} for control in controls}
for frame, (shape, gain) in mouth.items():
    target = {(b, p, i): v for b, p, i, v in channels(rigmap["mouth"][shape])}
    for control in controls:
        track[control][frame] = target.get(control, 0.0) * gain
write(track)

# ---------------------------------------------------------------- eyes and brows
blink_track = {}
for time in score.get("blinks") or np.arange(0.4, cues["duration"], 2.7):
    top = round(frame_at(time))
    for bone, path, index, value in channels(rigmap["blink"]):
        # Shut in 2 frames, open in 4.
        for offset, amount in ((-2, 0), (0, 1), (1, 1), (5, 0)):
            blink_track.setdefault((bone, path, index), {})[max(top + offset, 1)] = (
                value * amount
            )
brow_track = {}
for stress in cues["stress"]:
    top = round(frame_at(stress["time"]))
    for bone, path, index, value in channels(rigmap["brow_raise"]):
        points = brow_track.setdefault((bone, path, index), {1: 0.0, LAST: 0.0})
        points[max(top - 5, 1)] = value * 0.15
        points[top - 1] = value * (stress["strength"] - 0.45) * 1.8
        points[min(top + 9, LAST)] = value * 0.15
write(blink_track)
write(brow_track)
for time, x, z in score.get("gaze", []):
    for offset in (0, 2):  # eyes jump in 2 frames and then hold
        frame = max(round(frame_at(time)) + offset, 1)
        if offset:
            kit.key_pose(bones[rigmap["gaze"]], frame, (x, 0, z))
        elif frame > 1:
            bones[rigmap["gaze"]].keyframe_insert("location", frame=frame)

# ---------------------------------------------------------------- head and torso
nods = np.zeros(LAST + 2)
for index, stress in enumerate(cues["stress"]):
    center = frame_at(stress["time"])
    for frame in range(1, LAST + 1):
        t = (frame - center) / args.fps
        # Lift before the syllable, drop on it.
        nods[frame] += stress["strength"] * (
            4.5 * math.exp(-(((t - 0.03) / 0.10) ** 2))
            - 2.0 * math.exp(-(((t + 0.20) / 0.10) ** 2))
        )
phase = [random.uniform(0, 6.28) for _ in range(6)]


def drift(t, k, period):
    return (
        math.sin(2 * math.pi * t / period + phase[k]) * 0.6
        + math.sin(2 * math.pi * t / (period * 0.43) + phase[k + 1]) * 0.4
    )


for frame in range(1, LAST + 1, 2):
    t = frame / args.fps
    breath = math.sin(2 * math.pi * t / 3.6)
    inhale = math.exp(
        -(((t - args.lead_in * 0.7) / 0.22) ** 2)
    )  # before the first word
    kit.key_pose(
        bones[rigmap["head"]],
        frame,
        turn=(
            nods[frame] * 0.7 - 1.5 * inhale,
            2.2 * drift(t, 0, 3.1),
            5 * drift(t, 2, 4.3),
        ),
    )
    kit.key_pose(
        bones[rigmap["neck"]],
        frame,
        turn=(nods[frame] * 0.4, 0, 2 * drift(t - 0.1, 2, 4.3)),
    )
    late = nods[max(frame - 2, 1)]
    kit.key_pose(
        bones[rigmap["chest"]],
        frame,
        (0, 0, 0.003 * breath + 0.006 * inhale),
        (
            0.35 * late - 1.2 * inhale - 0.6 * breath,
            1.2 * drift(t, 1, 5.0),
            2.5 * drift(t - 0.2, 2, 4.3),
        ),
    )
    kit.key_pose(
        bones[rigmap["hips"]],
        frame,
        (0.012 * drift(t, 3, 5.6), 0, -0.012),
        (0, 0.8 * drift(t, 3, 5.6), 0),
    )

# ---------------------------------------------------------------- arms and hands
# lower: arm down from the T-pose; twist: turns the elbow so flexing lifts the hand;
# flex: elbow; wrist: hand back; spread: arm forward. Degrees.
ARMS = {
    "rest": {
        "lower": 70,
        "twist": 4,
        "flex": 34,
        "wrist": 4,
        "curl": (22, 26, 30, 34),
        "thumb": 8,
    },
    "low": {
        "lower": 66,
        "twist": 12,
        "flex": 78,
        "wrist": 6,
        "curl": (26, 30, 34, 38),
        "thumb": 10,
    },
    "open": {
        "lower": 58,
        "twist": -12,
        "flex": 88,
        "wrist": -14,
        "curl": (8, 12, 16, 20),
        "thumb": 0,
    },
    "sweep": {
        "lower": 50,
        "twist": -34,
        "flex": 62,
        "wrist": -18,
        "curl": (6, 9, 13, 18),
        "thumb": -4,
    },
    "two": {
        "lower": 62,
        "twist": -84,
        "flex": 138,
        "wrist": -4,
        "curl": (2, 2, 80, 82),
        "thumb": 42,
    },
    "one": {
        "lower": 62,
        "twist": -84,
        "flex": 138,
        "wrist": -4,
        "curl": (2, 80, 82, 84),
        "thumb": 42,
    },
}


def arm(name, side, frame, dip=0.0):
    sign = 1 if side == "L" else -1
    shape = ARMS[name]
    kit.key_pose(
        bones[f"{rigmap['upper_arm']}.{side}"],
        frame,
        turn=(shape["twist"], sign * (shape["lower"] + dip * 0.4), 0),
    )
    kit.key_pose(
        bones[f"{rigmap['forearm']}.{side}"],
        frame + 1,
        turn=(0, 0, -sign * (shape["flex"] - dip)),
    )
    kit.key_pose(
        bones[f"{rigmap['hand']}.{side}"],
        frame + 2,
        turn=(0, sign * (shape["wrist"] + dip * 0.8), 0),
    )
    for finger, curl in zip(("Index", "Middle", "Ring", "Pinky"), shape["curl"]):
        for joint in (1, 2, 3):
            bone = bones[
                rigmap["finger"].format(finger=finger, joint=joint) + f".{side}"
            ]
            kit.key_pose(bone, frame, turn=(0, sign * curl, 0))
    for joint in (1, 2, 3):
        bone = bones[rigmap["finger"].format(finger="Thumb", joint=joint) + f".{side}"]
        kit.key_pose(bone, frame, turn=(shape["thumb"], 0, sign * shape["thumb"] * 0.6))


for side, word in (("L", "left"), ("R", "right")):
    arm("rest", side, 1)
    now, free = "rest", 1
    for gesture in score.get("gestures", []):
        target = gesture.get(word, now)
        arrive = (
            round(frame_at(gesture["at"])) - 2
        )  # the stroke lands just before its word
        begin = max(arrive - round(0.34 * args.fps), free)
        arm(now, side, begin)
        arm(target, side, arrive, dip=0)
        arm(target, side, arrive + 4, dip=7)  # settle
        free = arrive + round(gesture["hold"] * args.fps)
        arm(target, side, free)
        now = target
    arm("rest", side, min(free + round(0.5 * args.fps), LAST))

for chain in rigmap.get("hair", []):
    kit.spring_chain(rig, chain, rigmap["head"], 1, LAST, gain=420)

# ---------------------------------------------------------------- measure
if args.measure:
    head = bpy.data.objects[rigmap["head_mesh"]]

    def points(frame=None):
        if frame:
            scene.frame_set(frame)
        bpy.context.view_layer.update()
        mesh = head.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        cloud = np.empty(len(mesh.vertices) * 3, np.float32)
        mesh.vertices.foreach_get("co", cloud)
        return cloud.reshape(-1, 3)

    def posed(shape):
        for bone, path, index, value in channels(rigmap["mouth"][shape]):
            getattr(bone, path)[index] = value
        cloud = points()
        for bone, path, index, _ in channels(rigmap["mouth"][shape]):
            getattr(bone, path)[index] = 0.0
        return cloud

    # Lip pair: the vertices at the mouth's middle that touch at rest and part most in D.
    scene.frame_set(1)
    shut, wide = posed("A"), posed("D")
    shift = np.linalg.norm(wide - shut, axis=1)
    mouth_x = np.median(shut[:, 0])
    middle = np.where(np.abs(shut[:, 0] - mouth_x) < 0.006)[0]
    lower = middle[shift[middle] > 0.5 * shift.max()]
    upper = middle[shift[middle] < 0.15 * shift.max()]
    gaps = np.linalg.norm(shut[lower][:, None] - shut[upper][None], axis=2)
    low, up = np.unravel_index(gaps.argmin(), gaps.shape)
    low, up = lower[low], upper[up]
    opening = np.zeros(LAST + 1)
    for frame in range(1, LAST + 1):
        cloud = points(frame)
        opening[frame] = np.linalg.norm(cloud[low] - cloud[up])
    full = np.linalg.norm(wide[low] - wide[up])
    base = np.linalg.norm(shut[low] - shut[up])
    relative = (opening - base) / (full - base)
    closures = [f for f, (shape, _) in mouth.items() if shape == "A"]
    asked = sum(c["shape"] == "A" for c in cues["mouth"])
    kit.log(
        "closures",
        f"cues={asked} keyed={len(closures)} widest_gap_pct={100 * max([relative[f] for f in closures] or [0]):.0f}",
    )
    envelope = np.array(
        [
            level(
                max(f / args.fps - args.lead_in - 1 / args.fps, 0),
                f / args.fps - args.lead_in + 1 / args.fps,
            )
            if f / args.fps > args.lead_in
            else 0
            for f in range(1, LAST + 1)
        ]
    )
    curve = relative[1:]
    lags = {
        lag: np.corrcoef(curve[10:-10], np.roll(envelope, lag)[10:-10])[0, 1]
        for lag in range(-8, 9)
    }
    best = max(lags, key=lags.get)
    kit.log(
        "mouth_vs_sound",
        f"best_lag_frames={best} r={lags[best]:.2f} (negative: mouth leads)",
    )

# ---------------------------------------------------------------- shot and sound
scene.world = scene.world or bpy.data.worlds.new("World")
kit.studio(scene, (0, 0, 1.2), 0.9, sky=(0.10, 0.13, 0.18), floor=(0.3, 0.32, 0.36))
if args.view == "face":
    kit.camera(scene, (0.15, -1.15, 1.47), (0, 0, 1.45), lens=75)
else:
    kit.camera(scene, (0.25, -2.35, 1.36), (-0.02, 0, 1.27), lens=82, fstop=2.0)
kit.output(scene, args.size, args.size)
if args.engine == "cycles":
    kit.use_cycles(scene, args.samples, need_mib=5000)
else:
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = args.samples

if args.still:
    kit.render_still(
        scene, os.path.join(args.out, f"still_{args.still}.png"), args.still
    )
else:
    kit.film(scene, args.out, cues["audio"], args.lead_in)
