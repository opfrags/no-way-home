import argparse
import glob
import json
import math
import os
import subprocess
import sys
import bpy
import bmesh
from mathutils import Vector, Euler

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
DEFAULT_CACHE = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/pbr_cache_a2"

POLY_HAVEN_MODELS = [
    "GothicBed_01",
    "ClassicNightstand_01",
    "GothicCabinet_01",
    "Sofa_01",
    "ArmChair_01",
    "CoffeeTable_01",
    "Shelf_01",
    "potted_plant_01",
    "potted_plant_04",
    "alarm_clock_01",
    "Lantern_01",
    "book_encyclopedia_set_01",
    "clipboard",
    "ammo_box",
    "wooden_crate_01",
    "vintage_electric_kettle",
    "classic_laptop",
]

POLY_HAVEN_TEXTURES = [
    "herringbone_parquet",
    "beige_wall_002",
    "brown_floor_tiles",
    "metal_plate_02",
    "oak_wood_planks",
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build Photorealistic Flat 3B Safehouse GLB + Cycles Preview.")
    parser.add_argument("--out", required=True, help="Output .glb file path")
    parser.add_argument("--preview", default="", help="Optional output Cycles preview .png path")
    parser.add_argument("--cache", default=DEFAULT_CACHE, help="Poly Haven cache directory")
    parser.add_argument("--samples", type=int, default=56, help="Cycles samples for preview")
    return parser.parse_args(argv)


def curl_json(url: str) -> dict:
    out = subprocess.check_output(["curl", "-fsSL", "--retry", "4", "-A", UA, url], timeout=30)
    return json.loads(out.decode())


def curl_file(url: str, dest: str) -> None:
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        return
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    tmp = dest + ".part"
    subprocess.check_call(["curl", "-fsSL", "--retry", "4", "-A", UA, "-o", tmp, url], timeout=60)
    os.replace(tmp, dest)


def ensure_polyhaven_assets(cache_dir: str) -> None:
    for aid in POLY_HAVEN_MODELS:
        bdir = os.path.join(cache_dir, "models", aid)
        if glob.glob(os.path.join(bdir, "*.gltf")):
            continue
        meta = curl_json(f"https://api.polyhaven.com/files/{aid}")
        gltf_root = meta["gltf"]
        res = "1k" if "1k" in gltf_root else next(iter(gltf_root.keys()))
        entry = gltf_root[res]["gltf"]
        os.makedirs(bdir, exist_ok=True)
        curl_file(entry["url"], os.path.join(bdir, os.path.basename(entry["url"])))
        for rel, info in entry.get("include", {}).items():
            curl_file(info["url"], os.path.join(bdir, rel))

    for aid in POLY_HAVEN_TEXTURES:
        bdir = os.path.join(cache_dir, "textures", aid)
        if os.path.isdir(bdir) and len(os.listdir(bdir)) >= 3:
            continue
        meta = curl_json(f"https://api.polyhaven.com/files/{aid}")
        os.makedirs(bdir, exist_ok=True)
        for mkey in ["Diffuse", "Rough", "arm", "nor_gl", "Metal"]:
            if mkey in meta:
                res = "1k" if "1k" in meta[mkey] else next(iter(meta[mkey].keys()))
                fmts = meta[mkey][res]
                fmt = "jpg" if "jpg" in fmts else ("png" if "png" in fmts else next(iter(fmts.keys())))
                url = fmts[fmt]["url"]
                curl_file(url, os.path.join(bdir, os.path.basename(url)))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def find_tex_file(tex_dir: str, patterns: list[str]) -> str | None:
    files = sorted(os.listdir(tex_dir))
    for pat in patterns:
        for fn in files:
            if pat in fn.lower():
                return os.path.join(tex_dir, fn)
    return None


def make_polyhaven_pbr_mat(
    name: str,
    cache_dir: str,
    tex_id: str,
    uv_scale: tuple = (1.0, 1.0, 1.0),
    roughness_mult: float = 1.0,
    normal_strength: float = 0.85,
    tint: tuple | None = None,
    metallic_override: float | None = None,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")

    tex_dir = os.path.join(cache_dir, "textures", tex_id)
    diff_path = find_tex_file(tex_dir, ["diff", "albedo", "col"])
    rough_path = find_tex_file(tex_dir, ["rough"])
    arm_path = find_tex_file(tex_dir, ["arm"])
    nor_path = find_tex_file(tex_dir, ["nor_gl", "nor_dx", "normal"])
    metal_path = find_tex_file(tex_dir, ["metal"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = uv_scale
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    if diff_path:
        img = bpy.data.images.load(diff_path, check_existing=True)
        img.colorspace_settings.name = "sRGB"
        t_diff = nodes.new("ShaderNodeTexImage")
        t_diff.image = img
        links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])
        if tint is not None:
            mix = nodes.new("ShaderNodeMixRGB")
            mix.blend_type = "MULTIPLY"
            mix.inputs["Fac"].default_value = 0.35
            mix.inputs["Color2"].default_value = tint
            links.new(t_diff.outputs["Color"], mix.inputs["Color1"])
            links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            links.new(t_diff.outputs["Color"], bsdf.inputs["Base Color"])

    if rough_path:
        img = bpy.data.images.load(rough_path, check_existing=True)
        img.colorspace_settings.name = "Non-Color"
        t_r = nodes.new("ShaderNodeTexImage")
        t_r.image = img
        links.new(mapping.outputs["Vector"], t_r.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 0.01:
            math_n = nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.inputs[1].default_value = roughness_mult
            links.new(t_r.outputs["Color"], math_n.inputs[0])
            links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            links.new(t_r.outputs["Color"], bsdf.inputs["Roughness"])
    elif arm_path:
        img = bpy.data.images.load(arm_path, check_existing=True)
        img.colorspace_settings.name = "Non-Color"
        t_arm = nodes.new("ShaderNodeTexImage")
        t_arm.image = img
        sep = nodes.new("ShaderNodeSeparateColor")
        links.new(mapping.outputs["Vector"], t_arm.inputs["Vector"])
        links.new(t_arm.outputs["Color"], sep.inputs["Color"])
        links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])

    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    elif metal_path:
        img = bpy.data.images.load(metal_path, check_existing=True)
        img.colorspace_settings.name = "Non-Color"
        t_m = nodes.new("ShaderNodeTexImage")
        t_m.image = img
        links.new(mapping.outputs["Vector"], t_m.inputs["Vector"])
        links.new(t_m.outputs["Color"], bsdf.inputs["Metallic"])

    if nor_path:
        img = bpy.data.images.load(nor_path, check_existing=True)
        img.colorspace_settings.name = "Non-Color"
        t_n = nodes.new("ShaderNodeTexImage")
        t_n.image = img
        n_map = nodes.new("ShaderNodeNormalMap")
        n_map.inputs["Strength"].default_value = normal_strength
        links.new(mapping.outputs["Vector"], t_n.inputs["Vector"])
        links.new(t_n.outputs["Color"], n_map.inputs["Color"])
        links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_mat(
    name: str,
    color: tuple,
    roughness: float = 0.5,
    metallic: float = 0.0,
    emission: tuple | None = None,
    emission_strength: float = 0.0,
    transmission: float = 0.0,
    alpha: float = 1.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if transmission > 0.0 and "Transmission" in bsdf.inputs:
        bsdf.inputs["Transmission"].default_value = transmission
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    if emission and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = emission
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def apply_box_uv(obj: bpy.types.Object, tile_size: float = 1.0) -> None:
    """World-space cubic UV projection so PBR textures have uniform real-world scale without stretching."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    mat_w = obj.matrix_world
    for f in bm.faces:
        n = (mat_w.to_3x3() @ f.normal).normalized()
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = mat_w @ loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x / tile_size, co.y / tile_size
            elif ax >= ay:
                u, v = co.y / tile_size, co.z / tile_size
            else:
                u, v = co.x / tile_size, co.z / tile_size
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def add_box(
    name: str,
    loc: tuple,
    dim: tuple,
    mat: bpy.types.Material,
    rot: tuple = (0.0, 0.0, 0.0),
    uv_tile: float = 1.0,
    bevel: float = 0.0,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = dim
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    apply_box_uv(obj, tile_size=uv_tile)
    return obj


def add_cylinder(
    name: str,
    loc: tuple,
    radius: float,
    depth: float,
    mat: bpy.types.Material,
    rot: tuple = (0.0, 0.0, 0.0),
    verts: int = 20,
) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def import_polyhaven_model(
    cache_dir: str,
    asset_id: str,
    instance_name: str,
    location: tuple,
    rot_z: float = 0.0,
    scale: float = 1.0,
    align_floor_z: float | None = None,
) -> bpy.types.Object:
    """Import a Poly Haven CC0 glTF model cleanly, parent under an Empty, and place flush."""
    gltfs = glob.glob(os.path.join(cache_dir, "models", asset_id, "*.gltf"))
    if not gltfs:
        raise FileNotFoundError(f"Missing glTF for {asset_id}")

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltfs[0])
    imported = [o for o in bpy.data.objects if o not in before]

    # Create clean parent empty
    root = bpy.data.objects.new(instance_name, None)
    bpy.context.collection.objects.link(root)

    # Re-parent top-level imported objects to root
    top_level = [o for o in imported if o.parent is None or o.parent not in imported]
    for o in top_level:
        o.parent = root

    root.scale = (scale, scale, scale)
    root.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    root.location = Vector(location)
    bpy.context.view_layer.update()

    # Optional exact floor/surface Z alignment using evaluated world bounding box
    if align_floor_z is not None:
        meshes = [o for o in imported if o.type == "MESH"]
        if meshes:
            min_z = min((o.matrix_world @ Vector(c)).z for o in meshes for c in o.bound_box)
            root.location.z += align_floor_z - min_z
            bpy.context.view_layer.update()

    return root


def build_architecture(cache_dir: str, mats: dict) -> dict:
    """Build 9m x 7m x 3m Harare Avenues Flat 3B architecture with cutaway ceiling, trim, doors, windows."""
    m_parquet = mats["parquet"]
    m_plaster = mats["plaster"]
    m_tile = mats["kitchen_tile"]
    m_trim = mats["wood_trim"]
    m_alu = mats["aluminum"]
    m_glass = mats["glass"]
    m_iron = mats["burglar_iron"]
    m_brass = mats["brass"]

    # --- Floors ---
    add_box("Floor_Parquet_Main", (0.0, 0.0, -0.06), (9.2, 7.2, 0.12), m_parquet, uv_tile=1.4)
    # Kitchen nook tiled zone (NE corner: X 1.1..4.45, Y 1.7..3.45)
    add_box("Floor_Kitchen_Tiles", (2.775, 2.575, 0.002), (3.35, 1.75, 0.006), m_tile, uv_tile=0.9)
    # Wooden floor transition strip around kitchen tiles
    add_box("Kitchen_Tile_Trim_W", (1.10, 2.575, 0.005), (0.04, 1.77, 0.01), m_trim, bevel=0.003)
    add_box("Kitchen_Tile_Trim_S", (2.775, 1.70, 0.005), (3.39, 0.04, 0.01), m_trim, bevel=0.003)

    # --- Perimeter Walls (9m x 7m x 3m, thickness 0.20m) ---
    # North Wall (Y = +3.5)
    add_box("Wall_North", (0.0, 3.5, 1.5), (9.2, 0.20, 3.0), m_plaster, uv_tile=2.2)
    # East Wall (X = +4.5)
    add_box("Wall_East", (4.5, 0.0, 1.5), (0.20, 6.80, 3.0), m_plaster, uv_tile=2.2)

    # South Wall (Y = -3.5) with wide 2.4m sliding balcony door (X in [0.40, 2.80], Z in [0.0, 2.35])
    add_box("Wall_South_Left", (-2.10, -3.5, 1.5), (5.00, 0.20, 3.0), m_plaster, uv_tile=2.2)
    add_box("Wall_South_Right", (3.70, -3.5, 1.5), (1.80, 0.20, 3.0), m_plaster, uv_tile=2.2)
    add_box("Wall_South_Header", (1.60, -3.5, 2.675), (2.40, 0.20, 0.65), m_plaster, uv_tile=2.2)

    # Detailed Aluminum Sliding Balcony Door (dual tracks, offset glass panels, handles)
    add_box("Balcony_Track_Bottom", (1.60, -3.50, 0.025), (2.40, 0.16, 0.05), m_alu, bevel=0.005)
    add_box("Balcony_Track_Top", (1.60, -3.50, 2.33), (2.40, 0.16, 0.05), m_alu, bevel=0.005)
    add_box("Balcony_Jamb_L", (0.43, -3.50, 1.175), (0.06, 0.16, 2.35), m_alu, bevel=0.005)
    add_box("Balcony_Jamb_R", (2.77, -3.50, 1.175), (0.06, 0.16, 2.35), m_alu, bevel=0.005)

    # Panel 1 (Fixed Left, inner track Y=-3.46)
    p1_x = 1.03
    add_box("Balcony_P1_Top", (p1_x, -3.46, 2.27), (1.18, 0.045, 0.06), m_alu, bevel=0.004)
    add_box("Balcony_P1_Bot", (p1_x, -3.46, 0.08), (1.18, 0.045, 0.07), m_alu, bevel=0.004)
    add_box("Balcony_P1_L", (p1_x - 0.56, -3.46, 1.175), (0.06, 0.045, 2.22), m_alu, bevel=0.004)
    add_box("Balcony_P1_R", (p1_x + 0.56, -3.46, 1.175), (0.06, 0.045, 2.22), m_alu, bevel=0.004)
    add_box("Balcony_P1_Glass", (p1_x, -3.46, 1.175), (1.06, 0.012, 2.13), m_glass)

    # Panel 2 (Sliding Right, outer track Y=-3.53, slightly open by 16cm)
    p2_x = 2.02
    add_box("Balcony_P2_Top", (p2_x, -3.53, 2.27), (1.18, 0.045, 0.06), m_alu, bevel=0.004)
    add_box("Balcony_P2_Bot", (p2_x, -3.53, 0.08), (1.18, 0.045, 0.07), m_alu, bevel=0.004)
    add_box("Balcony_P2_L", (p2_x - 0.56, -3.53, 1.175), (0.06, 0.045, 2.22), m_alu, bevel=0.004)
    add_box("Balcony_P2_R", (p2_x + 0.56, -3.53, 1.175), (0.06, 0.045, 2.22), m_alu, bevel=0.004)
    add_box("Balcony_P2_Glass", (p2_x, -3.53, 1.175), (1.06, 0.012, 2.13), m_glass)
    # Brushed metal pull handle
    add_box("Balcony_Handle_Bar", (p2_x + 0.50, -3.49, 1.08), (0.025, 0.05, 0.24), m_iron, bevel=0.004)

    # West Wall (X = -4.5) with Louvered Fire-Escape Window (Y in [-0.65, +0.65], Z in [0.95, 2.25])
    add_box("Wall_West_South", (-4.5, -2.025, 1.5), (0.20, 2.75, 3.0), m_plaster, uv_tile=2.2)
    add_box("Wall_West_North", (-4.5, 2.025, 1.5), (0.20, 2.75, 3.0), m_plaster, uv_tile=2.2)
    add_box("Wall_West_SillWall", (-4.5, 0.0, 0.475), (0.20, 1.30, 0.95), m_plaster, uv_tile=2.2)
    add_box("Wall_West_Header", (-4.5, 0.0, 2.625), (0.20, 1.30, 0.75), m_plaster, uv_tile=2.2)

    # Window sill & aluminum frame
    add_box("Window_Sill_Wood", (-4.44, 0.0, 0.95), (0.28, 1.38, 0.045), m_trim, bevel=0.006)
    add_box("Window_Frame_Bot", (-4.50, 0.0, 0.99), (0.14, 1.30, 0.05), m_alu)
    add_box("Window_Frame_Top", (-4.50, 0.0, 2.23), (0.14, 1.30, 0.05), m_alu)
    add_box("Window_Frame_L", (-4.50, -0.625, 1.61), (0.14, 0.05, 1.24), m_alu)
    add_box("Window_Frame_R", (-4.50, 0.625, 1.61), (0.14, 0.05, 1.24), m_alu)
    add_box("Window_Mullion_C", (-4.50, 0.0, 1.61), (0.12, 0.04, 1.20), m_alu)
    # Glass louver blades (tilted slightly open)
    for i in range(9):
        lz = 1.08 + i * 0.125
        add_box(f"Window_Louver_S_{i}", (-4.50, -0.31, lz), (0.09, 0.56, 0.008), m_glass, rot=(0.0, 0.32, 0.0))
        add_box(f"Window_Louver_N_{i}", (-4.50, 0.31, lz), (0.09, 0.56, 0.008), m_glass, rot=(0.0, 0.32, 0.0))
    # Harare Burglar Bars (inner security grid)
    for hz in [1.18, 1.50, 1.82, 2.10]:
        add_box(f"Burglar_Bar_H_{hz:.2f}", (-4.41, 0.0, hz), (0.016, 1.26, 0.016), m_iron)
    for vy in [-0.42, -0.21, 0.0, 0.21, 0.42]:
        add_box(f"Burglar_Bar_V_{vy:.2f}", (-4.41, vy, 1.61), (0.016, 0.016, 1.22), m_iron)

    # --- Bedroom Partition Wall (X = -0.80) with Framed Doorway (Y in [-1.55, -0.55], Z in [0, 2.15]) ---
    # North section of partition (Y in [-0.55, +3.40]) -> holds the Mission Corkboard on East face!
    add_box("Wall_Bedroom_North", (-0.80, 1.425, 1.5), (0.16, 3.95, 3.0), m_plaster, uv_tile=2.2)
    # South stub of partition (Y in [-3.40, -1.55])
    add_box("Wall_Bedroom_South", (-0.80, -2.475, 1.5), (0.16, 1.85, 3.0), m_plaster, uv_tile=2.2)
    # Doorway header (Y in [-1.55, -0.55], Z in [2.15, 3.00])
    add_box("Wall_Bedroom_Header", (-0.80, -1.05, 2.575), (0.16, 1.00, 0.85), m_plaster, uv_tile=2.2)

    # Molded Doorway Casing (both sides of doorway)
    add_box("Door_Jamb_N", (-0.80, -0.56, 1.075), (0.20, 0.04, 2.15), m_trim, bevel=0.005)
    add_box("Door_Jamb_S", (-0.80, -1.54, 1.075), (0.20, 0.04, 2.15), m_trim, bevel=0.005)
    add_box("Door_Jamb_Top", (-0.80, -1.05, 2.15), (0.20, 1.06, 0.05), m_trim, bevel=0.005)
    for side_x, tag in [(-0.71, "E"), (-0.89, "W")]:
        add_box(f"Door_Trim_N_{tag}", (side_x, -0.52, 1.09), (0.02, 0.08, 2.18), m_trim, bevel=0.004)
        add_box(f"Door_Trim_S_{tag}", (side_x, -1.58, 1.09), (0.02, 0.08, 2.18), m_trim, bevel=0.004)
        add_box(f"Door_Trim_Top_{tag}", (side_x, -1.05, 2.19), (0.02, 1.16, 0.08), m_trim, bevel=0.004)

    # Open Wooden Bedroom Door swung cleanly into bedroom
    door_angle = 1.25  # swung open into bedroom (-X)
    hinge_x, hinge_y = -0.92, -0.58
    dw = 0.90
    dx = hinge_x - math.sin(door_angle) * (dw * 0.5)
    dy = hinge_y - math.cos(door_angle) * (dw * 0.5)
    add_box("Bedroom_Door_Leaf", (dx, dy, 1.06), (0.042, dw, 2.10), m_trim, rot=(0.0, 0.0, -door_angle), bevel=0.005)
    # Brass door handle
    hx = hinge_x - math.sin(door_angle) * (dw - 0.10)
    hy = hinge_y - math.cos(door_angle) * (dw - 0.10)
    add_cylinder("Bedroom_Door_Handle", (hx, hy, 1.02), 0.022, 0.11, m_brass, rot=(0.0, math.pi / 2, -door_angle))

    # --- Molded Wooden Baseboards (Skirting) ---
    bh = 0.11
    bt = 0.022
    add_box("Baseboard_North_Bed", (-2.65, 3.39, bh / 2), (3.55, bt, bh), m_trim, bevel=0.004)
    add_box("Baseboard_North_Liv", (0.15, 3.39, bh / 2), (1.75, bt, bh), m_trim, bevel=0.004)
    add_box("Baseboard_East", (4.39, -0.40, bh / 2), (bt, 6.00, bh), m_trim, bevel=0.004)
    add_box("Baseboard_West", (-4.39, 0.0, bh / 2), (bt, 6.80, bh), m_trim, bevel=0.004)
    add_box("Baseboard_South_W", (-2.65, -3.39, bh / 2), (3.55, bt, bh), m_trim, bevel=0.004)
    add_box("Baseboard_South_Mid", (-0.18, -3.39, bh / 2), (1.16, bt, bh), m_trim, bevel=0.004)
    add_box("Baseboard_South_E", (3.60, -3.39, bh / 2), (1.60, bt, bh), m_trim, bevel=0.004)
    add_box("Baseboard_Part_E_N", (-0.71, 1.425, bh / 2), (bt, 3.92, bh), m_trim, bevel=0.004)
    add_box("Baseboard_Part_W_N", (-0.89, 1.425, bh / 2), (bt, 3.92, bh), m_trim, bevel=0.004)
    add_box("Baseboard_Part_E_S", (-0.71, -2.475, bh / 2), (bt, 1.82, bh), m_trim, bevel=0.004)
    add_box("Baseboard_Part_W_S", (-0.89, -2.475, bh / 2), (bt, 1.82, bh), m_trim, bevel=0.004)

    # Low-profile bedroom area rug under foot of bed
    add_box("Bedroom_Area_Rug", (-2.60, 1.75, 0.007), (1.90, 2.35, 0.014), mats["rug"], bevel=0.004)
    # Living room woven rug under coffee table & sofa
    add_box("Living_Area_Rug", (1.65, -0.35, 0.007), (2.75, 2.10, 0.014), mats["rug_living"], bevel=0.004)

    return {}


def build_corkboard(mats: dict) -> None:
    """Build detailed Harare safehouse wall-mounted mission corkboard with pinned photos, notes, pushpins, red string."""
    bx = -0.70  # East face of partition wall
    by = 1.65
    bz = 1.58
    bw = 1.48
    bh = 0.96

    m_trim = mats["wood_trim"]
    m_cork = mats["cork"]
    m_red = mats["red_string"]
    m_pin_r = mats["pin_red"]
    m_pin_y = mats["pin_yellow"]

    # Cork backing + mitered frame rails
    add_box("Corkboard_Back", (bx + 0.012, by, bz), (0.024, bw - 0.08, bh - 0.08), m_cork)
    add_box("Corkboard_Frame_Top", (bx + 0.022, by, bz + bh / 2 - 0.025), (0.044, bw, 0.05), m_trim, bevel=0.005)
    add_box("Corkboard_Frame_Bot", (bx + 0.022, by, bz - bh / 2 + 0.025), (0.044, bw, 0.05), m_trim, bevel=0.005)
    add_box("Corkboard_Frame_N", (bx + 0.022, by + bw / 2 - 0.025, bz), (0.044, 0.05, bh), m_trim, bevel=0.005)
    add_box("Corkboard_Frame_S", (bx + 0.022, by - bw / 2 + 0.025, bz), (0.044, 0.05, bh), m_trim, bevel=0.005)

    # Pinned items: (name, dy, dz, w, h, rot_x, mat)
    items = [
        ("Cork_Map_Harare", 0.02, 0.04, 0.44, 0.34, 0.02, mats["note_map"]),
        ("Cork_Photo_01", -0.42, 0.18, 0.24, 0.19, -0.06, mats["note_photo"]),
        ("Cork_Photo_02", 0.44, 0.20, 0.22, 0.18, 0.08, mats["note_photo"]),
        ("Cork_Note_Y1", -0.44, -0.14, 0.18, 0.18, 0.05, mats["note_yellow"]),
        ("Cork_Note_Y2", 0.42, -0.12, 0.18, 0.18, -0.09, mats["note_yellow"]),
        ("Cork_Note_R1", -0.18, -0.24, 0.22, 0.15, 0.04, mats["note_red"]),
        ("Cork_Note_W1", 0.18, -0.25, 0.24, 0.16, -0.03, mats["note_cream"]),
        ("Cork_Note_Y3", -0.22, 0.28, 0.16, 0.14, 0.07, mats["note_yellow"]),
    ]
    pin_pts = []
    for idx, (nm, dy, dz, w, h, rx, mat) in enumerate(items):
        px = bx + 0.028
        py = by + dy
        pz = bz + dz
        add_box(nm, (px, py, pz), (0.005, w, h), mat, rot=(rx, 0.0, 0.0))
        pin_y = py
        pin_z = pz + h * 0.38
        pin_pts.append(Vector((px + 0.010, pin_y, pin_z)))
        add_cylinder(
            f"Cork_Pin_{idx}",
            (px + 0.009, pin_y, pin_z),
            0.009,
            0.014,
            m_pin_r if idx % 2 == 0 else m_pin_y,
            rot=(0.0, math.pi / 2, 0.0),
            verts=12,
        )

    # Red investigation string lines connecting pins
    links_idx = [(0, 1), (0, 2), (0, 3), (0, 4), (1, 3), (2, 4), (0, 5), (0, 6), (1, 7)]
    for k, (i0, i1) in enumerate(links_idx):
        p0, p1 = pin_pts[i0], pin_pts[i1]
        mid = (p0 + p1) * 0.5
        vec = p1 - p0
        length = vec.length
        rot_quat = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.0032, depth=length, location=mid)
        s = bpy.context.active_object
        s.name = f"Cork_RedString_{k}"
        s.rotation_mode = "QUATERNION"
        s.rotation_quaternion = rot_quat
        s.data.materials.append(m_red)


def build_kitchen_nook(mats: dict) -> None:
    """Build detailed kitchen counter with granite top, sink basin, gooseneck faucet, cabinets, backsplash."""
    m_cab = mats["wood_trim"]
    m_granite = mats["granite"]
    m_steel = mats["stainless"]
    m_tile = mats["kitchen_tile"]
    m_alu = mats["aluminum"]

    # Base cabinet carcass (X in [1.30, 4.25], Y in [2.72, 3.38], Z in [0.0, 0.86])
    cx = 2.775
    cy = 3.05
    cw = 2.95
    cd = 0.66
    add_box("Kitchen_Base_ToeKick", (cx, cy + 0.03, 0.05), (cw - 0.04, cd - 0.06, 0.10), m_granite)
    add_box("Kitchen_Base_Carcass", (cx, cy, 0.48), (cw, cd, 0.76), m_cab, uv_tile=1.0)

    # 5 Cabinet doors + brushed handles facing South (-Y)
    for i in range(5):
        dx = 1.60 + i * 0.585
        add_box(f"Kitchen_Door_{i}", (dx, 2.71, 0.48), (0.55, 0.025, 0.70), m_cab, bevel=0.005)
        add_box(f"Kitchen_Handle_{i}", (dx + 0.20, 2.685, 0.68), (0.018, 0.025, 0.14), m_alu, bevel=0.003)

    # Granite countertop slab with overhang (split around sink cutout at X=3.20..3.80)
    add_box("Kitchen_Counter_Left", (2.22, 3.03, 0.88), (1.92, 0.72, 0.045), m_granite, bevel=0.006)
    add_box("Kitchen_Counter_Right", (4.06, 3.03, 0.88), (0.48, 0.72, 0.045), m_granite, bevel=0.006)
    add_box("Kitchen_Counter_SinkBack", (3.50, 3.31, 0.88), (0.66, 0.16, 0.045), m_granite)
    add_box("Kitchen_Counter_SinkFront", (3.50, 2.73, 0.88), (0.66, 0.12, 0.045), m_granite)

    # Stainless Steel Recessed Sink Basin + Rim + Gooseneck Faucet (X = 3.50, Y = 3.03)
    add_box("Sink_Rim_N", (3.50, 3.24, 0.905), (0.64, 0.03, 0.012), m_steel, bevel=0.003)
    add_box("Sink_Rim_S", (3.50, 2.80, 0.905), (0.64, 0.03, 0.012), m_steel, bevel=0.003)
    add_box("Sink_Rim_W", (3.19, 3.02, 0.905), (0.03, 0.46, 0.012), m_steel, bevel=0.003)
    add_box("Sink_Rim_E", (3.81, 3.02, 0.905), (0.03, 0.46, 0.012), m_steel, bevel=0.003)
    add_box("Sink_Bottom", (3.50, 3.02, 0.74), (0.60, 0.42, 0.02), m_steel)
    add_box("Sink_Wall_N", (3.50, 3.23, 0.82), (0.60, 0.02, 0.16), m_steel)
    add_box("Sink_Wall_S", (3.50, 2.81, 0.82), (0.60, 0.02, 0.16), m_steel)
    add_box("Sink_Wall_W", (3.20, 3.02, 0.82), (0.02, 0.42, 0.16), m_steel)
    add_box("Sink_Wall_E", (3.80, 3.02, 0.82), (0.02, 0.42, 0.16), m_steel)
    add_cylinder("Sink_Drain", (3.50, 3.02, 0.753), 0.035, 0.008, m_alu)

    # Chrome Faucet (pedestal + gooseneck)
    add_cylinder("Faucet_Base", (3.50, 3.30, 0.92), 0.028, 0.04, m_steel)
    add_cylinder("Faucet_Stem", (3.50, 3.30, 1.04), 0.014, 0.24, m_steel)
    add_cylinder("Faucet_Spout", (3.50, 3.21, 1.15), 0.012, 0.19, m_steel, rot=(math.pi / 2, 0.0, 0.0))
    add_cylinder("Faucet_Nozzle", (3.50, 3.12, 1.12), 0.013, 0.06, m_steel)
    add_cylinder("Faucet_Lever", (3.56, 3.30, 0.97), 0.009, 0.09, m_steel, rot=(0.0, math.pi / 2, 0.0))

    # Backsplash & Upper Wall Cabinets
    add_box("Kitchen_Backsplash", (2.775, 3.385, 1.24), (2.95, 0.025, 0.68), m_tile, uv_tile=0.7)
    add_box("Kitchen_Upper_Carcass", (2.775, 3.21, 2.02), (2.95, 0.36, 0.72), m_cab, uv_tile=1.0)
    for i in range(5):
        dx = 1.60 + i * 0.585
        add_box(f"Kitchen_Upper_Door_{i}", (dx, 3.02, 2.02), (0.55, 0.022, 0.68), m_cab, bevel=0.005)
        add_box(f"Kitchen_Upper_Handle_{i}", (dx + 0.20, 3.00, 1.78), (0.016, 0.022, 0.12), m_alu, bevel=0.003)


def build_zesa_solar_inverter(mats: dict) -> None:
    """Build detailed Harare wall-mounted 5kVA ZESA Hybrid Solar Inverter + LiFePO4 48V Battery Bank + conduits."""
    wx = 4.39  # inner face of East wall
    iy = 0.65
    m_metal = mats["inverter_metal"]
    m_dark = mats["inverter_dark"]
    m_lcd = mats["inverter_lcd"]
    m_led_g = mats["led_green"]
    m_led_a = mats["led_amber"]
    m_red = mats["cable_red"]
    m_blk = mats["cable_black"]
    m_pvc = mats["pvc_conduit"]

    # Main 5kVA Inverter Wall Chassis (Z = 1.28..1.86)
    add_box("Inverter_Chassis", (wx - 0.09, iy, 1.58), (0.18, 0.44, 0.58), m_metal, bevel=0.012)
    add_box("Inverter_Front_Bezel", (wx - 0.182, iy, 1.58), (0.018, 0.38, 0.50), m_dark, bevel=0.008)
    # Glowing green backlit LCD status screen + status LEDs
    add_box("Inverter_LCD_Display", (wx - 0.193, iy, 1.66), (0.008, 0.16, 0.095), m_lcd)
    add_cylinder("Inverter_LED_AC", (wx - 0.194, iy - 0.11, 1.73), 0.008, 0.008, m_led_g, rot=(0.0, math.pi / 2, 0.0))
    add_cylinder("Inverter_LED_INV", (wx - 0.194, iy - 0.11, 1.68), 0.008, 0.008, m_led_g, rot=(0.0, math.pi / 2, 0.0))
    add_cylinder("Inverter_LED_CHG", (wx - 0.194, iy - 0.11, 1.63), 0.008, 0.008, m_led_a, rot=(0.0, math.pi / 2, 0.0))
    # Cooling vents on front lower bezel
    for v in range(6):
        add_box(f"Inverter_Vent_{v}", (wx - 0.192, iy, 1.40 + v * 0.025), (0.008, 0.28, 0.009), m_metal)

    # AC/Solar Breaker Sub-Box beside inverter
    add_box("ZESA_Breaker_Box", (wx - 0.055, iy + 0.40, 1.56), (0.11, 0.24, 0.30), m_pvc, bevel=0.008)
    add_box("ZESA_Breaker_Window", (wx - 0.112, iy + 0.40, 1.60), (0.01, 0.16, 0.10), m_dark)
    add_box("ZESA_Breaker_Switch", (wx - 0.118, iy + 0.40, 1.50), (0.015, 0.05, 0.04), m_red)

    # LiFePO4 48V 5kWh Battery Bank (Floor-standing / rack mounted below inverter, Z = 0.0..0.62)
    add_box("LiFePO4_Stand", (wx - 0.16, iy, 0.04), (0.32, 0.56, 0.08), m_dark, bevel=0.005)
    add_box("LiFePO4_Module_1", (wx - 0.16, iy, 0.22), (0.30, 0.52, 0.24), m_metal, bevel=0.008)
    add_box("LiFePO4_Module_2", (wx - 0.16, iy, 0.48), (0.30, 0.52, 0.24), m_metal, bevel=0.008)
    # Battery SOC green LED bars & handles
    for m_idx, mz in enumerate([0.22, 0.48]):
        add_box(f"Batt_Panel_{m_idx}", (wx - 0.312, iy, mz), (0.01, 0.44, 0.16), m_dark)
        for s in range(4):
            add_box(f"Batt_SOC_{m_idx}_{s}", (wx - 0.32, iy - 0.12 + s * 0.028, mz + 0.02), (0.006, 0.016, 0.028), m_led_g)
        add_box(f"Batt_Handle_L_{m_idx}", (wx - 0.325, iy - 0.21, mz), (0.025, 0.018, 0.11), m_dark)
        add_box(f"Batt_Handle_R_{m_idx}", (wx - 0.325, iy + 0.21, mz), (0.025, 0.018, 0.11), m_dark)

    # Heavy DC Battery Cables (Red + / Black -) connecting Inverter to LiFePO4 Battery Bank
    add_cylinder("DC_Cable_Pos", (wx - 0.10, iy - 0.10, 0.94), 0.014, 0.72, m_red)
    add_cylinder("DC_Cable_Neg", (wx - 0.10, iy - 0.04, 0.94), 0.014, 0.72, m_blk)
    # PVC Conduits running vertically up to ceiling DB & across to breaker box
    add_cylinder("PVC_Conduit_Up1", (wx - 0.04, iy - 0.06, 2.40), 0.018, 1.15, m_pvc)
    add_cylinder("PVC_Conduit_Up2", (wx - 0.04, iy + 0.06, 2.40), 0.018, 1.15, m_pvc)
    add_cylinder("PVC_Conduit_Horiz", (wx - 0.04, iy + 0.24, 1.56), 0.016, 0.26, m_pvc, rot=(math.pi / 2, 0.0, 0.0))


def build_safehouse(cache_dir: str) -> None:
    # --- CC0 PBR Materials from Poly Haven ---
    mats = {
        "parquet": make_polyhaven_pbr_mat(
            "HarareParquet_PBR", cache_dir, "herringbone_parquet", uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.85, normal_strength=0.7
        ),
        "plaster": make_polyhaven_pbr_mat(
            "CreamPlaster_PBR", cache_dir, "beige_wall_002", uv_scale=(1.0, 1.0, 1.0), roughness_mult=1.0, normal_strength=0.55
        ),
        "kitchen_tile": make_polyhaven_pbr_mat(
            "KitchenTiles_PBR", cache_dir, "brown_floor_tiles", uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.9, normal_strength=0.75
        ),
        "wood_trim": make_polyhaven_pbr_mat(
            "MukwaWoodTrim_PBR",
            cache_dir,
            "oak_wood_planks",
            uv_scale=(1.2, 1.2, 1.2),
            roughness_mult=0.85,
            normal_strength=0.6,
            tint=(0.35, 0.20, 0.11, 1.0),
        ),
        "aluminum": make_polyhaven_pbr_mat(
            "AluminumFrame_PBR",
            cache_dir,
            "metal_plate_02",
            uv_scale=(2.0, 2.0, 2.0),
            roughness_mult=0.45,
            normal_strength=0.25,
            tint=(0.78, 0.80, 0.84, 1.0),
            metallic_override=0.88,
        ),
        "inverter_metal": make_polyhaven_pbr_mat(
            "InverterMetal_PBR",
            cache_dir,
            "metal_plate_02",
            uv_scale=(2.5, 2.5, 2.5),
            roughness_mult=0.55,
            normal_strength=0.3,
            tint=(0.86, 0.88, 0.90, 1.0),
            metallic_override=0.65,
        ),
        "glass": make_simple_mat("ArchitecturalGlass", (0.78, 0.90, 0.94, 1.0), roughness=0.05, metallic=0.05, transmission=0.82, alpha=0.22),
        "burglar_iron": make_simple_mat("BurglarBarIron", (0.07, 0.07, 0.08, 1.0), roughness=0.42, metallic=0.82),
        "brass": make_simple_mat("BrassHardware", (0.78, 0.58, 0.22, 1.0), roughness=0.28, metallic=0.92),
        "granite": make_simple_mat("GraniteCounter", (0.14, 0.145, 0.155, 1.0), roughness=0.22, metallic=0.05),
        "stainless": make_simple_mat("StainlessSteel", (0.76, 0.78, 0.80, 1.0), roughness=0.22, metallic=0.95),
        "cork": make_simple_mat("CorkSurface", (0.50, 0.34, 0.19, 1.0), roughness=0.92),
        "red_string": make_simple_mat("RedString", (0.78, 0.06, 0.06, 1.0), roughness=0.65),
        "pin_red": make_simple_mat("PinRed", (0.85, 0.08, 0.08, 1.0), roughness=0.25),
        "pin_yellow": make_simple_mat("PinYellow", (0.95, 0.78, 0.10, 1.0), roughness=0.25),
        "note_yellow": make_simple_mat("NoteYellow", (0.95, 0.86, 0.30, 1.0), roughness=0.78),
        "note_red": make_simple_mat("NoteRed", (0.82, 0.22, 0.20, 1.0), roughness=0.78),
        "note_cream": make_simple_mat("NoteCream", (0.92, 0.89, 0.80, 1.0), roughness=0.80),
        "note_photo": make_simple_mat("NotePhoto", (0.28, 0.32, 0.36, 1.0), roughness=0.30),
        "note_map": make_simple_mat("NoteMap", (0.84, 0.81, 0.70, 1.0), roughness=0.82),
        "inverter_dark": make_simple_mat("InverterDark", (0.09, 0.10, 0.12, 1.0), roughness=0.38, metallic=0.4),
        "inverter_lcd": make_simple_mat(
            "InverterLCD", (0.08, 0.85, 0.35, 1.0), roughness=0.15, emission=(0.08, 0.95, 0.38, 1.0), emission_strength=3.5
        ),
        "led_green": make_simple_mat(
            "LEDGreen", (0.05, 0.95, 0.25, 1.0), roughness=0.2, emission=(0.08, 1.0, 0.28, 1.0), emission_strength=5.5
        ),
        "led_amber": make_simple_mat(
            "LEDAmber", (0.95, 0.60, 0.05, 1.0), roughness=0.2, emission=(1.0, 0.65, 0.08, 1.0), emission_strength=4.0
        ),
        "cable_red": make_simple_mat("CableRed", (0.68, 0.06, 0.06, 1.0), roughness=0.45),
        "cable_black": make_simple_mat("CableBlack", (0.05, 0.05, 0.06, 1.0), roughness=0.45),
        "pvc_conduit": make_simple_mat("PVCConduit", (0.76, 0.75, 0.72, 1.0), roughness=0.48),
        "rug": make_simple_mat("BedroomRug", (0.52, 0.26, 0.18, 1.0), roughness=0.95),
        "rug_living": make_simple_mat("LivingRug", (0.58, 0.50, 0.38, 1.0), roughness=0.95),
    }

    # 1. Architecture, trim, doors, windows
    build_architecture(cache_dir, mats)

    # 2. Bespoke Harare Safehouse Fixtures
    build_corkboard(mats)
    build_kitchen_nook(mats)
    build_zesa_solar_inverter(mats)

    # 3. REAL CC0 Photogrammetry Furniture & Props from Poly Haven
    # --- BEDROOM ---
    # Real double bed with sculpted headboard, pillows, soft mattress & bedding (headboard against West wall)
    import_polyhaven_model(
        cache_dir, "GothicBed_01", "PH_Bed_GothicBed_01", location=(-3.32, 1.85, 0.0), rot_z=math.pi / 2, scale=1.0, align_floor_z=0.0
    )
    # Real nightstand beside bed
    import_polyhaven_model(
        cache_dir, "ClassicNightstand_01", "PH_Nightstand_ClassicNightstand_01", location=(-4.12, 0.72, 0.0), rot_z=math.pi / 2, scale=1.0, align_floor_z=0.0
    )
    # Alarm clock resting flush on nightstand top (Z=0.700)
    import_polyhaven_model(
        cache_dir, "alarm_clock_01", "PH_AlarmClock_01", location=(-4.08, 0.72, 0.70), rot_z=math.pi / 2 - 0.25, scale=1.0, align_floor_z=0.700
    )
    # Real wardrobe cabinet against West wall (doors facing East into bedroom)
    import_polyhaven_model(
        cache_dir, "GothicCabinet_01", "PH_Wardrobe_GothicCabinet_01", location=(-3.90, -1.95, 0.0), rot_z=math.pi / 2, scale=0.78, align_floor_z=0.0
    )

    # --- LIVING ROOM & OPS ZONE ---
    # Real sofa facing South (-Y) toward coffee table & balcony door
    import_polyhaven_model(
        cache_dir, "Sofa_01", "PH_Sofa_01", location=(1.65, 0.85, 0.0), rot_z=0.0, scale=1.15, align_floor_z=0.0
    )
    # Real armchair angled warmly toward coffee table
    import_polyhaven_model(
        cache_dir, "ArmChair_01", "PH_ArmChair_01", location=(0.15, -0.40, 0.0), rot_z=-math.pi / 2 + 0.35, scale=1.0, align_floor_z=0.0
    )
    # Real coffee table in front of sofa (scaled 0.82 -> top height ~0.429m)
    ct = import_polyhaven_model(
        cache_dir, "CoffeeTable_01", "PH_CoffeeTable_01", location=(1.65, -0.58, 0.0), rot_z=0.0, scale=0.82, align_floor_z=0.0
    )
    # Compute exact coffee table top Z
    ct_meshes = [o for o in bpy.data.objects if o.type == "MESH" and (o.parent == ct or (o.parent and o.parent.parent == ct))]
    ct_top_z = max((o.matrix_world @ Vector(c)).z for o in ct_meshes for c in o.bound_box) if ct_meshes else 0.429

    # Props on coffee table
    import_polyhaven_model(
        cache_dir, "Lantern_01", "PH_Lantern_01_ZESA", location=(1.22, -0.42, ct_top_z), rot_z=0.3, scale=1.0, align_floor_z=ct_top_z
    )
    import_polyhaven_model(
        cache_dir, "clipboard", "PH_Clipboard_Ops", location=(1.68, -0.72, ct_top_z), rot_z=-0.28, scale=1.0, align_floor_z=ct_top_z
    )
    import_polyhaven_model(
        cache_dir, "classic_laptop", "PH_Laptop_Safehouse", location=(2.00, -0.45, ct_top_z), rot_z=2.75, scale=0.56, align_floor_z=ct_top_z
    )
    import_polyhaven_model(
        cache_dir, "potted_plant_04", "PH_TablePlant_04", location=(1.42, -0.78, ct_top_z), rot_z=0.4, scale=1.0, align_floor_z=ct_top_z
    )

    # Tall bookshelf against North wall (open shelves facing South)
    import_polyhaven_model(
        cache_dir, "Shelf_01", "PH_Shelf_01", location=(0.15, 3.24, 0.0), rot_z=0.0, scale=1.0, align_floor_z=0.0
    )
    # Encyclopedia book set on bookshelf middle shelf
    import_polyhaven_model(
        cache_dir, "book_encyclopedia_set_01", "PH_Books_Encyclopedia", location=(0.15, 3.22, 1.05), rot_z=math.pi, scale=0.92, align_floor_z=1.06
    )

    # Tall potted indoor plant by sunny balcony door
    import_polyhaven_model(
        cache_dir, "potted_plant_01", "PH_FloorPlant_01", location=(3.45, 1.35, 0.0), rot_z=0.5, scale=1.05, align_floor_z=0.0
    )

    # Contraband Stash Corner: wooden crate + 2 steel ammo boxes
    wc = import_polyhaven_model(
        cache_dir, "wooden_crate_01", "PH_Contraband_Crate", location=(3.88, -0.55, 0.0), rot_z=math.pi / 2 + 0.08, scale=1.0, align_floor_z=0.0
    )
    wc_meshes = [o for o in bpy.data.objects if o.type == "MESH" and (o.parent == wc or (o.parent and o.parent.parent == wc))]
    wc_top_z = max((o.matrix_world @ Vector(c)).z for o in wc_meshes for c in o.bound_box) if wc_meshes else 0.35
    import_polyhaven_model(
        cache_dir, "ammo_box", "PH_AmmoBox_01", location=(3.88, -0.48, wc_top_z), rot_z=0.25, scale=1.15, align_floor_z=wc_top_z
    )
    import_polyhaven_model(
        cache_dir, "ammo_box", "PH_AmmoBox_02", location=(3.46, -0.82, 0.0), rot_z=-0.45, scale=1.15, align_floor_z=0.0
    )

    # Kitchen Counter Kettle
    import_polyhaven_model(
        cache_dir, "vintage_electric_kettle", "PH_Kettle_Kitchen", location=(1.82, 3.00, 0.902), rot_z=-0.5, scale=0.92, align_floor_z=0.902
    )


def render_cycles_preview(preview_path: str, samples: int = 56) -> None:
    """Render high-quality 1280x720 Cycles CPU cutaway preview with warm Harare golden-hour sunlight."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = preview_path

    # Filmic color management
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.15

    # Warm late-afternoon Harare sky world
    world = bpy.data.worlds.new("HarareGoldenHour")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.36, 0.42, 0.54, 1.0)
    bg.inputs["Strength"].default_value = 0.55

    # 1. Warm Harare golden-hour Sun streaming through South balcony door & West window
    sun_data = bpy.data.lights.new("Harare_GoldenSun", type="SUN")
    sun_data.energy = 4.2
    sun_data.color = (1.0, 0.84, 0.62)
    sun_data.angle = math.radians(1.5)
    sun_obj = bpy.data.objects.new("Harare_GoldenSun", sun_data)
    bpy.context.collection.objects.link(sun_obj)
    # Shine from South-West toward North-East at ~32 deg elevation
    sun_obj.rotation_euler = Euler((math.radians(56), math.radians(12), math.radians(-28)), "XYZ")

    # 2. Warm interior overhead fill area light (living room)
    l_liv = bpy.data.lights.new("Living_WarmArea", type="AREA")
    l_liv.energy = 260.0
    l_liv.color = (1.0, 0.90, 0.76)
    l_liv.shape = "RECTANGLE"
    l_liv.size = 3.2
    l_liv.size_y = 2.6
    o_liv = bpy.data.objects.new("Living_WarmArea", l_liv)
    bpy.context.collection.objects.link(o_liv)
    o_liv.location = (1.6, 0.4, 3.1)

    # 3. Warm bedroom overhead fill area light
    l_bed = bpy.data.lights.new("Bedroom_WarmArea", type="AREA")
    l_bed.energy = 210.0
    l_bed.color = (1.0, 0.88, 0.72)
    l_bed.shape = "RECTANGLE"
    l_bed.size = 2.6
    l_bed.size_y = 2.8
    o_bed = bpy.data.objects.new("Bedroom_WarmArea", l_bed)
    bpy.context.collection.objects.link(o_bed)
    o_bed.location = (-2.6, 0.8, 3.1)

    # 4. Subtle warm point light inside the ZESA backup lantern on coffee table
    l_lan = bpy.data.lights.new("Lantern_Glow", type="POINT")
    l_lan.energy = 12.0
    l_lan.color = (1.0, 0.72, 0.32)
    l_lan.shadow_soft_size = 0.06
    o_lan = bpy.data.objects.new("Lantern_Glow", l_lan)
    bpy.context.collection.objects.link(o_lan)
    o_lan.location = (1.22, -0.42, 0.56)

    # Elevated 3/4 isometric cutaway camera from South-South-East showing bedroom, living room,
    # corkboard, kitchen, inverter, plant, and sliding balcony door clearly.
    cam_data = bpy.data.cameras.new("CutawayCam")
    cam_data.lens = 30.0
    cam_obj = bpy.data.objects.new("CutawayCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = Vector((1.45, -8.35, 9.15))
    target = Vector((-0.20, 0.45, 0.80))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    # Temporarily lower the solid South-West wall section slightly ONLY for the cutaway render
    # so the wardrobe & bedroom floor aren't clipped, while keeping the full balcony door intact!
    # (The GLB has already been exported before this render with full 3.0m walls.)
    for nm in ["Wall_South_Left", "Wall_South_Right", "Wall_Bedroom_South"]:
        obj = bpy.data.objects.get(nm)
        if obj:
            obj.scale.z = 0.38
            obj.location.z = 0.57

    os.makedirs(os.path.dirname(preview_path), exist_ok=True)
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.02
    try:
        bpy.ops.render.render(write_still=True)
    except RuntimeError as e:
        if "OpenImageDenoiser" in str(e) or "denoise" in str(e).lower():
            print("WARNING: Blender built without OpenImageDenoiser; retrying Cycles render without OIDN...")
            scene.cycles.use_denoising = False
            bpy.ops.render.render(write_still=True)
        else:
            raise


def main() -> None:
    args = parse_args()
    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    ensure_polyhaven_assets(args.cache)
    clear_scene()
    build_safehouse(args.cache)

    # Pack all external textures cleanly before GLB export
    bpy.ops.file.pack_all()

    # Compute mesh stats before export
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    total_verts = sum(len(o.data.vertices) for o in meshes)
    total_faces = sum(len(o.data.polygons) for o in meshes)
    print(f"FLAT3B_STATS meshes={len(meshes)} verts={total_verts} faces={total_faces}")

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_image_format="JPEG",
    )
    print(f"EXPORTED_GLB: {out_path}")

    if args.preview:
        preview_path = os.path.abspath(args.preview)
        render_cycles_preview(preview_path, samples=args.samples)
        print(f"RENDERED_PREVIEW: {preview_path}")


if __name__ == "__main__":
    main()
