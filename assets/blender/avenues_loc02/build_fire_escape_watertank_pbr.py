import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build Avenues LOC-02 fire escape & JoJo tank GLB.")
    parser.add_argument("--out", required=True, help="Output .glb path")
    return parser.parse_args(argv)


def make_pbr_mat(
    name: str,
    base_color: tuple,
    metallic: float,
    roughness: float,
    noise_scale: float,
    bump_strength: float,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 6.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.015

    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_box(bm: bmesh.types.BMesh, center: tuple, size: tuple, rot_euler: tuple = (0.0, 0.0, 0.0)) -> None:
    mat = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot_euler[2], 4, "Z")
    mat = mat @ Matrix.Rotation(rot_euler[1], 4, "Y") @ Matrix.Rotation(rot_euler[0], 4, "X")
    mat = mat @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_cyl(
    bm: bmesh.types.BMesh,
    center: tuple,
    radius: float,
    height: float,
    segs: int = 16,
    rot_euler: tuple = (0.0, 0.0, 0.0),
) -> None:
    mat = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot_euler[2], 4, "Z")
    mat = mat @ Matrix.Rotation(rot_euler[1], 4, "Y") @ Matrix.Rotation(rot_euler[0], 4, "X")
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=height,
        matrix=mat,
    )


def finalize_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def build_fire_escape(steel_mat: bpy.types.Material) -> None:
    bm = bmesh.new()
    # 3 exterior fire-escape landings (z=3.2, 6.4, 9.6) + rooftop landing (z=12.8)
    for z in (3.2, 6.4, 9.6, 12.8):
        # Outer frame
        add_box(bm, (0.0, 0.6, z), (2.6, 0.08, 0.12))
        add_box(bm, (0.0, -0.6, z), (2.6, 0.08, 0.12))
        add_box(bm, (-1.26, 0.0, z), (0.08, 1.28, 0.12))
        add_box(bm, (1.26, 0.0, z), (0.08, 1.28, 0.12))
        # Perforated grate slats
        for i in range(-10, 11):
            add_box(bm, (i * 0.115, 0.0, z + 0.03), (0.04, 1.12, 0.03))
        # Guardrails (top & mid) + balusters
        for rail_z in (z + 0.55, z + 1.05):
            add_box(bm, (0.0, -0.6, rail_z), (2.6, 0.04, 0.04))
            add_box(bm, (-1.26, 0.0, rail_z), (0.04, 1.24, 0.04))
            add_box(bm, (1.26, 0.0, rail_z), (0.04, 1.24, 0.04))
        for px in (-1.26, -0.42, 0.42, 1.26):
            add_box(bm, (px, -0.6, z + 0.53), (0.04, 0.04, 1.08))
        # Wall brackets
        for bx in (-1.1, 1.1):
            add_box(bm, (bx, 0.25, z - 0.35), (0.07, 0.9, 0.07), (math.radians(38.0), 0.0, 0.0))

    # Zigzag flights between landings
    flights = [(3.2, 6.4, 1.0), (6.4, 9.6, -1.0), (9.6, 12.8, 1.0)]
    for z0, z1, direction in flights:
        steps = 12
        dz = (z1 - z0) / steps
        x_start = -0.95 * direction
        x_end = 0.95 * direction
        dx = (x_end - x_start) / steps
        span = math.hypot(x_end - x_start, z1 - z0)
        pitch = math.atan2(z1 - z0, x_end - x_start)
        mid_x, mid_z = 0.0, (z0 + z1) * 0.5
        for sy in (-0.32, 0.32):
            add_box(bm, (mid_x, sy, mid_z), (span, 0.04, 0.14), (0.0, -pitch, 0.0))
            add_box(bm, (mid_x, sy, mid_z + 0.95), (span, 0.035, 0.035), (0.0, -pitch, 0.0))
        for s in range(steps):
            tx = x_start + (s + 0.5) * dx
            tz = z0 + (s + 0.5) * dz
            for slat in (-0.07, 0.0, 0.07):
                add_box(bm, (tx + slat * 0.4, 0.0, tz), (0.16, 0.6, 0.025))

    # Lower drop-down ladder (suspended from z=3.2m landing)
    lx, ly = -0.85, -0.55
    for rx in (lx - 0.22, lx + 0.22):
        add_box(bm, (rx, ly, 1.75), (0.045, 0.06, 3.1))
    for r in range(10):
        add_cyl(bm, (lx, ly, 0.35 + r * 0.3), 0.016, 0.44, 10, (0.0, math.pi * 0.5, 0.0))

    finalize_mesh("FireEscape_Steel", bm, steel_mat)


def build_water_tank_assembly(
    steel_mat: bpy.types.Material,
    jojo_mat: bpy.types.Material,
    galv_mat: bpy.types.Material,
) -> None:
    # Rooftop steel stand (Blender Y=+2.8 maps to Godot Z=-2.8)
    tx, ty, roof_z, stand_h = 0.75, 2.8, 12.8, 0.85
    bm_stand = bmesh.new()
    add_box(bm_stand, (0.0, 2.6, roof_z - 0.1), (4.6, 4.2, 0.2))
    for ox in (-0.75, 0.75):
        for oy in (-0.75, 0.75):
            add_box(bm_stand, (tx + ox, ty + oy, roof_z + stand_h * 0.5), (0.09, 0.09, stand_h))
    top_z = roof_z + stand_h
    for oy in (-0.75, -0.25, 0.25, 0.75):
        add_box(bm_stand, (tx, ty + oy, top_z), (1.65, 0.08, 0.08))
    for ox in (-0.75, 0.75):
        add_box(bm_stand, (tx + ox, ty, top_z), (0.08, 1.65, 0.08))
        add_box(bm_stand, (tx + ox, ty, roof_z + 0.42), (0.05, 1.5, 0.05), (math.radians(28.0), 0.0, 0.0))
    finalize_mesh("RooftopStand_Steel", bm_stand, steel_mat)

    # Ribbed dark-green 5000L JoJo tank
    bm_tank = bmesh.new()
    tank_base = top_z + 0.04
    tank_h = 2.05
    tank_r = 0.92
    add_cyl(bm_tank, (tx, ty, tank_base + tank_h * 0.5), tank_r, tank_h, 32)
    for i in range(7):
        rz = tank_base + 0.22 + i * 0.27
        add_cyl(bm_tank, (tx, ty, rz), tank_r + 0.035, 0.06, 32)
    # Domed top shoulder & inspection lid
    add_cyl(bm_tank, (tx, ty, tank_base + tank_h + 0.06), tank_r * 0.86, 0.12, 32)
    add_cyl(bm_tank, (tx, ty, tank_base + tank_h + 0.17), 0.24, 0.12, 20)
    finalize_mesh("JoJoTank_5000L", bm_tank, jojo_mat)

    # Galvanized zinc pipework (outlet manifold, riser, overflow)
    bm_pipe = bmesh.new()
    add_cyl(bm_pipe, (tx - 1.15, ty, tank_base + 0.18), 0.035, 0.55, 12, (0.0, math.pi * 0.5, 0.0))
    add_cyl(bm_pipe, (tx - 1.4, ty, roof_z + 0.54), 0.035, 1.05, 12)
    add_cyl(bm_pipe, (tx - 1.4, ty - 0.9, roof_z + 0.06), 0.035, 1.85, 12, (math.pi * 0.5, 0.0, 0.0))
    add_cyl(bm_pipe, (tx + 1.08, ty, tank_base + tank_h - 0.18), 0.028, 0.35, 12, (0.0, math.pi * 0.5, 0.0))
    add_cyl(bm_pipe, (tx + 1.24, ty, roof_z + 1.4), 0.028, 2.7, 12)
    finalize_mesh("GalvanizedPipework", bm_pipe, galv_mat)


def main() -> None:
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)

    steel_mat = make_pbr_mat("Mat_OxidizedDarkGreySteel", (0.11, 0.12, 0.13, 1.0), 0.82, 0.58, 18.0, 0.12)
    jojo_mat = make_pbr_mat("Mat_JoJoGreenPoly", (0.055, 0.185, 0.085, 1.0), 0.0, 0.62, 24.0, 0.05)
    galv_mat = make_pbr_mat("Mat_GalvanizedZinc", (0.56, 0.59, 0.61, 1.0), 0.88, 0.36, 32.0, 0.08)

    build_fire_escape(steel_mat)
    build_water_tank_assembly(steel_mat, jojo_mat, galv_mat)

    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_apply=True)


if __name__ == "__main__":
    main()
