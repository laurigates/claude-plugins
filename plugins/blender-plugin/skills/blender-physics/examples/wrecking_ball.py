"""Rigid bodies and cloth: a chained ball breaks a brick wall and hits a banner.

blender -b --factory-startup -P wrecking_ball.py -- --out DIR [--still 50]
"""

import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(out="/tmp/wrecking_ball", still=0, samples=32, frames=96)
scene = kit.reset(frames=args.frames)
floor = kit.studio(scene, (0, 0, 1.5), 1.6)

bpy.ops.rigidbody.world_add()
world = scene.rigidbody_world
world.substeps_per_frame = 20
world.solver_iterations = 40
world.point_cache.frame_end = args.frames


def rigid(obj, kind="ACTIVE", mass=1.0, shape="BOX", friction=0.7, margin=0.0):
    with bpy.context.temp_override(
        object=obj, active_object=obj, selected_objects=[obj]
    ):
        bpy.ops.rigidbody.object_add(type=kind)
    body = obj.rigid_body
    body.mass, body.collision_shape, body.friction = mass, shape, friction
    body.use_margin, body.collision_margin = True, margin
    return body


def link_object(name, mesh, location, mat=None):
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.location = location
    if mat and not mesh.materials:
        mesh.materials.append(mat)
    return obj


def point_joint(a, b, location):
    empty = bpy.data.objects.new("Joint", None)
    scene.collection.objects.link(empty)
    empty.location = location
    with bpy.context.temp_override(
        object=empty, active_object=empty, selected_objects=[empty]
    ):
        bpy.ops.rigidbody.constraint_add(type="POINT")
    joint = empty.rigid_body_constraint
    joint.object1, joint.object2 = a, b
    joint.disable_collisions = True


rigid(floor, "PASSIVE", shape="BOX", friction=0.9)

# Wall in running bond. Bricks start asleep: no settling before the hit.
SIZE = Vector((0.5, 0.25, 0.2))
bpy.ops.mesh.primitive_cube_add(size=1)
source = bpy.context.object
source.scale = SIZE * 0.99
bpy.ops.object.transform_apply(scale=True)
bevel = source.modifiers.new("Bevel", "BEVEL")
bevel.width, bevel.segments = 0.012, 2
brick_mesh = bpy.data.meshes.new_from_object(
    source.evaluated_get(bpy.context.evaluated_depsgraph_get())
)
bpy.data.objects.remove(source)
brick_mat = kit.material("Brick", (0.5, 0.13, 0.06), 0.85)
tree = brick_mat.node_tree
info = tree.nodes.new("ShaderNodeObjectInfo")
ramp = tree.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.28, 0.06, 0.03, 1)
ramp.color_ramp.elements[1].color = (0.62, 0.22, 0.11, 1)
bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
tree.links.new(info.outputs["Random"], ramp.inputs[0])
tree.links.new(ramp.outputs[0], bsdf.inputs["Base Color"])

bricks = []
for row in range(13):
    for col in range(8):
        x = (col - 3.75 + (row % 2) * 0.5) * SIZE.x
        brick = link_object(
            f"Brick.{row}.{col}", brick_mesh, (x, 0, (row + 0.5) * SIZE.z), brick_mat
        )
        body = rigid(brick, mass=2.0)
        body.use_deactivation = body.use_start_deactivated = True
        bricks.append(brick)

# Ball on a chain of capsule links, held out at 60 degrees from a fixed anchor.
steel = kit.material("Steel", (0.12, 0.12, 0.13), 0.3, 1.0)
anchor_at = Vector((0, -0.55, 5.4))
angle = math.radians(68)
along = Vector((0, -math.sin(angle), -math.cos(angle)))
turn = along.to_track_quat("Z", "Y")
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.08, location=anchor_at)
anchor = bpy.context.object
anchor.data.materials.append(steel)
rigid(anchor, "PASSIVE", shape="SPHERE")

LINKS, LENGTH = 9, 0.4
bpy.ops.mesh.primitive_torus_add(major_radius=0.14, minor_radius=0.03)
torus = bpy.context.object
torus.rotation_euler = (math.pi / 2, 0, 0)
torus.scale = (0.6, 1.6, 1)
bpy.ops.object.transform_apply(rotation=True, scale=True)
link_mesh = torus.data
link_mesh.materials.append(steel)
link_mesh.shade_smooth()
bpy.data.objects.remove(torus)

previous = anchor
for i in range(LINKS):
    link = link_object(f"Link.{i}", link_mesh, anchor_at + along * LENGTH * (i + 0.5))
    link.rotation_mode = "QUATERNION"
    link.rotation_quaternion = turn @ Quaternion((0, 0, 1), math.pi / 2 * (i % 2))
    rigid(link, mass=6.0, shape="CAPSULE")
    point_joint(previous, link, anchor_at + along * LENGTH * i)
    previous = link
ball_at = anchor_at + along * (LENGTH * LINKS + 0.5)
bpy.ops.mesh.primitive_uv_sphere_add(
    radius=0.5, segments=48, ring_count=24, location=ball_at
)
ball = bpy.context.object
ball.data.shade_smooth()
ball.data.materials.append(steel)
rigid(ball, mass=70.0, shape="SPHERE")
point_joint(previous, ball, anchor_at + along * LENGTH * LINKS)

# Banner behind the wall, pinned by a vertex group along its top edge.
bpy.ops.mesh.primitive_grid_add(
    x_subdivisions=70, y_subdivisions=60, size=1, location=(0, 1.3, 2.3)
)
banner = bpy.context.object
banner.scale = (3.4, 2.9, 1)
banner.rotation_euler = (math.pi / 2, 0, 0)
bpy.ops.object.transform_apply(rotation=True, scale=True)
banner.data.shade_smooth()
banner.data.materials.append(
    kit.material("Banner", (0.02, 0.16, 0.42), 0.8, Sheen_Weight=0.4)
)
top = max(v.co.z for v in banner.data.vertices)
pins = banner.vertex_groups.new(name="Pin")
pins.add([v.index for v in banner.data.vertices if v.co.z > top - 1e-4], 1.0, "REPLACE")
cloth = banner.modifiers.new("Cloth", "CLOTH")
cloth.settings.quality = 10
cloth.settings.mass = 0.25
cloth.settings.tension_stiffness = cloth.settings.compression_stiffness = 25
cloth.settings.bending_stiffness = 0.4
cloth.settings.vertex_group_mass = "Pin"
cloth.collision_settings.collision_quality = 4
cloth.collision_settings.distance_min = 0.02
cloth.collision_settings.use_self_collision = True
cloth.collision_settings.self_distance_min = 0.012
cloth.point_cache.frame_end = args.frames
banner.modifiers.new("Subdivision", "SUBSURF").render_levels = 1
solid = banner.modifiers.new("Thickness", "SOLIDIFY")
solid.thickness = 0.012

# Cloth sees only objects with a Collision modifier; rigid bodies need it too.
for obj in [ball, floor, *bricks]:
    obj.modifiers.new("Collision", "COLLISION")
    obj.collision.thickness_outer = 0.02
    obj.collision.cloth_friction = 15

bpy.ops.mesh.primitive_cylinder_add(
    radius=0.05, depth=4, location=(0, 1.3, 3.77), rotation=(0, math.pi / 2, 0)
)
bpy.context.object.data.materials.append(steel)

kit.camera(scene, (6.3, -6.9, 3.3), (0, -0.2, 1.75), lens=36)
kit.output(scene)
kit.use_cycles(scene, args.samples)
scene.render.use_motion_blur = True

# One bake for both solvers: the cloth reads the rigid bodies' motion.
bpy.ops.ptcache.bake_all(bake=True)
kit.log("rigid_baked", world.point_cache.is_baked)
kit.log("cloth_baked", cloth.point_cache.is_baked)

start = {b.name: b.location.copy() for b in bricks}
lengths = []
for frame in range(1, args.frames + 1):
    scene.frame_set(frame)
    graph = bpy.context.evaluated_depsgraph_get()
    at = {
        o.name: o.evaluated_get(graph).matrix_world.translation.copy()
        for o in [ball, *bricks]
    }
    lengths.append((at[ball.name] - anchor_at).length)
    if frame in (1, 10, 20, 30, 40, args.frames):
        moved = sum((at[b.name] - start[b.name]).length > 0.05 for b in bricks)
        kit.log(f"frame_{frame}", f"ball_y={at[ball.name].y:.2f} bricks_moved={moved}")
kit.log("chain_stretch_pct", f"{(max(lengths) / lengths[0] - 1) * 100:.1f}")
kit.log("lowest_brick_z", f"{min(at[b.name].z for b in bricks):.3f}")

if args.still:
    kit.render_still(scene, os.path.join(args.out, "still.png"), args.still)
else:
    kit.film(scene, args.out)
