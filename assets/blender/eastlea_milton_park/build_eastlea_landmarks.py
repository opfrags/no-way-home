"""
MAP-24 (Eastlea, Milton Park & Avenues District) — Headless Blender Hero Landmark Generator

Usage:
    blender --background --python assets/blender/eastlea_milton_park/build_eastlea_landmarks.py

World Contract (MAP_CONTRACT.md):
    - Scale: 1 Blender unit = 1 meter
    - Export: Binary glTF 2.0 (.glb) with +Y up (export_yup=True)
    - Materials: PBR Principled BSDF (metallic-roughness)
"""

import os
import bpy
import bmesh
from mathutils import Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def reset_scene():
    """Clear default Blender scene for clean deterministic landmark generation."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, rgba, metallic=0.0, roughness=0.85, emissive=None, emission_strength=0.0):
    """Create a glTF-compatible Principled BSDF PBR material."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emissive is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emissive, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(name, loc, dims, mat):
    """Add an axis-aligned box in Blender Z-up space (exported +Y up)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    return obj


def add_cylinder(name, loc, radius, depth, mat, vertices=12):
    """Add a vertical cylinder in Blender Z-up space."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def add_gable_roof(name, center_xy, z_base, width_x, depth_y, height_z, mat, ridge_along_y=True):
    """Build a clean triangular gable roof prism using bmesh."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()

    cx, cy = center_xy
    hx, hy = width_x * 0.5, depth_y * 0.5
    z0, z1 = z_base, z_base + height_z

    if ridge_along_y:
        v0 = bm.verts.new(Vector((cx - hx, cy - hy, z0)))
        v1 = bm.verts.new(Vector((cx + hx, cy - hy, z0)))
        v2 = bm.verts.new(Vector((cx + hx, cy + hy, z0)))
        v3 = bm.verts.new(Vector((cx - hx, cy + hy, z0)))
        vr0 = bm.verts.new(Vector((cx, cy - hy, z1)))
        vr1 = bm.verts.new(Vector((cx, cy + hy, z1)))
        bm.faces.new((v0, v1, vr0))
        bm.faces.new((v2, v3, vr1))
        bm.faces.new((v1, v2, vr1, vr0))
        bm.faces.new((v3, v0, vr0, vr1))
        bm.faces.new((v3, v2, v1, v0))
    else:
        v0 = bm.verts.new(Vector((cx - hx, cy - hy, z0)))
        v1 = bm.verts.new(Vector((cx + hx, cy - hy, z0)))
        v2 = bm.verts.new(Vector((cx + hx, cy + hy, z0)))
        v3 = bm.verts.new(Vector((cx - hx, cy + hy, z0)))
        vr0 = bm.verts.new(Vector((cx - hx, cy, z1)))
        vr1 = bm.verts.new(Vector((cx + hx, cy, z1)))
        bm.faces.new((v3, v0, vr0))
        bm.faces.new((v1, v2, vr1))
        bm.faces.new((v0, v1, vr1, vr0))
        bm.faces.new((v2, v3, vr0, vr1))
        bm.faces.new((v3, v2, v1, v0))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    return obj


def export_glb(filename):
    """Export current scene to binary glTF 2.0 (.glb) with +Y up for Godot 4.3."""
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {out_path}")


def build_harare_sports_club_pavilion():
    """Classic brick-and-white colonial cricket pavilion with twin gable roofs, balcony, and green awning trim."""
    reset_scene()
    m_brick = make_pbr_mat("Pavilion_Colonial_Brick", (0.58, 0.25, 0.18, 1.0), 0.0, 0.88)
    m_stucco = make_pbr_mat("Pavilion_White_Stucco", (0.93, 0.92, 0.88, 1.0), 0.0, 0.80)
    m_green = make_pbr_mat("Pavilion_Green_Awning", (0.09, 0.36, 0.19, 1.0), 0.05, 0.65)
    m_roof = make_pbr_mat("Pavilion_Corrugated_Roof", (0.22, 0.26, 0.24, 1.0), 0.35, 0.55)

    add_box("PavilionPlinth", (0.0, 0.0, 0.4), (24.4, 11.2, 0.8), m_brick)
    add_box("PavilionGroundHall", (0.0, 0.8, 2.5), (23.0, 8.8, 3.4), m_brick)
    add_box("PavilionUpperHall", (0.0, 1.2, 5.7), (22.4, 7.6, 3.0), m_stucco)

    add_box("ViewingBalconyDeck", (0.0, -4.1, 4.25), (23.6, 3.2, 0.28), m_stucco)
    add_box("BalconyRailFront", (0.0, -5.55, 5.05), (23.6, 0.16, 0.95), m_stucco)
    add_box("BalconyRailWest", (-11.7, -4.1, 5.05), (0.16, 3.0, 0.95), m_stucco)
    add_box("BalconyRailEast", (11.7, -4.1, 5.05), (0.16, 3.0, 0.95), m_stucco)

    for idx, x in enumerate((-11.0, -7.4, -3.7, 0.0, 3.7, 7.4, 11.0)):
        add_cylinder(f"LowerCol_{idx}", (x, -5.2, 2.5), 0.18, 3.4, m_stucco, vertices=10)
        add_cylinder(f"UpperCol_{idx}", (x, -5.2, 5.78), 0.15, 2.85, m_stucco, vertices=10)

    add_gable_roof("WestGableRoof", (-6.2, 0.4), 7.2, 10.6, 10.8, 3.1, m_roof, ridge_along_y=True)
    add_gable_roof("EastGableRoof", (6.2, 0.4), 7.2, 10.6, 10.8, 3.1, m_roof, ridge_along_y=True)
    add_gable_roof("CenterRidgeRoof", (0.0, 1.2), 7.2, 6.2, 8.2, 2.2, m_roof, ridge_along_y=False)

    add_box("GreenAwningEave", (0.0, -5.35, 7.15), (24.0, 1.35, 0.45), m_green)
    add_box("WestGableTrim", (-6.2, -5.05, 7.25), (10.8, 0.22, 0.35), m_green)
    add_box("EastGableTrim", (6.2, -5.05, 7.25), (10.8, 0.22, 0.35), m_green)
    add_box("BalconyGreenBand", (0.0, -5.65, 4.05), (23.8, 0.24, 0.24), m_green)

    export_glb("harare_sports_club_pavilion.glb")


def build_parirenyatwa_canopy():
    """Parirenyatwa Hospital cantilevered drop-off canopy with ambulance bay pillars and red-cross fascia."""
    reset_scene()
    m_conc = make_pbr_mat("Hospital_Concrete_Canopy", (0.86, 0.86, 0.84, 1.0), 0.0, 0.82)
    m_steel = make_pbr_mat("Hospital_Steel_Pillars", (0.28, 0.32, 0.36, 1.0), 0.72, 0.38)
    m_red = make_pbr_mat(
        "Hospital_RedCross_Signage",
        (0.84, 0.08, 0.08, 1.0),
        0.05,
        0.40,
        emissive=(0.85, 0.08, 0.08),
        emission_strength=1.5,
    )

    add_box("DropOffKerb", (0.0, 4.6, 0.15), (22.0, 3.2, 0.30), m_conc)
    add_box("VestibuleWall", (0.0, 5.8, 2.6), (18.0, 0.8, 4.8), m_conc)

    add_box("CanopyDeck", (0.0, -0.4, 5.15), (22.6, 11.4, 0.65), m_conc)
    add_box("FasciaFront", (0.0, -5.85, 5.75), (22.6, 0.55, 0.65), m_conc)
    add_box("FasciaWest", (-11.05, -0.4, 5.75), (0.50, 11.4, 0.65), m_conc)
    add_box("FasciaEast", (11.05, -0.4, 5.75), (0.50, 11.4, 0.65), m_conc)

    for idx, x in enumerate((-9.6, -3.2, 3.2, 9.6)):
        add_cylinder(f"AmbulancePillar_{idx}", (x, -4.6, 2.425), 0.28, 4.85, m_steel, vertices=12)
        add_box(f"PillarBase_{idx}", (x, -4.6, 0.35), (0.78, 0.78, 0.70), m_steel)
        add_box(f"CantileverBeam_{idx}", (x, -0.4, 4.75), (0.34, 10.6, 0.38), m_steel)

    for idx, x in enumerate((-8.5, 8.5)):
        add_cylinder(f"RearPillar_{idx}", (x, 3.6, 2.575), 0.24, 4.55, m_steel, vertices=12)

    add_box("RedCrossHoriz", (0.0, -6.18, 5.78), (2.2, 0.14, 0.52), m_red)
    add_box("RedCrossVert", (0.0, -6.18, 5.78), (0.52, 0.14, 1.85), m_red)
    add_box("SignageStripeWest", (-6.5, -6.15, 5.75), (7.4, 0.10, 0.26), m_red)
    add_box("SignageStripeEast", (6.5, -6.15, 5.75), (7.4, 0.10, 0.26), m_red)

    export_glb("parirenyatwa_canopy.glb")


if __name__ == "__main__":
    build_harare_sports_club_pavilion()
    build_parirenyatwa_canopy()
