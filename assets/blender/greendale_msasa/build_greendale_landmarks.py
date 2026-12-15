"""
No Way Home — MAP-26 Blender Hero Landmark Generator (Greendale & Msasa Upgrade for MAP-13)
Usage (headless):
    blender --background --python assets/blender/greendale_msasa/build_greendale_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/greendale_msasa/kamfinsa_arcade.glb (4 PBR materials)
    - assets/blender/greendale_msasa/msasa_gantry_crane.glb (3 PBR materials)
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset to an empty scene before building each hero landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.7):
    """Create a Principled BSDF PBR material compatible with Godot 4.3 glTF 2.0 import."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign(obj, mat):
    """Assign a PBR material to the active mesh object."""
    obj.data.materials.append(mat)


def add_box(loc, scale, mat, name="Box"):
    """Add a 1m-unit scaled box (Blender Z-up -> glTF +Y up on export)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, scale=scale)
    obj = bpy.context.active_object
    obj.name = name
    assign(obj, mat)
    return obj


def add_cylinder(loc, radius, depth, mat, name="Cylinder", vertices=10):
    """Add a vertical cylinder in Blender Z-up space."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    assign(obj, mat)
    return obj


def add_strut(p0, p1, thickness, mat, name="Strut"):
    """Create an oriented rectangular structural steel beam between p0 and p1."""
    v0, v1 = Vector(p0), Vector(p1)
    diff = v1 - v0
    length = diff.length
    mid = (v0 + v1) * 0.5
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (thickness, thickness, length)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = diff.to_track_quat("Z", "Y")
    assign(obj, mat)
    return obj


def add_hipped_roof(name, cx, cy, z_base, sx, sy, height, mat, ridge_ratio=0.72):
    """Create a 4-sided hipped roof mesh in Blender Z-up space."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    hx, hy = sx * 0.5, sy * 0.5
    rx = hx * ridge_ratio
    v0 = bm.verts.new((cx - hx, cy - hy, z_base))
    v1 = bm.verts.new((cx + hx, cy - hy, z_base))
    v2 = bm.verts.new((cx + hx, cy + hy, z_base))
    v3 = bm.verts.new((cx - hx, cy + hy, z_base))
    r0 = bm.verts.new((cx - rx, cy, z_base + height))
    r1 = bm.verts.new((cx + rx, cy, z_base + height))
    bm.faces.new((v0, v1, r1, r0))
    bm.faces.new((v2, v3, r0, r1))
    bm.faces.new((v3, v0, r0))
    bm.faces.new((v1, v2, r1))
    bm.faces.new((v3, v2, v1, v0))
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    assign(obj, mat)
    return obj


def export_glb(filename):
    """Export current scene as a binary glTF 2.0 (.glb) with +Y up."""
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {out_path}")


def build_kamfinsa_arcade():
    """Build Kamfinsa Shopping Arcade (4 PBR materials)."""
    clear_scene()
    m_plaster = make_mat("KamfinsaCreamPlaster", (0.90, 0.86, 0.77, 1.0), metallic=0.0, roughness=0.76)
    m_brick = make_mat("MsasaRedBrick", (0.58, 0.24, 0.17, 1.0), metallic=0.0, roughness=0.84)
    m_ibr = make_mat("IBRCharcoalRoof", (0.22, 0.24, 0.27, 1.0), metallic=0.65, roughness=0.42)
    m_glass = make_mat("ShopfrontGlass", (0.18, 0.28, 0.34, 1.0), metallic=0.20, roughness=0.12)

    # Raised pedestrian walkway apron & main retail block
    add_box((0.0, 0.0, 0.15), (28.4, 12.4, 0.3), m_brick, "ArcadeWalkwayApron")
    add_box((0.0, 1.6, 2.95), (26.0, 8.4, 5.3), m_plaster, "ArcadeMainMass")

    # Red-brick wainscot base & stepped central signage parapet
    add_box((0.0, -2.65, 0.75), (26.2, 0.25, 0.9), m_brick, "WainscotBase")
    add_box((0.0, -2.45, 6.2), (11.0, 0.55, 1.3), m_plaster, "ParapetGableMid")
    add_box((0.0, -2.45, 7.1), (6.4, 0.6, 0.75), m_brick, "ParapetGableCap")

    # 5 glazed retail shopfront bays
    for i in range(5):
        bx = -10.0 + i * 5.0
        add_box((bx, -2.68, 2.45), (3.9, 0.18, 2.7), m_glass, f"ShopfrontBay_{i}")

    # 7 red-brick colonnade piers along shaded front verandah
    for i in range(7):
        px = -12.0 + i * 4.0
        add_box((px, -5.4, 2.05), (0.52, 0.52, 3.5), m_brick, f"VerandahPier_{i}")

    # IBR corrugated verandah awning & hipped roof
    add_box((0.0, -4.1, 3.95), (26.8, 3.3, 0.32), m_ibr, "VerandahAwningIBR")
    add_hipped_roof("ArcadeMainRoofIBR", 0.0, 1.6, 5.6, 26.8, 9.2, 1.8, m_ibr, ridge_ratio=0.72)
    export_glb("kamfinsa_arcade.glb")


def build_msasa_gantry_crane():
    """Build Msasa Industrial Container Gantry Crane (3 PBR materials)."""
    clear_scene()
    m_yellow = make_mat("IndustrialSafetyYellow", (0.92, 0.68, 0.08, 1.0), metallic=0.60, roughness=0.40)
    m_steel = make_mat("GalvanizedSteelDark", (0.24, 0.26, 0.29, 1.0), metallic=0.82, roughness=0.36)
    m_cont = make_mat("ContainerOxideRed", (0.56, 0.16, 0.14, 1.0), metallic=0.35, roughness=0.62)

    # Left & right rail sills, wheel bogies, and A-frame portal legs
    for side, sx in [("West", -11.0), ("East", 11.0)]:
        add_box((sx, 0.0, 0.55), (1.2, 9.2, 0.7), m_steel, f"RailSill_{side}")
        for i, wy in enumerate([-3.8, -1.8, 1.8, 3.8]):
            add_cylinder((sx, wy, 0.2), 0.35, 0.4, m_steel, f"Bogie_{side}_{i}", vertices=10)
        add_strut((sx, 4.0, 0.9), (sx * 0.92, 1.1, 13.5), 0.75, m_yellow, f"PortalLegN_{side}")
        add_strut((sx, -4.0, 0.9), (sx * 0.92, -1.1, 13.5), 0.75, m_yellow, f"PortalLegS_{side}")
        add_strut((sx * 0.96, 2.55, 7.2), (sx * 0.96, -2.55, 7.2), 0.45, m_steel, f"MidTie_{side}")
        add_strut((sx, 3.8, 1.2), (sx * 0.96, -2.4, 7.2), 0.28, m_steel, f"CrossBraceA_{side}")
        add_strut((sx, -3.8, 1.2), (sx * 0.96, 2.4, 7.2), 0.28, m_steel, f"CrossBraceB_{side}")

    # Twin 28m overhead box girders & end ties
    add_box((0.0, 1.15, 14.1), (28.0, 0.85, 1.35), m_yellow, "OverheadGirderNorth")
    add_box((0.0, -1.15, 14.1), (28.0, 0.85, 1.35), m_yellow, "OverheadGirderSouth")
    for i, ex in enumerate([-13.6, -10.1, 10.1, 13.6]):
        add_box((ex, 0.0, 14.1), (0.55, 2.6, 1.15), m_steel, f"GirderTie_{i}")

    # Overhead hoist trolley, operator cab, cables, spreader, and suspended 20-ft container
    tx = 2.0
    add_box((tx, 0.0, 15.1), (3.6, 2.9, 0.75), m_steel, "HoistTrolley")
    add_box((tx + 1.8, -1.8, 12.6), (2.1, 1.7, 2.2), m_yellow, "OperatorCab")
    for ci, (cx_off, cy_off) in enumerate([(-2.4, -0.9), (-2.4, 0.9), (2.4, -0.9), (2.4, 0.9)]):
        add_cylinder((tx + cx_off, cy_off, 11.0), 0.06, 7.5, m_steel, f"HoistCable_{ci}", vertices=6)
    add_box((tx, 0.0, 7.2), (6.2, 2.55, 0.35), m_yellow, "ContainerSpreader")
    add_box((tx, 0.0, 5.7), (6.06, 2.44, 2.59), m_cont, "SuspendedContainer20ft")
    export_glb("msasa_gantry_crane.glb")


if __name__ == "__main__":
    build_kamfinsa_arcade()
    build_msasa_gantry_crane()
