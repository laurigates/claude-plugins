"""Four shots of a chess opening: crane, tracking shot, rack focus, push-in.

One scene, one timeline. Markers switch the cameras; blinds cut the light into bars.

blender -b --factory-startup -P opening.py -- --out DIR [--still 110] [--sheet]
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/opening", still=0, sheet=False, samples=96)
scene = kit.reset(frames=240)
SQUARE = 0.06  # metres: a real board, so that depth of field behaves like a real lens


def square(name):
    """Centre of a square such as `e4`, with a1 at the front left."""
    return Vector(
        (("abcdefgh".index(name[0]) - 3.5) * SQUARE, (int(name[1]) - 4.5) * SQUARE, 0)
    )


# ------------------------------------------------ the set


def wood(name, dark, light, scale=18):
    mat = kit.material(name, light, 0.3, Coat_Weight=0.5, Coat_Roughness=0.12)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    where, stretch = nodes.new("ShaderNodeTexCoord"), nodes.new("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (scale, scale, scale * 0.12)
    grain, ramp = nodes.new("ShaderNodeTexNoise"), nodes.new("ShaderNodeValToRGB")
    grain.inputs["Scale"].default_value = 6
    grain.inputs["Detail"].default_value = 5
    grain.inputs["Distortion"].default_value = 1.2
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = (
        0.3,
        0.7,
    )
    ramp.color_ramp.elements[0].color = (*dark, 1)
    ramp.color_ramp.elements[1].color = (*light, 1)
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    links.new(where.outputs["Object"], stretch.inputs[0])
    links.new(stretch.outputs[0], grain.inputs["Vector"])
    links.new(grain.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], bsdf.inputs["Base Color"])
    return mat


BOXWOOD = wood("Boxwood", (0.5, 0.29, 0.11), (0.72, 0.48, 0.22))
EBONY = wood("Ebony", (0.012, 0.007, 0.005), (0.04, 0.022, 0.014))
LIGHT_SQUARE = wood("Maple", (0.45, 0.28, 0.13), (0.6, 0.42, 0.22))
DARK_SQUARE = wood("Walnut", (0.045, 0.018, 0.008), (0.11, 0.05, 0.022))

# Half profiles, radius and height in millimetres, turned on a lathe.
BASE = [(0, 0), (19, 0), (20, 2), (20, 6), (17, 9), (17, 11), (15, 13)]
PROFILES = {
    "pawn": [
        *BASE,
        (9, 18),
        (6.5, 27),
        (6, 32),
        (11, 34),
        (11, 36),
        (6, 38),
        (8.5, 41),
        (10, 46),
        (8.5, 51),
        (5, 54),
        (0, 55),
    ],
    "rook": [
        *BASE,
        (12, 18),
        (10, 30),
        (10, 40),
        (14, 44),
        (15, 46),
        (15, 57),
        (11, 57),
        (11, 52),
        (0, 52),
    ],
    "bishop": [
        *BASE,
        (10, 19),
        (7, 34),
        (6.5, 46),
        (13, 49),
        (13, 51),
        (7, 53),
        (10, 58),
        (11, 64),
        (8, 72),
        (3.5, 77),
        (4, 80),
        (2.5, 83),
        (0, 84),
    ],
    "queen": [
        *BASE,
        (11, 20),
        (8, 38),
        (7.5, 58),
        (14, 61),
        (14, 63),
        (8, 66),
        (9, 74),
        (14, 87),
        (11, 86),
        (8, 90),
        (4, 92),
        (4.5, 96),
        (3, 99),
        (0, 100),
    ],
    "king": [
        *BASE,
        (12, 20),
        (9, 38),
        (8.5, 62),
        (15, 65),
        (15, 68),
        (9, 70),
        (10, 78),
        (14, 92),
        (12, 94),
        (5, 98),
        (0, 99),
    ],
    "knight": [*BASE, (13, 17), (13, 19), (0, 20)],
}


def smooth(points, steps=5):
    """Catmull-Rom through the profile, which keeps its turned edges readable."""
    pts = [Vector((r, 0, z)) for r, z in points]
    out = []
    for i in range(len(pts) - 1):
        a, b = pts[max(i - 1, 0)], pts[i]
        c, d = pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for n in range(steps):
            t = n / steps
            p = 0.5 * (
                2 * b
                + (c - a) * t
                + (2 * a - 5 * b + 4 * c - d) * t * t
                + (3 * b - a - 3 * c + d) * t**3
            )
            p.x = max(p.x, 0)
            out.append(p)
    return [*out, pts[-1]]


def knight_head(bm):
    """Side view of a horse's head, extruded and rounded. It faces -X."""
    outline = [
        (-9, 19),
        (-7, 28),
        (-3, 35),
        (-8, 37),
        (-15, 34),
        (-18, 38),
        (-16, 44),
        (-9, 54),
        (-6, 60),
        (-3, 67),
        (0, 61),
        (6, 58),
        (12, 48),
        (14, 36),
        (12, 19),
    ]
    side = [bm.verts.new((x, -6, z)) for x, z in outline]
    face = bm.faces.new(side)
    made = bmesh.ops.extrude_face_region(bm, geom=[face])
    far = [v for v in made["geom"] if isinstance(v, bmesh.types.BMVert)]
    for vert in far:
        vert.co.y = 6
    edges = list({e for v in side + far for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=edges, offset=2.2, segments=4, profile=0.5, affect="EDGES")


def piece_mesh(kind):
    bm = bmesh.new()
    ring = [bm.verts.new(p) for p in smooth(PROFILES[kind])]
    edges = [bm.edges.new(pair) for pair in zip(ring, ring[1:])]
    bmesh.ops.spin(
        bm, geom=ring + edges, axis=(0, 0, 1), cent=(0, 0, 0), steps=64, angle=math.tau
    )
    if kind == "king":
        for size in ((3.2, 3.2, 15), (10, 3.2, 3.4)):
            bmesh.ops.create_cube(
                bm,
                size=1,
                matrix=Matrix.Translation((0, 0, 106)) @ Matrix.Diagonal((*size, 1)),
            )
    if kind == "knight":
        knight_head(bm)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.transform(Matrix.Scale(0.001, 4))
    mesh = bpy.data.meshes.new(kind)
    for face in bm.faces:
        face.smooth = True
    for edge in bm.edges:
        if len(edge.link_faces) == 2 and edge.calc_face_angle() > math.radians(50):
            edge.smooth = False
    bm.to_mesh(mesh)
    bm.free()
    return mesh


meshes = {}
for kind in PROFILES:
    for side, mat in (("white", BOXWOOD), ("black", EBONY)):
        mesh = piece_mesh(kind)
        mesh.materials.append(mat)
        meshes[kind, side] = mesh

pieces = {}
ORDER = ("rook", "knight", "bishop", "queen", "king", "bishop", "knight", "rook")
for file, kind in zip("abcdefgh", ORDER):
    for side, home, front in (("white", 1, 2), ("black", 8, 7)):
        for what, rank in ((kind, home), ("pawn", front)):
            obj = bpy.data.objects.new(f"{side} {what} {file}", meshes[what, side])
            scene.collection.objects.link(obj)
            obj.location = square(f"{file}{rank}")
            if what == "knight":
                obj.rotation_euler.z = math.radians(90 if side == "white" else -90)
            pieces[f"{file}{rank}"] = obj

board = bpy.data.meshes.new("Board")
bm = bmesh.new()
for file in range(8):
    for rank in range(8):
        place = Matrix.Translation(
            ((file - 3.5) * SQUARE, (rank - 4.5 + 1) * SQUARE, -0.005)
        )
        made = bmesh.ops.create_cube(
            bm, size=1, matrix=place @ Matrix.Diagonal((SQUARE, SQUARE, 0.01, 1))
        )
        for face in {f for v in made["verts"] for f in v.link_faces}:
            face.material_index = (file + rank + 1) % 2
made = bmesh.ops.create_cube(
    bm,
    size=1,
    matrix=Matrix.Translation((0, 0, -0.0125))
    @ Matrix.Diagonal((0.56, 0.56, 0.0235, 1)),
)
frame_faces = {f for v in made["verts"] for f in v.link_faces}
for face in frame_faces:
    face.material_index = 1
bm.to_mesh(board)
bm.free()
board.materials.append(LIGHT_SQUARE)
board.materials.append(DARK_SQUARE)
scene.collection.objects.link(bpy.data.objects.new("Board", board))

bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, -0.0245))
bpy.context.object.data.materials.append(
    kit.material("Table", (0.06, 0.034, 0.022), 0.75)
)
bpy.ops.mesh.primitive_plane_add(
    size=6, location=(0, 2.2, 1), rotation=(math.pi / 2, 0, 0)
)
bpy.context.object.data.materials.append(
    kit.material("Wall", (0.05, 0.065, 0.075), 0.9)
)


# ------------------------------------------------ light

scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs["Color"].default_value = (0.03, 0.045, 0.07, 1)

# Low evening sun through blinds. The slats are real objects, out of every frame.
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SPOT"))
sun.data.energy, sun.data.color = 1100, (1, 0.66, 0.36)
sun.data.spot_size, sun.data.shadow_soft_size = math.radians(26), 0.008
scene.collection.objects.link(sun)
sun.location = (-2.6, 1.5, 1.45)
kit.look_at(sun, (0, 0, 0.02))
blinds = bpy.data.objects.new("Blinds", None)
scene.collection.objects.link(blinds)
blinds.location = sun.location.lerp(Vector((0, 0, 0.02)), 0.6)
blinds.rotation_euler = sun.rotation_euler
slat = bpy.data.meshes.new("Slat")
slat.from_pydata(
    [(-0.9, -0.012, 0), (0.9, -0.012, 0), (0.9, 0.012, 0), (-0.9, 0.012, 0)],
    [],
    [(0, 1, 2, 3)],
)
slat.materials.append(kit.material("Slat", (0.02, 0.02, 0.02), 1.0))
for index in range(-9, 10):
    obj = bpy.data.objects.new("Slat", slat)
    scene.collection.objects.link(obj)
    obj.parent, obj.location = blinds, (0, index * 0.05, 0)
    obj.visible_camera = False
for place, energy, size in (((1.1, -0.9, 1.1), 11, 1.2), ((0.3, 1.3, 1.5), 9, 0.7)):
    kit.area_light(
        scene, place, (0, 0, 0.03), energy, size, (0.55, 0.74, 1)
    ).visible_camera = False

# Haze makes the bars visible in the air. Thin: it also eats light and adds noise.
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.9))
haze = bpy.context.object
haze.name, haze.scale = "Haze", (5.5, 4.2, 1.84)
fog = bpy.data.materials.new("Haze")
fog.use_nodes = True
tree = fog.node_tree
tree.nodes.remove(next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"))
scatter = tree.nodes.new("ShaderNodeVolumeScatter")
scatter.inputs["Density"].default_value = 0.11
scatter.inputs["Anisotropy"].default_value = 0.45
out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
tree.links.new(scatter.outputs[0], out.inputs["Volume"])
haze.data.materials.append(fog)


# ------------------------------------------------ cameras


def shot(name, start, end, lens, fstop, path, aim, focus=None):
    """A camera that is live from `start`. `path`, `aim` and `focus` are keys
    (frame, point); it looks at one empty and focuses on another."""
    made = {}
    for role, keys in (("aim", aim), ("focus", focus or aim)):
        target = bpy.data.objects.new(f"{name} {role}", None)
        scene.collection.objects.link(target)
        made[role] = target
        for frame, point in keys:
            target.location = point
            target.keyframe_insert("location", frame=frame)
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    scene.collection.objects.link(cam)
    cam.data.lens, cam.data.clip_start = lens, 0.005
    for frame, point in path:
        cam.location = point
        cam.keyframe_insert("location", frame=frame)
    track = cam.constraints.new("TRACK_TO")
    track.target, track.track_axis, track.up_axis = (
        made["aim"],
        "TRACK_NEGATIVE_Z",
        "UP_Y",
    )
    cam.data.dof.use_dof = True
    cam.data.dof.focus_object, cam.data.dof.aperture_fstop = made["focus"], fstop
    scene.timeline_markers.new(name, frame=start).camera = cam
    return cam


def v(name, z=0.0, **offset):
    return square(name) + Vector((offset.get("x", 0), offset.get("y", 0), z))


shots = (
    # Crane: the whole board, sinking to table height.
    shot(
        "1 crane",
        1,
        60,
        35,
        5.6,
        ((1, (0.5, -0.95, 0.85)), (66, (0.34, -0.85, 0.36))),
        ((1, (0, 0, 0)), (66, (0, 0, 0.03))),
    ),
    # Track along White's pawns, from the open side of the board.
    shot(
        "2 track",
        61,
        115,
        50,
        2.0,
        ((56, (-0.33, 0.06, 0.06)), (120, (-0.02, 0.07, 0.055))),
        ((56, v("b2", 0.036)), (120, v("f2", 0.036))),
    ),
    # Rack focus from the white king to the black king.
    shot(
        "3 rack",
        116,
        170,
        85,
        1.4,
        ((112, v("e1", 0.085, x=0.05, y=-0.5)), (174, v("e1", 0.085, x=0.035, y=-0.5))),
        ((116, v("e4", 0.068)),),
        ((136, v("e1", 0.09)), (152, v("e8", 0.09))),
    ),
    # Push in on e4 while the pawn arrives.
    shot(
        "4 push",
        171,
        240,
        60,
        1.8,
        ((168, v("e4", 0.05, x=-0.3, y=0.2)), (240, v("e4", 0.042, x=-0.19, y=0.13))),
        ((171, v("e3", 0.03)), (204, v("e4", 0.032))),
    ),
)
# A breath of hand-held movement in the last shot.
for curve in kit.fcurves_of(shots[3]):
    wobble = curve.modifiers.new("NOISE")
    wobble.scale, wobble.strength, wobble.phase = 38, 0.005, curve.array_index * 17

# 1. e4: lift, carry, set down.
pawn = pieces["e2"]
for frame, where, lift in (
    (180, "e2", 0),
    (186, "e2", 0.012),
    (200, "e4", 0.012),
    (205, "e4", 0),
):
    pawn.location = v(where, lift)
    pawn.keyframe_insert("location", frame=frame)

kit.output(scene, 1280, 536)
scene.render.use_motion_blur = True
scene.render.motion_blur_shutter = 0.5
kit.use_cycles(scene, args.samples)
scene.cycles.volume_bounces = 0

if args.sheet:  # one frame from each shot, to judge framing and light
    for frame in (1, 58, 70, 112, 120, 165, 176, 230):
        kit.render_still(scene, os.path.join(args.out, f"shot_{frame:03d}.png"), frame)
elif args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
