"""A 2D character drawn by script in a 3D scene: runs in, hops onto books, waves.

Every second frame gets a new drawing (animation on twos). The line wobbles because
each drawing is redrawn with slightly different points, as by hand.

blender -b --factory-startup -P hop.py -- --out DIR [--still 100] [--sheet]
"""

import math
import os
import random
import sys

import bpy
from mathutils import Euler, Vector

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/hop", still=0, samples=64, sheet=False)
END, TWOS = 132, 2
scene = kit.reset(frames=END)
os.makedirs(args.out, exist_ok=True)

# ------------------------------------------------ the 3D set

BOOKS = (
    (1.25, 0.86, 0.17, (0.10, 0.20, 0.34)),
    (1.12, 0.80, 0.13, (0.62, 0.26, 0.10)),
    (1.02, 0.74, 0.20, (0.12, 0.30, 0.20)),
)
STACK_X = 0.95
TOP = sum(book[2] for book in BOOKS)


def box(name, size, location, mat, turn=0.0, bevel=0.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location, rotation=(0, 0, turn))
    obj = bpy.context.object
    obj.name, obj.scale = name, size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        edge = obj.modifiers.new("Bevel", "BEVEL")
        edge.width, edge.segments = bevel, 3
        for face in obj.data.polygons:
            face.use_smooth = True
        obj.modifiers.new("Normals", "WEIGHTED_NORMAL")
    obj.data.materials.append(mat)
    return obj


paper = kit.material("Paper", (0.78, 0.72, 0.6), 0.9)
height = 0.0
for index, (wide, deep, thick, color) in enumerate(BOOKS):
    cloth = kit.material(f"Cover{index}", color, 0.65)
    turn = (0.06, -0.09, 0.04)[index]
    middle = (STACK_X, 0.05, height + thick / 2)
    for side in (-1, 1):
        cover = (STACK_X, 0.05, middle[2] + side * (thick / 2 - 0.011))
        box("Cover", (wide, deep, 0.022), cover, cloth, turn, 0.006)
    box("Pages", (wide - 0.05, deep - 0.05, thick - 0.04), middle, paper, turn, 0)
    spine = Vector((0, -deep / 2 + 0.012, 0))
    spine.rotate(Euler((0, 0, turn)))
    box("Spine", (wide, 0.03, thick), Vector(middle) + spine, cloth, turn, 0.01)
    height += thick

bpy.ops.mesh.primitive_plane_add(size=40)
bpy.context.object.data.materials.append(kit.material("Desk", (0.52, 0.36, 0.24), 0.45))
bpy.ops.mesh.primitive_plane_add(
    size=40, location=(0, 5, 0), rotation=(math.pi / 2, 0, 0)
)
bpy.context.object.data.materials.append(kit.material("Wall", (0.55, 0.66, 0.68), 0.9))

bpy.ops.mesh.primitive_cylinder_add(
    vertices=6,
    radius=0.05,
    depth=1.7,
    location=(-1.0, -0.62, 0.044),
    rotation=(0, math.pi / 2, 0.16),
)
bpy.context.object.data.materials.append(
    kit.material("Pencil", (0.85, 0.48, 0.06), 0.4)
)
mug = kit.material("Mug", (0.75, 0.2, 0.15), 0.25)
bpy.ops.mesh.primitive_cylinder_add(
    vertices=64, radius=0.42, depth=0.95, location=(-1.5, 1.5, 0.475)
)
bpy.context.object.data.materials.append(mug)
bpy.ops.object.shade_smooth_by_angle(angle=0.6)
bpy.context.object.modifiers.new("Bevel", "BEVEL").width = 0.03
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.24,
    minor_radius=0.05,
    location=(-1.95, 1.5, 0.5),
    rotation=(math.pi / 2, 0, 0),
)
bpy.context.object.data.materials.append(mug)
for face in bpy.context.object.data.polygons:
    face.use_smooth = True

scene.world.use_nodes = True
sky = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
sky.inputs["Color"].default_value = (0.5, 0.6, 0.75, 1)
sky.inputs["Strength"].default_value = 0.45
kit.area_light(scene, (-3.5, -3, 5), (0, 0, 0.3), 560, 1.2, (1, 0.86, 0.68))

# ------------------------------------------------ drawing tools

pencil = bpy.data.grease_pencils.new("Character")
holder = bpy.data.objects.new("Character", pencil)
scene.collection.objects.link(holder)
INKS = {}


def ink(name, color, fill=True, line=True):
    """A Grease Pencil material: one colour for its lines or for its filled shapes."""
    mat = bpy.data.materials.new(name)
    bpy.data.materials.create_gpencil_data(mat)
    style = mat.grease_pencil
    style.show_fill, style.show_stroke = fill, line
    style.color = (0.035, 0.03, 0.05, 1) if fill else (*color, 1)
    style.fill_color = (*color, color[3]) if len(color) == 4 else (*color, 1)
    pencil.materials.append(mat)
    INKS[name] = (len(pencil.materials) - 1, fill, line)


ink("Line", (0.035, 0.03, 0.05), fill=False)
ink("Body", (0.95, 0.42, 0.08))
ink("Belly", (1.0, 0.68, 0.3), line=False)
ink("Scarf", (0.05, 0.36, 0.5))
ink("White", (0.95, 0.93, 0.88))
ink("Dark", (0.035, 0.03, 0.05), line=False)
ink("Mouth", (0.45, 0.05, 0.07))
ink("Shoe", (0.16, 0.12, 0.3))
ink("Dust", (0.9, 0.85, 0.75), line=False)
ink("Shadow", (0.05, 0.03, 0.04), line=False)

# One layer per thing that overlaps; later layers are drawn over earlier ones.
LAYERS = {
    name: pencil.layers.new(name)
    for name in ("Shadow", "Far", "Body", "Scarf", "Face", "Near", "Dust")
}
for layer in LAYERS.values():
    layer.use_lights = False  # flat colour, as on paper


def smooth(points, closed=False, steps=6):
    """Catmull-Rom curve through the points."""
    count = len(points)
    points = [Vector(p) for p in points]

    def at(i):
        return points[i % count] if closed else points[min(max(i, 0), count - 1)]

    line = []
    for i in range(count if closed else count - 1):
        a, b, c, d = (at(i + k) for k in (-1, 0, 1, 2))
        for step in range(steps):
            t = step / steps
            line.append(
                0.5
                * (
                    (2 * b)
                    + (c - a) * t
                    + (2 * a - 5 * b + 4 * c - d) * t * t
                    + (3 * b - a - 3 * c + d) * t**3
                )
            )
    return line if closed else [*line, points[-1]]


class Page:
    """The drawings of one frame, one per layer."""

    def __init__(self, frame):
        self.frame, self.random, self.drawings = frame, random.Random(frame), {}

    def stroke(
        self,
        layer,
        mat,
        points,
        width=0.011,
        closed=False,
        flat=None,
        wobble=0.004,
        opacity=1.0,
        steps=6,
    ):
        """Draw a line in the XZ plane, or at height `flat` on the XY plane."""
        if layer not in self.drawings:
            self.drawings[layer] = LAYERS[layer].frames.new(self.frame).drawing
        drawing = self.drawings[layer]
        rough = [
            Vector(p)
            + Vector((self.random.gauss(0, wobble), self.random.gauss(0, wobble)))
            for p in points
        ]
        line = smooth(rough, closed, steps)
        drawing.add_strokes([len(line)])
        made = drawing.strokes[len(drawing.strokes) - 1]
        made.material_index, filled, lined = INKS[mat]
        made.cyclic = closed
        # A shape is filled only with a fill_id of its own; 0 means "just a line".
        made.fill_id = len(drawing.strokes) if filled else 0
        made.hide_stroke = not lined
        made.fill_opacity = opacity
        for index, (point, (x, y)) in enumerate(zip(made.points, line)):
            point.position = (x, y, flat) if flat is not None else (x, 0, y)
            share = index / (len(line) - 1)
            # Ends taper like a pen; closed shapes swell on one side.
            press = (
                0.75 + 0.35 * math.sin(share * math.tau + 2)
                if closed
                else 0.35 + 0.65 * math.sin(math.pi * share) ** 0.5
            )
            point.radius = width * press
            point.opacity = 1

    def blob(self, layer, mat, center, rx, ry, tilt=0.0, count=10, **options):
        """Closed ellipse."""
        c, s = math.cos(tilt), math.sin(tilt)
        ring = [
            (rx * math.cos(a), ry * math.sin(a))
            for a in (math.tau * i / count for i in range(count))
        ]
        points = [
            (center[0] + c * x - s * y, center[1] + s * x + c * y) for x, y in ring
        ]
        self.stroke(layer, mat, points, closed=True, **options)


# ------------------------------------------------ acting: numbers over time


def over(frame, *keys):
    """Value at a frame, eased between (frame, value) keys."""
    if frame <= keys[0][0]:
        return keys[0][1]
    for (f0, v0), (f1, v1) in zip(keys, keys[1:]):
        if frame <= f1:
            t = (frame - f0) / (f1 - f0)
            return v0 + (v1 - v0) * t * t * (3 - 2 * t)
    return keys[-1][1]


START, STOP, OFF, LAND = 1, 49, 58, 72  # run, skid to a stop, leave the desk, land
RUN_FROM, RUN_TO = -2.95, -0.25
CYCLE = 12
STRIDE = (RUN_TO - RUN_FROM) / (STOP - START) * CYCLE  # keeps planted feet still
HIP = 0.27


def acting(frame):
    """Everything the drawing needs: place, squash, lean and limb targets."""
    running = frame < STOP
    air = min(max((frame - OFF) / (LAND - OFF), 0), 1)
    x = RUN_FROM + (RUN_TO - RUN_FROM) * min((frame - START) / (STOP - START), 1)
    x += (STACK_X - RUN_TO) * air
    ground = TOP if air >= 1 else 0.0
    lift = TOP * air + 4 * 0.52 * air * (1 - air)
    phase = (frame - START) / CYCLE
    bounce = 0.035 * abs(math.sin(math.tau * phase)) if running else 0
    squash = over(
        frame,
        (STOP - 2, 1),
        (STOP + 5, 0.66),
        (OFF, 1.22),
        (OFF + 7, 1.0),
        (LAND - 2, 1.15),
        (LAND + 2, 0.62),
        (LAND + 8, 1.12),
        (LAND + 13, 1.0),
    )
    lean = over(
        frame,
        (STOP - 6, 0.24),
        (STOP + 2, -0.16),
        (STOP + 6, 0.2),
        (OFF, 0.3),
        (LAND - 4, -0.1),
        (LAND + 3, 0.1),
        (LAND + 10, 0),
    )
    crouch = HIP * min(squash, 1.12)
    feet = []
    for offset in (0, 0.5):
        if running:
            u = (phase + offset) % 1
            reach, rise = (
                (STRIDE / 2 * (0.5 - 2 * u), 0)
                if u < 0.5
                else (STRIDE / 2 * (2 * u - 1.5), 0.15 * math.sin(math.tau * (u - 0.5)))
            )
            feet.append((x + reach, rise))
        elif air in (0, 1):
            feet.append((x + (offset - 0.25) * 0.42, ground))
        else:
            tuck = math.sin(math.pi * air)
            feet.append(
                (
                    x + (offset - 0.25) * (0.42 + 0.3 * tuck) - 0.1 * (1 - air) * tuck,
                    lift + 0.02 * tuck + 0.06 * tuck * offset,
                )
            )
    hip = (x, (ground if air in (0, 1) else lift) + crouch + bounce)
    return {
        "x": x,
        "hip": hip,
        "feet": feet,
        "squash": squash,
        "lean": lean,
        "phase": phase,
        "running": running,
        "air": air,
        "ground": ground,
        "turn": over(frame, (LAND + 6, 1), (LAND + 14, 0)),  # 1 faces right, 0 faces us
        "wave": over(frame, (LAND + 12, 0), (LAND + 20, 1)),
        "smile": over(
            frame,
            (OFF, 0.25),
            (OFF + 5, 1),
            (LAND, 0.5),
            (LAND + 4, 0.3),
            (LAND + 14, 1),
        ),
        "blink": frame in range(LAND + 8, LAND + 12) or frame in range(112, 116),
    }


def body_point(pose, across, up):
    """A point of the body: across and up from the hip, squashed and leaned."""
    wide = 1 / math.sqrt(pose["squash"])
    x, y = across * wide, up * pose["squash"]
    c, s = math.cos(pose["lean"]), math.sin(pose["lean"])
    return pose["hip"][0] + c * x + s * y, pose["hip"][1] - s * x + c * y


def scarf_tails():
    """Scarf points for every frame: links that lag behind the neck, pulled down."""
    links, size = 7, 0.075
    now = [Vector(body_point(acting(1), -0.15 - i * size, 0.3)) for i in range(links)]
    before = [p - Vector((0.05, 0)) for p in now]
    tails = {}
    for frame in range(1, END + 1):
        pose = acting(frame)
        neck = Vector(body_point(pose, -0.15, 0.31))
        for i in range(links):
            flutter = 0.004 * math.sin(frame * 0.9 - i * 1.1)
            step = (now[i] - before[i]) * 0.86
            before[i] = now[i].copy()
            now[i] = now[i] + step + Vector((0, -0.0065 + flutter))
        for _ in range(12):
            now[0] = neck.copy()
            for i in range(1, links):
                gap = now[i] - now[i - 1]
                fix = gap * (1 - size / max(gap.length, 1e-6))
                now[i] -= fix * (1.0 if i == 1 else 0.5)
                if i > 1:
                    now[i - 1] += fix * 0.5
            for point in now[1:]:
                point.y = max(point.y, pose["ground"] + 0.02)
        tails[frame] = [p.copy() for p in now]
    return tails


TAILS = scarf_tails()

# ------------------------------------------------ draw


def limb(page, layer, root, tip, bend, width):
    """An arm or leg: one thick line with a bend in the middle."""
    root, tip = Vector(root), Vector(tip)
    middle = (root + tip) / 2
    side = Vector((-(tip - root).y, (tip - root).x))
    slack = max(0.0, 1 - (tip - root).length / 0.36)
    middle += side.normalized() * bend * (0.03 + 0.2 * slack) if side.length else side
    page.stroke(layer, "Line", [root, middle, tip], width * 1.7, wobble=0.002)


def draw(frame):
    page, pose = Page(frame), acting(frame)
    x, turn = pose["x"], pose["turn"]
    # Cycles casts no shadow from a drawing, so the shadow is drawn as well.
    under = TOP if x > STACK_X - BOOKS[-1][0] / 2 else 0.0
    gap = max(pose["hip"][1] - HIP - under, 0)
    size = 0.3 * max(0.35, 1 - gap)
    page.blob(
        "Shadow",
        "Shadow",
        (x + 0.06, 0.05),
        size,
        size * 0.4,
        flat=under + 0.004,
        opacity=0.5 * max(0.3, 1 - gap),
    )

    swing = math.sin(math.tau * pose["phase"]) if pose["running"] else 0
    raised = math.sin(math.pi * pose["air"]) if 0 < pose["air"] < 1 else 0
    for side in (1, 0):  # far side first
        foot = pose["feet"][side]
        across = (0.07 if side else -0.07) * (1.2 - 0.5 * turn)
        limb(
            page,
            "Far",
            body_point(pose, across, 0.03),
            (foot[0], foot[1] + 0.045),
            1,
            0.02,
        )
        toe = 0.045 * turn + (0.03 if side else -0.03) * (1 - turn)
        page.blob(
            "Far",
            "Shoe",
            (foot[0] + toe, foot[1] + 0.04),
            0.085,
            0.045,
            tilt=0.5 * raised,
        )
        sign = 1 if side else -1
        shoulder = body_point(pose, sign * 0.19 * (1 - 0.75 * turn), 0.27)
        rest = Vector(body_point(pose, sign * (0.26 - 0.12 * turn), 0.06))
        run = Vector(body_point(pose, 0.2 * swing * -sign, 0.13 + 0.05 * swing * -sign))
        up = Vector(body_point(pose, sign * 0.3, 0.55))
        hand = run if pose["running"] else rest.lerp(up, raised)
        if side and pose["wave"] > 0:
            sweep = math.sin((frame - LAND) * math.tau / 14) * 0.5
            high = Vector(shoulder) + Vector(
                (0.16 + 0.15 * math.sin(sweep), 0.3 * math.cos(sweep))
            )
            hand = hand.lerp(high, pose["wave"])
        arm = "Near" if not side or pose["wave"] > 0 else "Far"
        limb(page, arm, shoulder, hand, -sign, 0.017)
        page.blob(arm, "White", hand, 0.042, 0.042, count=8)

    outline = [
        (-0.2, 0.06),
        (-0.225, 0.22),
        (-0.2, 0.42),
        (-0.12, 0.56),
        (0.0, 0.605),
        (0.12, 0.56),
        (0.2, 0.42),
        (0.225, 0.22),
        (0.2, 0.06),
        (0.1, -0.03),
        (-0.1, -0.03),
    ]
    page.stroke(
        "Body", "Body", [body_point(pose, *p) for p in outline], 0.013, closed=True
    )
    belly = [
        (0.03 * turn + a * 0.125, 0.115 + b * 0.095)
        for a, b in (
            (-1, 0),
            (-0.6, 0.8),
            (0.6, 0.8),
            (1, 0),
            (0.6, -0.8),
            (-0.6, -0.8),
        )
    ]
    page.stroke("Body", "Belly", [body_point(pose, *p) for p in belly], closed=True)
    for lock in (-0.05, 0.0, 0.05):
        tip = body_point(pose, lock * 1.8 - 0.07 * turn, 0.69 - abs(lock))
        page.stroke("Body", "Line", [body_point(pose, lock * 0.5, 0.6), tip], 0.012)

    tail = TAILS[frame]
    edge = []
    for i, point in enumerate(tail):
        along = (tail[min(i + 1, len(tail) - 1)] - tail[max(i - 1, 0)]).normalized()
        edge.append(Vector((-along.y, along.x)) * (0.028 + 0.005 * i))
    page.stroke(
        "Far",
        "Scarf",
        [
            *(p + e for p, e in zip(tail, edge)),
            *(p - e for p, e in reversed(list(zip(tail, edge)))),
        ],
        closed=True,
        wobble=0.002,
        steps=4,
    )
    band = [
        (-0.215, 0.33),
        (-0.1, 0.285),
        (0.1, 0.285),
        (0.215, 0.33),
        (0.21, 0.265),
        (0.1, 0.215),
        (-0.1, 0.215),
        (-0.225, 0.265),
    ]
    page.stroke("Scarf", "Scarf", [body_point(pose, *p) for p in band], closed=True)

    look = 0.07 * turn
    for side in (-1, 1):
        eye = (look + side * 0.075, 0.45)
        if pose["blink"]:
            lid = [(eye[0] - 0.035, 0.45), (eye[0], 0.435), (eye[0] + 0.035, 0.45)]
            page.stroke(
                "Face", "Line", [body_point(pose, *p) for p in lid], 0.012, wobble=0.001
            )
        else:
            page.blob(
                "Face",
                "White",
                body_point(pose, *eye),
                0.042,
                0.054 * pose["squash"],
                width=0.008,
                wobble=0.0015,
            )
            page.blob(
                "Face",
                "Dark",
                body_point(pose, eye[0] + 0.014 * turn, 0.447),
                0.021,
                0.029 * pose["squash"],
                wobble=0.001,
            )
        rise = 0.535 + 0.02 * pose["smile"]
        brow = [
            (eye[0] - 0.03, rise - 0.004 * side),
            (eye[0] + 0.03, rise + 0.004 * side),
        ]
        page.stroke(
            "Face", "Line", [body_point(pose, *p) for p in brow], 0.011, wobble=0.0015
        )
    wide, deep = 0.055, 0.06 * pose["smile"]
    mouth = [
        (look - wide, 0.383),
        (look, 0.375),
        (look + wide, 0.383),
        (look + wide * 0.55, 0.375 - deep),
        (look - wide * 0.55, 0.375 - deep),
    ]
    page.stroke(
        "Face",
        "Mouth",
        [body_point(pose, *p) for p in mouth],
        0.008,
        closed=True,
        wobble=0.0015,
    )

    puffs = [(LAND, STACK_X, TOP, 2), (OFF, RUN_TO, 0, 2), (STOP, RUN_TO + 0.1, 0, 1)]
    for begin, center, floor, sides in puffs:
        age = (frame - begin) / 14
        if 0 <= age < 1:
            for side in (-1, 1)[2 - sides :]:
                for n in range(3):
                    far = 0.16 + (0.2 + 0.07 * n) * math.sqrt(age)
                    page.blob(
                        "Dust",
                        "Dust",
                        (center + side * far, floor + 0.04 + 0.07 * n * age),
                        *[0.05 * (1 - age) * (1.3 - 0.2 * n)] * 2,
                        count=7,
                        opacity=0.9 * (1 - age),
                    )
    # A layer keeps showing its last drawing until it gets a new, here empty, one.
    for name, layer in LAYERS.items():
        if name not in page.drawings:
            layer.frames.new(frame)


for number in range(1, END + 1, TWOS):
    draw(number)
kit.log("drawings", len(LAYERS["Body"].frames))
kit.log(
    "strokes",
    sum(len(f.drawing.strokes) for layer in LAYERS.values() for f in layer.frames),
)

# ------------------------------------------------ camera and render

camera = kit.camera(scene, (0.1, -5.2, 1.35), (0.1, 0, 0.72), lens=50)
for number, x, distance in (
    (1, -0.75, -5.6),
    (STOP, -0.1, -5.4),
    (OFF + 5, 0.15, -5.9),
    (LAND + 6, 0.45, -5.4),
    (END, 0.75, -3.9),
):
    camera.location = (x, distance, 1.35)
    camera.keyframe_insert("location", frame=number)

kit.output(scene, 1280, 720)
# AgX would grey the ink colours; Standard shows them as they were picked.
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
kit.use_cycles(scene, args.samples)
if args.sheet:
    for number in (1, 23, 47, 55, 63, 71, 75, 87, 103, 125):
        kit.render_still(
            scene, os.path.join(args.out, f"sheet_{number:04d}.png"), number
        )
elif args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
