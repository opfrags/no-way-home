"""
No Way Home — MAP-19 Blender Hero Landmark Generator (Kuwadzana & Dzivarasekwa District)
Usage (headless):
    blender --background --python assets/blender/kuwadzana_dzivarasekwa/build_kuwadzana_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/kuwadzana_dzivarasekwa/kuwadzana_terminus_canopy.glb
    - assets/blender/kuwadzana_dzivarasekwa/dzivarasekwa_clock_plaza.glb
"""
import os
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset Blender to an empty scene before building each hero landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.7):
    """Create a PBR Principled BSDF material for glTF 2.0 export."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_box(name, loc_y_up, size_y_up, mat):
    """Add a box specified in Godot (+Y up) coordinates, converted to Blender (+Z up)."""
    x, y, z = loc_y_up
    sx, sy, sz = size_y_up
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -z, y))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (sx, sz, sy)
    bpy.ops.object.transform_apply(scale=True)
    obj.data.materials.append(mat)
    return obj


def add_cone(name, loc_y_up, r1, r2, height, mat, verts=8):
    """Add a cylinder/cone specified in Godot (+Y up) coordinates."""
    x, y, z = loc_y_up
    bpy.ops.mesh.primitive_cone_add(
        vertices=verts, radius1=r1, radius2=r2, depth=height, location=(x, -z, y)
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def export_glb(filename):
    """Export the active scene to binary glTF 2.0 (+Y up, 1 unit = 1m)."""
    filepath = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"[MAP-19] Exported {filepath}")


def build_kuwadzana_terminus_canopy():
    """Build commuter kombi/bus terminus steel truss canopy with boarding islands and shelter bays."""
    clear_scene()
    m_concrete = make_mat("Harare_BoardingConcrete", (0.58, 0.56, 0.53, 1.0), metallic=0.0, roughness=0.88)
    m_steel = make_mat("Galvanized_TrussSteel", (0.32, 0.36, 0.40, 1.0), metallic=0.78, roughness=0.38)
    m_roof = make_mat("IBR_RoofingSheet", (0.20, 0.42, 0.34, 1.0), metallic=0.45, roughness=0.48)
    m_yellow = make_mat("KombiBay_SafetyYellow", (0.92, 0.72, 0.10, 1.0), metallic=0.10, roughness=0.45)

    for idx, iz in enumerate((-7.0, 0.0, 7.0)):
        add_box(f"BoardingIsland_{idx}", (0.0, 0.16, iz), (28.0, 0.32, 2.6), m_concrete)
        add_box(f"KerbNorth_{idx}", (0.0, 0.34, iz - 1.22), (27.6, 0.05, 0.14), m_yellow)
        add_box(f"KerbSouth_{idx}", (0.0, 0.34, iz + 1.22), (27.6, 0.05, 0.14), m_yellow)
        for b_i, bx in enumerate((-9.0, -3.0, 3.0, 9.0)):
            add_box(f"Bench_{idx}_{b_i}", (bx, 0.56, iz), (2.2, 0.48, 0.55), m_concrete)
            add_box(f"BayDivider_{idx}_{b_i}", (bx, 1.55, iz), (0.12, 1.4, 1.2), m_yellow)

    for ix_i, ix in enumerate((-12.0, -4.0, 4.0, 12.0)):
        for iz_i, iz in enumerate((-7.0, 0.0, 7.0)):
            add_box(f"SteelCol_{ix_i}_{iz_i}", (ix, 2.7, iz), (0.36, 5.0, 0.36), m_steel)
            add_box(f"ColPlinth_{ix_i}_{iz_i}", (ix, 0.55, iz), (0.65, 0.55, 0.65), m_concrete)
        add_box(f"TrussBottom_{ix_i}", (ix, 5.15, 0.0), (0.28, 0.30, 18.0), m_steel)
        add_box(f"TrussTop_{ix_i}", (ix, 6.05, 0.0), (0.24, 0.26, 16.4), m_steel)
        for w_i, wz in enumerate((-6.5, -3.25, 0.0, 3.25, 6.5)):
            add_box(f"TrussWeb_{ix_i}_{w_i}", (ix, 5.60, wz), (0.18, 0.85, 0.18), m_steel)

    for p_i, pz in enumerate((-8.2, -4.1, 0.0, 4.1, 8.2)):
        add_box(f"Purlin_{p_i}", (0.0, 6.22, pz), (29.0, 0.20, 0.20), m_steel)

    add_box("CanopyRoofNorth", (0.0, 6.55, -4.6), (30.0, 0.18, 9.4), m_roof)
    add_box("CanopyRoofSouth", (0.0, 6.55, 4.6), (30.0, 0.18, 9.4), m_roof)
    add_box("RidgeMonitor", (0.0, 7.05, 0.0), (29.6, 0.22, 2.2), m_roof)
    add_box("FasciaNorth", (0.0, 6.32, -9.35), (30.0, 0.52, 0.14), m_yellow)
    add_box("FasciaSouth", (0.0, 6.32, 9.35), (30.0, 0.52, 0.14), m_yellow)

    export_glb("kuwadzana_terminus_canopy.glb")


def build_dzivarasekwa_clock_plaza():
    """Build civic plaza clock pillar with stepped brick plinth and brass dial housing."""
    clear_scene()
    m_brick = make_mat("Zimbabwe_FaceBrick", (0.56, 0.25, 0.17, 1.0), metallic=0.0, roughness=0.84)
    m_stone = make_mat("Civic_LimestonePillar", (0.82, 0.79, 0.72, 1.0), metallic=0.0, roughness=0.68)
    m_brass = make_mat("Polished_ClockBrass", (0.84, 0.66, 0.24, 1.0), metallic=0.88, roughness=0.24)

    add_box("PlinthStep1", (0.0, 0.25, 0.0), (10.0, 0.50, 10.0), m_brick)
    add_box("PlinthStep2", (0.0, 0.75, 0.0), (7.6, 0.50, 7.6), m_brick)
    add_box("PlinthStep3", (0.0, 1.25, 0.0), (5.4, 0.50, 5.4), m_brick)
    for b_i, (bx, bz) in enumerate(((-4.2, -4.2), (4.2, -4.2), (-4.2, 4.2), (4.2, 4.2))):
        add_box(f"Bollard_{b_i}", (bx, 0.95, bz), (0.55, 0.90, 0.55), m_brick)
        add_box(f"BollardCap_{b_i}", (bx, 1.45, bz), (0.62, 0.10, 0.62), m_brass)

    add_box("PillarBase", (0.0, 3.00, 0.0), (3.0, 3.0, 3.0), m_stone)
    add_box("LowerCornice", (0.0, 4.65, 0.0), (3.3, 0.30, 3.3), m_stone)
    add_box("PillarShaft", (0.0, 7.20, 0.0), (2.35, 4.8, 2.35), m_stone)
    add_box("UpperCornice", (0.0, 9.75, 0.0), (2.75, 0.30, 2.75), m_stone)

    add_box("DialHousing", (0.0, 11.10, 0.0), (2.50, 2.40, 2.50), m_brass)
    add_box("DialFaceS", (0.0, 11.10, 1.28), (1.80, 1.80, 0.08), m_stone)
    add_box("DialFaceN", (0.0, 11.10, -1.28), (1.80, 1.80, 0.08), m_stone)
    add_box("DialFaceE", (1.28, 11.10, 0.0), (0.08, 1.80, 1.80), m_stone)
    add_box("DialFaceW", (-1.28, 11.10, 0.0), (0.08, 1.80, 1.80), m_stone)

    for i, sz in enumerate((1.34, -1.34)):
        add_box(f"HandMinZ_{i}", (0.0, 11.35, sz), (0.10, 0.68, 0.05), m_brass)
        add_box(f"HandHrZ_{i}", (0.25, 11.10, sz), (0.52, 0.10, 0.05), m_brass)
    for i, sx in enumerate((1.34, -1.34)):
        add_box(f"HandMinX_{i}", (sx, 11.35, 0.0), (0.05, 0.68, 0.10), m_brass)
        add_box(f"HandHrX_{i}", (sx, 11.10, 0.25), (0.05, 0.10, 0.52), m_brass)

    add_box("CrownTrim", (0.0, 12.48, 0.0), (2.80, 0.36, 2.80), m_brass)
    add_cone("SpireRoof", (0.0, 13.45, 0.0), 1.15, 0.08, 1.60, m_brass, verts=8)
    add_cone("SpireFinial", (0.0, 14.55, 0.0), 0.08, 0.04, 0.70, m_brass, verts=8)

    export_glb("dzivarasekwa_clock_plaza.glb")


if __name__ == "__main__":
    build_kuwadzana_terminus_canopy()
    build_dzivarasekwa_clock_plaza()
