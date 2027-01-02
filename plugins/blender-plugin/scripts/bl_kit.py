"""Shared helpers for headless Blender scripts (Blender 5.x).

Load from a script run with `blender -b --factory-startup -P script.py -- ARGS`:

    sys.path.insert(0, "<plugin>/scripts"); import bl_kit as kit
"""

import argparse
import math
import os
import subprocess
import sys
import time

import bpy
import numpy as np
from bpy_extras import anim_utils
from mathutils import Quaternion, Vector


def parse_args(**defaults):
    """Parse the arguments after `--`; each keyword is an option with its default."""
    parser = argparse.ArgumentParser(prog="blender -b -P script.py --")
    for name, value in defaults.items():
        flag = "--" + name.replace("_", "-")
        if isinstance(value, bool):
            parser.add_argument(
                flag, action=argparse.BooleanOptionalAction, default=value
            )
        else:
            parser.add_argument(flag, type=type(value), default=value)
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    return parser.parse_args(argv)


def log(key, value):
    print(f"KIT {key}={value}", flush=True)


def reset(fps=24, frames=72):
    """Empty file with a world; returns the scene."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = fps
    scene.frame_start, scene.frame_end = 1, frames
    scene.world = bpy.data.worlds.new("World")
    return scene


# ---------------------------------------------------------------- GPU, render


def gpu_state():
    """(free VRAM in MiB, utilisation in percent); (0, 100) without an NVIDIA GPU."""
    try:
        out = subprocess.run(
            [
                "nvidia-smi",
                "--query-gpu=memory.free,utilization.gpu",
                "--format=csv,noheader,nounits",
            ],
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        free, busy = out.splitlines()[0].split(",")
        return int(free), int(busy)
    except (OSError, subprocess.CalledProcessError, IndexError, ValueError):
        return 0, 100


def use_cycles(scene, samples=64, need_mib=2500, device=None):
    """Cycles on OptiX when the GPU is idle and has `need_mib` free, else on the CPU.

    `device` or $BL_KIT_DEVICE (`cpu`, `gpu`, `auto`) overrides the check.
    """
    device = device or os.environ.get("BL_KIT_DEVICE", "auto")
    scene.render.engine = "CYCLES"
    cycles = scene.cycles
    cycles.samples = samples
    cycles.use_adaptive_sampling = True
    cycles.use_denoising = True
    cycles.denoiser = "OPENIMAGEDENOISE"
    free, busy = gpu_state()
    gpu = device == "gpu" or (device == "auto" and free >= need_mib and busy < 50)
    if gpu:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for dev in prefs.devices:
            dev.use = dev.type == "OPTIX"
        gpu = any(dev.use for dev in prefs.devices)
    cycles.device = "GPU" if gpu else "CPU"
    log("device", f"{cycles.device} (free VRAM {free} MiB, GPU {busy}% busy)")
    return cycles.device


def output(scene, width=960, height=540, look="AgX - Medium High Contrast"):
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = look


def render_still(scene, path, frame=None):
    if frame is not None:
        scene.frame_set(frame)
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = os.path.abspath(path)
    start = time.time()
    bpy.ops.render.render(write_still=True)
    log("still", f"{path} {time.time() - start:.1f}s")


def render_frames(scene, folder, start=None, end=None, step=1):
    """PNG sequence that resumes after a kill.

    Existing frames are kept, so use a new folder after changing the scene.
    """
    os.makedirs(folder, exist_ok=True)
    scene.render.image_settings.media_type = "IMAGE"
    scene.render.image_settings.file_format = "PNG"
    scene.render.use_overwrite = False
    scene.render.use_persistent_data = True
    scene.frame_start = start or scene.frame_start
    scene.frame_end = end or scene.frame_end
    scene.frame_step = step
    scene.render.filepath = os.path.join(os.path.abspath(folder), "")
    begin = time.time()
    bpy.ops.render.render(animation=True)
    log("frames", f"{folder} {time.time() - begin:.1f}s")


def film(scene, folder, audio=None, audio_delay=0.0):
    """Render the frame range to `folder`/frames and encode `folder`/film.mp4."""
    frames = os.path.join(folder, "frames")
    render_frames(scene, frames)
    encode(
        frames, os.path.join(folder, "film.mp4"), scene.render.fps, audio, audio_delay
    )


# ---------------------------------------------------------------- scene parts


def material(name, color, roughness=0.5, metallic=0.0, **inputs):
    """Principled material; extra keywords are input names with `_` for spaces."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    values = {"Base Color": (*color, 1), "Roughness": roughness, "Metallic": metallic}
    values |= {key.replace("_", " "): value for key, value in inputs.items()}
    for key, value in values.items():
        bsdf.inputs[key].default_value = value
    return mat


def look_at(obj, target):
    obj.rotation_euler = (
        (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    )


def camera(scene, location, target, lens=50, fstop=None):
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    scene.collection.objects.link(cam)
    cam.location = location
    cam.data.lens = lens
    look_at(cam, target)
    if fstop:
        cam.data.dof.use_dof = True
        cam.data.dof.focus_distance = (Vector(target) - cam.location).length
        cam.data.dof.aperture_fstop = fstop
    scene.camera = cam
    return cam


def area_light(scene, location, target, energy, size=2.0, color=(1, 1, 1)):
    light = bpy.data.objects.new("Area", bpy.data.lights.new("Area", "AREA"))
    scene.collection.objects.link(light)
    light.location = location
    light.data.energy, light.data.size, light.data.color = energy, size, color
    look_at(light, target)
    return light


def studio(
    scene, target=(0, 0, 1), scale=1.0, sky=(0.05, 0.06, 0.08), floor=(0.35, 0.36, 0.38)
):
    """Key, fill and rim light, a dim world and a large floor."""
    scene.world.use_nodes = True
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (*sky, 1)
    power = scale * scale
    t = Vector(target)
    area_light(
        scene,
        t + Vector((-4, -4, 5)) * scale,
        t,
        900 * power,
        3 * scale,
        (1, 0.93, 0.85),
    )
    area_light(
        scene, t + Vector((5, -3, 2)) * scale, t, 250 * power, 4 * scale, (0.8, 0.88, 1)
    )
    area_light(scene, t + Vector((2, 5, 4)) * scale, t, 700 * power, 2 * scale)
    bpy.ops.mesh.primitive_plane_add(size=60 * scale)
    plane = bpy.context.object
    plane.name = "Floor"
    plane.data.materials.append(material("Floor", floor, 0.6))
    return plane


# ---------------------------------------------------------------- animation


def fcurves_of(datablock):
    """F-curves of a datablock's action (`action.fcurves` is gone in 5.0)."""
    anim = datablock.animation_data
    if not anim or not anim.action or not anim.action_slot:
        return []
    bag = anim_utils.action_get_channelbag_for_slot(anim.action, anim.action_slot)
    return list(bag.fcurves) if bag else []


def key(owner, path, frame, value, index=-1, interpolation="BEZIER"):
    """Set a property and keyframe it, with the interpolation after that key."""
    if index >= 0:
        getattr(owner, path)[index] = value
    else:
        setattr(owner, path, value)
    owner.keyframe_insert(path, index=index, frame=frame)
    for curve in fcurves_of(owner.id_data):
        for point in curve.keyframe_points:
            if math.isclose(point.co.x, frame):
                point.interpolation = interpolation


# ---------------------------------------------------------------- node groups


def asset_group(name):
    """Append a node group from Blender's bundled Essentials asset files."""
    if name in bpy.data.node_groups:
        return bpy.data.node_groups[name]
    folder = os.path.join(bpy.utils.system_resource("DATAFILES"), "assets", "nodes")
    for file in sorted(os.listdir(folder)):
        if not file.endswith(".blend"):
            continue
        with bpy.data.libraries.load(os.path.join(folder, file), assets_only=True) as (
            src,
            dst,
        ):
            if name in src.node_groups:
                dst.node_groups = [name]
        if name in bpy.data.node_groups:
            return bpy.data.node_groups[name]
    raise KeyError(f"no bundled node group {name!r}")


class Tree:
    """Build a geometry-nodes tree in few lines.

    `add(kind, {input: value})` makes a node. A value is a constant, a socket or a
    node (its first output). Inputs are found by name or index among the enabled
    sockets, so set modes (`data_type=`) as keywords: they are applied first.
    """

    def __init__(self, name, **inputs):
        self.group = bpy.data.node_groups.new(name, "GeometryNodeTree")
        face = self.group.interface
        face.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
        for label, default in inputs.items():
            socket = face.new_socket(
                label.replace("_", " "), in_out="INPUT", socket_type="NodeSocketFloat"
            )
            socket.default_value = default
        self.inputs = self.group.nodes.new("NodeGroupInput").outputs

    @staticmethod
    def output(value):
        if isinstance(value, bpy.types.Node):
            return next(s for s in value.outputs if s.enabled)
        return value

    def add(self, kind, inputs=None, **props):
        node = self.group.nodes.new(kind)
        for prop, value in props.items():
            setattr(node, prop, value)
        for label, value in (inputs or {}).items():
            enabled = [s for s in node.inputs if s.enabled]
            if isinstance(label, int):
                socket = enabled[label]
            else:
                socket = next((s for s in enabled if s.name == label), None)
            if socket is None:
                raise KeyError(
                    f"{kind}: no input {label!r} in {[s.name for s in enabled]}"
                )
            value = self.output(value)
            if isinstance(value, bpy.types.NodeSocket):
                self.group.links.new(value, socket)
            else:
                socket.default_value = value
        return node

    def math(self, operation, *values):
        return self.output(
            self.add("ShaderNodeMath", dict(enumerate(values)), operation=operation)
        )

    def vector(self, operation, *values):
        return self.output(
            self.add(
                "ShaderNodeVectorMath", dict(enumerate(values)), operation=operation
            )
        )

    def finish(self, geometry):
        self.add("NodeGroupOutput", {0: geometry})
        return self.group


def add_nodes(obj, group, **values):
    """Add a geometry-nodes modifier and set inputs by name (`_` for spaces).

    A name used by several sockets (`Surface`: geometry and object) is matched
    to the socket that accepts the value.
    """
    group = asset_group(group) if isinstance(group, str) else group
    modifier = obj.modifiers.new(group.name, "NODES")
    modifier.node_group = group
    sockets = [
        s
        for s in group.interface.items_tree
        if s.item_type == "SOCKET" and s.in_out == "INPUT"
    ]
    for key_name, value in values.items():
        name = key_name.replace("_", " ")
        matches = [s.identifier for s in sockets if s.name == name]
        if not matches:
            raise KeyError(
                f"{group.name}: no input {name!r}; has {[s.name for s in sockets]}"
            )
        for identifier in matches:
            try:
                getattr(modifier.properties.inputs, identifier).value = value
                break
            except (TypeError, AttributeError):
                continue
        else:
            raise TypeError(f"{group.name}: no input {name!r} accepts {value!r}")
    return modifier


# ---------------------------------------------------------------- posing


def pose(bone, move=(0, 0, 0), turn=(0, 0, 0), order="XYZ"):
    """Pose a control in the character's axes, whatever its bone roll.

    `move` is metres and `turn` degrees about X (right), Y (back), Z (up) of the
    armature, for a character facing -Y. Values are relative to the rest pose.
    `order` is the order the turns are applied in: to lower a T-pose arm and then
    swing it, the Y turn must come before the X turn ("YXZ").
    """
    rest = bone.bone.matrix_local.to_quaternion()
    world = Quaternion()
    for axis in order:
        index = "XYZ".index(axis)
        unit = [float(i == index) for i in range(3)]
        world = Quaternion(unit, math.radians(turn[index])) @ world
    local = rest.inverted() @ world @ rest
    bone.location = rest.inverted() @ Vector(move)
    if bone.rotation_mode == "QUATERNION":
        bone.rotation_quaternion = local
    else:
        bone.rotation_euler = local.to_euler(bone.rotation_mode)


def key_pose(bone, frame, move=(0, 0, 0), turn=(0, 0, 0), order="XYZ"):
    """`pose`, then keyframe location and rotation."""
    pose(bone, move, turn, order)
    bone.keyframe_insert("location", frame=frame)
    channel = (
        "rotation_quaternion"
        if bone.rotation_mode == "QUATERNION"
        else "rotation_euler"
    )
    bone.keyframe_insert(channel, frame=frame)


def spring_chain(
    rig,
    chain,
    driver,
    start,
    end,
    gain=260,
    stiffness=0.30,
    damping=0.22,
    loop=False,
    droop=0,
):
    """Key a hair or cloth chain that lags behind a bone's motion, link after link.

    `droop` is a constant turn in degrees per link, for a chain modelled sticking out.
    `loop` runs the spring twice and keys the second pass, for a cycle.
    """
    scene = bpy.context.scene
    path = []
    for frame in range(start, end + 1):
        scene.frame_set(frame)
        path.append(np.array(rig.pose.bones[driver].tail))
    travel = np.gradient(np.array(path), axis=0)
    travel -= travel.mean(axis=0)  # steady travel does not bend the chain
    position, velocity = np.zeros(3), np.zeros(3)
    swing = []
    for step in np.concatenate([travel, travel] if loop else [travel]):
        velocity = (velocity + stiffness * (-step * gain - position)) * (1 - damping)
        position = position + velocity * 0.5
        swing.append(position)
    swing = swing[-len(travel) :]
    for index, name in enumerate(chain):
        for offset in range(len(travel)):
            source = offset - index * 2
            x, y, z = swing[source if loop or source > 0 else 0]
            turn = (
                float(np.clip(1.6 * z - y, -28, 28)) - droop,
                0,
                float(np.clip(x, -25, 25)),
            )
            key_pose(rig.pose.bones[name], start + offset, turn=turn)


# ---------------------------------------------------------------- video


def encode(folder, path, fps, audio=None, audio_delay=0.0):
    """H.264 from a PNG sequence, with optional sound delayed by seconds."""
    pattern = os.path.join(folder, "%04d.png")
    first = min(int(f[:4]) for f in os.listdir(folder) if f.endswith(".png"))
    command = [
        "ffmpeg",
        "-v",
        "error",
        "-y",
        "-framerate",
        str(fps),
        "-start_number",
        str(first),
        "-i",
        pattern,
    ]
    if audio:
        command += [
            "-i",
            audio,
            "-af",
            f"adelay={round(audio_delay * 1000)}:all=1,apad",
            "-shortest",
            "-c:a",
            "aac",
            "-b:a",
            "160k",
        ]
    command += [
        "-c:v",
        "libx264",
        "-crf",
        "17",
        "-pix_fmt",
        "yuv420p",
        "-movflags",
        "+faststart",
        path,
    ]
    subprocess.run(command, check=True)
    log("video", path)
