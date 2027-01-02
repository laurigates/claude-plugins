"""Mantaflow from Python: a liquid dam break with foam, or a fire with smoke.

blender -b --factory-startup -P fluids.py -- --kind liquid --out DIR [--res 64] [--still 30]
"""

import math
import os
import sys
import time

import bpy

sys.path.insert(
    0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")
)
import bl_kit as kit

args = kit.parse_args(
    kind="liquid", out="/tmp/fluids", still=0, res=96, samples=48, frames=72
)
scene = kit.reset(frames=args.frames)


def fluid(obj, kind):
    """Fluid modifier with its type set: the settings struct exists only after that."""
    modifier = obj.modifiers.new("Fluid", "FLUID")
    modifier.fluid_type = kind
    return {
        "DOMAIN": modifier.domain_settings,
        "FLOW": modifier.flow_settings,
        "EFFECTOR": modifier.effector_settings,
    }[kind]


def box(name, size, location):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name, obj.scale = name, size
    bpy.ops.object.transform_apply(scale=True)
    return obj


def domain(size, location, kind):
    obj = box("Domain", size, location)
    settings = fluid(obj, "DOMAIN")
    settings.domain_type = kind
    settings.resolution_max = args.res
    settings.cache_directory = os.path.join(
        os.path.abspath(args.out), f"cache_{args.kind}"
    )
    settings.cache_type = (
        "ALL"  # the default, REPLAY, bakes one frame and reports FINISHED
    )
    settings.cache_frame_start, settings.cache_frame_end = 1, args.frames
    return obj, settings


def liquid():
    size = (3.0, 1.2, 1.6)
    tank, settings = domain(size, (0, 0, 0.8), "LIQUID")
    settings.use_mesh = True
    settings.mesh_scale = 2
    settings.mesh_particle_radius = 1.6
    settings.use_fractions = True  # smooth walls on curved obstacles, no stair steps
    settings.flip_ratio = 0.95
    settings.use_spray_particles = settings.use_foam_particles = True
    settings.sndparticle_combined_export = "SPRAY_FOAM"
    settings.timesteps_min, settings.timesteps_max = 2, 6

    water = kit.material(
        "Water", (0.75, 0.93, 0.97), 0.0, IOR=1.33, Transmission_Weight=1.0
    )
    tank.data.materials.append(water)
    tank.data.shade_smooth()

    column = box("Column", (0.8, 1.16, 0.95), (-1.07, 0, 0.51))
    flow = fluid(column, "FLOW")
    flow.flow_type, flow.flow_behavior = "LIQUID", "GEOMETRY"
    column.hide_render = True

    bpy.ops.mesh.primitive_monkey_add(
        size=0.75,
        location=(0.45, 0, 0.3),
        rotation=(math.radians(-30), 0, math.radians(-90)),
    )
    head = bpy.context.object
    subdivision = head.modifiers.new("Subdivision", "SUBSURF")
    subdivision.levels = subdivision.render_levels = 2
    head.data.shade_smooth()
    head.data.materials.append(kit.material("Clay", (0.75, 0.2, 0.05), 0.45))
    fluid(head, "EFFECTOR").effector_type = "COLLISION"

    glass = box(
        "Glass", (size[0] + 0.06, size[1] + 0.06, size[2]), (0, 0, size[2] / 2 + 0.004)
    )
    # No glass at the top, nor at the bottom: glass lying on the floor renders black.
    for face in [f for f in glass.data.polygons if abs(f.normal.z) > 0.9]:
        face.material_index = 1
    glass.data.materials.append(
        kit.material("Glass", (1, 1, 1), 0.0, IOR=1.1, Transmission_Weight=1.0)
    )
    glass.data.materials.append(bpy.data.materials.new("Open"))
    open_top = glass.data.materials[1]
    open_top.use_nodes = True
    open_top.node_tree.nodes.clear()
    clear = open_top.node_tree.nodes.new("ShaderNodeBsdfTransparent")
    target = open_top.node_tree.nodes.new("ShaderNodeOutputMaterial")
    open_top.node_tree.links.new(clear.outputs[0], target.inputs[0])

    # Foam is a particle system on the domain: it renders as an instanced sphere.
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=(0, 0, -5))
    drop = bpy.context.object
    drop.data.shade_smooth()
    drop.data.materials.append(kit.material("Foam", (0.95, 0.97, 1.0), 0.6))
    for system in tank.particle_systems:
        if system.name == "Liquid":  # the FLIP particles the mesh is made from
            system.settings.render_type = "NONE"
            continue
        system.settings.render_type = "OBJECT"
        system.settings.instance_object = drop
        system.settings.particle_size = 0.005
        system.settings.size_random = 0.5
        kit.log("particle_system", system.name)

    kit.studio(scene, (0, 0, 0.5), 1.0, sky=(0.25, 0.3, 0.36), floor=(0.5, 0.52, 0.54))
    kit.camera(scene, (2.5, -3.9, 2.1), (0.05, 0, 0.5), lens=42)
    return tank, settings


def fire():
    size = (1.8, 1.8, 3.6)
    tank, settings = domain(size, (0, 0, 1.75), "GAS")
    settings.use_adaptive_domain = True
    settings.use_noise = True
    settings.noise_scale = 2
    settings.vorticity = 0.15
    settings.flame_vorticity = 0.6
    settings.burning_rate = 0.4
    settings.flame_smoke = 0.9
    settings.flame_max_temp = 3.0
    settings.use_dissolve_smoke = True
    settings.dissolve_speed = 55

    for index, turn in enumerate((0, 60, 120)):
        bpy.ops.mesh.primitive_cylinder_add(
            radius=0.08,
            depth=1.1,
            location=(0, 0, 0.1 + index * 0.1),
            rotation=(math.pi / 2, 0, math.radians(turn)),
        )
        log = bpy.context.object
        log.data.materials.append(kit.material("Log", (0.06, 0.03, 0.015), 0.9))
        fluid(log, "EFFECTOR").effector_type = "COLLISION"
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=3, radius=0.36, location=(0, 0, 0.42)
    )
    source = bpy.context.object
    source.scale.z = 0.5
    source.hide_render = True
    flow = fluid(source, "FLOW")
    flow.flow_type, flow.flow_behavior = "FIRE", "INFLOW"
    flow.fuel_amount = 1.6
    flow.surface_distance = 0.5
    flow.subframes = 1
    texture = bpy.data.textures.new("Flicker", "CLOUDS")
    texture.noise_scale = 0.25
    flow.use_texture, flow.noise_texture = True, texture
    for frame, offset in ((1, 0.0), (args.frames, 4.0)):
        kit.key(flow, "texture_offset", frame, offset, interpolation="LINEAR")

    mat = bpy.data.materials.new("FireSmoke")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    volume = tree.nodes.new("ShaderNodeVolumePrincipled")
    volume.inputs["Color"].default_value = (0.25, 0.25, 0.27, 1)
    volume.inputs["Density"].default_value = 9
    # Fire light comes from the `flame` grid.
    flame = tree.nodes.new("ShaderNodeAttribute")
    flame.attribute_name = "flame"
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (1.0, 0.05, 0.0, 1)
    ramp.color_ramp.elements[0].position = 0.1
    ramp.color_ramp.elements[1].color = (1.0, 0.55, 0.12, 1)
    strength = tree.nodes.new("ShaderNodeMath")
    strength.operation = "MULTIPLY"
    strength.inputs[1].default_value = 11
    tree.links.new(flame.outputs["Fac"], ramp.inputs[0])
    tree.links.new(ramp.outputs[0], volume.inputs["Emission Color"])
    tree.links.new(flame.outputs["Fac"], strength.inputs[0])
    tree.links.new(strength.outputs[0], volume.inputs["Emission Strength"])
    tree.links.new(volume.outputs[0], out.inputs["Volume"])
    tank.data.materials.append(mat)

    kit.studio(scene, (0, 0, 1), 1.0, sky=(0.01, 0.012, 0.02), floor=(0.18, 0.17, 0.16))
    for light in [o for o in scene.objects if o.type == "LIGHT"]:
        light.data.energy *= 0.25
    kit.camera(scene, (0, -6.2, 1.5), (0, 0, 1.3), lens=62)
    return tank, settings


tank, settings = {"liquid": liquid, "fire": fire}[args.kind]()
kit.output(scene, *((960, 540) if args.kind == "liquid" else (540, 720)))
kit.use_cycles(scene, args.samples)
scene.cycles.transmission_bounces = 10
scene.cycles.volume_step_rate = 1.0 if hasattr(scene.cycles, "volume_step_rate") else 0

start = time.time()
if settings.has_cache_baked_data:
    kit.log("bake", "reused")
else:
    with bpy.context.temp_override(
        object=tank, active_object=tank, selected_objects=[tank]
    ):
        kit.log("bake", bpy.ops.fluid.bake_all())
kit.log("bake_seconds", f"{time.time() - start:.1f}")
cache = settings.cache_directory
for kind in sorted(os.listdir(cache)):
    files = os.listdir(os.path.join(cache, kind))
    size = sum(os.path.getsize(os.path.join(cache, kind, f)) for f in files)
    kit.log(f"cache_{kind}", f"{len(files)} files {size / 1e6:.0f} MB")

if args.still:
    kit.render_still(
        scene, os.path.join(args.out, f"still_{args.kind}.png"), args.still
    )
else:
    kit.film(scene, os.path.join(args.out, args.kind))
