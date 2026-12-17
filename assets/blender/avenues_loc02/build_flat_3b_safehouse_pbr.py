import argparse
import os
import sys
import bpy


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build Flat 3B Safehouse PBR GLB.")
    parser.add_argument("--out", required=True, help="Output .glb file path")
    return parser.parse_args(argv)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(
    name: str,
    color: tuple[float, float, float, float],
    roughness: float = 0.6,
    metallic: float = 0.0,
    emission: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = emission
    return mat


def add_box(
    name: str,
    loc: tuple[float, float, float],
    dim: tuple[float, float, float],
    mat: bpy.types.Material,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dim
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    return obj


def build_safehouse() -> None:
    m_parquet = make_pbr_mat("ParquetWood", (0.34, 0.21, 0.11, 1.0), roughness=0.38)
    m_plaster = make_pbr_mat("CreamPlaster", (0.86, 0.82, 0.72, 1.0), roughness=0.85)
    m_trim = make_pbr_mat("WoodTrim", (0.24, 0.15, 0.09, 1.0), roughness=0.5)
    m_alu = make_pbr_mat("AluminumFrame", (0.62, 0.65, 0.68, 1.0), roughness=0.3, metallic=0.85)
    m_glass = make_pbr_mat("SlidingGlass", (0.55, 0.72, 0.78, 1.0), roughness=0.08, metallic=0.1)
    m_fabric = make_pbr_mat("MattressFabric", (0.76, 0.74, 0.70, 1.0), roughness=0.9)
    m_blanket = make_pbr_mat("BlanketTeal", (0.14, 0.30, 0.34, 1.0), roughness=0.88)
    m_cork = make_pbr_mat("CorkBoard", (0.52, 0.36, 0.22, 1.0), roughness=0.92)
    m_note_y = make_pbr_mat("NoteYellow", (0.95, 0.85, 0.25, 1.0), roughness=0.75)
    m_note_r = make_pbr_mat("NoteRed", (0.82, 0.20, 0.18, 1.0), roughness=0.75)
    m_inverter = make_pbr_mat("InverterChassis", (0.18, 0.20, 0.23, 1.0), roughness=0.35, metallic=0.6)
    m_led = make_pbr_mat(
        "InverterLED", (0.1, 0.95, 0.35, 1.0), roughness=0.2,
        emission=(0.1, 1.0, 0.35, 1.0), emission_strength=4.0,
    )
    m_counter = make_pbr_mat("KitchenCounter", (0.30, 0.31, 0.33, 1.0), roughness=0.4)

    # 9m x 7m x 3m Room Shell (Open ceiling cutaway; Blender Y = -Godot Z)
    add_box("Floor_Parquet", (0.0, 0.0, -0.05), (9.0, 7.0, 0.1), m_parquet)
    add_box("Wall_North", (0.0, 3.5, 1.5), (9.0, 0.2, 3.0), m_plaster)
    add_box("Wall_East", (4.5, 0.0, 1.5), (0.2, 7.0, 3.0), m_plaster)

    # South wall with balcony sliding door opening (X: 0.4 to 2.8)
    add_box("Wall_South_Left", (-2.05, -3.5, 1.5), (4.9, 0.2, 3.0), m_plaster)
    add_box("Wall_South_Right", (3.65, -3.5, 1.5), (1.7, 0.2, 3.0), m_plaster)
    add_box("Wall_South_Header", (1.6, -3.5, 2.65), (2.4, 0.2, 0.7), m_plaster)
    add_box("Balcony_Door_Frame_L", (0.44, -3.5, 1.15), (0.08, 0.18, 2.3), m_alu)
    add_box("Balcony_Door_Frame_R", (2.76, -3.5, 1.15), (0.08, 0.18, 2.3), m_alu)
    add_box("Balcony_Door_Glass_1", (1.02, -3.48, 1.15), (1.16, 0.04, 2.2), m_glass)
    add_box("Balcony_Door_Glass_2", (2.18, -3.52, 1.15), (1.16, 0.04, 2.2), m_glass)

    # West wall with fire-escape window opening (Y: -0.6 to 0.6, Z: 0.9 to 2.2)
    add_box("Wall_West_South", (-4.5, -2.05, 1.5), (0.2, 2.9, 3.0), m_plaster)
    add_box("Wall_West_North", (-4.5, 2.05, 1.5), (0.2, 2.9, 3.0), m_plaster)
    add_box("Wall_West_Sill", (-4.5, 0.0, 0.45), (0.2, 1.2, 0.9), m_plaster)
    add_box("Wall_West_Header", (-4.5, 0.0, 2.6), (0.2, 1.2, 0.8), m_plaster)
    add_box("FireEscape_Window_Frame", (-4.5, 0.0, 1.55), (0.14, 1.2, 0.08), m_alu)

    # Bedroom interior partition wall (X = -0.8, Y = -0.7 to 3.5)
    add_box("Wall_Bedroom_Partition", (-0.8, 1.4, 1.5), (0.15, 4.2, 3.0), m_plaster)

    # Bedroom: Bed frame, mattress, blanket & wardrobe
    add_box("Bed_Frame", (-3.1, 1.8, 0.18), (2.0, 1.5, 0.36), m_trim)
    add_box("Bed_Headboard", (-4.05, 1.8, 0.62), (0.1, 1.5, 0.9), m_trim)
    add_box("Bed_Mattress", (-3.08, 1.8, 0.48), (1.92, 1.42, 0.24), m_fabric)
    add_box("Bed_Blanket", (-2.75, 1.8, 0.52), (1.25, 1.44, 0.2), m_blanket)
    add_box("Wooden_Wardrobe", (-3.95, -1.6, 1.05), (0.7, 1.4, 2.1), m_trim)

    # Living Room: Mission corkboard with pinned notes, low table & stash crate
    add_box("Corkboard_Frame", (-0.69, 1.4, 1.55), (0.06, 1.4, 0.95), m_trim)
    add_box("Corkboard_Surface", (-0.66, 1.4, 1.55), (0.03, 1.28, 0.83), m_cork)
    add_box("Corkboard_Note_M01", (-0.64, 1.75, 1.72), (0.01, 0.22, 0.22), m_note_y)
    add_box("Corkboard_Note_M11", (-0.64, 1.35, 1.58), (0.01, 0.24, 0.18), m_note_r)
    add_box("Corkboard_Note_M27", (-0.64, 1.02, 1.42), (0.01, 0.22, 0.22), m_note_y)
    add_box("Low_Table_Top", (1.8, -0.8, 0.42), (1.3, 0.75, 0.06), m_trim)
    for lx, ly in [(1.22, -0.48), (2.38, -0.48), (1.22, -1.12), (2.38, -1.12)]:
        add_box(f"Table_Leg_{lx}_{ly}", (lx, ly, 0.2), (0.06, 0.06, 0.4), m_trim)
    add_box("Contraband_Stash_Box", (3.8, -1.8, 0.25), (0.8, 0.55, 0.5), m_trim)

    # Kitchen Nook & Wall ZESA Inverter Unit
    add_box("Kitchen_Counter", (2.6, 3.05, 0.45), (2.6, 0.65, 0.9), m_counter)
    add_box("Inverter_Wall_Unit", (4.32, 0.8, 1.65), (0.16, 0.42, 0.52), m_inverter)
    add_box("Inverter_Battery", (4.22, 0.8, 0.22), (0.34, 0.52, 0.44), m_inverter)
    add_box("Inverter_Status_LED", (4.23, 0.8, 1.78), (0.02, 0.06, 0.03), m_led)


def main() -> None:
    args = parse_args()
    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    clear_scene()
    build_safehouse()
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
    )


if __name__ == "__main__":
    main()
