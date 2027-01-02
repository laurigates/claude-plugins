"""A treasure chest from detailed model to game-ready GLB, checked by importing it back.

Models a dense chest, bakes its look onto a few hundred triangles, exports a GLB with
the lid animation, and films detailed, bare and imported chests side by side.

blender -b --factory-startup -P chest.py -- --out DIR [--still 60] [--size 1024]
"""

import json
import math
import os
import random
import sys
import time

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/chest", still=0, samples=48, size=1024, bake_samples=32)
END = 120
W, D, H = 1.3, 0.8, 0.5  # body, in metres; the lid is half a cylinder on top
WALL = 0.07
scene = kit.reset(frames=END)
random.seed(4)
os.makedirs(args.out, exist_ok=True)


# ------------------------------------------------ detailed model


def wood():
    mat = kit.material("Wood", (1, 1, 1), 0.6)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    where = nodes.new("ShaderNodeTexCoord")
    stretch = nodes.new("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (2.2, 26, 26)  # grain runs along X
    grain = nodes.new("ShaderNodeTexNoise")
    grain.inputs["Detail"].default_value = 6
    grain.inputs["Distortion"].default_value = 0.6
    tone = nodes.new("ShaderNodeAttribute")
    tone.attribute_name = "tone"  # one value per plank
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = (0.05, 0.02, 0.008, 1)
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[1].color = (0.33, 0.15, 0.055, 1)
    shade = nodes.new("ShaderNodeVectorMath")
    shade.operation = "MULTIPLY"
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.5
    bump.inputs["Distance"].default_value = 0.01
    rough = nodes.new("ShaderNodeMapRange")
    rough.inputs["To Min"].default_value, rough.inputs["To Max"].default_value = (
        0.85,
        0.5,
    )
    for source, target in (
        (where.outputs["Object"], stretch.inputs["Vector"]),
        (stretch.outputs[0], grain.inputs["Vector"]),
        (grain.outputs[0], ramp.inputs[0]),
        (ramp.outputs[0], shade.inputs[0]),
        (tone.outputs["Color"], shade.inputs[1]),
        (shade.outputs[0], bsdf.inputs["Base Color"]),
        (grain.outputs[0], bump.inputs["Height"]),
        (bump.outputs[0], bsdf.inputs["Normal"]),
        (grain.outputs[0], rough.inputs[0]),
        (rough.outputs[0], bsdf.inputs["Roughness"]),
    ):
        links.new(source, target)
    return mat


WOOD = wood()
IRON = kit.material("Iron", (0.19, 0.2, 0.22), 0.38, 1.0)
GOLD = kit.material("Gold", (1.0, 0.62, 0.16), 0.22, 1.0)


def solid(name, build, mat, parent=None):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def plank(size, matrix, parent, mat=None, wear=0.006, bevel=0.012):
    """A board with rounded edges and hand-cut unevenness."""

    def build(bm):
        bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Diagonal((*size, 1)))
        bmesh.ops.bevel(
            bm, geom=bm.edges[:], offset=bevel, segments=3, profile=0.6, affect="EDGES"
        )
        cuts = [e for e in bm.edges if e.calc_length() > 0.12]
        bmesh.ops.subdivide_edges(bm, edges=cuts, cuts=14, use_grid_fill=True)
        offset = Vector([random.uniform(-50, 50) for _ in range(3)])
        for vert in bm.verts:
            vert.co += noise.noise_vector(vert.co * 7 + offset) * wear
            vert.co = matrix @ vert.co
        shade = random.uniform(0.65, 1.25)
        layer = bm.loops.layers.float_color.new("tone")
        for face in bm.faces:
            face.smooth = True
            for loop in face.loops:
                loop[layer] = (shade, shade * random.uniform(0.99, 1.01), shade, 1)

    return solid("Plank", build, mat or WOOD, parent)


def rivet(location, outward, parent):
    def build(bm):
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.02)
        turn = Vector((0, 0, 1)).rotation_difference(outward).to_matrix().to_4x4()
        flatten = Matrix.Diagonal((1, 1, 0.7, 1))
        bm.transform(Matrix.Translation(location) @ turn @ flatten)
        for face in bm.faces:
            face.smooth = True

    solid("Rivet", build, IRON, parent)


def empty(name, location=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    scene.collection.objects.link(obj)
    obj.location, obj.parent = location, parent
    return obj


HINGE = Vector((0, D / 2, H))
at = Matrix.Translation
detailed = empty("Detailed")
body = empty("DetailedBody", parent=detailed)
lid = empty("DetailedLid", HINGE, detailed)
treasure = empty("DetailedTreasure", parent=detailed)
BANDS = (-W / 2 + 0.14, W / 2 - 0.14)
ROWS = 4
for row in range(ROWS):
    z = H / ROWS * (row + 0.5)
    tall = H / ROWS - 0.006
    for y in (-1, 1):
        plank((W, WALL, tall), at((0, y * (D - WALL) / 2, z)), body)
    for x in (-1, 1):
        plank((WALL, D - 2 * WALL, tall), at((x * (W - WALL) / 2, 0, z)), body)
plank((W - 0.02, D - 0.02, 0.06), at((0, 0, 0.03)), body)
for x in BANDS:
    for y in (-1, 1):
        plank(
            (0.1, 0.02, H),
            at((x, y * (D / 2 + 0.006), H / 2)),
            body,
            IRON,
            0.002,
            0.005,
        )
        for z in (0.07, H / 2, H - 0.07):
            rivet(Vector((x, y * (D / 2 + 0.014), z)), Vector((0, y, 0)), body)

STAVES, RADIUS = 8, D / 2
for index in range(STAVES):
    angle = math.pi * (index + 0.5) / STAVES
    width = 2 * RADIUS * math.sin(math.pi / STAVES / 2)
    face = at((0, -RADIUS, 0)) @ Matrix.Rotation(angle - math.pi / 2, 4, "X")
    plank((W, width * 0.985, WALL), face @ at((0, 0, RADIUS - WALL / 2)), lid)
    for x in BANDS:
        plank(
            (0.1, width * 1.04, 0.02),
            face @ at((x, 0, RADIUS + 0.006)),
            lid,
            IRON,
            0.001,
            0.005,
        )
        if index % 2:
            out = face.to_3x3() @ Vector((0, 0, 1))
            rivet(face @ Vector((x, 0, RADIUS + 0.014)), out, lid)


def end_cap(bm, x, depth, inner):
    """Half disc closing the lid."""
    ring = [
        bm.verts.new((x, -RADIUS - inner * math.cos(a), inner * math.sin(a)))
        for a in [math.pi * i / 24 for i in range(25)]
    ]
    face = bm.faces.new(ring)
    made = bmesh.ops.extrude_face_region(bm, geom=[face])
    for item in made["geom"]:
        if isinstance(item, bmesh.types.BMVert):
            item.co.x += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


for x in (-W / 2 + 0.01, W / 2 - 0.01 - WALL):
    cap = solid("Cap", lambda bm: end_cap(bm, x, WALL, RADIUS - WALL * 0.6), WOOD, lid)
    tone = cap.data.color_attributes.new("tone", "FLOAT_COLOR", "CORNER")
    for value in tone.data:
        value.color = (0.8, 0.8, 0.8, 1)
plank((0.2, 0.03, 0.13), at((0, -D - 0.008, 0.075)), lid, IRON, 0.002, 0.01)
for x, z in ((-0.075, 0.115), (0.075, 0.115), (-0.075, 0.035), (0.075, 0.035)):
    rivet(Vector((x, -D - 0.023, z)), Vector((0, -1, 0)), lid)
plank((0.055, 0.03, 0.065), at((0, -D - 0.018, 0.075)), lid, GOLD, 0.0, 0.01)


def heap(x, y):
    """Height of the treasure, over the floor of the chest."""
    fall = (x / (W / 2)) ** 2 * 0.12 + (y / (D / 2)) ** 2 * 0.09
    return H - 0.05 - fall


for _ in range(520):
    x = random.uniform(-W / 2 + 0.12, W / 2 - 0.12)
    y = random.uniform(-D / 2 + 0.12, D / 2 - 0.12)

    def coin(bm, x=x, y=y):
        tilt = Matrix.Rotation(
            random.gauss(0, 0.28),
            4,
            Vector((random.random(), random.random(), 0.1)).normalized(),
        )
        place = at((x, y, heap(x, y) + random.uniform(-0.012, 0.004))) @ tilt
        for radius, depth in ((0.042, 0.009), (0.033, 0.006)):
            bmesh.ops.create_cone(
                bm,
                cap_ends=True,
                segments=28,
                radius1=radius,
                radius2=radius,
                depth=depth,
                matrix=place,
            )
        bmesh.ops.bevel(
            bm,
            geom=[
                e
                for e in bm.edges
                if len(e.link_faces) == 2 and e.calc_face_angle() > 1
            ],
            offset=0.0015,
            segments=2,
            affect="EDGES",
        )

    solid("Coin", coin, GOLD, treasure)


# ------------------------------------------------ light model: what the game draws


def quad_strip(bm, rows):
    """Faces between equally long rows of points."""
    rows = [[bm.verts.new(p) for p in row] for row in rows]
    for a, b in zip(rows, rows[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))


def light_body(bm):
    x, y, i, j = W / 2, D / 2, W / 2 - WALL, D / 2 - WALL

    def loop(a, b, z):
        return [(-a, -b, z), (a, -b, z), (a, b, z), (-a, b, z), (-a, -b, z)]

    quad_strip(bm, [loop(x, y, 0), loop(x, y, H), loop(i, j, H), loop(i, j, H - 0.24)])
    bottom = [bm.verts.new(p) for p in loop(x, y, 0)[:4]]
    bm.faces.new(reversed(bottom))


def light_treasure(bm):
    i, j = W / 2 - WALL, D / 2 - WALL
    steps = [n / 6 * 2 - 1 for n in range(7)]
    quad_strip(bm, [[(i * u, j * v, heap(i * u, j * v)) for u in steps] for v in steps])


def light_lid(bm):
    arc = [math.pi * n / STAVES for n in range(STAVES + 1)]

    def row(r, a):
        return -RADIUS - r * math.cos(a), r * math.sin(a)

    for r, flip in ((RADIUS, 1), (RADIUS - WALL, -1)):
        edge = (W / 2 if flip == 1 else W / 2 - WALL) * flip
        quad_strip(bm, [[(-edge, *row(r, a)), (edge, *row(r, a))] for a in arc])
    for side in (-1, 1):
        for r, x in ((RADIUS, W / 2 * side), (RADIUS - WALL, (W / 2 - WALL) * side)):
            points = [bm.verts.new((x, *row(r, a))) for a in arc]
            bm.faces.new(points)
    rim = [(-W / 2, 0), (W / 2, 0), (W / 2, -D), (-W / 2, -D), (-W / 2, 0)]
    k = WALL
    hole = [
        (-W / 2 + k, -k),
        (W / 2 - k, -k),
        (W / 2 - k, -D + k),
        (-W / 2 + k, -D + k),
        (-W / 2 + k, -k),
    ]
    quad_strip(bm, [[(a, b, 0) for a, b in rim], [(a, b, 0) for a, b in hole]])


def finish_light(name, build, origin, parent, closed=False):
    obj = solid(name, build, GAME, parent)
    obj.location = origin
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    if closed:  # a face turned inward would bake an inside-out normal map
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


GAME = kit.material("Chest", (0.5, 0.5, 0.5), 0.6)
light = empty("Chest")
light_body_obj = finish_light("Body", light_body, (0, 0, 0), light)
light_lid_obj = finish_light("Lid", light_lid, HINGE, light, closed=True)
light_gold_obj = finish_light("Treasure", light_treasure, (0, 0, 0), light)
lights = (light_body_obj, light_lid_obj, light_gold_obj)


def select(objects, active):
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active


# ------------------------------------------------ unwrap all parts into one texture

select(lights, light_body_obj)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.012)
bpy.ops.object.mode_set(mode="OBJECT")


# ------------------------------------------------ bake

nodes, links = GAME.node_tree.nodes, GAME.node_tree.links
target = nodes.new("ShaderNodeTexImage")
nodes.active = target  # the bake writes to the active image node


def image(name, color_space):
    made = bpy.data.images.new(name, args.size, args.size, alpha=False)
    made.colorspace_settings.name = color_space
    return made


def emit_input(name):
    """Show a Principled input as light, to bake it unlit.

    A DIFFUSE colour bake would be black wherever Metallic is 1.
    """
    undo = []
    for mat in (WOOD, IRON, GOLD):
        tree = mat.node_tree
        bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
        emit = tree.nodes.new("ShaderNodeEmission")
        source = bsdf.inputs[name]
        if source.is_linked:
            tree.links.new(source.links[0].from_socket, emit.inputs["Color"])
        else:
            value = source.default_value
            value = [value] * 3 + [1] if isinstance(value, float) else value
            emit.inputs["Color"].default_value = value
        tree.links.new(emit.outputs[0], out.inputs["Surface"])
        undo.append((tree, bsdf, out, emit))
    return undo


def restore(undo):
    for tree, bsdf, out, emit in undo:
        tree.links.new(bsdf.outputs[0], out.inputs["Surface"])
        tree.nodes.remove(emit)


def parts_of(holder):
    return [o for o in holder.children_recursive if o.type == "MESH"]


# One mesh per part: a bake with hundreds of selected objects takes many minutes.
for holder in (body, lid, treasure):
    pieces = parts_of(holder)
    select(pieces, pieces[0])
    bpy.ops.object.join()


def bake(kind, into):
    begin = time.time()
    target.image = into
    for index, (holder, low) in enumerate(zip((body, lid, treasure), lights)):
        select([*parts_of(holder), low], low)
        bpy.ops.object.bake(
            type=kind,
            use_selected_to_active=True,
            cage_extrusion=0.05,  # past the highest detail, or rays start inside it
            max_ray_distance=0.11,
            margin=8,
            use_clear=index == 0,  # later parts must not wipe the first
        )
    kit.log("baked", f"{into.name} {time.time() - begin:.1f}s")


kit.use_cycles(scene, args.bake_samples)
scene.cycles.use_denoising = False
# Apart, so that no part shades another or lands in its texture: coins touching the walls
# would be baked onto the wood.
APART = ((lid, 3), (light_lid_obj, 3), (treasure, 6), (light_gold_obj, 6))
for obj, lift in APART:
    obj.location.z += lift

maps = {}
for name, source in (
    ("color", "Base Color"),
    ("rough", "Roughness"),
    ("metal", "Metallic"),
):
    maps[name] = image(name, "sRGB" if name == "color" else "Non-Color")
    undo = emit_input(source)
    bake("EMIT", maps[name])
    restore(undo)
for name, kind in (("normal", "NORMAL"), ("occlusion", "AO")):
    maps[name] = image(name, "Non-Color")
    bake(kind, maps[name])
for obj, lift in APART:
    obj.location.z -= lift
select((light_body_obj, light_gold_obj), light_body_obj)
bpy.ops.object.join()  # one object less for the game to draw
lights = (light_body_obj, light_lid_obj)

# glTF reads occlusion, roughness and metal from one image's red, green and blue.
import numpy as np  # noqa: E402

packed = image("orm", "Non-Color")
pixels = np.ones(args.size * args.size * 4, dtype=np.float32)
for channel, name in enumerate(("occlusion", "rough", "metal")):
    source = np.empty_like(pixels)
    maps[name].pixels.foreach_get(source)
    pixels[channel::4] = source[0::4]
packed.pixels.foreach_set(pixels)
packed.update()
for name, img in (
    ("color", maps["color"]),
    ("normal", maps["normal"]),
    ("orm", packed),
):
    img.filepath_raw = os.path.join(args.out, f"chest_{name}.png")
    img.file_format = "PNG"
    img.save()

nodes.remove(target)
bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")


def texture(img):
    node = nodes.new("ShaderNodeTexImage")
    node.image = img
    return node.outputs["Color"]


links.new(texture(maps["color"]), bsdf.inputs["Base Color"])
channels = nodes.new("ShaderNodeSeparateColor")
links.new(texture(packed), channels.inputs[0])
links.new(channels.outputs["Green"], bsdf.inputs["Roughness"])
links.new(channels.outputs["Blue"], bsdf.inputs["Metallic"])
tangent = nodes.new("ShaderNodeNormalMap")
links.new(texture(maps["normal"]), tangent.inputs["Color"])
links.new(tangent.outputs[0], bsdf.inputs["Normal"])
# The exporter takes occlusion from a group with this name; renders ignore it.
settings = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
settings.interface.new_socket(
    "Occlusion", in_out="INPUT", socket_type="NodeSocketFloat"
)
extra = nodes.new("ShaderNodeGroup")
extra.node_tree = settings
links.new(channels.outputs["Red"], extra.inputs["Occlusion"])


# ------------------------------------------------ animate, export


def open_lid(obj):
    for frame, angle in (
        (1, 0),
        (22, 0),
        (26, 4),
        (48, -112),
        (54, -103),
        (60, -106),
        (92, -106),
        (106, 0),
        (109, -3),
        (112, 0),
    ):
        obj.rotation_euler.x = math.radians(min(angle, 0))
        obj.keyframe_insert("rotation_euler", index=0, frame=frame)


open_lid(lid)
open_lid(light_lid_obj)
light_lid_obj.animation_data.action.name = "Open"
glb = os.path.join(args.out, "chest.glb")
select([light, *lights], light)
bpy.ops.export_scene.gltf(
    filepath=glb, use_selection=True, export_apply=True, export_tangents=True
)


def triangles(objects):
    return sum(len(p.vertices) - 2 for o in objects for p in o.data.polygons)


kit.log("triangles_detailed", triangles(parts_of(detailed)))
kit.log("triangles_game", triangles(lights))
kit.log("glb_kib", os.path.getsize(glb) // 1024)

# ------------------------------------------------ check: import it back

# The importer looks for its own group of this name, with more sockets, and stops on
# ours: rename it first.
settings.name = "Exported settings"
with open(glb, "rb") as file:
    file.seek(12)
    length = int.from_bytes(file.read(4), "little")
    file.seek(20)
    described = json.loads(file.read(length))
assert "occlusionTexture" in described["materials"][0], "occlusion was not exported"
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=glb)
imported = [o for o in bpy.data.objects if o not in before]
game = next(o for o in imported if o.parent is None)
moving = [o.name for o in imported if o.animation_data and o.animation_data.action]
used = {
    n.image.name
    for o in imported
    if o.type == "MESH"
    for n in o.data.materials[0].node_tree.nodes
    if n.type == "TEX_IMAGE"
}
kit.log(
    "imported", f"{len(imported)} objects, animated {moving}, images {sorted(used)}"
)
assert moving and len(used) == 3, "the GLB lost its animation or a texture"
assert triangles(o for o in imported if o.type == "MESH") == triangles(lights)

# ------------------------------------------------ film: detailed, bare, imported

bare = kit.material("Bare", (0.55, 0.57, 0.6), 0.55)
wire = bare.node_tree.nodes.new("ShaderNodeWireframe")
wire.inputs[0].default_value = 0.008
mix = bare.node_tree.nodes.new("ShaderNodeMix")
mix.data_type = "RGBA"
sockets = [s for s in mix.inputs if s.enabled]
sockets[1].default_value, sockets[2].default_value = (
    (0.5, 0.52, 0.56, 1),
    (0.0, 0.12, 0.4, 1),
)
bare.node_tree.links.new(wire.outputs[0], sockets[0])
bare.node_tree.links.new(
    next(s for s in mix.outputs if s.enabled),
    next(n for n in bare.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs[
        "Base Color"
    ],
)
for obj in lights:
    obj.data.materials[0] = bare
for holder, x in ((detailed, -1.75), (light, 0), (game, 1.75)):
    holder.rotation_mode = "XYZ"
    holder.location.x = x
    for frame, angle in ((1, -38), (END, 38)):
        holder.rotation_euler.z = math.radians(angle)
        holder.keyframe_insert("rotation_euler", index=2, frame=frame)

kit.studio(scene, (0, 0, 0.5), 1.15, sky=(0.1, 0.11, 0.13), floor=(0.16, 0.15, 0.15))
kit.camera(scene, (0, -7.4, 3.0), (0, 0, 0.5), lens=52)
kit.output(scene, 1280, 540)
kit.use_cycles(scene, args.samples)
if args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
