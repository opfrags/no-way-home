import argparse
import os
import sys
import bpy
import bmesh
from mathutils import Matrix


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build King's Cutz Barbershop GLB")
    parser.add_argument("--out", required=True, help="Output .glb path")
    return parser.parse_args(argv)


def make_pbr_mat(
    name: str,
    color: tuple[float, float, float, float],
    roughness: float = 0.5,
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
    if emission is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = emission
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(
    name: str,
    center_gd: tuple[float, float, float],
    size_gd: tuple[float, float, float],
    mat: bpy.types.Material,
) -> bpy.types.Object:
    """Create box using Godot Y-up coordinates (gx, gy, gz) -> Blender (gx, -gz, gy)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    sx, sy, sz = size_gd
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sz, sy, 1.0)))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    gx, gy, gz = center_gd
    obj.location = (gx, -gz, gy)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_cyl(
    name: str,
    center_gd: tuple[float, float, float],
    radius: float,
    height: float,
    mat: bpy.types.Material,
    segs: int = 16,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=radius, radius2=radius, depth=height,
    )
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    gx, gy, gz = center_gd
    obj.location = (gx, -gz, gy)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def build_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    m_tile_a = make_pbr_mat("TileLight", (0.82, 0.80, 0.75, 1.0), roughness=0.25)
    m_tile_b = make_pbr_mat("TileDark", (0.12, 0.13, 0.14, 1.0), roughness=0.30)
    m_wall = make_pbr_mat("PlasterWall", (0.88, 0.86, 0.80, 1.0), roughness=0.75)
    m_zim_green = make_pbr_mat("ZimGreen", (0.04, 0.36, 0.14, 1.0), roughness=0.45)
    m_zim_gold = make_pbr_mat("ZimGold", (0.85, 0.65, 0.08, 1.0), roughness=0.30, metallic=0.35)
    m_zim_black = make_pbr_mat("ZimBlack", (0.05, 0.05, 0.06, 1.0), roughness=0.40)
    m_leather = make_pbr_mat("ChairLeather", (0.09, 0.08, 0.08, 1.0), roughness=0.38)
    m_chrome = make_pbr_mat("Chrome", (0.86, 0.88, 0.90, 1.0), roughness=0.12, metallic=0.95)
    m_mirror = make_pbr_mat("Mirror", (0.94, 0.96, 0.98, 1.0), roughness=0.02, metallic=1.0)
    m_wood = make_pbr_mat("TimberWood", (0.28, 0.16, 0.08, 1.0), roughness=0.55)
    m_glass = make_pbr_mat("StoreGlass", (0.65, 0.82, 0.88, 0.35), roughness=0.08)
    m_red = make_pbr_mat("PoleRed", (0.78, 0.08, 0.08, 1.0), roughness=0.25)
    m_led = make_pbr_mat("EmergencyLED", (0.95, 0.78, 0.35, 1.0), roughness=0.2,
                         emission=(0.95, 0.78, 0.35, 1.0), emission_strength=2.5)

    # Tiled floor (8.0m x 6.5m checkered strips) + ceiling
    for ix in range(8):
        for iz in range(6):
            mat = m_tile_a if (ix + iz) % 2 == 0 else m_tile_b
            add_box(f"Tile_{ix}_{iz}", (-3.5 + ix, -0.05, -2.7 + iz * 1.08), (1.0, 0.1, 1.08), mat)
    add_box("Ceiling", (0.0, 3.25, 0.0), (8.0, 0.1, 6.5), m_wall)

    # Exterior shell walls (8.0m x 6.5m x 3.2m)
    add_box("RightWall", (3.9, 1.6, 0.0), (0.2, 3.2, 6.5), m_wall)
    add_box("BackWall", (0.0, 1.6, -3.15), (8.0, 3.2, 0.2), m_wall)
    add_box("FrontLeftWall", (-2.4, 1.6, 3.15), (3.2, 3.2, 0.2), m_wall)
    add_box("FrontRightWall", (2.4, 1.6, 3.15), (3.2, 3.2, 0.2), m_wall)
    add_box("DoorHeader", (0.0, 2.75, 3.15), (1.6, 0.9, 0.2), m_wall)
    add_box("ShopWindowLeft", (-2.4, 1.6, 3.22), (2.4, 1.5, 0.06), m_glass)
    add_box("ShopWindowRight", (2.4, 1.6, 3.22), (2.4, 1.5, 0.06), m_glass)

    # Bold Zimbabwean green/gold/black accent wall (left cutting wall)
    add_box("AccentBlackBase", (-3.9, 0.55, 0.0), (0.2, 1.1, 6.5), m_zim_black)
    add_box("AccentGoldBand", (-3.89, 1.25, 0.0), (0.2, 0.3, 6.5), m_zim_gold)
    add_box("AccentGreenUpper", (-3.9, 2.3, 0.0), (0.2, 1.8, 6.5), m_zim_green)

    # Counter + 3 framed mirrors + 3 barber chairs
    add_box("BarberCounter", (-3.5, 0.45, 0.0), (0.55, 0.9, 5.4), m_zim_black)
    add_box("CounterTop", (-3.5, 0.92, 0.0), (0.60, 0.05, 5.45), m_zim_gold)
    for idx, z_pos in enumerate((-1.7, 0.0, 1.7)):
        add_box(f"MirrorFrame_{idx}", (-3.78, 1.75, z_pos), (0.06, 1.15, 1.15), m_zim_gold)
        add_box(f"MirrorGlass_{idx}", (-3.74, 1.75, z_pos), (0.02, 1.02, 1.02), m_mirror)
        add_cyl(f"ChairBase_{idx}", (-2.2, 0.05, z_pos), 0.30, 0.10, m_chrome)
        add_cyl(f"ChairPost_{idx}", (-2.2, 0.32, z_pos), 0.06, 0.45, m_chrome)
        add_box(f"ChairSeat_{idx}", (-2.2, 0.58, z_pos), (0.58, 0.12, 0.58), m_leather)
        add_box(f"ChairBack_{idx}", (-1.94, 0.95, z_pos), (0.12, 0.65, 0.56), m_leather)
        add_box(f"ChairFoot_{idx}", (-2.55, 0.22, z_pos), (0.20, 0.05, 0.36), m_chrome)

    # Waiting bench + stereo/radio shelf
    add_box("BenchSeat", (3.5, 0.45, 1.0), (0.52, 0.10, 2.4), m_leather)
    add_box("BenchBack", (3.72, 0.78, 1.0), (0.08, 0.55, 2.4), m_wood)
    add_box("BenchLegA", (3.5, 0.22, 0.0), (0.45, 0.44, 0.10), m_zim_black)
    add_box("BenchLegB", (3.5, 0.22, 2.0), (0.45, 0.44, 0.10), m_zim_black)
    add_box("RadioShelf", (3.5, 0.95, -0.7), (0.45, 0.06, 0.8), m_wood)
    add_box("StereoBoombox", (3.5, 1.13, -0.7), (0.28, 0.30, 0.58), m_zim_black)

    # Back-room partition wall + stash/meeting door
    add_box("BackroomPartition", (2.4, 1.6, -1.6), (3.2, 3.2, 0.18), m_wall)
    add_box("BackroomDoor", (2.2, 1.1, -1.56), (0.95, 2.2, 0.22), m_wood)
    add_cyl("BackroomHandle", (2.56, 1.02, -1.43), 0.03, 0.10, m_zim_gold)

    # Exterior sign fascia + barber pole + interior ZESA LED strip bar
    add_box("SignFasciaBase", (0.0, 2.85, 3.35), (6.4, 0.65, 0.18), m_zim_black)
    add_box("SignFasciaTrim", (0.0, 2.85, 3.45), (6.1, 0.48, 0.04), m_zim_green)
    add_box("SignGoldBar", (0.0, 2.85, 3.48), (4.6, 0.14, 0.03), m_zim_gold)
    add_cyl("BarberPoleBody", (-1.15, 1.6, 3.42), 0.10, 0.72, m_red)
    add_cyl("BarberPoleBand", (-1.15, 1.6, 3.42), 0.104, 0.22, m_zim_gold)
    add_cyl("BarberPoleCapTop", (-1.15, 2.0, 3.42), 0.12, 0.10, m_chrome)
    add_cyl("BarberPoleCapBot", (-1.15, 1.2, 3.42), 0.12, 0.10, m_chrome)
    add_box("ZesaEmergencyStrip", (-2.5, 3.16, 0.0), (0.12, 0.06, 3.6), m_led)


def main() -> None:
    args = parse_args()
    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    build_scene()
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_apply=True)


if __name__ == "__main__":
    main()
