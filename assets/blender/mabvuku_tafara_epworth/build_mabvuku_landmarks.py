"""
MAP-22 (Mabvuku, Tafara & Epworth District) — Headless Blender Hero Landmark Generator

Usage:
    blender --background --python assets/blender/mabvuku_tafara_epworth/build_mabvuku_landmarks.py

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
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, rgba, metallic=0.0, roughness=0.85):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_boulder(name, loc, scale, mat, subdivs=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivs, radius=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Apply subtle organic granite displacement
    for v in obj.data.vertices:
        wobble = 1.0 + 0.06 * ((v.co.x * 1.3 + v.co.y * 0.9) % 1.0 - 0.5)
        v.co *= wobble
    obj.data.materials.append(mat)
    return obj


def add_box(name, loc, dims, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    return obj


def build_chiremba_balancing_rocks():
    """Sculpted multi-boulder granite monument on a terraced kopje base."""
    reset_scene()
    m_base = make_pbr_mat("Kopje_Mossy_Base", (0.32, 0.31, 0.27, 1.0), 0.0, 0.94)
    m_granite = make_pbr_mat("Harare_Weathered_Granite", (0.49, 0.46, 0.42, 1.0), 0.0, 0.88)
    m_lichen = make_pbr_mat("Chiremba_Golden_Lichen", (0.68, 0.56, 0.28, 1.0), 0.0, 0.82)

    # Terraced kopje base (Blender Z-up -> exported +Y up)
    add_boulder("KopjeBaseMain", (0.0, 0.0, 1.0), (7.2, 5.8, 1.6), m_base)
    add_boulder("KopjeBaseWest", (-3.2, -1.1, 2.2), (3.8, 3.2, 1.5), m_base)
    add_boulder("KopjeBaseEast", (3.4, 0.9, 2.0), (3.5, 3.0, 1.4), m_base)

    # Iconic stacked balancing granite boulders
    add_boulder("GraniteTier1", (0.0, 0.0, 3.8), (3.6, 2.9, 2.1), m_granite)
    add_boulder("GraniteTier2", (0.2, 0.1, 6.4), (2.6, 2.2, 1.6), m_granite)
    add_boulder("GraniteTier3", (-0.3, -0.1, 8.6), (3.1, 2.3, 1.4), m_granite)
    add_boulder("GraniteFlank", (-3.5, -1.2, 4.1), (1.9, 1.7, 1.4), m_granite)

    # Golden-lichen weathered capstones
    add_boulder("LichenCapTop", (0.1, 0.0, 10.6), (2.2, 1.8, 1.15), m_lichen)
    add_boulder("LichenCapEast", (3.3, 0.8, 3.7), (1.8, 1.5, 1.1), m_lichen)

    out_path = os.path.join(OUT_DIR, "chiremba_balancing_rocks.glb")
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_yup=True)
    print("Exported:", out_path)


def build_mabvuku_community_hall():
    """Eastern Harare red-brick community hall with corrugated gable roof and covered veranda."""
    reset_scene()
    m_brick = make_pbr_mat("Zim_Red_Face_Brick", (0.58, 0.25, 0.18, 1.0), 0.0, 0.86)
    m_roof = make_pbr_mat("Corrugated_Galvanized_Iron", (0.56, 0.59, 0.62, 1.0), 0.65, 0.42)
    m_plaster = make_pbr_mat("Concrete_Veranda_Plaster", (0.80, 0.77, 0.70, 1.0), 0.0, 0.78)

    # Main brick hall & veranda pillars
    add_box("HallMainBody", (0.0, 0.0, 2.6), (18.0, 11.0, 4.8), m_brick)
    for px in (-7.5, -3.75, 0.0, 3.75, 7.5):
        add_box(f"VerandaPillar_{px}", (px, -6.8, 1.8), (0.5, 0.5, 3.2), m_brick)
    add_box("StageAnnex", (0.0, 5.6, 1.7), (4.2, 0.4, 3.0), m_brick)

    # Corrugated gable roof (triangular prism) + veranda canopy + ridge cap
    mesh = bpy.data.meshes.new("GableRoofMesh")
    bm = bmesh.new()
    hw, hl, h = 9.8, 6.3, 3.2
    v_fl = bm.verts.new((-hw, -hl, 5.0))
    v_fr = bm.verts.new((hw, -hl, 5.0))
    v_ft = bm.verts.new((0.0, -hl, 5.0 + h))
    v_bl = bm.verts.new((-hw, hl, 5.0))
    v_br = bm.verts.new((hw, hl, 5.0))
    v_bt = bm.verts.new((0.0, hl, 5.0 + h))
    bm.faces.new((v_fl, v_fr, v_ft))
    bm.faces.new((v_br, v_bl, v_bt))
    bm.faces.new((v_fl, v_ft, v_bt, v_bl))
    bm.faces.new((v_fr, v_br, v_bt, v_ft))
    bm.faces.new((v_bl, v_br, v_fr, v_fl))
    bm.to_mesh(mesh)
    bm.free()
    roof_obj = bpy.data.objects.new("GableRoof", mesh)
    bpy.context.collection.objects.link(roof_obj)
    roof_obj.data.materials.append(m_roof)

    add_box("VerandaRoof", (0.0, -6.4, 3.55), (18.8, 3.2, 0.22), m_roof)
    add_box("RidgeCap", (0.0, 0.0, 8.22), (0.35, 12.8, 0.18), m_roof)

    # Concrete plinth, steps, and front window/door trim
    add_box("ConcretePlinth", (0.0, -1.2, 0.2), (19.2, 14.4, 0.4), m_plaster)
    add_box("EntranceSteps", (0.0, -8.8, 0.1), (6.0, 1.2, 0.2), m_plaster)
    add_box("WindowFrameWest", (-5.5, -5.55, 2.8), (2.6, 0.12, 1.4), m_plaster)
    add_box("WindowFrameEast", (5.5, -5.55, 2.8), (2.6, 0.12, 1.4), m_plaster)
    add_box("MainDoorFrame", (0.0, -5.55, 1.6), (2.4, 0.14, 2.6), m_plaster)

    out_path = os.path.join(OUT_DIR, "mabvuku_community_hall.glb")
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_yup=True)
    print("Exported:", out_path)


if __name__ == "__main__":
    build_chiremba_balancing_rocks()
    build_mabvuku_community_hall()
