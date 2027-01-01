"""Scripted scene: a pin-art wall driven by one geometry-nodes tree built in Python.

blender -b --factory-startup -P pin_wave.py -- --out DIR [--still 30]
"""

import os
import sys

import bmesh
import bpy

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/pin_wave", still=0, samples=48, side=90)
scene = kit.reset(frames=72)

# One pin as the instance source, built with bmesh: no operators, no context.
pin = bpy.data.meshes.new("Pin")
bm = bmesh.new()
bmesh.ops.create_cone(
    bm, cap_ends=True, segments=16, radius1=0.022, radius2=0.022, depth=0.5
)
bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=0.03)
for vert in bm.verts:
    vert.co.z -= 0.25 if vert.co.length > 0.1 else 0.0
for face in bm.faces:
    face.smooth = True
bm.to_mesh(pin)
bm.free()
pin_obj = bpy.data.objects.new("PinSource", pin)  # never linked: instanced only


def build_tree():
    tree = bpy.data.node_groups.new("PinWave", "GeometryNodeTree")
    tree.interface.new_socket(
        "Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry"
    )
    for name, default in (("Phase", 0.0), ("Height", 0.35)):
        socket = tree.interface.new_socket(
            name, in_out="INPUT", socket_type="NodeSocketFloat"
        )
        socket.default_value = default
    nodes, links = tree.nodes, tree.links

    def node(kind, **props):
        made = nodes.new(kind)
        for prop, value in props.items():
            setattr(made, prop, value)
        return made

    def math(op, a, b):
        made = node("ShaderNodeMath", operation=op)
        for socket, value in zip(made.inputs, (a, b)):
            if isinstance(value, (int, float)):
                socket.default_value = value
            else:
                links.new(value, socket)
        return made.outputs[0]

    group_in, group_out = node("NodeGroupInput"), node("NodeGroupOutput")
    grid = node("GeometryNodeMeshGrid")
    for name, value in (
        ("Size X", 4),
        ("Size Y", 4),
        ("Vertices X", args.side),
        ("Vertices Y", args.side),
    ):
        grid.inputs[name].default_value = value
    position = node("GeometryNodeInputPosition")
    length = node("ShaderNodeVectorMath", operation="LENGTH")
    links.new(position.outputs[0], length.inputs[0])
    dist = length.outputs["Value"]
    wave = math(
        "SINE",
        math("SUBTRACT", math("MULTIPLY", dist, 5.0), group_in.outputs["Phase"]),
        0,
    )
    falloff = math("DIVIDE", 1.0, math("ADD", 1.0, math("MULTIPLY", dist, 0.6)))
    height = math(
        "MULTIPLY", math("MULTIPLY", wave, falloff), group_in.outputs["Height"]
    )

    points = node("GeometryNodeInstanceOnPoints")
    source = node("GeometryNodeObjectInfo")
    source.inputs["Object"].default_value = pin_obj
    store = node(
        "GeometryNodeStoreNamedAttribute", data_type="FLOAT", domain="INSTANCE"
    )
    store.inputs["Name"].default_value = "lift"
    move = node("GeometryNodeTranslateInstances")
    offset = node("ShaderNodeCombineXYZ")
    links.new(height, offset.inputs["Z"])
    links.new(grid.outputs["Mesh"], points.inputs["Points"])
    links.new(source.outputs["Geometry"], points.inputs["Instance"])
    links.new(points.outputs[0], store.inputs["Geometry"])
    # `wave` is a field: it is evaluated where it is used, here per instance.
    links.new(wave, store.inputs["Value"])
    links.new(store.outputs[0], move.inputs["Instances"])
    links.new(offset.outputs[0], move.inputs["Translation"])
    links.new(move.outputs[0], group_out.inputs[0])
    return tree


host = bpy.data.objects.new("PinWall", bpy.data.meshes.new("PinWall"))
scene.collection.objects.link(host)
modifier = host.modifiers.new("PinWave", "NODES")
modifier.node_group = build_tree()

# Colour by the stored instance attribute.
mat = kit.material("Pins", (0.8, 0.8, 0.8), 0.25, 0.9)
tree = mat.node_tree
attribute = tree.nodes.new("ShaderNodeAttribute")
attribute.attribute_type, attribute.attribute_name = "INSTANCER", "lift"
ramp = tree.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.02, 0.09, 0.25, 1)
ramp.color_ramp.elements[1].color = (1.0, 0.35, 0.06, 1)
remap = tree.nodes.new("ShaderNodeMapRange")
remap.inputs["From Min"].default_value = -1
bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
tree.links.new(attribute.outputs["Fac"], remap.inputs["Value"])
tree.links.new(remap.outputs[0], ramp.inputs[0])
tree.links.new(ramp.outputs[0], bsdf.inputs["Base Color"])
pin.materials.append(mat)

# Animate the modifier input by its socket identifier, one seamless loop.
name = next(
    s.identifier for s in modifier.node_group.interface.items_tree if s.name == "Phase"
)
phase = getattr(modifier.properties.inputs, name)  # 5.2+; `modifier[name]` raises
for frame, value in ((1, 0.0), (73, 6.283185 * 2)):
    phase.value = value
    phase.keyframe_insert("value", frame=frame)
for curve in kit.fcurves_of(host):
    for point in curve.keyframe_points:
        point.interpolation = "LINEAR"

kit.studio(scene, (0, 0, 0), 1.0, floor=(0.05, 0.05, 0.06)).location.z = -0.7
kit.camera(scene, (3.3, -4.2, 2.9), (0, 0, -0.15), lens=42, fstop=2.8)
kit.output(scene)
kit.use_cycles(scene, args.samples)

depsgraph = bpy.context.evaluated_depsgraph_get()
kit.log("instances", sum(1 for i in depsgraph.object_instances if i.is_instance))
if args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
