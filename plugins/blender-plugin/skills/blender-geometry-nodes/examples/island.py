"""A procedural island that grows out of the sea, with trees and a flock of birds.

blender -b --factory-startup -P island.py -- --out DIR [--still 100] [--seed 11]
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/island", still=0, samples=64, seed=11, birds=70)
END = 168
scene = kit.reset(frames=END)


# ------------------------------------------------ parts that are instanced


def cone(bm, radius, depth, z, material, top=0.0, segments=7):
    made = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        segments=segments,
        radius1=radius,
        radius2=top,
        depth=depth,
        matrix=Matrix.Translation((0, 0, z + depth / 2)),
    )
    for face in {f for v in made["verts"] for f in v.link_faces}:
        face.material_index = material


def part(name, build, materials, collection=None):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    if collection:
        collection.objects.link(obj)
    return obj


def pine(bm):
    cone(bm, 0.035, 0.16, -0.02, 0, 0.025)
    for radius, depth, z in (
        (0.17, 0.24, 0.10),
        (0.135, 0.22, 0.22),
        (0.09, 0.2, 0.34),
    ):
        cone(bm, radius, depth, z, 1)


def leafy(bm):
    cone(bm, 0.035, 0.22, -0.02, 0, 0.025)
    for x, y, z, radius in ((0, 0, 0.3, 0.14), (0.08, 0.03, 0.24, 0.1)):
        made = bmesh.ops.create_icosphere(
            bm, subdivisions=1, radius=radius, matrix=Matrix.Translation((x, y, z))
        )
        for face in {f for v in made["verts"] for f in v.link_faces}:
            face.material_index = 1


def rock(bm):
    bmesh.ops.create_icosphere(
        bm, subdivisions=1, radius=0.09, matrix=Matrix.Diagonal((1.2, 0.9, 0.7, 1))
    )


def bird(bm):
    """Wings in a V: scaling Z from 1 to -1 flaps them."""
    nose, tail = bm.verts.new((0.09, 0, 0)), bm.verts.new((-0.07, 0, 0))
    for side in (1, -1):
        tip = bm.verts.new((-0.03, side * 0.17, 0.09))
        bm.faces.new((nose, tip, tail))


bark = kit.material("Bark", (0.12, 0.06, 0.03), 0.9)
plants = bpy.data.collections.new("Plants")  # never linked: instanced only
part("A pine", pine, [bark, kit.material("Needles", (0.02, 0.11, 0.06), 0.8)], plants)
part("B leafy", leafy, [bark, kit.material("Leaves", (0.12, 0.24, 0.03), 0.8)], plants)
part("C rock", rock, [kit.material("Rock", (0.22, 0.21, 0.2), 0.9)], plants)
feather = part("Bird", bird, [kit.material("Feather", (0.9, 0.9, 0.88), 0.7)])


# ------------------------------------------------ the island


def ground_material():
    """Sand, grass, rock and snow, from height and slope."""
    mat = kit.material("Ground", (1, 1, 1), 0.9)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")

    def attribute(name):
        node = nodes.new("ShaderNodeAttribute")
        node.attribute_name = name
        return node.outputs["Fac"]

    def ramp(value, stops):
        node = nodes.new("ShaderNodeValToRGB")
        node.color_ramp.interpolation = "CONSTANT"
        elements = node.color_ramp.elements
        while len(elements) < len(stops):
            elements.new(1.0)
        for element, (at, color) in zip(elements, stops):
            element.position, element.color = at, (*color, 1)
        links.new(value, node.inputs[0])
        return node.outputs[0]

    # `height` is stored as 0..1 over the island's range.
    by_height = ramp(
        attribute("height"),
        (
            (0.0, (0.5, 0.38, 0.2)),
            (0.1, (0.13, 0.2, 0.04)),
            (0.42, (0.06, 0.13, 0.035)),
            (0.66, (0.2, 0.18, 0.17)),
            (0.82, (0.85, 0.88, 0.92)),
        ),
    )
    steep = ramp(attribute("flat"), ((0.0, (1, 1, 1)), (0.66, (0, 0, 0))))
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    color_in = [s for s in mix.inputs if s.enabled]
    links.new(steep, color_in[0])
    links.new(by_height, color_in[1])
    color_in[2].default_value = (0.17, 0.15, 0.14, 1)
    links.new(next(s for s in mix.outputs if s.enabled), bsdf.inputs["Base Color"])
    return mat


PEAK, FLOOR = 2.5, -0.55


def island_tree():
    t = kit.Tree("Island", Grow=1.0)
    position = t.add("GeometryNodeInputPosition")
    flat = t.vector("MULTIPLY", position, (1, 1, 0))
    radius = t.add("ShaderNodeVectorMath", {0: flat}, operation="LENGTH").outputs[
        "Value"
    ]

    # Height field: broad noise for the coast, ridges for the mountain.
    offset = t.vector("ADD", flat, (args.seed * 7.3, args.seed * 3.1, 0))
    coast = t.add(
        "ShaderNodeTexNoise", {"Vector": offset, "Scale": 0.45, "Detail": 3.0}
    )
    ridge = t.add(
        "ShaderNodeTexNoise", {"Vector": offset, "Scale": 0.55, "Detail": 3.5}
    )
    fold = t.math(
        "SUBTRACT", 1.0, t.math("ABSOLUTE", t.math("MULTIPLY_ADD", ridge, 4.0, -2.0))
    )
    edge = t.math("ADD", radius, t.math("MULTIPLY_ADD", coast, -4.4, 2.2))
    shore = t.add(
        "ShaderNodeMapRange",
        {"Value": edge, "From Min": 4.9, "From Max": 0.2, "To Min": 0.0, "To Max": 1.0},
        interpolation_type="SMOOTHSTEP",
    )
    middle = t.math("POWER", t.output(shore), 3.0)
    height = t.math("MULTIPLY", t.output(shore), 1.45)
    height = t.math("MULTIPLY_ADD", t.math("MULTIPLY", middle, fold), 2.3, height)
    height = t.math("ADD", height, FLOOR)

    grid = t.add(
        "GeometryNodeMeshGrid",
        {"Size X": 11.0, "Size Y": 11.0, "Vertices X": 130, "Vertices Y": 130},
    )
    offset = t.add("ShaderNodeCombineXYZ", {"Z": height})
    land = t.add("GeometryNodeSetPosition", {"Geometry": grid, "Offset": offset})
    normal = t.add("GeometryNodeInputNormal").outputs["True Normal"]
    up = t.add("ShaderNodeSeparateXYZ", {0: normal}).outputs["Z"]
    z = t.add("ShaderNodeSeparateXYZ", {0: position}).outputs["Z"]
    share = t.math("DIVIDE", z, PEAK)
    land = t.add(
        "GeometryNodeStoreNamedAttribute",
        {"Geometry": land, "Name": "flat", "Value": up},
        domain="FACE",
    )
    land = t.add(
        "GeometryNodeStoreNamedAttribute",
        {"Geometry": land, "Name": "height", "Value": share},
        domain="FACE",
    )

    # Scatter on the finished shape. On the growing one the points would be dealt
    # out anew every frame, and the forest would flicker.
    fertile = t.math(
        "MULTIPLY", t.math("GREATER_THAN", z, 0.16), t.math("LESS_THAN", z, 1.55)
    )
    fertile = t.math("MULTIPLY", fertile, t.math("GREATER_THAN", up, 0.74))
    points = t.add(
        "GeometryNodeDistributePointsOnFaces",
        {
            "Mesh": land,
            "Selection": fertile,
            "Distance Min": 0.15,
            "Density Max": 40.0,
            "Seed": args.seed,
        },
        distribute_method="POISSON",
    )

    # Growth runs outward from the middle: 0 before a place's turn, 1 after it.
    def turn(delay, length):
        begin = t.math("MULTIPLY_ADD", radius, 0.1, delay)
        return t.add(
            "ShaderNodeMapRange",
            {
                "Value": t.inputs["Grow"],
                "From Min": begin,
                "From Max": t.math("ADD", begin, length),
            },
            interpolation_type="SMOOTHERSTEP",
        )

    # The same field moves the ground and the points standing on it.
    risen = t.math(
        "MULTIPLY_ADD",
        t.math("SUBTRACT", z, FLOOR),
        t.output(turn(0.0, 0.3)),
        FLOOR - 0.02,
    )
    place = t.add("ShaderNodeSeparateXYZ", {0: position})
    lifted = t.add(
        "ShaderNodeCombineXYZ",
        {"X": place.outputs["X"], "Y": place.outputs["Y"], "Z": risen},
    )
    ground = t.add("GeometryNodeSetPosition", {"Geometry": land, "Position": lifted})
    ground = t.add(
        "GeometryNodeSetMaterial", {"Geometry": ground, "Material": ground_material()}
    )
    points = t.add(
        "GeometryNodeSetPosition",
        {"Geometry": points.outputs["Points"], "Position": lifted},
    )

    # Pines high up, leafy trees low down, a rock now and then.
    roll = t.add("FunctionNodeRandomValue", {"Seed": 1})
    tall = t.math("GREATER_THAN", t.math("MULTIPLY_ADD", roll, 0.7, z), 0.85)
    stone = t.math(
        "GREATER_THAN", t.output(t.add("FunctionNodeRandomValue", {"Seed": 2})), 0.9
    )
    which = t.math("SUBTRACT", 1.0, tall)
    which = t.math("MAXIMUM", which, t.math("MULTIPLY", stone, 2.0))
    source = t.add(
        "GeometryNodeCollectionInfo",
        {"Collection": plants, "Separate Children": True, "Reset Children": True},
    )
    spin = t.add("FunctionNodeRandomValue", {"Max": math.tau, "Seed": 3})
    size = t.add("FunctionNodeRandomValue", {"Min": 0.6, "Max": 1.25, "Seed": 4})
    # Overshoot, then settle: s * (1 + 0.5 sin(pi s)).
    sprout = t.output(turn(0.28, 0.12))
    pop = t.math(
        "MULTIPLY_ADD", t.math("SINE", t.math("MULTIPLY", sprout, math.pi)), 0.5, 1.0
    )
    forest = t.add(
        "GeometryNodeInstanceOnPoints",
        {
            "Points": points,
            "Instance": source,
            "Pick Instance": True,
            "Instance Index": which,
            "Rotation": t.add("ShaderNodeCombineXYZ", {"Z": spin}),
            "Scale": t.math(
                "MULTIPLY", t.math("MULTIPLY", sprout, pop), t.output(size)
            ),
        },
    )
    both = t.add("GeometryNodeJoinGeometry", {0: ground})
    t.group.links.new(forest.outputs[0], both.inputs[0])
    return t.finish(both)


# ------------------------------------------------ the birds: a simulation zone


def flock_tree():
    """Each frame: read last frame's velocity, steer, move. State stays on the points."""
    t = kit.Tree("Flock")
    begin = t.add("GeometryNodeSimulationInput")
    finish = t.add("GeometryNodeSimulationOutput")
    begin.pair_with_output(finish)

    def spread(low, high, seed):
        return t.add(
            "FunctionNodeRandomValue",
            {"Min": low, "Max": high, "Seed": seed},
            data_type="FLOAT_VECTOR",
        )

    start = t.add(
        "GeometryNodePoints",
        {"Count": args.birds, "Position": spread((-7, -3, 2.0), (-4, 1, 3.4), 1)},
    )
    start = t.add(
        "GeometryNodeStoreNamedAttribute",
        {
            "Geometry": start,
            "Name": "velocity",
            "Value": spread((1, -1, 0), (2, 0, 0.2), 2),
        },
        data_type="FLOAT_VECTOR",
    )
    t.group.links.new(start.outputs[0], begin.inputs["Geometry"])
    state, step = begin.outputs["Geometry"], begin.outputs["Delta Time"]

    position = t.output(t.add("GeometryNodeInputPosition"))
    velocity = t.output(
        t.add(
            "GeometryNodeInputNamedAttribute",
            {"Name": "velocity"},
            data_type="FLOAT_VECTOR",
        )
    )

    def mean(field):
        return t.output(
            t.add("GeometryNodeFieldAverage", {0: field}, data_type="FLOAT_VECTOR")
        )

    def scaled(vector, factor):
        node = t.add("ShaderNodeVectorMath", {0: vector}, operation="SCALE")
        socket = next(s for s in node.inputs if s.name == "Scale")
        if isinstance(factor, bpy.types.NodeSocket):
            t.group.links.new(factor, socket)
        else:
            socket.default_value = factor
        return node.outputs[0]

    # Circle the mountain: along the tangent, back to a ring of radius 3.6 at z 2.7.
    flat = t.vector("MULTIPLY", position, (1, 1, 0))
    outward = t.vector("NORMALIZE", flat)
    tangent = t.vector("CROSS_PRODUCT", (0, 0, 1), outward)
    ring = t.vector("ADD", scaled(outward, 3.6), (0, 0, 2.7))
    steer = scaled(tangent, 2.4)
    steer = t.vector("ADD", steer, scaled(t.vector("SUBTRACT", ring, position), 1.3))
    # Together and alike, but not into the nearest neighbour.
    steer = t.vector(
        "ADD", steer, scaled(t.vector("SUBTRACT", mean(position), position), 0.9)
    )
    steer = t.vector("ADD", steer, t.vector("SUBTRACT", mean(velocity), velocity))
    near = t.add("GeometryNodeIndexOfNearest", {"Position": position})
    other = t.add(
        "GeometryNodeSampleIndex",
        {"Geometry": state, "Value": position, "Index": near.outputs["Index"]},
        data_type="FLOAT_VECTOR",
    )
    away = t.vector("SUBTRACT", position, other)
    gap = t.add("ShaderNodeVectorMath", {0: away}, operation="LENGTH").outputs["Value"]
    push = t.math("MAXIMUM", 0.0, t.math("MULTIPLY_ADD", gap, -28.0, 12.0))
    steer = t.vector("ADD", steer, scaled(t.vector("NORMALIZE", away), push))
    gust = t.add("ShaderNodeTexNoise", {"Vector": position, "Scale": 0.9})
    gust = t.vector("SUBTRACT", gust.outputs["Color"], (0.5, 0.5, 0.5))
    steer = t.vector("ADD", steer, scaled(gust, 6.0))

    new = t.vector("ADD", velocity, scaled(steer, step))
    speed = t.add("ShaderNodeVectorMath", {0: new}, operation="LENGTH").outputs["Value"]
    new = scaled(
        t.vector("NORMALIZE", new),
        t.add("ShaderNodeClamp", {0: speed, 1: 1.6, 2: 3.0}).outputs[0],
    )
    moved = t.add(
        "GeometryNodeStoreNamedAttribute",
        {"Geometry": state, "Name": "velocity", "Value": new},
        data_type="FLOAT_VECTOR",
    )
    moved = t.add(
        "GeometryNodeSetPosition", {"Geometry": moved, "Offset": scaled(velocity, step)}
    )
    t.group.links.new(moved.outputs[0], finish.inputs["Geometry"])

    heading = t.add(
        "FunctionNodeAxesToRotation",
        {"Primary Axis": velocity, "Secondary Axis": (0, 0, 1)},
        primary_axis="X",
        secondary_axis="Z",
    )
    beat = t.add("FunctionNodeRandomValue", {"Min": 11.0, "Max": 16.0, "Seed": 5})
    phase = t.add("FunctionNodeRandomValue", {"Max": math.tau, "Seed": 6})
    seconds = t.add("GeometryNodeInputSceneTime").outputs["Seconds"]
    flap = t.math(
        "SINE", t.math("MULTIPLY_ADD", seconds, t.output(beat), t.output(phase))
    )
    source = t.add("GeometryNodeObjectInfo", {"Object": feather})
    birds = t.add(
        "GeometryNodeInstanceOnPoints",
        {
            "Points": finish.outputs["Geometry"],
            "Instance": source.outputs["Geometry"],
            "Rotation": heading,
            "Scale": t.add("ShaderNodeCombineXYZ", {"X": 1.0, "Y": 1.0, "Z": flap}),
        },
    )
    return t.finish(birds)


def host(name, tree):
    obj = bpy.data.objects.new(name, bpy.data.meshes.new(name))
    scene.collection.objects.link(obj)
    obj.modifiers.new(name, "NODES").node_group = tree
    return obj


island = host("Island", island_tree())
flock = host("Flock", flock_tree())
modifier = island.modifiers[0]
grow = next(
    s.identifier for s in modifier.node_group.interface.items_tree if s.name == "Grow"
)
grow = getattr(modifier.properties.inputs, grow)
for frame, value in ((1, 0.0), (110, 1.0)):
    grow.value = value
    grow.keyframe_insert("value", frame=frame)
for curve in kit.fcurves_of(island):
    for point in curve.keyframe_points:
        point.interpolation = "LINEAR"


# ------------------------------------------------ sea, sky, camera

bpy.ops.mesh.primitive_plane_add(size=120)
sea = bpy.context.object
water = kit.material("Sea", (0.01, 0.11, 0.14), 0.12, IOR=1.33)
nodes, links = water.node_tree.nodes, water.node_tree.links
noise, bump = nodes.new("ShaderNodeTexNoise"), nodes.new("ShaderNodeBump")
noise.noise_dimensions = "4D"
where = nodes.new("ShaderNodeNewGeometry")
links.new(where.outputs["Position"], noise.inputs["Vector"])
noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 2.2, 4
bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.35, 0.1
links.new(noise.outputs[0], bump.inputs["Height"])
bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
links.new(bump.outputs[0], bsdf.inputs["Normal"])
for frame, value in ((1, 0.0), (END, 2.5)):
    noise.inputs["W"].default_value = value
    noise.inputs["W"].keyframe_insert("default_value", frame=frame)
sea.data.materials.append(water)

scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs["Color"].default_value = (0.5, 0.68, 0.9, 1)
background.inputs["Strength"].default_value = 0.7
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy, sun.data.angle, sun.data.color = 4.5, 0.02, (1, 0.86, 0.68)
sun.rotation_euler = (math.radians(58), 0, math.radians(-50))
scene.collection.objects.link(sun)

pivot = bpy.data.objects.new("Pivot", None)
scene.collection.objects.link(pivot)
camera = kit.camera(scene, (0, -12.5, 5.6), (0, 0, 0.75), lens=40)
camera.parent = pivot
for frame, angle in ((1, -24), (END, 22)):
    pivot.rotation_euler.z = math.radians(angle)
    pivot.keyframe_insert("rotation_euler", index=2, frame=frame)

kit.output(scene)
kit.use_cycles(scene, args.samples)

# A simulation advances one frame at a time: visit every frame before a still.
last = args.still or END
for frame in range(1, last + 1):
    scene.frame_set(frame)
depsgraph = bpy.context.evaluated_depsgraph_get()
count = {}
for item in depsgraph.object_instances:
    if item.is_instance:
        count[item.object.name] = count.get(item.object.name, 0) + 1
kit.log("instances", count)
if args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
