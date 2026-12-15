"""
MAP-23 (Southerton, Workington & Willowvale Industrial District) — Headless Blender Hero Landmark Generator

Usage:
    blender --background --python assets/blender/southerton_workington/build_southerton_landmarks.py

World Contract (MAP_CONTRACT.md):
    - Scale: 1 Blender unit = 1 meter
    - Export: Binary glTF 2.0 (.glb) with +Y up (export_yup=True)
    - Materials: PBR Principled BSDF (metallic-roughness)
"""

import os
import math
import bpy
import bmesh

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def reset_scene():
    """Start from a clean empty Blender scene before constructing each landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, rgba, metallic=0.0, roughness=0.85):
    """Create a glTF-compatible Principled BSDF PBR material."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_box(name, loc, dims, mat):
    """Add an axis-aligned box (Blender Z-up; converted to +Y up on glTF export)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    return obj


def add_cylinder(name, loc, radius, depth, mat, vertices=24, top_radius=None):
    """Add a vertical cylinder or tapered frustum (cone) centered at loc."""
    if top_radius is None or abs(top_radius - radius) < 1e-4:
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=vertices, radius=radius, depth=depth, location=loc
        )
    else:
        bpy.ops.mesh.primitive_cone_add(
            vertices=vertices, radius1=radius, radius2=top_radius, depth=depth, location=loc
        )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def add_sawtooth_bay(name, x0, x1, y0, y1, z_base, peak_h, mat):
    """Build a single north-light sawtooth industrial roof bay using bmesh."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    v0 = bm.verts.new((x0, y0, z_base))
    v1 = bm.verts.new((x1, y0, z_base))
    v2 = bm.verts.new((x0, y0, z_base + peak_h))
    v3 = bm.verts.new((x0, y1, z_base))
    v4 = bm.verts.new((x1, y1, z_base))
    v5 = bm.verts.new((x0, y1, z_base + peak_h))
    bm.faces.new((v0, v1, v2))
    bm.faces.new((v4, v3, v5))
    bm.faces.new((v1, v4, v5, v2))
    bm.faces.new((v3, v0, v2, v5))
    bm.faces.new((v0, v3, v4, v1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    return obj


def export_glb(filepath):
    """Export all scene meshes to binary glTF 2.0 (+Y up, materials included)."""
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
    )


def build_southerton_grain_silos():
    """Cluster of 4 cylindrical concrete grain silos with elevated conveyor headhouse and steel loading chute."""
    reset_scene()
    m_concrete = make_pbr_mat("Silo_Weathered_Concrete", (0.64, 0.62, 0.58, 1.0), 0.0, 0.90)
    m_plinth = make_pbr_mat("Concrete_Foundation_Plinth", (0.44, 0.43, 0.41, 1.0), 0.0, 0.93)
    m_headhouse = make_pbr_mat("Galvanized_Headhouse_Steel", (0.58, 0.61, 0.64, 1.0), 0.72, 0.42)
    m_chute = make_pbr_mat("Painted_Chute_Steel", (0.62, 0.28, 0.16, 1.0), 0.65, 0.48)

    # Reinforced concrete foundation plinth (Blender Z-up)
    add_box("FoundationPlinth", (0.0, 0.0, 0.7), (18.0, 18.0, 1.4), m_plinth)

    # 2x2 battery of cylindrical concrete grain silos with tapered cap rings
    for idx, (sx, sy) in enumerate([(-4.1, -4.1), (4.1, -4.1), (-4.1, 4.1), (4.1, 4.1)], start=1):
        add_cylinder(f"GrainSilo_{idx}", (sx, sy, 12.4), 3.6, 22.0, m_concrete, vertices=24)
        add_cylinder(f"GrainSiloCap_{idx}", (sx, sy, 24.0), 3.6, 1.2, m_concrete, vertices=24, top_radius=1.8)

    # Central grain elevator shaft and elevated conveyor headhouse
    add_box("ElevatorShaft", (0.0, 0.0, 14.0), (3.2, 3.2, 25.2), m_plinth)
    add_box("ConveyorHeadhouse", (0.0, 0.0, 26.2), (16.4, 5.2, 3.2), m_headhouse)
    add_box("CrossGallery", (0.0, 0.0, 25.4), (4.2, 14.8, 2.2), m_headhouse)

    # Angled steel loading chute, discharge hopper, and truck-bay support gantry
    chute = add_box("LoadingChute", (0.0, -7.4, 10.0), (1.4, 10.8, 1.2), m_chute)
    chute.rotation_euler.x = math.radians(52.0)
    add_box("DischargeHopper", (0.0, -10.8, 5.0), (2.0, 2.0, 1.4), m_chute)
    add_box("GantryPostWest", (-3.6, -10.8, 3.8), (0.45, 0.45, 7.6), m_chute)
    add_box("GantryPostEast", (3.6, -10.8, 3.8), (0.45, 0.45, 7.6), m_chute)
    add_box("GantryCrossbeam", (0.0, -10.8, 7.4), (7.8, 0.65, 0.55), m_chute)

    export_glb(os.path.join(OUT_DIR, "southerton_grain_silos.glb"))


def build_workington_foundry_hall():
    """Sawtooth industrial warehouse with twin smokestacks and steel gantry crane bay."""
    reset_scene()
    m_brick = make_pbr_mat("Foundry_Red_Brick", (0.54, 0.25, 0.19, 1.0), 0.0, 0.88)
    m_roof = make_pbr_mat("Sawtooth_Corrugated_Roof", (0.42, 0.46, 0.49, 1.0), 0.58, 0.52)
    m_steel = make_pbr_mat("Smokestack_Gantry_Steel", (0.24, 0.26, 0.28, 1.0), 0.78, 0.44)

    # Main brick foundry warehouse hall and plinth collar
    add_box("FoundryMainHall", (0.0, 0.0, 4.25), (24.0, 16.0, 8.5), m_brick)
    add_box("FoundryPlinth", (0.0, 0.0, 0.4), (24.6, 16.6, 0.8), m_steel)

    # 3-bay sawtooth north-light roof
    for i in range(3):
        bx0 = -12.0 + i * 8.0
        add_sawtooth_bay(f"SawtoothBay_{i+1}", bx0, bx0 + 8.0, -8.2, 8.2, 8.5, 3.4, m_roof)

    # Twin tapered industrial smokestacks with flue bases and collar bands
    for idx, sx in enumerate((-6.5, 6.5), start=1):
        add_box(f"FlueBase_{idx}", (sx, 9.8, 2.0), (3.2, 3.2, 4.0), m_brick)
        add_cylinder(f"Smokestack_{idx}", (sx, 9.8, 13.0), 1.05, 18.0, m_steel, vertices=20, top_radius=0.78)
        add_cylinder(f"StackCollarLow_{idx}", (sx, 9.8, 11.18), 1.15, 0.35, m_roof, vertices=20)
        add_cylinder(f"StackCollarHigh_{idx}", (sx, 9.8, 17.68), 1.02, 0.35, m_roof, vertices=20)

    # Steel gantry crane bay along loading apron
    for idx, gx in enumerate((-11.0, -3.6, 3.6, 11.0), start=1):
        add_box(f"GantryColumn_{idx}", (gx, -13.5, 3.6), (0.5, 0.5, 7.2), m_steel)
        add_box(f"GantryTie_{idx}", (gx, -10.75, 7.1), (0.45, 6.0, 0.55), m_steel)
    add_box("CraneRailOuter", (0.0, -13.5, 7.0), (22.8, 0.55, 0.7), m_steel)
    add_box("CraneRailInner", (0.0, -8.4, 7.0), (22.8, 0.55, 0.7), m_steel)
    add_box("OverheadBridgeBeam", (2.0, -10.95, 7.65), (1.1, 5.8, 0.75), m_roof)

    export_glb(os.path.join(OUT_DIR, "workington_foundry_hall.glb"))


if __name__ == "__main__":
    build_southerton_grain_silos()
    build_workington_foundry_hall()
