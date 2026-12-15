"""
MAP-25 (Vainona, Pomona & Mount Hampden Corridor) — Headless Blender Hero Landmark Generator
=============================================================================================
Generates two PBR glTF 2.0 (.glb) hero landmarks for `opfrags/no-way-home`:
  1. `pomona_farmers_market.glb` — Open-timber and galvanized-steel farmers market hall
     with raised clerestory roof ridge and perimeter stone base walls (4 PBR materials).
  2. `vainona_civic_rotunda.glb` — Octagonal sandstone-and-bronze civic rotunda pavilion
     with two-tier stone plinth and domed roof cap (3 PBR materials).

World Contract (`MAP_CONTRACT.md`):
  - Scale: 1 Blender unit = 1 metre
  - Export axis: +Y up (`export_yup=True`), binary glTF 2.0 (`export_format='GLB'`)
  - Origin: Ground-level centre (y = 0 on export) for clean `HarareGeo.to_world(lat, lon)` placement

Run headlessly:
  blender --background --python assets/blender/vainona_pomona/build_vainona_landmarks.py
"""

import math
import os
import bpy


OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene() -> None:
    """Reset the Blender scene before building each landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(name: str, rgba: tuple, metallic: float = 0.0, roughness: float = 0.8):
    """Create a Principled BSDF material compatible with glTF 2.0 export."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat


def add_box(name: str, loc: tuple, scale: tuple, mat, rot: tuple = (0.0, 0.0, 0.0)):
    """Add a scaled cube primitive (Blender Z-up; glTF exporter converts to +Y up)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    return obj


def add_oct_prism(name: str, loc: tuple, r_bot: float, r_top: float, depth: float, mat, rot_z: float = math.pi / 8.0):
    """Add an 8-sided frustum/cylinder primitive for octagonal rotunda masonry."""
    bpy.ops.mesh.primitive_cone_add(
        vertices=8,
        radius1=r_bot,
        radius2=r_top,
        depth=depth,
        location=loc,
        rotation=(0.0, 0.0, rot_z),
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def export_glb(filename: str) -> None:
    """Export all scene meshes to binary glTF 2.0 with +Y up."""
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_apply=True,
    )
    print(f"[MAP-25] Exported {out_path}")


def build_pomona_farmers_market() -> None:
    """Build the open-timber & galvanized-steel Pomona Farmers Market hall (4 PBR materials)."""
    clear_scene()
    m_floor = make_pbr_material("MarketConcreteFloor", (0.58, 0.56, 0.52, 1.0), metallic=0.0, roughness=0.90)
    m_stone = make_pbr_material("StoneBaseWall",       (0.49, 0.44, 0.37, 1.0), metallic=0.0, roughness=0.88)
    m_timber = make_pbr_material("TimberPostBeam",     (0.36, 0.22, 0.12, 1.0), metallic=0.0, roughness=0.72)
    m_steel = make_pbr_material("GalvanizedSteelRoof", (0.68, 0.72, 0.75, 1.0), metallic=0.82, roughness=0.36)

    # Concrete plinth (24m x 14m x 0.36m)
    add_box("FloorSlab", (0.0, 0.0, 0.18), (24.0, 14.0, 0.36), m_floor)

    # Low stone perimeter walls with open market entries
    for sx in (-7.2, 7.2):
        for sy in (-6.75, 6.75):
            add_box(f"StoneWallNS_{sx}_{sy}", (sx, sy, 0.935), (8.8, 0.45, 1.15), m_stone)
    for sx in (-11.75, 11.75):
        for sy in (-4.4, 4.4):
            add_box(f"StoneWallEW_{sx}_{sy}", (sx, sy, 0.935), (0.45, 4.4, 1.15), m_stone)

    # Timber colonnade posts, cross ties, and clerestory king posts
    for i, x in enumerate([-11.2, -6.72, -2.24, 2.24, 6.72, 11.2]):
        for sy in (-6.4, 6.4):
            add_box(f"TimberPost_{i}_{sy}", (x, sy, 2.71), (0.32, 0.32, 4.70), m_timber)
        add_box(f"TimberTie_{i}", (x, 0.0, 4.95), (0.24, 13.0, 0.28), m_timber)
        add_box(f"ClerestoryPostN_{i}", (x, -1.5, 6.45), (0.22, 0.22, 1.65), m_timber)
        add_box(f"ClerestoryPostS_{i}", (x,  1.5, 6.45), (0.22, 0.22, 1.65), m_timber)

    # Longitudinal eaves & clerestory beams
    for sy in (-6.4, 6.4):
        add_box(f"EavesBeam_{sy}", (0.0, sy, 5.05), (23.2, 0.30, 0.30), m_timber)
    for sy in (-1.5, 1.5):
        add_box(f"ClerestoryBeam_{sy}", (0.0, sy, 7.25), (23.2, 0.24, 0.24), m_timber)

    # Main galvanized-steel roof slopes + raised clerestory roof ridge
    pitch = math.atan2(1.60, 5.85)
    add_box("MainRoofNorth", (0.0, -4.48, 5.72), (24.8, 6.10, 0.14), m_steel, rot=( pitch, 0.0, 0.0))
    add_box("MainRoofSouth", (0.0,  4.48, 5.72), (24.8, 6.10, 0.14), m_steel, rot=(-pitch, 0.0, 0.0))

    ridge_pitch = math.atan2(0.80, 2.20)
    add_box("ClerestoryRoofNorth", (0.0, -1.10, 7.60), (24.4, 2.35, 0.12), m_steel, rot=( ridge_pitch, 0.0, 0.0))
    add_box("ClerestoryRoofSouth", (0.0,  1.10, 7.60), (24.4, 2.35, 0.12), m_steel, rot=(-ridge_pitch, 0.0, 0.0))

    export_glb("pomona_farmers_market.glb")


def build_vainona_civic_rotunda() -> None:
    """Build the octagonal sandstone-and-bronze Vainona Civic Rotunda (3 PBR materials)."""
    clear_scene()
    r_plinth = make_pbr_material("CivicPlinthStone", (0.54, 0.51, 0.46, 1.0), metallic=0.0, roughness=0.86)
    r_sand   = make_pbr_material("SandstoneMasonry", (0.76, 0.64, 0.48, 1.0), metallic=0.0, roughness=0.78)
    r_bronze = make_pbr_material("PatinaBronzeTrim", (0.38, 0.46, 0.39, 1.0), metallic=0.85, roughness=0.34)

    # Two-tier octagonal stone plinth
    add_oct_prism("PlinthLower", (0.0, 0.0, 0.225), 7.2, 7.0, 0.45, r_plinth)
    add_oct_prism("PlinthUpper", (0.0, 0.0, 0.675), 6.4, 6.3, 0.45, r_plinth)

    # Eight sandstone columns with stone bases and bronze capitals
    oct_off = math.pi / 8.0
    for i in range(8):
        ang = oct_off + 2.0 * math.pi * i / 8.0
        cx, cy = 5.4 * math.cos(ang), 5.4 * math.sin(ang)
        add_oct_prism(f"ColBase_{i}", (cx, cy, 1.075), 0.50, 0.44, 0.35, r_plinth, rot_z=0.0)
        add_oct_prism(f"ColShaft_{i}", (cx, cy, 3.50), 0.38, 0.34, 4.50, r_sand, rot_z=0.0)
        add_oct_prism(f"ColCap_{i}", (cx, cy, 5.90), 0.36, 0.48, 0.30, r_bronze, rot_z=0.0)

    # Octagonal sandstone drum, bronze cornice, tiered domed roof cap & lantern spire
    add_oct_prism("EntablatureDrum", (0.0, 0.0, 6.45), 6.10, 6.10, 0.80, r_sand)
    add_oct_prism("BronzeCornice",   (0.0, 0.0, 7.00), 6.35, 6.15, 0.30, r_bronze)
    add_oct_prism("DomeLower",       (0.0, 0.0, 7.675), 5.85, 4.35, 1.05, r_bronze)
    add_oct_prism("DomeUpper",       (0.0, 0.0, 8.675), 4.35, 2.10, 0.95, r_bronze)
    add_oct_prism("LanternDrum",     (0.0, 0.0, 9.425), 1.40, 1.20, 0.55, r_sand)
    add_oct_prism("SpireCap",        (0.0, 0.0, 10.175), 1.15, 0.05, 0.95, r_bronze)

    export_glb("vainona_civic_rotunda.glb")


if __name__ == "__main__":
    build_pomona_farmers_market()
    build_vainona_civic_rotunda()
