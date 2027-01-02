"""Runs inside Blender: see test-bl-kit.sh."""

import os
import sys
import unittest

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import bl_kit as kit  # noqa: E402


def mesh_object(name="Cube"):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(0, 0, 0), (1, 0, 0), (0, 1, 0)], [], [(0, 1, 2)])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def armature(rolls):
    """Two arms pointing left and right, each with its own bone roll."""
    obj = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    for (name, side), roll in zip((("arm.L", 1), ("arm.R", -1)), rolls):
        bone = obj.data.edit_bones.new(name)
        bone.head, bone.tail, bone.roll = (0, 0, 0), (side, 0, 0), roll
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


class Kit(unittest.TestCase):
    def setUp(self):
        self.scene = kit.reset(frames=10)

    def test_keys_are_found_through_the_slot(self):
        obj = mesh_object()
        obj.keyframe_insert("location", frame=1)
        self.assertEqual(len(list(kit.fcurves_of(obj))), 3)
        self.assertFalse(hasattr(obj.animation_data.action, "fcurves"))

    def test_new_keys_do_not_overshoot(self):
        obj = mesh_object()
        obj.keyframe_insert("location", frame=1)
        handles = {
            p.handle_left_type for c in kit.fcurves_of(obj) for p in c.keyframe_points
        }
        self.assertEqual(handles, {"AUTO_CLAMPED"})

    def test_modifier_inputs(self):
        tree = bpy.data.node_groups.new("T", "GeometryNodeTree")
        tree.interface.new_socket(
            "My Size", in_out="INPUT", socket_type="NodeSocketFloat"
        )
        modifier = kit.add_nodes(mesh_object(), tree, My_Size=2.5)
        name = tree.interface.items_tree[0].identifier
        self.assertEqual(getattr(modifier.properties.inputs, name).value, 2.5)
        with self.assertRaises(TypeError):
            modifier[name] = 1.0
        with self.assertRaises(KeyError):
            kit.add_nodes(mesh_object(), tree, Missing=1)

    def test_hair_dynamics_starts_without_physics(self):
        group = kit.asset_group("Hair Dynamics")
        mode = next(s for s in group.interface.items_tree if s.name == "Mode")
        self.assertEqual(mode.default_value, "Animation")

    def test_fluid_cache_starts_as_replay(self):
        modifier = mesh_object().modifiers.new("Fluid", "FLUID")
        self.assertIsNone(modifier.domain_settings)
        modifier.fluid_type = "DOMAIN"
        self.assertEqual(modifier.domain_settings.cache_type, "REPLAY")

    def test_pose_ignores_bone_roll(self):
        rig = armature((0.0, 1.3))
        for name, sign in (("arm.L", 1), ("arm.R", -1)):
            kit.pose(rig.pose.bones[name], turn=(0, 90 * sign, 0))
        bpy.context.view_layer.update()
        for name in ("arm.L", "arm.R"):
            self.assertLess(
                (rig.pose.bones[name].tail - Vector((0, 0, -1))).length, 1e-4
            )

    def test_pose_order_lowers_then_swings(self):
        rig = armature((0.4, 0.0))
        arm = rig.pose.bones["arm.L"]
        kit.pose(arm, turn=(90, 90, 0), order="YXZ")
        bpy.context.view_layer.update()
        self.assertGreater(abs(arm.tail.y), 0.99)
        kit.pose(arm, turn=(90, 90, 0))
        bpy.context.view_layer.update()
        self.assertLess(abs(arm.tail.y), 0.01)

    def test_tree_builds_a_modifier(self):
        t = kit.Tree("Lift", Height=2.0)
        raised = t.add(
            "GeometryNodeSetPosition",
            {
                "Geometry": t.add("GeometryNodeMeshCube"),
                "Offset": t.add(
                    "ShaderNodeCombineXYZ", {"Z": t.math("ADD", t.inputs["Height"], 1)}
                ),
            },
        )
        t.finish(raised)
        obj = mesh_object()
        kit.add_nodes(obj, t.group)
        shape = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        self.assertEqual(len(shape.vertices), 8)
        self.assertAlmostEqual(max(v.co.z for v in shape.vertices), 3.5)
        with self.assertRaises(KeyError):
            t.add("GeometryNodeMeshCube", {"Missing": 1})

    def test_new_strokes_have_no_fill(self):
        pencil = bpy.data.grease_pencils.new("P")
        drawing = pencil.layers.new("L").frames.new(1).drawing
        drawing.add_strokes([3])
        self.assertEqual(drawing.strokes[-1].fill_id, 0)


result = unittest.TextTestRunner(verbosity=1).run(
    unittest.defaultTestLoader.loadTestsFromTestCase(Kit)
)
if not result.wasSuccessful():
    raise SystemExit(1)
