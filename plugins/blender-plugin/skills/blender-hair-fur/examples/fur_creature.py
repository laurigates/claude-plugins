"""Fur on a hopping creature: bundled hair node groups plus baked Hair Dynamics.

blender -b --factory-startup -P fur_creature.py -- --out DIR [--still 30] [--density 2500]
"""

import math
import os
import sys
import time

import bpy
from mathutils import Vector

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(
    out="/tmp/fur", still=0, samples=64, frames=72, density=2500, dynamics=True
)
scene = kit.reset(frames=args.frames)

# ---- body: an egg with UVs (hair roots are stored as UV coordinates)
bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=1)
body = bpy.context.object
body.name = "Body"
for vert in body.data.vertices:
    z = vert.co.z
    vert.co *= 1.0 - 0.16 * max(z, 0) ** 2
    vert.co.z = z * 1.12
body.data.shade_smooth()
body.data.materials.append(kit.material("Skin", (0.02, 0.07, 0.11), 0.7))
body.add_rest_position_attribute = True  # "Resting Surface" reads it

# Fur density per vertex: none under the eyes and mouth or on the sole.
mask = body.data.attributes.new("fur", "FLOAT", "POINT")
for vert in body.data.vertices:
    eye = Vector((math.copysign(0.27, vert.co.x), -0.95, 0.38))
    bare = (vert.co - eye).length < 0.2 or vert.co.z < -0.98
    mask.data[vert.index].value = 0.0 if bare else 1.0

eye_white = kit.material("Eye", (0.9, 0.9, 0.88), 0.08, Coat_Weight=1.0)
iris = kit.material("Pupil", (0.005, 0.005, 0.006), 0.05, Coat_Weight=1.0)
horn = kit.material("Horn", (0.75, 0.6, 0.4), 0.35)


def part(kind, location, mat, scale=(1, 1, 1), rotation=(0, 0, 0), **options):
    getattr(bpy.ops.mesh, f"primitive_{kind}_add")(
        location=location, rotation=rotation, **options
    )
    obj = bpy.context.object
    obj.scale = scale
    obj.data.shade_smooth()
    obj.data.materials.append(mat)
    obj.parent = body
    return obj


for side in (-1, 1):
    part("uv_sphere", (side * 0.27, -0.95, 0.38), eye_white, radius=0.24)
    part("uv_sphere", (side * 0.25, -1.165, 0.40), iris, (1, 0.35, 1), radius=0.12)
    part(
        "cone",
        (side * 0.5, 0, 1.02),
        horn,
        rotation=(0, side * 0.5, 0),
        radius1=0.13,
        radius2=0.01,
        depth=0.5,
    )
    part("uv_sphere", (side * 0.42, -0.35, -1.12), horn, (1, 1.5, 0.45), radius=0.24)

# ---- hop with squash and stretch; the last third is still, so the fur settles
for frame, height, squash in (
    (1, 0, 1),
    (8, 0, 0.78),
    (13, 0.7, 1.16),
    (18, 1.05, 1.0),
    (23, 0.6, 1.1),
    (27, 0, 0.74),
    (32, 0, 1.06),
    (36, 0, 1),
    (72, 0, 1),
):
    wide = 1 / math.sqrt(squash)
    kit.key(body, "location", frame, (0, 0, 1.2 * squash + height))
    kit.key(body, "scale", frame, (wide, wide, squash))
for frame, turn in (
    (8, 0),
    (27, math.radians(38)),
    (44, math.radians(38)),
    (60, math.radians(-12)),
):
    kit.key(body, "rotation_euler", frame, turn, index=2)

# ---- fur: one Curves object, one modifier stack
curves = bpy.data.hair_curves.new("Fur")
fur = bpy.data.objects.new("Fur", curves)
scene.collection.objects.link(fur)
fur.parent = body
curves.surface = body
curves.surface_uv_map = "UVMap"

fur_mat = bpy.data.materials.new("Fur")
fur_mat.use_nodes = True
tree = fur_mat.node_tree
tree.nodes.clear()
hair = tree.nodes.new("ShaderNodeBsdfHairPrincipled")
hair.model = "CHIANG"
hair.parametrization = "COLOR"
hair.inputs["Roughness"].default_value = 0.32
hair.inputs["Random Roughness"].default_value = 0.2
info = tree.nodes.new("ShaderNodeHairInfo")
ramp = tree.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.03, 0.10, 0.20, 1)  # root
ramp.color_ramp.elements[1].color = (0.25, 0.72, 0.80, 1)  # tip
out = tree.nodes.new("ShaderNodeOutputMaterial")
tree.links.new(info.outputs["Intercept"], ramp.inputs[0])
tree.links.new(ramp.outputs[0], hair.inputs["Color"])
tree.links.new(hair.outputs[0], out.inputs["Surface"])
curves.materials.append(fur_mat)

generate = kit.add_nodes(
    fur,
    "Generate Hair Curves",
    Surface_Source="Object",
    Surface=body,
    Hair_Length=0.42,
    Hair_Material=fur_mat,
    Control_Points=8,
    Density=float(args.density),
    Viewport_Amount=1.0,
    Seed=3,
)
name = next(
    s.identifier
    for s in generate.node_group.interface.items_tree
    if s.name == "Density Mask"
)
density = getattr(generate.properties.inputs, name)
density.type, density.attribute_name = "ATTRIBUTE", "fur"

if args.dynamics:
    kit.add_nodes(
        # The default mode, "Animation", only follows the surface: no physics, no warning.
        fur,
        "Hair Dynamics",
        Mode="Physics (Experimental)",
        Substeps=6,
        Bendiness=0.25,
        Root_Bendiness=0.08,
        Surface_Collision=True,
    )
# Styling goes after the simulation: clumps and frizz then follow the moved hair.
kit.add_nodes(
    fur,
    "Clump Hair Curves",
    Factor=0.75,
    Shape=0.35,
    Guide_Distance=0.085,
    Tip_Spread=0.012,
    Existing_Guide_Map=False,
)
kit.add_nodes(fur, "Hair Curves Noise", Distance=0.03, Scale=2.2, Shape=0.4)
kit.add_nodes(fur, "Frizz Hair Curves", Distance=0.008)
kit.add_nodes(
    fur, "Trim Hair Curves", Replace_Length=False, Length_Factor=1.0, Random_Offset=0.35
)
kit.add_nodes(fur, "Set Hair Curve Profile", Radius=0.0028, Shape=0.5)

kit.studio(scene, (0, 0, 1.3), 1.3, sky=(0.12, 0.13, 0.17), floor=(0.55, 0.35, 0.25))
kit.camera(scene, (1.2, -7.2, 2.6), (0, 0, 1.5), lens=50)
kit.output(scene, 720, 720)
kit.use_cycles(scene, args.samples)
scene.render.hair_type = "STRAND"
scene.cycles_curves.shape = "RIBBONS"


def measure(frame):
    """Evaluated hair: curve count, mean length, and mean tip height above the root."""
    import numpy as np

    data = fur.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    points = np.empty(len(data.points) * 3, dtype=np.float32)
    data.attributes["position"].data.foreach_get("vector", points)
    points = points.reshape(-1, 3)
    first = np.array([c.first_point_index for c in data.curves])
    last = first + np.array([c.points_length for c in data.curves]) - 1
    reach = points[last] - points[first]
    kit.log(
        f"fur_{frame}",
        f"curves={len(first)} reach={np.linalg.norm(reach, axis=1).mean():.3f} tip_height={reach[:, 2].mean():.3f} nan={int(np.isnan(points).sum())}",
    )


if args.dynamics:
    scene.frame_set(1)
    cache = os.path.join(os.path.abspath(args.out), "cache_fur")
    os.makedirs(cache, exist_ok=True)
    simulation = next(m for m in fur.modifiers if m.name == "Hair Dynamics")
    simulation.bake_target, simulation.bake_directory = "DISK", cache
    start = time.time()
    with bpy.context.temp_override(
        object=fur, active_object=fur, selected_objects=[fur]
    ):
        kit.log("bake", bpy.ops.object.simulation_nodes_cache_bake(selected=True))
    kit.log("bake_seconds", f"{time.time() - start:.1f}")
for frame in (1, 8, 18, 27, 30, 72):
    if frame <= args.frames:
        scene.frame_set(frame)
        measure(frame)

if args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
